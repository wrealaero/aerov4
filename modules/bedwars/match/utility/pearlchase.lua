local ctx = ...
local collectionService = ctx.collectionService
local entitylib = ctx.entitylib
local getHotbar = ctx.getHotbar
local hotbarSwitch = ctx.hotbarSwitch
local httpService = ctx.httpService
local invItems = ctx.invItems
local lplr = ctx.lplr
local notif = ctx.notif
local playersService = ctx.playersService
local prediction = ctx.prediction
local replicatedStorage = ctx.replicatedStorage
local store = ctx.store
local switchItem = ctx.switchItem
local vape = ctx.vape
local PearlChase
local Range
local FastPearl
local LegitSwitch
local SwitchBack
local Highlight
local PEARL = 'telepearl'
local BOX = Vector3.new(1, 1, 1)
local STEP = 0.05
local MAX_FLIGHT = 6
local GROUND_DROP = 7
local MAX_TRIES = 2
local HOLD_COLOR = Color3.fromRGB(255, 214, 0)
local THROWN_COLOR = Color3.fromRGB(255, 60, 60)
local cast = RaycastParams.new()
cast.FilterType = Enum.RaycastFilterType.Include
cast.IgnoreWater = true
local gen = 0
local loopGen = 0
local busy = false
local pending = nil
local readyAt = 0
local airUntil = 0
local lockUntil = 0
local rejects = 0
local seen = {}
local flying = {}
local marks = {}
local folder

local function mapFilter()
	local map = workspace:FindFirstChild('Map')
	if not map then
		return false
	end
	cast.FilterDescendantsInstances = { map }
	return true
end

local function ownRoot()
	local ent = entitylib.character
	if entitylib.isAlive and ent and ent.RootPart and ent.RootPart.Parent then
		return ent.RootPart
	end
end

local function oneWay()
	local lag = prediction and prediction.getrawlag and prediction.getrawlag()
	if type(lag) == 'number' and lag >= 0 then
		return math.clamp(lag, 0, 0.5)
	end
	return 0.05
end

local function pearlMeta()
	return ctx.bedwars.ProjectileMeta and ctx.bedwars.ProjectileMeta[PEARL]
end

local function pearlSource()
	local meta = ctx.bedwars.ItemMeta and ctx.bedwars.ItemMeta[PEARL]
	return meta and meta.projectileSource
end

local function gameCooldown(src)
	local cd = tonumber(src and src.fireDelaySec) or 0.15
	pcall(function()
		local ev = ctx.bedwars.ClientSyncEvents.ProjectileCooldownModifierCheck:fire(cd)
		if ev and type(ev.cooldown) == 'number' then
			cd = ev.cooldown
		end
	end)
	return cd
end

local function cooldownId(src)
	return (src and src.cooldownId) or (PEARL .. '-proj-source')
end

local function gameCooling(src)
	local left = 0
	pcall(function()
		local controller = ctx.bedwars.CooldownController
		local id = cooldownId(src)
		if controller and controller:isOnCooldown(id) then
			left = tonumber(controller:getRemainingCooldown(id)) or 0
		end
	end)
	return left
end

local function effectOn(char, name)
	local value = char and char:GetAttribute('StatusEffect_' .. name)
	if type(value) == 'number' then
		return value > workspace:GetServerTimeNow() + 0.05
	end
	return value == true
end

local function cantThrow()
	if lplr:GetAttribute('FlagHolder') == true then
		return true
	end
	local char = lplr.Character
	return effectOn(char, 'grounded') or effectOn(char, 'frosted') or effectOn(char, 'silence')
end

local function findPearl()
	for _, item in invItems() do
		if item.itemType == PEARL and item.tool and item.tool.Parent and (tonumber(item.amount) or 1) > 0 then
			return item
		end
	end
end

local function handValue()
	local hand = lplr.Character and lplr.Character:FindFirstChild('HandInvItem')
	return hand and hand.Value
end

local function shooterChar(shooter)
	if typeof(shooter) == 'Instance' then
		if shooter:IsA('Player') then
			return shooter.Character
		end
		return shooter
	elseif type(shooter) == 'number' then
		local plr = playersService:GetPlayerByUserId(shooter)
		return plr and plr.Character
	end
end

local function enemyEntity(char)
	if not char or char == lplr.Character then
		return nil
	end
	for _, ent in entitylib.List do
		if ent.Character == char then
			if ent.Targetable and ent.RootPart and ent.RootPart.Parent and (ent.Health == nil or ent.Health > 0) then
				return ent
			end
			return nil
		end
	end
