local ctx = ...
local cloneref = ctx.cloneref
local formatNumber = ctx.formatNumber
local leaderboardText = ctx.leaderboardText
local lplr = ctx.lplr
local newHooks = ctx.newHooks
local notif = ctx.notif
local placementOff = ctx.placementOff
local rankByName = ctx.rankByName
local rankList = ctx.rankList
local rankProps = ctx.rankProps
local replicatedStorage = ctx.replicatedStorage
local run = ctx.run
local runService = ctx.runService
local tryRequire = ctx.tryRequire
local vape = ctx.vape
local LobbySpoofer
local sections = {}
local info = {
	LeaderboardSpoof = { toggle = 'leaderboard', prefix = 'leaderboard' },
	PlayerProfileSpoof = { toggle = 'profile', prefix = 'profile' },
	SetPlayerLevel = { toggle = 'player level', prefix = '' },
	SetPlayerWins = { toggle = 'player wins', prefix = '' },
	WinstreakSpoofer = { toggle = 'winstreak', prefix = 'winstreak' },
	StatsBoardSpoof = { toggle = 'stats board', prefix = 'stats' },
	LARPKits = { toggle = 'own kits', prefix = '' },
	LARPBedCoins = { toggle = 'bed coins', prefix = '' },
	NametagSpoof = { toggle = 'nametag', prefix = 'nametag' },
}

LobbySpoofer = vape.Categories.Minigames:CreateModule({
	Name = 'LobbySpoofer',
	Function = function()
		for _, s in sections do
			s.sync()
		end
	end,
	Tooltip = 'fake stuff in the lobby (client sided), turn on the spoofs u want then turn this on',
})

local function section(settings)
	local meta = info[settings.Name] or { toggle = settings.Name:lower(), prefix = settings.Name:lower() }
	local fn = settings.Function or function() end
	local s = { Enabled = false, Name = settings.Name, Connections = {} }
	local wants = {}
	local opts = {}

	local function open()
		return s.toggle ~= nil and s.toggle.Enabled
	end

	local function paint()
		local show = open()
		for _, opt in opts do
			pcall(function()
				opt.Object.Visible = show and wants[opt]
			end)
		end
	end

	function s.sync()
		local should = LobbySpoofer.Enabled and open()
		if should and not s.Enabled then
			s.Enabled = true
			task.spawn(fn, true)
		elseif not should and s.Enabled then
			s.Enabled = false
			for _, conn in s.Connections do
				pcall(function()
					conn:Disconnect()
				end)
			end
			table.clear(s.Connections)
			task.spawn(fn, false)
		end
	end

	function s:Clean(callback)
		if typeof(callback) == 'Instance' then
			table.insert(self.Connections, {
				Disconnect = function()
					callback:ClearAllChildren()
					callback:Destroy()
				end,
			})
		elseif type(callback) == 'function' then
			table.insert(self.Connections, { Disconnect = callback })
		else
			table.insert(self.Connections, callback)
		end
	end

	function s:SetOptionVisible(opt, show)
		wants[opt] = show and true or false
		if open() and opt.Object then
			opt.Object.Visible = wants[opt]
		end
	end

	setmetatable(s, {
		__index = function(_, key)
			if type(key) == 'string' and key:sub(1, 6) == 'Create' and type(LobbySpoofer[key]) == 'function' then
				return function(_, optionsettings)
					local want = optionsettings.Visible ~= false
					if optionsettings.Name then
						local lowered = tostring(optionsettings.Name):lower()
						optionsettings.Name = meta.prefix ~= '' and (meta.prefix .. ' ' .. lowered) or lowered
					end
					local opt = LobbySpoofer[key](LobbySpoofer, optionsettings)
					wants[opt] = want
					table.insert(opts, opt)
					paint()
					return opt
				end
			end
			return nil
		end,
	})

	s.toggle = LobbySpoofer:CreateToggle({
		Name = meta.toggle,
		Tooltip = settings.Tooltip,
		Function = function()
			paint()
			s.sync()
		end,
	})
	table.insert(sections, s)
	return s
end

