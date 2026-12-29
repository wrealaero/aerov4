local ctx = ...
local coreGui = ctx.coreGui
local inputService = ctx.inputService
local kitImageIds = ctx.kitImageIds
local playersService = ctx.playersService
local store = ctx.store
local vape = ctx.vape
local KitRender
local Players = playersService
local player = Players.LocalPlayer
local PlayerGui = player:FindFirstChildOfClass('PlayerGui') or player:WaitForChild('PlayerGui', 10)
local teamColors = getgenv().aeroTeamColors
local PAST_KITS = 4
local FETCH_TIMEOUT = 8
local perf = ctx.core and ctx.core.perf
local FETCH_ATTEMPTS = 4
local FETCH_BACKOFF = 2
local MAX_PENDING = 3
local generation = 0
local lastKitAttempts = {}
local lastKitExhausted = {}
local lastKitCache = {}
local lastKitPending = {}
local lastKitRetry = {}
local pendingCount = 0
local savedPos
local gui
local panel
local scroll
local listLayout
local sections = {}
local rows = {}
local loop

local function resolveKitImage(kit)
	kit = kit or 'none'
	local meta = ctx.bedwars.BedwarsKitMeta and (ctx.bedwars.BedwarsKitMeta[kit] or ctx.bedwars.BedwarsKitMeta.none)
	return (meta and meta.renderImage) or kitImageIds[kit] or kitImageIds['none'] or ''
end

local function extractHistory(payload)
	if type(payload) ~= 'table' then
		return nil
	end
	if type(payload.matchHistory) == 'table' then
		return payload.matchHistory
	end
	if type(payload.data) == 'table' then
		if type(payload.data.matchHistory) == 'table' then
			return payload.data.matchHistory
		end
		if type(payload.data.history) == 'table' then
			return payload.data.history
		end
		if next(payload.data) ~= nil then
			return payload.data
		end
	end
	if type(payload.history) == 'table' then
		return payload.history
	end
	return payload
end

local function getMatchEntry(match, uid)
	if type(match) ~= 'table' or type(match.players) ~= 'table' then
		return nil
	end
	for _, entry in match.players do
		local info = entry and entry.playerInfo
		if info and tostring(info.userId) == tostring(uid) then
			return entry
		end
	end
	return nil
end

local function readLastKits(history, uid)
	if type(history) ~= 'table' then
		return nil
	end
	local matches = {}
	local order = 0
	for index, match in pairs(history) do
		if type(match) == 'table' then
			order += 1
			table.insert(matches, {
				match = match,
				time = tonumber(match.matchStartTime) or tonumber(match.startTime) or 0,
				order = order,
				index = tonumber(index) or order,
			})
		end
	end
	table.sort(matches, function(a, b)
		if a.time ~= b.time then
			return a.time > b.time
		end
		if a.index ~= b.index then
			return a.index < b.index
		end
		return a.order < b.order
	end)
	local kits = {}
	local loose = {}
	for _, record in matches do
		local entry = getMatchEntry(record.match, uid)
		local kit = entry and entry.bedwars and entry.bedwars.kit
		if type(kit) == 'string' and kit ~= '' then
			local outcome = entry.generic and string.lower(tostring(entry.generic.matchOutcome or '')) or ''
			if
				outcome == 'win'
				or outcome == 'loss'
				or outcome == 'lose'
				or outcome == 'lost'
				or outcome == 'defeat'
				or outcome == 'victory'
			then
				table.insert(kits, kit)
				if #kits >= PAST_KITS then
					break
				end
			elseif #loose < PAST_KITS then
				table.insert(loose, kit)
			end
		end
	end
	if #kits == 0 then
		kits = loose
	end
	return #kits > 0 and kits or nil
end

local function settlePending(uid)
	if lastKitPending[uid] == nil then
		return false
	end
	lastKitPending[uid] = nil
	pendingCount = math.max(pendingCount - 1, 0)
	return true
end

local function finishFetch(uid, payload, owner)
	if owner ~= generation then
		return
	end
	lastKitCache[uid] = readLastKits(extractHistory(payload), uid) or false
	settlePending(uid)
	lastKitRetry[uid] = nil
	lastKitAttempts[uid] = nil
end