end

local function pointAt(origin, velocity, gravity, t)
	return origin + velocity * t - Vector3.new(0, 0.5 * gravity * t * t, 0)
end

local function nonBlocking(part)
	return part:GetAttribute('IgnoreProjectileCollision') == true or collectionService:HasTag(part, 'ProjectilesIgnore')
end

local function castBlock(from, segment)
	local total = segment.Magnitude
	local dir = segment / total
	local travelled = 0
	for _ = 1, 8 do
		local hit = workspace:Blockcast(CFrame.new(from + dir * travelled), BOX, dir * (total - travelled), cast)
		if not hit then
			return nil
		end
		if not nonBlocking(hit.Instance) then
			return hit, travelled + hit.Distance
		end
		travelled = travelled + hit.Distance + 0.3
		if travelled >= total then
			return nil
		end
	end
end

local function groundBelow(from)
	local origin = from
	local left = GROUND_DROP
	for _ = 1, 4 do
		local hit = workspace:Raycast(origin, Vector3.new(0, -left, 0), cast)
		if not hit then
			return false
		end
		if not nonBlocking(hit.Instance) then
			return true
		end
		left = left - (origin.Y - hit.Position.Y) - 0.1
		if left <= 0 then
			return false
		end
		origin = Vector3.new(hit.Position.X, hit.Position.Y - 0.1, hit.Position.Z)
	end
	return false
end

local function predictLanding(origin, velocity, gravity)
	if not mapFilter() then
		return nil
	end
	local previous = origin
	for step = 1, math.floor(MAX_FLIGHT / STEP) do
		local point = pointAt(origin, velocity, gravity, step * STEP)
		local segment = point - previous
		if segment.Magnitude > 0.001 then
			local hit, distance = castBlock(previous, segment)
			if hit then
				local landing = previous + segment.Unit * distance
				if not groundBelow(landing + Vector3.new(0, 1, 0)) then
					return nil
				end
				return landing, (step - 1) * STEP + STEP * math.clamp(distance / segment.Magnitude, 0, 1)
			end
		end
		previous = point
	end
	return nil
end

local function firstBlock(origin, velocity, gravity, duration, destination)
	if not mapFilter() then
		return origin
	end
	local previous = origin
	local steps = math.clamp(math.ceil(duration / 0.06), 8, 70)
	for step = 1, steps do
		local point = pointAt(origin, velocity, gravity, duration * step / steps)
		local segment = point - previous
		if segment.Magnitude > 0.001 then
			local hit = castBlock(previous, segment)
			if hit and (hit.Position - destination).Magnitude > 4 then
				return hit.Position
			end
		end
		previous = point
	end
end

local function aimAt(origin, destination, boost)
	local meta = pearlMeta()
	local speed = (tonumber(meta and meta.launchVelocity) or 120) * boost
	local gravity = tonumber(meta and meta.gravitationalAcceleration) or 70
	if speed <= 0 or gravity <= 0 then
		return nil
	end
	local delta = destination - origin
	local flat = Vector3.new(delta.X, 0, delta.Z)
	local range = flat.Magnitude
	if range < 1 then
		return nil
	end
	local disc = speed ^ 4 - gravity * (gravity * range ^ 2 + 2 * delta.Y * speed ^ 2)
	if disc < 0 then
		return nil
	end
	local best
	for _, sign in { -1, 1 } do
		local angle = math.atan((speed ^ 2 + sign * math.sqrt(disc)) / (gravity * range))
		local flatSpeed = math.cos(angle) * speed
		if flatSpeed > 0.001 then
			local duration = range / flatSpeed
			local velocity = flat.Unit * flatSpeed + Vector3.new(0, math.sin(angle) * speed, 0)
			if duration <= MAX_FLIGHT then
				local block = firstBlock(origin, velocity, gravity, duration, destination)
				if not block then
					return velocity, duration
				end
				local miss = (block - destination).Magnitude
				if not best or miss < best.miss then
					best = { velocity = velocity, duration = duration, miss = miss }
				end
			end
		end
	end
	return nil, nil, best
end

local function solve(origin, destination, preferBoost)
	local best
	for _, boost in (preferBoost and { 2, 1 } or { 1, 2 }) do
		local velocity, duration, blocked = aimAt(origin, destination, boost)
		if velocity then
			return velocity, duration, boost > 1
		end
		if blocked and (not best or blocked.miss < best.miss) then
			best = blocked
			best.boosted = boost > 1
		end
	end
	if best then
		return best.velocity, best.duration, best.boosted
	end