run(function()
	local LeaderboardSpoof
	local BoardDrop
	local PositionSlider
	local RankSlider
	local AmountSlider
	local ShowToggle
	local saved = nil
	local pending = 0

	local rankMeta = tryRequire(function()
		return require(replicatedStorage.TS.rank['rank-meta']).RankMeta
	end)
	local rankUtil = tryRequire(function()
		return require(replicatedStorage.TS.rank['rank-util']).RankUtil
	end)

	local function boardKey()
		local board = BoardDrop.Value
		if board == 'Ranked' then
			local key = 'RankPoints_S15'
			pcall(function()
				key = rankUtil.activeRankMeta.leaderboard
			end)
			return key, true
		elseif board == 'Overall Wins' then
			return 'OverallWins', false
		elseif board == 'Monthly Wins' then
			return 'Wins', false
		elseif board == 'Top Gifters' then
			return 'gift_leaderboard', false
		end
		return nil, false
	end

	local function rankDisplay(points)
		if not rankMeta then
			return nil
		end
		local division = math.min(math.floor(points / 100), 24)
		local info = rankMeta[division]
		if not info then
			return nil
		end
		return { image = info.image, rankName = info.name, rankStatValue = points - division * 100 }
	end

	local function dispatch()
		local store = ctx.bedwars.Store
		if not store then
			return
		end
		local key, ranked = boardKey()
		if not key then
			return
		end

		local current = store:getState().Leaderboard and store:getState().Leaderboard.leaderboards
		if not saved and current then
			saved = table.clone(current)
		end

		local display = ranked and rankDisplay(math.floor(RankSlider.Value)) or nil
		local stat = display and display.rankStatValue or math.floor(AmountSlider.Value)
		local position = math.floor(PositionSlider.Value)

		local me = {
			username = lplr.Name,
			avatarImage = 'rbxthumb://type=AvatarHeadShot&id=' .. lplr.UserId .. '&w=60&h=60',
			statValue = stat,
			userId = lplr.UserId,
		}
		if display then
			me.statRank = display
		end

		local all = current and table.clone(current) or {}
		for name, data in saved or {} do
			if name ~= key then
				all[name] = data
			end
		end

		local board = current and current[key]
		local users = {}
		if board and board.users then
			for _, user in board.users do
				if user.userId ~= lplr.UserId then
					table.insert(users, user)
				end
			end
		end
		if ShowToggle.Enabled then
			table.insert(users, math.max(1, math.min(position, #users + 1)), me)
		end

		local data = {
			lastRefresh = os.time(),
			users = users,
			leaderboardPosition = position,
			localStatValue = stat,
			nextReset = board and board.nextReset or nil,
		}
		if display then
			data.localStatRank = display
		end
		all[key] = data
		store:dispatch({ type = 'UpdateAllLeaderboards', leaderboards = all })
	end

	local function schedule()
		if not LeaderboardSpoof.Enabled then
			return
		end
		pending += 1
		local id = pending
		task.delay(0.35, function()
			if id == pending and LeaderboardSpoof.Enabled then
				dispatch()
			end
		end)
	end

	local function showFor(board)
		if RankSlider and RankSlider.Object then
			LeaderboardSpoof:SetOptionVisible(RankSlider, board == 'Ranked')
		end
		if AmountSlider and AmountSlider.Object then
			LeaderboardSpoof:SetOptionVisible(AmountSlider, board ~= 'Ranked')
		end
	end

	LeaderboardSpoof = section({
		Name = 'LeaderboardSpoof',
		Function = function(enabled)
			if enabled then
				dispatch()
			else
				pending += 1
				if saved and ctx.bedwars.Store then
					ctx.bedwars.Store:dispatch({ type = 'UpdateAllLeaderboards', leaderboards = saved })
				end
				saved = nil
			end
		end,
		Tooltip = 'puts u on the lobby leaderboards (client sided)',
	})

	BoardDrop = LeaderboardSpoof:CreateDropdown({
		Name = 'board',
		List = { 'Ranked', 'Overall Wins', 'Monthly Wins', 'Top Gifters' },
		Default = 'Ranked',
		Function = function(value)
			showFor(value)
			schedule()
		end,
	})
	PositionSlider = LeaderboardSpoof:CreateSlider({
		Name = 'position',
		Min = 1,
		Max = 200,
		Default = 1,
		Decimal = 1,
		Function = schedule,
	})
	RankSlider = LeaderboardSpoof:CreateSlider({
		Name = 'rank points',
		Min = 0,
		Max = 3000,
		Default = 2400,
		Decimal = 1,
		Tooltip = '100 points per rank, 2400 and up is nightmare',
		Function = schedule,
	})
	AmountSlider = LeaderboardSpoof:CreateSlider({
		Name = 'amount',
		Min = 0,
		Max = 50000,
		Default = 500,
		Decimal = 1,
		Visible = false,
		Function = schedule,
	})
	ShowToggle = LeaderboardSpoof:CreateToggle({
		Name = 'show in list',
		Default = true,
		Function = schedule,
	})
	task.defer(showFor, BoardDrop.Value)
end)

run(function()
	local PlayerProfileSpoof
	local RankDrop
	local RPSlider
	local LBSlider
	local placementActive = false

	local function viewingSelf()
		local ok, result = pcall(function()
			local data = ctx.bedwars.Store:getState().Lobby.currentlyViewingProfileData
			return data == nil or data.userId == lplr.UserId
		end)
		return not ok or result
	end

	local hooks = newHooks(function(key, real)
		if not PlayerProfileSpoof.Enabled or not viewingSelf() then
			return nil
		end
		local entry = rankByName[RankDrop.Value]
		if not entry then
			return nil
		end
		local rp = math.floor(RPSlider.Value)
		if not entry.noLimit then
			rp = math.clamp(rp, 0, 100)
		end
		if key == 'lb' then
			return { Text = leaderboardText(real.Text, LBSlider.Value) }
		end
		return rankProps(key, entry, rp)
	end)

	local function hookRow(nameLabel)
		if not PlayerProfileSpoof.Enabled or not nameLabel.Parent then
			return
		end
		local box = nameLabel.Parent
		local container = box.Parent
		local row = container and container.Parent
		if not row then
			return
		end
		hooks.add(nameLabel, 'name')
		local image = row:FindFirstChildWhichIsA('ImageLabel')
		if image then
			hooks.add(image, 'image')
		end
		local lb = box:FindFirstChild('LeaderboardRank')
		if lb then
			hooks.add(lb, 'lb')
		end
		local rp = container:FindFirstChild('CurrentRP', true)
		if rp then
			hooks.add(rp, 'rp')
		end
		local holder = container:FindFirstChild('ProgressBarContainer', true)
		if holder then
			hooks.add(holder, 'holder')
		end
		local bar = container:FindFirstChild('ProgressBar', true)
		if bar then
			hooks.add(bar, 'bar')
		end
	end

	PlayerProfileSpoof = section({
		Name = 'PlayerProfileSpoof',
		Function = function(callback)
			if callback then
				placementActive = true
				placementOff(true)
				local gui = lplr:FindFirstChild('PlayerGui') or lplr:WaitForChild('PlayerGui')
				PlayerProfileSpoof:Clean(gui.DescendantAdded:Connect(function(obj)
					if obj.Name == 'RankName' and obj:IsA('TextLabel') then
						task.delay(0.05, hookRow, obj)
					end
				end))
				for _, obj in gui:GetDescendants() do
					if obj.Name == 'RankName' and obj:IsA('TextLabel') then
						hookRow(obj)
					end
				end
			else
				hooks.clear()
				if placementActive then
					placementActive = false
					placementOff(false)
				end
			end
		end,
		Tooltip = 'fakes ur rank on ur profile, reopen the profile after turning it on (only u see it)',
	})

	RankDrop = PlayerProfileSpoof:CreateDropdown({
		Name = 'rank',
		List = rankList,
		Default = rankList[#rankList],
		Function = hooks.refresh,
	})

	RPSlider = PlayerProfileSpoof:CreateSlider({
		Name = 'rp',
		Min = 0,
		Max = 1000,
		Decimal = 1,
		Default = 50,
		Tooltip = 'only emerald 4 and nightmare go past 100',
		Function = hooks.refresh,
	})

	LBSlider = PlayerProfileSpoof:CreateSlider({
		Name = 'leaderboard rank',
		Min = 0,
		Max = 10000,
		Decimal = 1,
		Default = 1,
		Tooltip = '0 shows not on leaderboard',
		Function = hooks.refresh,
	})
end)

run(function()
	local SetPlayerLevel
	local originalLevel = nil
	local customLevel = 1

	SetPlayerLevel = section({
		Name = 'SetPlayerLevel',
		Function = function(state)
			if state then
				originalLevel = lplr:GetAttribute('PlayerLevel')
				lplr:SetAttribute('PlayerLevel', customLevel)
			else
				lplr:SetAttribute('PlayerLevel', originalLevel)
				originalLevel = nil
			end
		end,
		Tooltip = 'Spoof your player level (client-sided)',
	})

	SetPlayerLevel:CreateSlider({
		Name = 'Level',
		Min = 1,
		Max = 1000,
		Default = 1,
		Decimal = 1,
		Function = function(val)
			customLevel = math.floor(val)
			if SetPlayerLevel.Enabled then
				lplr:SetAttribute('PlayerLevel', customLevel)
			end
		end,
	})
end)

run(function()
	local SetPlayerWins
	local originalWins = nil
	local customWins = 0
	local winsValue = nil

	local function findWinsValue()
		local leaderstats = lplr:FindFirstChild('leaderstats')
		if leaderstats then
			return leaderstats:FindFirstChild('Wins') or leaderstats:FindFirstChild('OverallWins')
		end
		return nil
	end

	local function applyWinsOverride()
		winsValue = findWinsValue()
		if winsValue and winsValue:IsA('IntValue') then
			if originalWins == nil then
				originalWins = winsValue.Value
			end
			winsValue.Value = customWins
		else
			notif('SetPlayerWins', 'Could not find Wins value', 3)
		end
	end

	local function restoreWins()
		if winsValue and winsValue:IsA('IntValue') and originalWins ~= nil then
			winsValue.Value = originalWins
		end
		winsValue = nil
		originalWins = nil
	end

	SetPlayerWins = section({
		Name = 'SetPlayerWins',
		Function = function(state)
			if state then
				applyWinsOverride()
				SetPlayerWins:Clean(lplr.ChildAdded:Connect(function(child)
					if child.Name == 'leaderstats' and SetPlayerWins.Enabled then
						applyWinsOverride()
					end
				end))
			else
				restoreWins()
			end
		end,
		Tooltip = 'Modify your wins in leaderstats (client‑sided)',
	})

	SetPlayerWins:CreateSlider({
		Name = 'Wins',
		Min = 0,
		Max = 10000,
		Default = 0,
		Decimal = 1,
		Function = function(val)
			customWins = math.floor(val)
			if SetPlayerWins.Enabled and winsValue then
				winsValue.Value = customWins
			end
		end,
	})
end)

run(function()
	local WinstreakSpoofer
	local Wins
	local created = false
	local oldText

	local function getNametag()
		local char = lplr.Character
		local head = char and char:FindFirstChild('Head')
		return head and head:FindFirstChild('Nametag')
	end

	local function createCounter(nametag)
		local main = Instance.new('Frame')
		main.Name = 'WinStreakCounter'
		main.AnchorPoint = Vector2.new(1, 0.5)
		main.Size = UDim2.new(0.1, 0, 0.75, 0)
		main.Position = UDim2.new(1.05, 0, 0.6, 0)
		main.BackgroundTransparency = 1
		main.BorderSizePixel = 0
		main.LayoutOrder = 3
		main.Parent = nametag

		local icon = Instance.new('ImageLabel')
		icon.Name = 'WinStreakFire'
		icon.BackgroundTransparency = 1
		icon.Size = UDim2.fromScale(1, 1)
		icon.Image = 'rbxassetid://7101948108'
		icon.ScaleType = Enum.ScaleType.Fit
		icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
		icon.Parent = main

		local value = Instance.new('TextLabel')
		value.Name = 'WinStreakValue'
		value.BackgroundTransparency = 1
		value.AnchorPoint = Vector2.new(0.5, 0)
		value.Position = UDim2.fromScale(0.5, 0.375)
		value.Size = UDim2.fromScale(0.8, 0.9)
		value.FontFace = Font.new('Roboto', Enum.FontWeight.Bold)
		value.TextSize = 8
		value.TextScaled = true
		value.TextColor3 = Color3.fromRGB(255, 255, 255)
		value.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
		value.TextStrokeTransparency = 0.5
		value.TextXAlignment = Enum.TextXAlignment.Center
		value.AutoLocalize = false
		value.Text = tostring(Wins.Value)
		value.Parent = main
		return main
	end

	local function apply()
		local nametag = getNametag()
		if not nametag then
			return
		end
		local counter = nametag:FindFirstChild('WinStreakCounter')
		if not counter then
			created = true
			createCounter(nametag)
			return
		end
		local value = counter:FindFirstChild('WinStreakValue')
		if value then
			if oldText == nil and not created then
				oldText = value.Text
			end
			value.Text = tostring(Wins.Value)
		end
	end

	local function restore()
		local nametag = getNametag()
		local counter = nametag and nametag:FindFirstChild('WinStreakCounter')
		if counter then
			local value = counter:FindFirstChild('WinStreakValue')
			if created then
				counter:Destroy()
			elseif value and oldText then
				value.Text = oldText
			end
		end
		created = false
		oldText = nil
	end

	WinstreakSpoofer = section({
		Name = 'WinstreakSpoofer',
		Function = function(callback)
			if callback then
				apply()
				WinstreakSpoofer:Clean(lplr.CharacterAdded:Connect(function(char)
					created = false
					oldText = nil
					local head = char:WaitForChild('Head', 5)
					if head and head:WaitForChild('Nametag', 10) and WinstreakSpoofer.Enabled then
						apply()
					end
				end))
			else
				restore()
			end
		end,
		Tooltip = 'modifies or adds ur winstreak (client sided)',
	})

	Wins = WinstreakSpoofer:CreateSlider({
		Name = 'Wins',
		Min = 0,
		Max = 1000,
		Default = 0,
		Decimal = 1,
		Function = function()
			if WinstreakSpoofer.Enabled then
				apply()
			end
		end,
	})
end)

run(function()
	local StatsBoardSpoof
	local RankDrop
	local RPSlider
	local LBSlider
	local LevelSlider
	local WinsSlider
	local BedsSlider
	local KillsSlider
	local placementActive = false
	local queued = false

	local hooks = newHooks(function(key, real)
		if not StatsBoardSpoof.Enabled then
			return nil
		end
		local entry = rankByName[RankDrop.Value]
		if not entry then
			return nil
		end
		local rp = math.floor(RPSlider.Value)
		if not entry.noLimit then
			rp = math.clamp(rp, 0, 100)
		end
		if key == 'lb' then
			return { Text = leaderboardText(real.Text, LBSlider.Value) }
		elseif key == 'level' then
			return { Text = 'Player Level ' .. math.floor(LevelSlider.Value) }
		elseif key == 'wins' then
			return { Text = tostring(math.floor(WinsSlider.Value)) }
		elseif key == 'beds' then
			return { Text = tostring(math.floor(BedsSlider.Value)) }
		elseif key == 'kills' then
			return { Text = tostring(math.floor(KillsSlider.Value)) }
		end
		return rankProps(key, entry, rp)
	end)

	local function getBoard()
		local lobby = workspace:FindFirstChild('Lobby')
		local boards = lobby and lobby:FindFirstChild('Boards')
		local sb = boards and boards:FindFirstChild('StatsBoard')
		local board = sb and sb:FindFirstChild('Board')
		return board and board:FindFirstChild('StatsBoard')
	end

	local function child(obj, ...)
		for _, name in { ... } do
			obj = obj and obj:FindFirstChild(name)
		end
		return obj
	end

	local function scan()
		local gui = getBoard()
		local inner = child(gui, '1', '1')
		local scroll = inner and inner:FindFirstChild('AutoCanvasScrollingFrame')
		if not scroll then
			return false
		end
		local rankRoot = scroll:FindFirstChild('4')
		local rankDisplay = rankRoot and (rankRoot:FindFirstChild('4') or rankRoot:FindFirstChild('3'))
		local rankInfo = rankDisplay and rankDisplay:FindFirstChild('3')
		local nameFrame = rankInfo and rankInfo:FindFirstChild('2')
		local rpFrame = rankInfo and rankInfo:FindFirstChild('3')
		local holder = rpFrame and rpFrame:FindFirstChild('ProgressBarContainer')
		local stats = child(scroll, '5', '3', '2')
		local level = scroll:FindFirstChild('3')
		local parts = {
			image = rankDisplay and rankDisplay:FindFirstChild('2'),
			name = nameFrame and nameFrame:FindFirstChild('RankName'),
			lb = nameFrame and nameFrame:FindFirstChild('LeaderboardRank'),
			rp = rpFrame and rpFrame:FindFirstChild('CurrentRP'),
			holder = holder,
			bar = holder and holder:FindFirstChild('ProgressBar'),
			level = level and level:FindFirstChild('2'),
			wins = child(stats, '3', '5'),
			beds = child(stats, '4', '5'),
			kills = child(stats, '5', '5'),
		}
		for key, obj in parts do
			hooks.add(obj, key)
		end
		return true
	end

	local function queueScan()
		if queued then
			return
		end
		queued = true
		task.delay(0.1, function()
			queued = false
			if StatsBoardSpoof.Enabled then
				scan()
			end
		end)
	end

	StatsBoardSpoof = section({
		Name = 'StatsBoardSpoof',
		Function = function(callback)
			if callback then
				placementActive = true
				placementOff(true)
				local board = getBoard()
				if not board then
					notif('StatsBoardSpoof', 'cant find the stats board, u gotta be in the lobby', 3)
					return
				end
				StatsBoardSpoof:Clean(board.DescendantAdded:Connect(queueScan))
				scan()
			else
				hooks.clear()
				if placementActive then
					placementActive = false
					placementOff(false)
				end
			end
		end,
		Tooltip = 'fakes ur stats on the lobby stats board (only u see it)',
	})

	RankDrop = StatsBoardSpoof:CreateDropdown({
		Name = 'rank',
		List = rankList,
		Default = rankByName['Silver 3'] and 'Silver 3' or rankList[1],
		Function = hooks.refresh,
	})
	RPSlider = StatsBoardSpoof:CreateSlider({
		Name = 'rp',
		Min = 0,
		Max = 1000,
		Decimal = 1,
		Default = 26,
		Tooltip = 'only emerald 4 and nightmare go past 100',
		Function = hooks.refresh,
	})
	LBSlider = StatsBoardSpoof:CreateSlider({
		Name = 'leaderboard rank',
		Min = 0,
		Max = 100000,
		Decimal = 1,
		Default = 11469,
		Tooltip = '0 shows not on leaderboard',
		Function = hooks.refresh,
	})
	LevelSlider = StatsBoardSpoof:CreateSlider({
		Name = 'level',
		Min = 1,
		Max = 200,
		Decimal = 1,
		Default = 40,
		Function = hooks.refresh,
	})
	WinsSlider = StatsBoardSpoof:CreateSlider({
		Name = 'wins',
		Min = 0,
		Max = 50000,
		Decimal = 1,
		Default = 621,
		Function = hooks.refresh,
	})
	BedsSlider = StatsBoardSpoof:CreateSlider({
		Name = 'bed breaks',
		Min = 0,
		Max = 50000,
		Decimal = 1,
		Default = 269,
		Function = hooks.refresh,
	})
	KillsSlider = StatsBoardSpoof:CreateSlider({
		Name = 'final kills',
		Min = 0,
		Max = 100000,
		Decimal = 1,
		Default = 457,
		Function = hooks.refresh,
	})
end)

run(function()
	local LARPKits
	local wanted = {}

	local function norm(text)
		return (tostring(text):lower():gsub('[^%w]', ''))
	end

	local function isWanted(kit)
		if next(wanted) == nil then
			return false
		end
		if wanted[norm(kit)] then
			return true
		end
		local meta = ctx.bedwars.BedwarsKitMeta and ctx.bedwars.BedwarsKitMeta[kit]
		return meta ~= nil and meta.name ~= nil and wanted[norm(meta.name)] == true
	end

	LARPKits = section({
		Name = 'LARPKits',
		Function = function(callback)
			if not callback then
				return
			end
			local controller = ctx.bedwars.UnlockController
			if not controller or type(controller.isKitOwned) ~= 'function' then
				notif('LARPKits', 'cant find the unlock controller', 4)
				return
			end
			local hadOwn = rawget(controller, 'isKitOwned') ~= nil
			local original = controller.isKitOwned
			local wrapper
			wrapper = function(self, kit, ...)
				if isWanted(kit) then
					return true
				end
				return original(self, kit, ...)
			end
			controller.isKitOwned = wrapper
			LARPKits:Clean(function()
				if controller.isKitOwned == wrapper then
					controller.isKitOwned = hadOwn and original or nil
				end
			end)
		end,
		Tooltip = 'do u own it or not !!! (client sided, reopen the kit menu after changing the list)',
	})

	LARPKits:CreateTextList({
		Name = 'Kits To Own',
		Placeholder = 'Type kit names here',
		Function = function(list)
			table.clear(wanted)
			for _, name in list do
				if name and name ~= '' then
					wanted[norm(name)] = true
				end
			end
		end,
	})
end)

run(function()
	local LARPBedCoins
	local customAmount = 0
	local cachedLabel = nil
	local hookedLabel = nil
	local realText = nil
	local textConn = nil
	local applying = false

	local function findLabel()
		if cachedLabel and cachedLabel.Parent then
			return cachedLabel
		end
		local pg = lplr:FindFirstChild('PlayerGui')
		if not pg then
			return nil
		end
		local sideGui = pg:FindFirstChild('LobbyHudSideGui')
		if not sideGui then
			return nil
		end
		local side = sideGui:FindFirstChild('LobbyHudSide')
		if not side then
			return nil
		end
		local currency = side:FindFirstChild('LobbyHudCurrency')
		if not currency then
			return nil
		end
		local inner = currency:FindFirstChild('LobbyHudCurrency')
		if not inner then
			return nil
		end
		local container = inner:FindFirstChild('Container')
		if not container then
			return nil
		end
		local amount = container:FindFirstChild('CurrencyAmount')
		if not amount then
			return nil
		end
		if not amount:IsA('TextLabel') then
			return nil
		end
		cachedLabel = amount
		return amount
	end

	local function updateCoins()
		if not LARPBedCoins or not LARPBedCoins.Enabled then
			return
		end
		local label = findLabel()
		if not label then
			return
		end
		if label ~= hookedLabel then
			if textConn then
				textConn:Disconnect()
			end
			hookedLabel = label
			realText = label.Text
			textConn = label:GetPropertyChangedSignal('Text'):Connect(function()
				if applying then
					return
				end
				realText = label.Text
				updateCoins()
			end)
		end
		local want = formatNumber(customAmount)
		if label.Text ~= want then
			applying = true
			label.Text = want
			applying = false
		end
	end

	LARPBedCoins = section({
		Name = 'LARPBedCoins',
		Tooltip = 'larp ur bed coins',
		Function = function(callback)
			if callback then
				LARPBedCoins:Clean(runService.RenderStepped:Connect(function()
					updateCoins()
				end))
				updateCoins()
			else
				if textConn then
					textConn:Disconnect()
					textConn = nil
				end
				if hookedLabel and hookedLabel.Parent and realText then
					applying = true
					hookedLabel.Text = realText
					applying = false
				end
				hookedLabel = nil
				realText = nil
				cachedLabel = nil
			end
		end,
	})

	LARPBedCoins:CreateSlider({
		Name = 'Coin Amount',
		Min = 0,
		Max = 1000000,
		Default = 0,
		Decimal = 1,
		Function = function(val)
			customAmount = math.floor(val)
			if LARPBedCoins.Enabled then
				updateCoins()
			end
		end,
	})
end)

run(function()
	local NametagSpoof
	local RankList
	local collectionService = cloneref(game:GetService('CollectionService'))
	local BedwarsImageId = require(replicatedStorage.TS.image['image-id']).BedwarsImageId
	local rankKeys = {
		Bronze = 'BRONZE_RANK',
		Silver = 'SILVER_RANK',
		Gold = 'GOLD_RANK',
		Platinum = 'PLATINUM_RANK',
		Diamond = 'DIAMOND_RANK',
		Emerald = 'EMERALD_RANK',
		Nightmare = 'NIGHTMARE_RANK',
	}
	local rankImages = {}
	for _, key in rankKeys do
		local img = BedwarsImageId[key]
		if img and img ~= '' then
			rankImages[img] = true
		end
	end
	local loop

	local function findNametag(char)
		local head = char:FindFirstChild('Head')
		if not head then
			return nil
		end

		for _, gui in collectionService:GetTagged('EntityNameTag') do
			if gui:IsA('BillboardGui') and gui.Name ~= 'NSSpoofGui' and (gui.Adornee == head or gui:IsDescendantOf(char)) then
				return gui
			end
		end

		local direct = head:FindFirstChild('Nametag')
		return direct and direct:IsA('BillboardGui') and direct or nil
	end

	local function applySpoof(char)
		local head = char:WaitForChild('Head', 5)
		if not head then
			return nil
		end

		local original
		for _ = 1, 50 do
			original = findNametag(char)
			if original then
				break
			end
			task.wait(0.1)
		end
		if not original then
			return nil
		end

		local old = head:FindFirstChild('NSSpoofGui')
		if old then
			old:Destroy()
		end
		local clone = original:Clone()
		clone.Name = 'NSSpoofGui'
		clone.Adornee = head
		clone.Parent = head
		original.Enabled = false
		return clone
	end

	local function updateRank(spoof)
		local wanted = BedwarsImageId[rankKeys[RankList.Value]]
		if not wanted then
			return
		end
		for _, obj in spoof:GetDescendants() do
			if obj:IsA('ImageLabel') and rankImages[obj.Image] and obj.Image ~= wanted then
				obj.Image = wanted
			end
		end
	end

	local function cleanup(char)
		if loop then
			task.cancel(loop)
			loop = nil
		end
		local head = char and char:FindFirstChild('Head')
		if not head then
			return
		end

		local spoof = head:FindFirstChild('NSSpoofGui')
		if spoof then
			spoof:Destroy()
		end
		local original = findNametag(char)
		if original then
			original.Enabled = true
		end
	end

	local function startSpoof(char)
		local spoof = applySpoof(char)
		if not spoof then
			return
		end
		if not NametagSpoof.Enabled then
			cleanup(char)
			return
		end
		updateRank(spoof)

		if loop then
			task.cancel(loop)
		end
		loop = task.spawn(function()
			while NametagSpoof.Enabled and char.Parent and spoof.Parent do
				updateRank(spoof)
				task.wait(0.25)
			end
		end)
	end

	NametagSpoof = section({
		Name = 'NametagSpoof',
		Function = function(callback)
			if callback then
				if lplr.Character then
					task.spawn(startSpoof, lplr.Character)
				end
				NametagSpoof:Clean(lplr.CharacterAdded:Connect(function(char)
					task.spawn(startSpoof, char)
				end))
			else
				cleanup(lplr.Character)
			end
		end,
		Tooltip = 'swaps the rank icon on ur own nametag (client sided)',
	})

	RankList = NametagSpoof:CreateDropdown({
		Name = 'Rank',
		List = { 'Bronze', 'Silver', 'Gold', 'Platinum', 'Diamond', 'Emerald', 'Nightmare' },
		Default = 'Nightmare',
		Function = function()
			if NametagSpoof.Enabled and lplr.Character then
				local head = lplr.Character:FindFirstChild('Head')
				local spoof = head and head:FindFirstChild('NSSpoofGui')
				if spoof then
					updateRank(spoof)
				end
			end
		end,
	})
end)
