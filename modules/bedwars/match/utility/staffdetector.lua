local ctx = ...
local addBlur = ctx.addBlur
local getcustomasset = ctx.getcustomasset
local getfontsize = ctx.getfontsize
local lplr = ctx.lplr
local notif = ctx.notif
local playersService = ctx.playersService
local removeTags = ctx.removeTags
local store = ctx.store
local vape = ctx.vape
local vapeEvents = ctx.vapeEvents
local whitelist = ctx.whitelist
local StaffDetector
local Mode
local Clans
local Party
local Profile
local Users
local RankCheck
local StaffList
local Compact
local ShowAll
local FontOption
local TextSize
local BorderColor
local Title
local TitleOffset = {}
local holder
local label
local stroke
local blacklistedclans = { 'gg', 'gg2', 'DV', 'DV2', 'nwr' }
local blacklisteduserids =
	{ 1502104539, 3826146717, 4531785383, 1049767300, 4926350670, 653085195, 184655415, 2752307430, 5087196317, 5744061325, 1536265275 }
local apiModNames = {}
local teamNameMap = { [1] = 'Blue', [2] = 'Orange', [3] = 'Pink', [4] = 'Yellow' }
local joined = {}
local detectedPlayers = {}
local processing = {}
for _, name in ipairs({
	'chasemaser',
	'IllIlllIIIllllIIIll',
	'7SlyR',
	'DoordashRP',
	'OrionYeets',
	'lIllllllllllIllIIlll',
	'AUW345678',
	'the2ndtestaccount',
	'IllIIIIlllIlllIIIIIl',
	'IllIIIIlllIlllIlIIII',
	'ProSurferGamer1',
	'22willow_place',
	'celisnix',
	'G_TP56',
	'celisnix_3',
	'nwrkr',
	'lIIlIlIllllllIIlI',
	'IllIIIIIIlllllIIlIlI',
	'GorillaWithASuit',
	'liilliilliiiliill',
	'IllIllIllllIIIIIIlIl',
	'Typhoon_Kang',
	'VictoryForLife2468',
	'IlIIIlllllIIIIlIIIIl',
	'Erin_Ireland22',
	'IIIIllIIIIIIlllIlIII',
	'IIIIIlllIlllllIlII',
	'Ghostwxstaken',
	'wvwvwvwwvwvvwvw',
	'lllIIllIllIIllIllII',
	'TheAwkwardSponge',
	'TotallyKoaIa',
	'YT_GoraPlays',
	'LegendaryToragon',
	'appleapplelllllll',
	'Yo_johnny67',
	'llIIllIIllllIlIl',
	'PoopFarm_1',
	'llIIIllIIIIIllllIII',
	'Lemon01204',
	'HugeMudOtter',
	'AGameMasterHD',
	'krustykrab204',
	'kevinchuey',
	'IllIIIIlIllIlIIIlI',
	'YoZevStar',
	'pzlican',
	'Deevicus',
	'Blackprincess1',
	'yhpro1230',
	'eple_147',
	'whoisdv2_erin',
	'whoisdv4_erin',
	'whoisdv3_erin',
	'VicForLife14',
	'SleeplessSoulmate',
	'Jsquire07',
	'DVwastaken',
	'pxIican',
	'devzebu',
	'FunFamilyKids177',
	'Artan3333',
	'3MEWMTS5LJCB',
	'Zengoulen',
	'GloriousConfigB2',
	'heywasupsir',
	'c6chisa',
}) do
	apiModNames[name:lower()] = true
end
local listsLoaded = true
local LIST_REFRESH_SECONDS = 0.5
local LIST_ERROR_SECONDS = 5

local STAFF_GROUP = 5774246
local STATES = {
	red = { hex = '#ff4d4d', name = 'staff', sev = 4 },
	orange = { hex = '#ff9f43', name = 'sus', sev = 3 },
	yellow = { hex = '#ffe14d', name = 'unchecked', sev = 2 },
	green = { hex = '#5dff7a', name = 'spectator', sev = 1 },
}
local CHECK_LABELS = {
	blacklisted_user = 'blacklisted user',
	known_mod = 'known mod',
	group_admin = 'group admin',
	group_artist = 'group artist',
	group_director = 'group director',
	group_ac_mod = 'group ac mod',
	group_mod = 'group mod',
	impossible_join = 'impossible join',
	unverified = 'cant check friends',
	spectator = 'spectator with friend',
}