end

local function newId()
	return httpService:GenerateGUID(false):sub(1, 8):upper()
end

local function sendPearl(pearl, origin, selfPos, velocity)
	local source = pearlSource()
	if not source then
		return false
	end
	local shotId = newId()
	local launch = { shotId = newId(), drawDurationSec = math.max(1, tonumber(source.maxStrengthChargeSec) or 0) }
	local localProj
	pcall(function()
		localProj = ctx.bedwars.ProjectileController:createLocalProjectile(
			source,
			PEARL,
			PEARL,
			origin,
			shotId,
			velocity,
			launch,
			nil,
			nil,
			pearl.tool
		)
	end)
	local done = false
	local accepted = false
	task.spawn(function()
		local ok, res = pcall(function()
			local name = type(ctx.remotes.FireProjectile) == 'string' and ctx.remotes.FireProjectile ~= '' and ctx.remotes.FireProjectile
				or 'ProjectileFire'
			return ctx.bedwars.Client
				:Get(name)
				:CallServer(pearl.tool, PEARL, PEARL, origin, selfPos, velocity, shotId, launch, workspace:GetServerTimeNow() - 0.045)
		end)
		if ok and type(res) == 'table' and res.accepted == true then
			accepted = true
			if typeof(res.model) == 'Instance' then
				pcall(function()
					res.model.Parent = replicatedStorage
				end)
			end
		end
		done = true
	end)
	local limit = os.clock() + 1.5
	while not done and os.clock() < limit do
		task.wait()
	end
	if not accepted and localProj and typeof(localProj) == 'Instance' and localProj.Parent then
		pcall(function()
			localProj:Destroy()
		end)
	end
	return accepted
end

local function equipPearl(tool)
	local hand = lplr.Character and lplr.Character:FindFirstChild('HandInvItem')
	if not hand then
		return false
	end
	if hand.Value == tool then
		return true
	end
	if LegitSwitch.Enabled then
		local slot = getHotbar(tool)
		if slot then
			hotbarSwitch(slot)
			local limit = os.clock() + 0.35
			while hand.Value ~= tool and os.clock() < limit do
				task.wait()
			end
		end
	end
	if hand.Value ~= tool then
		switchItem(tool, 0)
	end
	if hand.Value ~= tool then
		return false
	end
	task.wait(math.clamp(oneWay() + 0.03, 0.05, 0.25))
	return hand.Value == tool
end

local function restoreHand(tool, before, beforeSlot)
	local now = handValue()
	if now ~= nil and now ~= tool then
		return
	end
	if not (before and before.Parent) then
		return
	end
	if LegitSwitch.Enabled and beforeSlot ~= nil then
		hotbarSwitch(beforeSlot)
	end
	if handValue() ~= before then
		switchItem(before, 0)
	end
end

local function targetAlive(c)
	return enemyEntity(c.char) ~= nil and os.clock() <= c.expires
end

local function chase(c, myGen)
	local src = pearlSource()
	if not src then
		return
	end
	local function live()
		return PearlChase.Enabled and myGen == gen and ownRoot() ~= nil
	end
	local function refresh()
		local newer = pending
		if newer and newer ~= c then
			pending = nil
			if targetAlive(newer) then
				c = newer
			end
		end
	end
	while live() do
		refresh()
		if not targetAlive(c) then
			return
		end
		local left = math.max(readyAt - os.clock(), gameCooling(src))
		if left <= 0.004 then
			break
		end
		task.wait(math.min(left, 0.1))
	end
	if not live() then
		return
	end
	refresh()
	if not targetAlive(c) or cantThrow() or os.clock() < airUntil then
		return
	end
	local pearl = findPearl()
	if not pearl then
		return
	end

	local before = handValue()
	local beforeSlot = store.inventory and store.inventory.hotbarSlot
	local moved = before ~= pearl.tool
	local rootNow = ownRoot()
	if not rootNow then
		return
	end
	local firstVelocity = solve(rootNow.Position + Vector3.new(0, 1.5, 0), c.landing, FastPearl.Enabled)
	if not firstVelocity then
		return
	end
	local flight = nil
	local tried = false
	lockUntil = math.huge
	pcall(function()
		if moved and not equipPearl(pearl.tool) then
			return
		end
		for attempt = 1, MAX_TRIES do
			if not (live() and targetAlive(c)) or cantThrow() then
				return
			end
			if handValue() ~= pearl.tool and not equipPearl(pearl.tool) then
				return
			end
			local root = ownRoot()
			if not root then
				return
			end
			local origin = root.Position + Vector3.new(0, 1.5, 0)
			local velocity, duration, boosted = solve(origin, c.landing, FastPearl.Enabled and attempt == 1)
			if not velocity then
				return
			end
			tried = true
			if sendPearl(pearl, origin, root.Position, velocity) then
				flight = duration
				return
			end
			if boosted then
				local slow, slowDuration = aimAt(origin, c.landing, 1)
				if slow and sendPearl(pearl, origin, root.Position, slow) then
					flight = slowDuration
					return
				end
			end
			task.wait(0.12)
		end
	end)
	if moved and (not LegitSwitch.Enabled or SwitchBack.Enabled) then
		pcall(restoreHand, pearl.tool, before, beforeSlot)
	end
	lockUntil = os.clock() + 0.3
	if flight then
		rejects = 0
		local cd = gameCooldown(src)
		readyAt = os.clock() + cd + 0.03
		airUntil = os.clock() + flight + 0.5
		pcall(function()
			ctx.bedwars.CooldownController:setOnCooldown(cooldownId(src), cd, {})
		end)
	elseif tried then
		rejects = rejects + 1
		readyAt = os.clock() + math.min(0.25 * 2 ^ (rejects - 1), 2)
	end