local function failFetch(uid, owner)
	if owner ~= generation or not settlePending(uid) then
		return
	end
	if perf then
		perf:count('kitrender.failed')
	end
	local attempts = (lastKitAttempts[uid] or 0) + 1
	lastKitAttempts[uid] = attempts
	if attempts >= FETCH_ATTEMPTS then
		lastKitCache[uid] = false
		lastKitExhausted[uid] = true
		lastKitRetry[uid] = nil
	else
		lastKitRetry[uid] = tick() + FETCH_BACKOFF * 2 ^ (attempts - 1)
	end
end

local function expirePending()
	local now = tick()
	for uid, started in lastKitPending do
		if now - started > FETCH_TIMEOUT then
			failFetch(uid, generation)
		end
	end
end

local function consumeRequest(uid, request, owner)
	if type(request) == 'table' and type(request.andThen) == 'function' then
		local chained = pcall(function()
			request
				:andThen(function(data)
					finishFetch(uid, data, owner)
				end)
				:catch(function()
					failFetch(uid, owner)
				end)
		end)
		if not chained then
			failFetch(uid, owner)
		end
	elseif type(request) == 'table' then
		finishFetch(uid, request, owner)
	else
		failFetch(uid, owner)
	end
end

local function fetchLastKits(plr)
	local uid = plr.UserId
	expirePending()
	if lastKitCache[uid] ~= nil or lastKitPending[uid] or pendingCount >= MAX_PENDING then
		return
	end
	if lastKitRetry[uid] and tick() < lastKitRetry[uid] then
		return
	end
	local owner = generation
	lastKitPending[uid] = tick()
	pendingCount += 1
	if perf then
		perf:count('kitrender.requests')
	end
	task.spawn(function()
		local controllers = (ctx.bedwars.KnitClient and ctx.bedwars.KnitClient.Controllers)
			or (ctx.bedwars.Knit and ctx.bedwars.Knit.Controllers)
		local controller = ctx.bedwars.MatchHistoryController or (controllers and controllers.MatchHistoryController)
		local request
		if controller and type(controller.requestMatchHistory) == 'function' then
			local ok, result = pcall(function()
				return controller:requestMatchHistory(plr.Name)
			end)
			if ok then
				request = result
			end
		end
		if not request then
			pcall(function()
				request = ctx.bedwars.Client:Get('RequestMatchHistory'):CallServerAsync(plr.Name)
			end)
		end
		if not request then
			failFetch(uid, owner)
			return
		end
		consumeRequest(uid, request, owner)
	end)
end

local function currentKit(plr)
	local raw = plr:GetAttribute('PlayingAsKits')
	if type(raw) ~= 'string' then
		return nil
	end
	for kit in raw:gmatch('[%w_]+') do
		if kit ~= 'none' then
			return kit
		end
	end
	return nil
end

local draftPhase
local function pickedKits()
	local picks = {}
	local ok, draft = pcall(function()
		return ctx.bedwars.Store:getState().Draft
	end)
	if not ok or type(draft) ~= 'table' then
		return picks
	end
	local sources = {}
	if type(draft.teamData) == 'table' and type(draft.teamData.kitSelection) == 'table' then
		table.insert(sources, draft.teamData.kitSelection)
	end
	if type(draft.enemyTeamData) == 'table' then
		for _, data in draft.enemyTeamData do
			if type(data) == 'table' and type(data.kitSelection) == 'table' then
				table.insert(sources, data.kitSelection)
			end
		end
	end
	for _, source in sources do
		for key, entry in source do
			local uid = tonumber(key)
			if
				uid
				and picks[uid] == nil
				and type(entry) == 'table'
				and type(entry.kit) == 'string'
				and entry.kit ~= ''
				and entry.kit ~= 'none'
			then
				picks[uid] = { kit = entry.kit, option = entry.selectorOption }
			end
		end
	end
	return picks
end