local function stateOf(checktype)
	if checktype == 'spectator' then
		return 'green'
	end
	if checktype == 'unverified' then
		return 'yellow'
	end
	if checktype == 'impossible_join' then
		return 'orange'
	end
	return 'red'
end

local function labelOf(checktype, rank)
	local text = CHECK_LABELS[checktype]
	if not text and checktype:sub(1, 17) == 'blacklisted_clan_' then
		text = 'clan ' .. checktype:sub(18)
	end
	text = text or checktype
	if rank and checktype:sub(1, 6) == 'group_' then
		text = text .. ' ' .. tostring(rank)
	end
	return text
end

local function groupStaffType(plr)
	local rank
	for _ = 1, 2 do
		local done = false
		task.spawn(function()
			local ok, res = pcall(function()
				return plr:GetRankInGroup(STAFF_GROUP)
			end)
			if ok and type(res) == 'number' then
				rank = res
			end
			done = true
		end)
		local t = tick()
		repeat
			task.wait(0.1)
		until done or tick() - t > 8
		if rank or not plr.Parent then
			break
		end
		task.wait(3)
	end
	if not rank then
		return nil
	end
	if rank >= 230 then
		return 'group_admin', rank
	end
	if rank == 160 then
		return 'group_artist', rank
	end
	if rank == 159 then
		return 'group_director', rank
	end
	if rank == 121 then
		return 'group_ac_mod', rank
	end
	if rank >= 100 and rank <= 150 then
		return 'group_mod', rank
	end
	return nil, rank
end

getgenv()._onnation_staffCounts = { spec = 0, mod = 0, impossible = 0 }
local function refreshStaffCounts()
	local c = { spec = 0, mod = 0, impossible = 0 }
	for _, data in pairs(detectedPlayers) do
		local ct = data.checktype
		if ct == 'spectator' then
			c.spec += 1
		elseif ct == 'impossible_join' then
			c.impossible += 1
		elseif ct == 'unverified' then
			c.impossible += 1
		else
			c.mod += 1
		end
	end
	getgenv()._aerov4_staffCounts = c
	vapeEvents.StaffCountUpdate:Fire()
end

local function record(plr, checktype, rank)
	local state = stateOf(checktype)
	detectedPlayers[plr.UserId] = {
		name = plr.Name,
		checktype = checktype,
		state = state,
		sev = STATES[state].sev,
		label = labelOf(checktype, rank),
		detectedTime = tick(),
	}
end

local function staffFunction(plr, checktype, rank)
	local state = stateOf(checktype)
	local existing = detectedPlayers[plr.UserId]
	if existing and existing.sev >= STATES[state].sev then
		return
	end
	if not vape.Loaded then
		repeat
			task.wait()
		until vape.Loaded
	end
	local duration = 30
	local playerName = plr.Name
	local playerId = plr.UserId
	record(plr, checktype, rank)
	notif(
		'StaffDetector',
		'staff detected (' .. labelOf(checktype, rank) .. '): ' .. playerName .. ' (' .. playerId .. ')',
		duration,
		'alert'
	)
	if state == 'red' then
		whitelist.customtags[playerName] = { { text = 'GAME STAFF', color = Color3.new(1, 0, 0) } }
	else
		whitelist.customtags[playerName] = { { text = 'SUS', color = Color3.fromRGB(255, 159, 67) } }
	end
	local isClanCheck = checktype:find('clan')
	if Party.Enabled and not isClanCheck then
		pcall(ctx.bedwars.PartyController.leaveParty)
	end
	local modeValue = Mode.Value
	if modeValue == 'Uninject' then
		task.spawn(function()
			vape:Uninject()
		end)
		game:GetService('StarterGui'):SetCore('SendNotification', {
			Title = 'StaffDetector',
			Text = 'Staff Detected (' .. labelOf(checktype, rank) .. ')\n' .. playerName .. ' (' .. playerId .. ')',
			Duration = duration,
		})
	elseif modeValue == 'Requeue' then
		pcall(ctx.bedwars.QueueController.leaveQueue)
		local queued, queueErr = pcall(function()
			ctx.bedwars.QueueController:joinQueue(store.queueType)
		end)
		if not queued then
			ctx.core.diagnostics:report('Module', 'StaffDetector', queueErr, 'requeue')
		end
	elseif modeValue == 'Profile' then
		if state == 'red' then
			vape.Save = function() end
			if vape.Profile ~= Profile.Value then
				vape:Load(true, Profile.Value)
			end
		end
	elseif modeValue == 'AutoConfig' then
		local safe = { AutoClicker = true, Reach = true, Sprint = true, HitFix = true, StaffDetector = true }
		vape.Save = function() end
		for i, v in vape.Modules do
			if not (safe[i] or v.Category == 'Render') then
				if v.Enabled then
					v:Toggle()
				end
				v:SetBind('')
			end
		end
	end
	refreshStaffCounts()