end

local function drain(myGen)
	while PearlChase.Enabled and myGen == gen do
		local c = pending
		pending = nil
		if not c then
			break
		end
		if os.clock() <= c.expires then
			pcall(chase, c, myGen)
		end
	end
	if myGen == gen then
		busy = false
	end
end

local function submit(c)
	pending = c
	if busy then
		return
	end
	busy = true
	task.spawn(drain, gen)
end

local function handle(char, origin, velocity)
	local meta = pearlMeta()
	local gravity = tonumber(meta and meta.gravitationalAcceleration) or 70
	local landing, landTime = predictLanding(origin, velocity, gravity)
	local now = os.clock()
	if char == lplr.Character then
		airUntil = math.max(airUntil, now + (landTime or 2) + 0.4)
		return
	end
	if not enemyEntity(char) then
		return
	end
	for key, f in flying do
		if now > f.till then
			flying[key] = nil
		end
	end
	flying[char] = { till = now + (landTime or MAX_FLIGHT) + 0.5 }
	local root = ownRoot()
	if not (root and landing) then
		return
	end
	if (origin - root.Position).Magnitude > Range.Value then
		return
	end
	submit({ char = char, landing = landing, expires = now + landTime + 2 })
end

local function onLaunch(data)
	if not PearlChase.Enabled or type(data) ~= 'table' or data.projectileType ~= PEARL then
		return
	end
	local origin, velocity = data.origin, data.launchVelocity
	if typeof(origin) ~= 'Vector3' or typeof(velocity) ~= 'Vector3' then
		return
	end
	local char = shooterChar(data.shooter)
	if not char then
		return
	end
	local key = data.projectile or (tostring(origin) .. tostring(velocity))
	local now = os.clock()
	if seen[key] then
		return
	end
	seen[key] = now
	for k, t in seen do
		if now - t > 6 then
			seen[k] = nil
		end
	end
	task.spawn(pcall, handle, char, origin, velocity)
end

local function onDestroy(data)
	if type(data) ~= 'table' or data.projectileType ~= PEARL then
		return
	end
	local proj = data.projectile
	local uid = typeof(proj) == 'Instance' and proj:GetAttribute('ProjectileShooter') or nil
	if type(uid) ~= 'number' then
		return
	end
	if uid == lplr.UserId then
		airUntil = 0
		return
	end
	local plr = playersService:GetPlayerByUserId(uid)
	local char = plr and plr.Character
	if char then
		flying[char] = nil
	end
end

local function onStart(data)
	if type(data) == 'table' and data.projectileType == PEARL and os.clock() < lockUntil then
		pcall(function()
			data:setCancelled(true)
		end)
	end
end

local function holdsPearl(char)
	local held = char:FindFirstChild('PublicHandInvItem')
	if held and held:IsA('ObjectValue') and held.Value and held.Value.Name == PEARL then
		return true
	end
	return char:FindFirstChild(PEARL) ~= nil
end

local function clearMarks()
	for char, mark in marks do
		mark:Destroy()
		marks[char] = nil
	end
end