local function collectTeams()
	local out = {}
	local myId
	local ok, state = pcall(function()
		return ctx.bedwars.Store:getState()
	end)
	local gameState = ok and state and state.Game
	local list = gameState and gameState.teams
	myId = gameState and gameState.myTeam and gameState.myTeam.id
	if type(list) == 'table' then
		for index, team in list do
			if type(team) == 'table' and type(team.members) == 'table' then
				local members = {}
				for _, member in team.members do
					local uid = type(member) == 'table' and tonumber(member.userId) or tonumber(member)
					if uid then
						table.insert(members, uid)
					end
				end
				if #members > 0 then
					local palette = teamColors[tonumber(team.id)]
					table.insert(out, {
						key = tostring(team.id or index),
						name = string.lower(tostring(team.name or (palette and palette.name) or 'team')),
						color = typeof(team.color) == 'Color3' and team.color or (palette and palette.color) or Color3.new(1, 1, 1),
						members = members,
						mine = myId ~= nil and team.id == myId,
					})
				end
			end
		end
	end
	if #out == 0 then
		local byTeam = {}
		local order = {}
		for _, plr in Players:GetPlayers() do
			local id = tonumber(plr:GetAttribute('Team'))
			if id then
				local entry = byTeam[id]
				if not entry then
					local palette = teamColors[id]
					entry = {
						key = tostring(id),
						name = palette and palette.name or ('team ' .. id),
						color = palette and palette.color or Color3.new(1, 1, 1),
						members = {},
						mine = tonumber(player:GetAttribute('Team')) == id,
					}
					byTeam[id] = entry
					table.insert(order, id)
				end
				table.insert(entry.members, plr.UserId)
			end
		end
		table.sort(order)
		for _, id in order do
			table.insert(out, byTeam[id])
		end
	end
	table.sort(out, function(a, b)
		if a.mine ~= b.mine then
			return a.mine
		end
		return false
	end)
	return out
end

local NAME_W = 80
local FACE = 18
local ROW_H = 24
local NOW_X = 104
local NOW_SIZE = 22
local PAST_X = 136
local PAST_STEP = 22
local PAST_SIZE = 18
local PANEL_WIDTH = PAST_X + PAST_KITS * PAST_STEP + 8
local C_BG = Color3.fromRGB(22, 22, 24)
local C_LINE = Color3.fromRGB(50, 50, 54)
local C_TEXT = Color3.fromRGB(210, 210, 210)
local C_DIM = Color3.fromRGB(125, 125, 130)

local function draftActive()
	local ok, state = pcall(function()
		return ctx.bedwars.Store:getState()
	end)
	local draft = ok and state and state.Draft
	if draft and draft.draftMode ~= nil then
		return true
	end
	local meta = ctx.bedwars.QueueMeta and ctx.bedwars.QueueMeta[store.queueType]
	return (meta and meta.drafting and meta.drafting.enabled and player:GetAttribute('CustomMatchRole') == nil) == true
end

local function text(parent, str, font, size, color, x, y, w, h, align)
	local l = Instance.new('TextLabel')
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, h)
	l.Font = font
	l.TextSize = size
	l.TextColor3 = color
	l.Text = str
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

local function makeSection(team)
	local frame = Instance.new('Frame')
	frame.Name = team.key
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.new(1, 0, 0, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Parent = scroll

	local layout = Instance.new('UIListLayout')
	layout.Padding = UDim.new(0, 1)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	local header = Instance.new('TextLabel')
	header.Name = 'Header'
	header.LayoutOrder = 0
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, 20)
	header.Font = Enum.Font.RobotoMono
	header.TextSize = 11
	header.RichText = true
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextYAlignment = Enum.TextYAlignment.Bottom
	header.Parent = frame

	sections[team.key] = { frame = frame, header = header }
	return sections[team.key]
end

local function makeRow(plr)
	local frame = Instance.new('Frame')
	frame.Name = tostring(plr.UserId)
	frame.Size = UDim2.new(1, 0, 0, ROW_H)
	frame.BackgroundTransparency = 1

	local face = Instance.new('ImageLabel')
	face.Name = 'Face'
	face.Position = UDim2.fromOffset(0, (ROW_H - FACE) / 2)
	face.Size = UDim2.fromOffset(FACE, FACE)
	face.BackgroundColor3 = C_LINE
	face.BorderSizePixel = 0
	face.Image = 'rbxthumb://type=AvatarHeadShot&id=' .. plr.UserId .. '&w=150&h=150'
	face.Parent = frame
	local round = Instance.new('UICorner')
	round.CornerRadius = UDim.new(0, 2)
	round.Parent = face

	local name = text(frame, '', Enum.Font.SourceSansSemibold, 14, C_TEXT, FACE + 6, 0, NAME_W - FACE - 6, ROW_H)
	name.Name = 'PName'
	name.TextTruncate = Enum.TextTruncate.AtEnd

	local slots = {}
	for i = 1, PAST_KITS + 1 do
		local size = i == 1 and NOW_SIZE or PAST_SIZE
		local x = i == 1 and NOW_X or PAST_X + (i - 2) * PAST_STEP
		local img = Instance.new('ImageLabel')
		img.Name = 'Kit' .. i
		img.BackgroundTransparency = 1
		img.Position = UDim2.fromOffset(x + ((i == 1 and NOW_SIZE or PAST_STEP) - size) / 2, (ROW_H - size) / 2)
		img.Size = UDim2.fromOffset(size, size)
		img.ScaleType = Enum.ScaleType.Fit
		img.ImageTransparency = i == 1 and 0 or 0.35
		img.Visible = false
		img.Parent = frame
		slots[i] = img
	end

	local row = { frame = frame, name = name, slots = slots }
	rows[plr.UserId] = row
	return row