end

local function playerAdded(plr)
	joined[plr.UserId] = plr.Name
	if plr == lplr then
		return
	end
	if processing[plr.UserId] then
		return
	end
	processing[plr.UserId] = true

	if not listsLoaded then
		local t = tick()
		repeat
			task.wait(0.1)
		until listsLoaded or (tick() - t > 3)
	end

	if table.find(blacklisteduserids, plr.UserId) or (Users and table.find(Users.ListEnabled, tostring(plr.UserId))) then
		staffFunction(plr, 'blacklisted_user')
		processing[plr.UserId] = nil
		return
	end

	if apiModNames[plr.Name:lower()] then
		staffFunction(plr, 'known_mod')
		processing[plr.UserId] = nil
		return
	end

	if RankCheck and RankCheck.Enabled then
		task.spawn(function()
			local checktype, rank = groupStaffType(plr)
			if checktype and plr.Parent and StaffDetector.Enabled then
				staffFunction(plr, checktype, rank)
			end
		end)
	end

	local function spectatorFunction(plr)
		local existing = detectedPlayers[plr.UserId]
		if existing and existing.sev >= STATES.green.sev then
			return
		end
		if not vape.Loaded then
			repeat
				task.wait()
			until vape.Loaded
		end
		record(plr, 'spectator')
		notif('StaffDetector', 'spectator: ' .. plr.Name .. ' (' .. tostring(plr.UserId) .. ') [has friend(s) in server]', 15, 'info')
		refreshStaffCounts()
	end

	local function unverifiedFunction(plr, failed, checked)
		local existing = detectedPlayers[plr.UserId]
		if existing and existing.sev >= STATES.yellow.sev then
			return
		end
		if not vape.Loaded then
			repeat
				task.wait()
			until vape.Loaded
		end
		record(plr, 'unverified')
		notif(
			'StaffDetector',
			'cant check '
				.. plr.Name
				.. ' ('
				.. tostring(plr.UserId)
				.. ') friends list gng, could be staff. couldnt check '
				.. tostring(failed)
				.. '/'
				.. tostring(checked)
				.. ' ppl',
			30,
			'warning'
		)
		refreshStaffCounts()
	end

	local function checkJoin()
		if not plr:GetAttribute('Team') and plr:GetAttribute('Spectator') then
			local hasFriend = false
			local failed = 0
			local checked = 0
			for _, sp in ipairs(playersService:GetPlayers()) do
				if sp ~= plr then
					checked = checked + 1
					local ok, res = pcall(function()
						return plr:IsFriendsWith(sp.UserId)
					end)
					if not ok then
						failed = failed + 1
					end
					if ok and res then
						hasFriend = true
						break
					end
				end
			end
			if hasFriend then
				spectatorFunction(plr)
			elseif failed > 0 or checked == 0 then
				unverifiedFunction(plr, failed, checked)
			else
				staffFunction(plr, 'impossible_join')
			end
			return true
		end
		return false
	end

	local spectatorConnection
	spectatorConnection = plr:GetAttributeChangedSignal('Spectator'):Connect(function()
		if checkJoin() then
			spectatorConnection:Disconnect()
			processing[plr.UserId] = nil
		end
	end)
	StaffDetector:Clean(spectatorConnection)

	if checkJoin() then
		processing[plr.UserId] = nil
		return
	end

	if Clans.Enabled then
		local function checkClanTag()
			local clanTag = plr:GetAttribute('ClanTag')
			if clanTag and table.find(blacklistedclans, clanTag) then
				staffFunction(plr, 'blacklisted_clan_' .. clanTag:lower())
			end
		end
		if plr:GetAttribute('ClanTag') then
			checkClanTag()
		else
			local clanConnection
			clanConnection = plr:GetAttributeChangedSignal('ClanTag'):Connect(function()
				clanConnection:Disconnect()
				checkClanTag()
			end)
			StaffDetector:Clean(clanConnection)
			task.delay(5, function()
				if clanConnection then
					clanConnection:Disconnect()
				end
			end)
		end
	end

	processing[plr.UserId] = nil
