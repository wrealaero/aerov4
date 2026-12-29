local ctx = ...
local collectionService = ctx.collectionService
local replicatedStorage = ctx.replicatedStorage
local scanDescendants = ctx.scanDescendants
local vape = ctx.vape
local RIPE_TAG = 'HarvestableCrop'
local kinds = {
	chicken_egg_block = {
		stages = { 13.75, 13.75, 13.75, 13.75 },
		learn = true,
		icons = { 'chicken_egg', 'throwable_egg' },
	},
	carrot = { stages = { 35, 40, 45 }, icons = { 'carrot_seeds', 'carrot' } },
	melon = { stages = { 40, 50, 50 }, icons = { 'melon_seeds', 'melon' } },
	pumpkin = { stages = { 15, 15, 15 }, icons = { 'pumpkin_seeds', 'pumpkin' } },
}
local plots = {}
local partKeys = setmetatable({}, { __mode = 'k' })
local pending = {}
local stageTimeCache = {}
local stageObs = {}
local convOf = {}
local convLocked = {}
local iconCache = {}
local noted = {}
local owners = {}
local listeners = {}
local connections = {}
local scan
local Plots = {}

local function bind(group, signal, callback)
	local connection = signal:Connect(callback)
	table.insert(group, connection)
	return connection
end

local function disconnect(group)
	for _, connection in group do
		connection:Disconnect()
	end
	table.clear(group)
end

local function note(kind, label, text)
	local key = kind .. ':' .. label
	if noted[key] then
		return
	end
	noted[key] = true
	pcall(function()
		ctx.core.diagnostics:report('KitPlots', kind, label .. ': ' .. text)
	end)
end

local function release(plot)
	for owner, handlers in listeners do
		if handlers.onRelease then
			local ok, err = pcall(handlers.onRelease, plot)
			if not ok then
				note(plot.type or 'plot', 'listener ' .. tostring(owner), tostring(err))
			end
		end
	end
end

local function announce(plot)
	for owner, handlers in listeners do
		if handlers.onAttach then
			local ok, err = pcall(handlers.onAttach, plot)
			if not ok then
				note(plot.type or 'plot', 'listener ' .. tostring(owner), tostring(err))
			end
		end
	end
end