end

local function updateRow(row, plr, picks)
	local shown = plr:GetAttribute('DisguiseDisplayName') or plr.DisplayName
	if row.name.Text ~= shown then
		row.name.Text = shown
	end
	row.name.TextColor3 = plr == player and Color3.new(1, 1, 1) or C_TEXT
	local pick = picks[plr.UserId]
	local picked = pick and pick.kit
	local option = pick and pick.option
	local now = picked
	if not now and draftPhase ~= 3 then
		now = currentKit(plr)
	end
	local cur = row.slots[1]
	if now then
		local image = resolveKitImage(now)
		if cur.Image ~= image then
			cur.Image = image
		end
		cur.ImageTransparency = (picked and option == 0) and 0.5 or 0
		cur.Visible = true
	else
		cur.Visible = false
	end
	local cached = lastKitCache[plr.UserId]
	if cached == nil then
		fetchLastKits(plr)
	end
	for i = 1, PAST_KITS do
		local slot = row.slots[i + 1]
		local kit = type(cached) == 'table' and cached[i]
		if kit then
			local image = resolveKitImage(kit)
			if slot.Image ~= image then
				slot.Image = image
			end
			slot.Visible = true
		else
			slot.Visible = false
		end
	end
end

local function resize()
	local camera = workspace.CurrentCamera
	local maxHeight = (camera and camera.ViewportSize.Y or 800) * 0.75
	local want = math.min(listLayout.AbsoluteContentSize.Y, maxHeight)
	scroll.Size = UDim2.new(1, 0, 0, math.max(want, 0))
	panel.Visible = want > 0
end

local function refresh()
	local drafting = false
	local askedApp = pcall(function()
		drafting = ctx.bedwars.AppController:isAppOpen('MatchDraftApp') == true
	end)
	if not askedApp then
		local readable, state = pcall(function()
			return ctx.bedwars.Store:getState()
		end)
		drafting = readable and type(state) == 'table' and type(state.Draft) == 'table' and state.Draft.draftMode ~= nil
	end
	if not drafting or not draftActive() then
		if panel then
			panel.Visible = false
		end
		return
	end
	draftPhase = nil
	pcall(function()
		draftPhase = ctx.bedwars.Store:getState().Draft.sharedData.matchDraftPhase
	end)
	local teams = collectTeams()
	local picks = pickedKits()
	local seenTeams = {}
	local seenRows = {}
	for teamIndex, team in teams do
		local section = sections[team.key] or makeSection(team)
		seenTeams[team.key] = true
		section.frame.LayoutOrder = teamIndex
		local r = math.floor(team.color.R * 255)
		local g = math.floor(team.color.G * 255)
		local b = math.floor(team.color.B * 255)
		section.header.Text = string.format(
			'<font color="rgb(%d,%d,%d)">%s</font>%s',
			r,
			g,
			b,
			team.name,
			team.mine and '  <font color="rgb(125,125,130)">you</font>' or ''
		)
		for memberIndex, uid in team.members do
			local plr = Players:GetPlayerByUserId(uid)
			if plr then
				local row = rows[uid] or makeRow(plr)
				row.frame.Parent = section.frame
				row.frame.LayoutOrder = memberIndex
				updateRow(row, plr, picks)
				seenRows[uid] = true
			end
		end
	end
	for uid, row in rows do
		if not seenRows[uid] then
			row.frame:Destroy()
			rows[uid] = nil
		end
	end
	for key, section in sections do
		if not seenTeams[key] then
			section.frame:Destroy()
			sections[key] = nil
		end
	end
	resize()
end

local function clampPosition(x, y)
	local camera = workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(1280, 720)
	return math.clamp(x, 0, math.max(view.X - 60, 0)), math.clamp(y, 0, math.max(view.Y - 30, 0))
end