end

local function playerRemoving(plr)
	local userId = plr.UserId
	joined[userId] = nil
	processing[userId] = nil
	if detectedPlayers[userId] then
		local data = detectedPlayers[userId]
		notif('StaffDetector', data.name .. ' (' .. data.label .. ') has left the server', 30, 'warning')
		if whitelist.customtags[data.name] then
			whitelist.customtags[data.name] = nil
		end
		detectedPlayers[userId] = nil
		refreshStaffCounts()
	end
end

local function buildText()
	local rows = {}
	local counts = { red = 0, orange = 0, yellow = 0, green = 0 }
	for _, data in pairs(detectedPlayers) do
		counts[data.state] += 1
		table.insert(rows, { name = data.name, state = data.state, sev = data.sev, label = data.label })
	end
	if ShowAll.Enabled then
		for _, plr in playersService:GetPlayers() do
			if plr ~= lplr and not detectedPlayers[plr.UserId] then
				table.insert(rows, { name = plr.Name, sev = 0, label = 'clear' })
			end
		end
	end
	table.sort(rows, function(a, b)
		if a.sev ~= b.sev then
			return a.sev > b.sev
		end
		return a.name:lower() < b.name:lower()
	end)
	local lines = {}
	if Title.Enabled then
		lines[1] = TitleOffset.Enabled and '<b>Staff List</b>\n<font size="4"> </font>' or '<b>Staff List</b>'
	end
	if Compact.Enabled then
		local parts = {}
		for _, key in { 'red', 'orange', 'yellow', 'green' } do
			if counts[key] > 0 then
				table.insert(parts, '<font color="' .. STATES[key].hex .. '">' .. counts[key] .. ' ' .. STATES[key].name .. '</font>')
			end
		end
		table.insert(lines, #parts > 0 and table.concat(parts, '  ') or 'no staff')
	else
		for _, row in rows do
			if row.state then
				table.insert(lines, '<font color="' .. STATES[row.state].hex .. '">' .. row.name .. '</font>  [' .. row.label .. ']')
			else
				table.insert(lines, '<font color="#9a9a9a">' .. row.name .. '  [' .. row.label .. ']</font>')
			end
		end
		if #rows == 0 then
			table.insert(lines, 'no staff')
		end
	end
	return table.concat(lines, '\n')
end

StaffDetector = vape.Categories.Utility:CreateModule({
	Name = 'StaffDetector',
	Function = function(callback)
		if callback then
			StaffDetector:Clean(playersService.PlayerAdded:Connect(playerAdded))
			StaffDetector:Clean(playersService.PlayerRemoving:Connect(playerRemoving))
			for _, v in playersService:GetPlayers() do
				task.spawn(playerAdded, v)
			end
		else
			for _, data in detectedPlayers do
				if whitelist.customtags[data.name] then
					whitelist.customtags[data.name] = nil
				end
			end
			table.clear(joined)
			table.clear(processing)
			table.clear(detectedPlayers)
			refreshStaffCounts()
		end
	end,
	Tooltip = 'detects people with staff role and etc. red is staff, orange is sus, yellow is couldnt check, green is a spectator with a friend',
})

Mode = StaffDetector:CreateDropdown({
	Name = 'Mode',
	List = { 'Uninject', 'Profile', 'Requeue', 'AutoConfig', 'Notify' },
	Function = function(val)
		if Profile.Object then
			Profile.Object.Visible = val == 'Profile'
		end
	end,
})
Clans = StaffDetector:CreateToggle({ Name = 'Blacklist clans', Default = true })
RankCheck = StaffDetector:CreateToggle({
	Name = 'Group rank check',
	Default = true,
	Tooltip = 'checks the bedwars group rank of everyone, same ranks the game uses for mods, ac mods, directors and admins',
})
Party = StaffDetector:CreateToggle({ Name = 'Leave party' })
Profile = StaffDetector:CreateTextBox({ Name = 'Profile', Default = 'default', Darker = true, Visible = false })
Users = StaffDetector:CreateTextList({ Name = 'Users', Placeholder = 'player (userid)', Function = function() end })
task.defer(function()
	if Profile and Profile.Object then
		Profile.Object.Visible = (Mode.Value == 'Profile')
	end
end)

StaffList = vape:CreateOverlay({
	Name = 'Staff List',
	Icon = getcustomasset('aerov4/assets/new/textguiicon.png'),
	Size = UDim2.fromOffset(16, 12),
	Position = UDim2.fromOffset(12, 14),
	Function = function(callback)
		if callback then
			local lastText
			local lastSize
			local lastFont
			ctx.core.modules.Loop.start({
				key = 'StaffDetector.list',
				interval = LIST_REFRESH_SECONDS,
				errorInterval = LIST_ERROR_SECONDS,
				spawn = task.spawn,
				wait = task.wait,
				isActive = function()
					return StaffList.Button and StaffList.Button.Enabled
				end,
				report = function(err)
					ctx.core.diagnostics:report('Loop', 'StaffDetector', err, 'staff list')
				end,
				body = function()
					local text = buildText()
					local size = TextSize.Value
					local font = FontOption.Value
					if text ~= lastText or size ~= lastSize or font ~= lastFont then
						lastText, lastSize, lastFont = text, size, font
						label.Text = text
						label.FontFace = font
						label.TextSize = size
						local bounds = getfontsize(removeTags(text), size, font)
						holder.Size = UDim2.fromOffset(bounds.X + 16, bounds.Y + (Title.Enabled and TitleOffset.Enabled and 4 or 16))
					end
				end,
			})
		end
	end,
})
FontOption = StaffList:CreateFont({
	Name = 'font',
	Blacklist = 'Arial',
})
Compact = StaffList:CreateToggle({
	Name = 'compact',
	Tooltip = 'just shows how many of each color instead of every name',
})
ShowAll = StaffList:CreateToggle({
	Name = 'show all players',
	Tooltip = 'also lists everyone else in the server in gray',
})
StaffList:CreateColorSlider({
	Name = 'background color',
	DefaultValue = 0,
	DefaultOpacity = 0.5,
	Function = function(hue, sat, val, opacity)
		holder.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
		holder.BackgroundTransparency = 1 - opacity
	end,
})
BorderColor = StaffList:CreateColorSlider({
	Name = 'border color',
	Function = function(hue, sat, val, opacity)
		stroke.Color = Color3.fromHSV(hue, sat, val)
		stroke.Transparency = 1 - opacity
	end,
	Darker = true,
	Visible = false,
})
TextSize = StaffList:CreateSlider({
	Name = 'text size',
	Min = 1,
	Max = 30,
	Default = 16,
})
Title = StaffList:CreateToggle({
	Name = 'title',
	Function = function(callback)
		if TitleOffset.Object then
			TitleOffset.Object.Visible = callback
		end
	end,
	Default = true,
})
TitleOffset = StaffList:CreateToggle({
	Name = 'offset',
	Default = true,
	Darker = true,
})
StaffList:CreateToggle({
	Name = 'border',
	Function = function(callback)
		stroke.Enabled = callback
		BorderColor.Object.Visible = callback
	end,
})
holder = Instance.new('Frame')
holder.BackgroundColor3 = Color3.new()
holder.BackgroundTransparency = 0.5
holder.Parent = StaffList.Children
vape:Clean(StaffList.Children:GetPropertyChangedSignal('AbsolutePosition'):Connect(function()
	if vape.ThreadFix then
		setthreadidentity(8)
	end
	local newside = StaffList.Children.AbsolutePosition.X > (vape.gui.AbsoluteSize.X / 2)
	holder.Position = UDim2.fromScale(newside and 1 or 0, 0)
	holder.AnchorPoint = Vector2.new(newside and 1 or 0, 0)
end))
local corner = Instance.new('UICorner')
corner.CornerRadius = UDim.new(0, 5)
corner.Parent = holder
label = Instance.new('TextLabel')
label.Size = UDim2.new(1, -16, 1, -16)
label.Position = UDim2.fromOffset(8, 8)
label.BackgroundTransparency = 1
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextYAlignment = Enum.TextYAlignment.Top
label.TextSize = 16
label.TextColor3 = Color3.new(1, 1, 1)
label.TextStrokeColor3 = Color3.new()
label.TextStrokeTransparency = 0.8
label.Font = Enum.Font.Arial
label.RichText = true
label.Parent = holder
stroke = Instance.new('UIStroke')
stroke.Enabled = false
stroke.Color = Color3.fromHSV(0.44, 1, 1)
stroke.Parent = holder
addBlur(holder)