local function stageTimes(kind)
	local cached = stageTimeCache[kind]
	if cached == nil then
		local list
		if not kinds[kind].learn then
			if vape.ThreadFix then
				setthreadidentity(8)
			end
			local ok, config = pcall(function()
				return require(replicatedStorage.TS.crop['crop-meta']).getCropConfig(kind)
			end)
			if ok and type(config) == 'table' and type(config.stages) == 'table' then
				list = {}
				for _, stage in config.stages do
					list[#list + 1] = tonumber(stage.time) or 0
				end
			end
		end
		if not list or #list == 0 or (list[1] or 0) <= 0 then
			list = table.clone(kinds[kind].stages)
		end
		stageTimeCache[kind] = list
		cached = list
	end
	local obs = stageObs[kind]
	if obs and obs.list then
		return obs.list
	end
	return cached
end

local function learnStage(kind, seconds)
	if not kinds[kind].learn then
		return
	end
	if seconds < 8 or seconds > 20 then
		note(kind, 'rejected stage time', string.format('%.1f s is outside the 8 to 20 s window', seconds))
		return
	end
	local obs = stageObs[kind]
	if not obs then
		obs = { sum = 0, n = 0 }
		stageObs[kind] = obs
	end
	obs.sum += seconds
	obs.n += 1
	local each = obs.sum / obs.n
	local list = {}
	for i = 1, #stageTimes(kind) do
		list[i] = each
	end
	obs.list = list
end

local function stageOf(part)
	local best
	for _, child in part:GetChildren() do
		local n = tonumber(child.Name:match('^stage_(%d+)$'))
		if n and (not best or n > best) then
			best = n
		end
	end
	return best
end

local function trackStage(plot, now)
	local part = plot.part
	if not part or plot.ripe then
		return
	end
	local n = stageOf(part)
	if n == nil or n == plot.stage then
		return
	end
	local prev = plot.stage
	plot.stage = n
	if prev == nil then
		if plot.freshAt then
			if now - plot.freshAt < 2 then
				plot.stageAt = plot.freshAt
				if n == 1 and not convLocked[plot.type] then
					convOf[plot.type] = 'start'
				end
			else
				plot.stageAt = now
				if n == 1 then
					learnStage(plot.type, now - plot.freshAt)
					if not convLocked[plot.type] then
						convOf[plot.type] = 'end'
					end
				end
			end
		else
			plot.stageAt = nil
			plot.seenAt = plot.seenAt or now
		end
	else
		if plot.stageAt and n == prev + 1 then
			learnStage(plot.type, now - plot.stageAt)
		end
		plot.stageAt = now
	end
end

local function remaining(plot, now)
	if plot.ripe then
		return nil
	end
	local list = stageTimes(plot.type)
	local count = #list
	local n = plot.stage
	local stageAt = plot.stageAt
	if n == nil then
		if not plot.freshAt then
			return nil
		end
		n = 0
		stageAt = plot.freshAt
	end
	local first = (convOf[plot.type] or 'start') == 'start' and math.max(n, 1) or n + 1
	local left = 0
	for i = first + 1, count do
		left += list[i] or 0
	end
	local current = list[first] or 0
	if stageAt then
		left += math.max(current - (now - stageAt), 0)
		return left, true
	end
	left += math.max((current - (now - (plot.seenAt or now))) / 2, 0)
	return left, false
end

local function progress(plot, now)
	if plot.ripe then
		return 1
	end
	local left = remaining(plot, now)
	if not left then
		return 0
	end
	local total = 0
	for _, time in stageTimes(plot.type) do
		total += time
	end
	if total <= 0 then
		return 0
	end
	return math.clamp(1 - left / total, 0, 0.98)
end

local function plotKey(part)
	local position = part.Position
	return string.format('%d,%d,%d', math.floor(position.X * 2 + 0.5), math.floor(position.Y * 2 + 0.5), math.floor(position.Z * 2 + 0.5))
end

local function dropPlot(key)
	local plot = plots[key]
	if plot then
		if plot.conn then
			plot.conn:Disconnect()
			plot.conn = nil
		end
		release(plot)
		plots[key] = nil
	end
end

local function ripen(plot, now)
	local list = stageTimes(plot.type)
	if plot.stageAt and plot.stage and plot.stage >= #list and plot.stage > 0 then
		local waited = now - plot.stageAt
		if waited < 1.5 then
			convOf[plot.type] = 'end'
		else
			convOf[plot.type] = 'start'
			learnStage(plot.type, waited)
		end
		convLocked[plot.type] = true
	end
	plot.ripe = true
end

local attach

function attach(part, existing)
	if partKeys[part] or pending[part] then
		return
	end
	if not kinds[part.Name] or not kinds[part.Name].stages or not part:IsA('BasePart') then
		return
	end
	local owner = part:GetAttribute('PlacedByUserId')
	if type(owner) ~= 'number' then
		pending[part] = part:GetAttributeChangedSignal('PlacedByUserId'):Connect(function()
			if type(part:GetAttribute('PlacedByUserId')) == 'number' then
				local conn = pending[part]
				pending[part] = nil
				if conn then
					conn:Disconnect()
				end
				attach(part, existing)
			end
		end)
		return
	end

	local key = plotKey(part)
	local ripe = collectionService:HasTag(part, RIPE_TAG)
	local now = os.clock()
	local plot = plots[key]

	if plot and plot.type == part.Name then
		plot.part = part
		plot.owner = owner
		if plot.goneAt and not plot.ripe then
			local back = stageOf(part)
			if back ~= plot.stage then
				plot.stage, plot.stageAt, plot.seenAt = back, nil, now
			end
		end
		plot.goneAt = nil
		if ripe and not plot.ripe then
			ripen(plot, now)
		elseif not ripe and plot.ripe then
			plot.ripe = false
			plot.stage, plot.stageAt, plot.seenAt = nil, nil, now
			plot.freshAt = now
		end
	else
		if plot then
			if plot.conn then
				plot.conn:Disconnect()
				plot.conn = nil
			end
			release(plot)
		end
		local fresh = not ripe and not existing
		if fresh and workspace.StreamingEnabled then
			local first = stageOf(part)
			fresh = first == nil or first <= 1
		end
		plot = {
			key = key,
			type = part.Name,
			owner = owner,
			part = part,
			ripe = ripe,
			freshAt = fresh and now or nil,
			seenAt = now,
		}
		plots[key] = plot
	end
	if not plot.conn then
		plot.conn = part.ChildAdded:Connect(function()
			trackStage(plot, os.clock())
		end)
	end
	trackStage(plot, now)
	partKeys[part] = key
	announce(plot)
end

local function detach(part)
	local conn = pending[part]
	if conn then
		conn:Disconnect()
		pending[part] = nil
	end
	local key = partKeys[part]
	if key then
		partKeys[part] = nil
		local plot = plots[key]
		if plot and plot.part == part then
			plot.part = nil
			plot.goneAt = os.clock()
			if plot.conn then
				plot.conn:Disconnect()
				plot.conn = nil
			end
			release(plot)
		end
	end
end

local function stop()
	if scan then
		scan.cancelled = true
		scan = nil
	end
	disconnect(connections)
	for part, conn in pending do
		conn:Disconnect()
	end
	table.clear(pending)
	for key in plots do
		dropPlot(key)
	end
	table.clear(partKeys)
end

local function start()
	stop()

	for _, object in collectionService:GetTagged(RIPE_TAG) do
		attach(object, true)
	end

	scan = scanDescendants(workspace, function(object)
		if kinds[object.Name] and kinds[object.Name].stages then
			attach(object, true)
		end
	end)

	bind(connections, workspace.DescendantAdded, function(object)
		if kinds[object.Name] and kinds[object.Name].stages then
			attach(object, false)
		end
	end)

	bind(connections, workspace.DescendantRemoving, function(object)
		if partKeys[object] or pending[object] then
			detach(object)
		end
	end)

	bind(connections, collectionService:GetInstanceAddedSignal(RIPE_TAG), function(object)
		local key = partKeys[object]
		local plot = key and plots[key]
		if plot and plot.part == object then
			if not plot.ripe then
				ripen(plot, os.clock())
			end
		else
			attach(object, true)
		end
	end)

	bind(connections, collectionService:GetInstanceRemovedSignal(RIPE_TAG), function(object)
		local key = partKeys[object]
		local plot = key and plots[key]
		if plot and plot.part == object and plot.ripe then
			plot.ripe = false
			plot.stage, plot.stageAt = nil, nil
			plot.seenAt = os.clock()
			plot.freshAt = os.clock()
		end
	end)
end

function Plots.clock(seconds)
	seconds = math.max(0, math.ceil(seconds))
	return string.format('%d:%02d', math.floor(seconds / 60), seconds % 60)
end

function Plots.readyWord(kind)
	return kind == 'chicken_egg_block' and 'hatched' or 'ripe'
end

function Plots.timerWord(kind, left)
	if not left then
		return '?'
	end
	if left <= 0 then
		return 'soon'
	end
	return Plots.clock(left)
end

function Plots.label(plot, now)
	if plot.ripe then
		return Plots.readyWord(plot.type), true
	end
	trackStage(plot, now)
	local left, exact = remaining(plot, now)
	return Plots.timerWord(plot.type, left), exact
end

function Plots.iconOf(kind)
	local cached = iconCache[kind]
	if cached then
		return cached
	end
	local def = kinds[kind]
	for _, name in def and def.icons or {} do
		local game = ctx.bedwars
		local getIcon = game and game.getIcon
		local ok, icon = false, nil
		if getIcon then
			ok, icon = pcall(getIcon, { itemType = name }, true)
		end
		if ok and type(icon) == 'string' and icon ~= '' then
			iconCache[kind] = icon
			return icon
		end
	end
	note(kind, 'no icon', 'none of ' .. table.concat(def and def.icons or {}, ', ') .. ' has an image in the item meta')
	return ''
end

function Plots.acquire(owner)
	owners[owner] = true
	if not scan and #connections == 0 then
		start()
	end
end

function Plots.release(owner)
	owners[owner] = nil
	if next(owners) == nil then
		stop()
	end
end

function Plots.listen(owner, handlers)
	listeners[owner] = handlers
	for _, plot in plots do
		if plot.part and handlers.onAttach then
			pcall(handlers.onAttach, plot)
		end
	end
end

function Plots.unlisten(owner)
	listeners[owner] = nil
end

function Plots.running()
	return scan ~= nil or #connections > 0
end

function Plots.listenerCount()
	local count = 0
	for _ in listeners do
		count += 1
	end
	return count
end

Plots.kinds = kinds
Plots.plots = plots
Plots.ripeTag = RIPE_TAG
Plots.stageTimes = stageTimes
Plots.trackStage = trackStage
Plots.remaining = remaining
Plots.progress = progress
Plots.detach = detach
Plots.dropPlot = dropPlot

ctx.kitPlots = Plots