local function makeGui()
	gui = Instance.new('ScreenGui')
	gui.Name = 'aerov4KitRender'
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 2000
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function()
		gui.Parent = gethui and gethui() or coreGui
	end)
	if not gui.Parent then
		gui.Parent = PlayerGui
	end

	local camera = workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local startX, startY = clampPosition(view.X - PANEL_WIDTH - 12, 70)
	panel = Instance.new('Frame')
	panel.Name = 'Panel'
	panel.Position = savedPos or UDim2.fromOffset(startX, startY)
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = C_BG
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = gui
	local round = Instance.new('UICorner')
	round.CornerRadius = UDim.new(0, 3)
	round.Parent = panel
	local stroke = Instance.new('UIStroke')
	stroke.Thickness = 1
	stroke.Color = C_LINE
	stroke.Parent = panel

	local layout = Instance.new('UIListLayout')
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = panel

	local bar = Instance.new('Frame')
	bar.Name = 'Bar'
	bar.LayoutOrder = 0
	bar.Size = UDim2.new(1, 0, 0, 22)
	bar.BackgroundTransparency = 1
	bar.Active = true
	bar.Parent = panel
	text(bar, 'kits', Enum.Font.RobotoMono, 12, C_TEXT, 8, 0, 60, 22)
	text(bar, '1 is last game', Enum.Font.RobotoMono, 10, C_DIM, 0, 1, PANEL_WIDTH - 8, 22, Enum.TextXAlignment.Right)

	local heads = Instance.new('Frame')
	heads.Name = 'Columns'
	heads.LayoutOrder = 1
	heads.Size = UDim2.new(1, 0, 0, 14)
	heads.BackgroundTransparency = 1
	heads.Parent = panel
	local ruler = Instance.new('Frame')
	ruler.Position = UDim2.new(0, 6, 1, -1)
	ruler.Size = UDim2.new(1, -12, 0, 1)
	ruler.BackgroundColor3 = C_LINE
	ruler.BorderSizePixel = 0
	ruler.Parent = heads
	text(heads, 'now', Enum.Font.RobotoMono, 10, C_TEXT, 6 + NOW_X - 3, 0, NOW_SIZE + 6, 13, Enum.TextXAlignment.Center)
	for i = 1, PAST_KITS do
		text(
			heads,
			tostring(i),
			Enum.Font.RobotoMono,
			10,
			C_DIM,
			6 + PAST_X + (i - 1) * PAST_STEP,
			0,
			PAST_STEP,
			13,
			Enum.TextXAlignment.Center
		)
	end

	scroll = Instance.new('ScrollingFrame')
	scroll.Name = 'List'
	scroll.LayoutOrder = 2
	scroll.Size = UDim2.new(1, 0, 0, 0)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 2
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.Parent = panel

	local pad = Instance.new('UIPadding')
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.Parent = scroll

	listLayout = Instance.new('UIListLayout')
	listLayout.Padding = UDim.new(0, 3)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scroll
	listLayout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(resize)

	local dragging = false
	local dragStart = nil
	local startPos = nil
	KitRender:Clean(bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = panel.Position
		end
	end))
	KitRender:Clean(inputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			local x, y = clampPosition(startPos.X.Offset + delta.X, startPos.Y.Offset + delta.Y)
			panel.Position = UDim2.fromOffset(x, y)
		end
	end))
	KitRender:Clean(inputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			savedPos = panel.Position
		end
	end))
end

local function teardown()
	if loop then
		pcall(task.cancel, loop)
		loop = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
	panel, scroll, listLayout = nil, nil, nil
	table.clear(sections)
	table.clear(rows)
	for uid in lastKitExhausted do
		lastKitCache[uid] = nil
	end
	table.clear(lastKitExhausted)
	table.clear(lastKitPending)
	table.clear(lastKitRetry)
	table.clear(lastKitAttempts)
	generation += 1
	pendingCount = 0
end

KitRender = vape.Categories.Utility:CreateModule({
	Name = 'KitRender',
	Tooltip = "shows every player's current kit and the last 4 kits they played in kit draft games, 1 is the last game",
	Function = function(callback)
		if callback then
			teardown()
			makeGui()
			loop = task.spawn(function()
				while KitRender.Enabled do
					ctx.core.diagnostics:guard('kitrender', 'refresh', refresh)
					task.wait(0.5)
				end
				loop = nil
			end)
		else
			teardown()
		end
	end,
})