local function paint(char, color)
	local mark = marks[char]
	if not color then
		if mark then
			mark:Destroy()
			marks[char] = nil
		end
		return
	end
	if not mark or not mark.Parent then
		mark = Instance.new('Highlight')
		mark.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		mark.FillTransparency = 0.55
		mark.OutlineTransparency = 0
		mark.Adornee = char
		if not folder or not folder.Parent then
			folder = Instance.new('Folder')
			folder.Name = 'PearlChaseHighlights'
			folder.Parent = vape.gui
		end
		mark.Parent = folder
		marks[char] = mark
	end
	if mark.Adornee ~= char then
		mark.Adornee = char
	end
	mark.FillColor = color
	mark.OutlineColor = color
end

local function highlightLoop(myLoop)
	local function step()
		local now = os.clock()
		local present = {}
		for _, ent in entitylib.List do
			local char = ent.Character
			if ent.Player and ent.Targetable and char and char.Parent and char ~= lplr.Character then
				present[char] = true
				local f = flying[char]
				if f and now > f.till then
					flying[char] = nil
					f = nil
				end
				if f then
					paint(char, THROWN_COLOR)
				elseif holdsPearl(char) then
					paint(char, HOLD_COLOR)
				else
					paint(char, nil)
				end
			end
		end
		for char in marks do
			if not present[char] then
				paint(char, nil)
			end
		end
		task.wait(0.2)
	end
	while PearlChase.Enabled and Highlight.Enabled and myLoop == loopGen do
		local ok, err = pcall(step)
		if not ok then
			ctx.core.diagnostics:report('module', 'PearlChase', tostring(err))
			task.wait(1)
		end
	end
	if myLoop == loopGen then
		clearMarks()
	end
end

local function startHighlight()
	if PearlChase.Enabled and Highlight.Enabled then
		loopGen = loopGen + 1
		task.spawn(highlightLoop, loopGen)
	end
end

local function keep(conn)
	PearlChase:Clean(function()
		pcall(function()
			if conn.Disconnect then
				conn:Disconnect()
			elseif conn.Destroy then
				conn:Destroy()
			end
		end)
	end)
end

PearlChase = vape.Categories.Utility:CreateModule({
	Name = 'PearlChase',
	Function = function(callback)
		gen = gen + 1
		loopGen = loopGen + 1
		busy = false
		pending = nil
		lockUntil = 0
		table.clear(seen)
		table.clear(flying)
		if not callback then
			clearMarks()
			return
		end
		readyAt, airUntil, rejects = 0, 0, 0
		startHighlight()
		local events = ctx.bedwars.ClientSyncEvents
		local hooked = false
		for name, handler in { ProjectileLaunched = onLaunch, ProjectileDestroy = onDestroy, StartLaunchProjectile = onStart } do
			local signal = events and events[name]
			if signal then
				local ok, conn = pcall(function()
					return signal:connect(handler)
				end)
				if ok and conn then
					keep(conn)
					if name == 'ProjectileLaunched' then
						hooked = true
					end
				end
			end
		end
		if not hooked then
			notif('PearlChase', 'couldnt hook pearl throws, try turning it off and on gng', 6, 'alert')
		end
	end,
	Tooltip = 'when an enemy in range throws a pearl, throws yours to the same landing spot',
})
Range = PearlChase:CreateSlider({
	Name = 'Range',
	Min = 10,
	Max = 200,
	Default = 120,
	Suffix = 'studs',
})
FastPearl = PearlChase:CreateToggle({
	Name = 'Fast pearl',
	Default = true,
	Tooltip = 'throws ur pearl at double speed so it lands before theirs',
})
LegitSwitch = PearlChase:CreateToggle({
	Name = 'Legit switch',
	Default = true,
	Tooltip = 'switches slots like a real player instead of snapping to the pearl',
	Function = function(enabled)
		if SwitchBack and SwitchBack.Object then
			SwitchBack.Object.Visible = enabled
		end
	end,
})
SwitchBack = PearlChase:CreateToggle({
	Name = 'Switch back',
	Default = true,
	Darker = true,
	Visible = LegitSwitch.Enabled,
	Tooltip = 'goes back to what u were holding after the throw',
})
Highlight = PearlChase:CreateToggle({
	Name = 'Highlight',
	Tooltip = 'enemies holding a pearl glow yellow, ones with a pearl in the air glow red',
	Function = function(enabled)
		if enabled then
			startHighlight()
		else
			loopGen = loopGen + 1
			clearMarks()
		end
	end,
})
