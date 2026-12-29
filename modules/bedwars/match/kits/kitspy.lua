local ctx = ...
local collectionService = ctx.collectionService
local lplr = ctx.lplr
local notif = ctx.notif
local playersService = ctx.playersService
local replicatedStorage = ctx.replicatedStorage
local runService = ctx.runService
local scanDescendants = ctx.scanDescendants
local vape = ctx.vape
local vapeEvents = ctx.vapeEvents
local KitSpy
local BeehiveToggle
local BeehiveBackground
local BeehiveColor
local BeehiveIgnoreTeammates
local LuciaToggle
local LuciaIgnoreTeammates
local LuciaDisplayName
local FishermanToggle
local FishermanIgnoreTeammates
local BountyHunterToggle
local BountyTargetToggle
local BountyLootToggle
local BountyIgnoreTeammates
local TaliyahToggle
local TaliyahIgnoreTeammates
local CropsToggle
local CropsIgnoreTeammates
local SantaToggle
local SantaIgnoreTeammates
local ESP
local ESPScale
local Compact
local Position
local espFolder = Instance.new('Folder')
espFolder.Name = 'KitSpyESP'
espFolder.Parent = vape.gui
local hiveConnections = {}
local pinataConnections = {}
local fishConnections = {}
local bountyConnections = {}
local chickenConnections = {}
local chimneyConnections = {}
local pinatas = {}
local bounties = {}
local hives = {}
local hiveSeq = 0
local kitPlots = ctx.kitPlots
local crops = kitPlots.plots
local trackStage = kitPlots.trackStage
local remaining = kitPlots.remaining
local progress = kitPlots.progress
local detach = kitPlots.detach
local dropPlot = kitPlots.dropPlot
local chickens = {}
local chimneys = {}
local ownerTeams = {}
local iconCache = {}
local panelRefs = {}
local UPDATE_SECONDS = 0.25
local UPDATE_ERROR_SECONDS = 5
local hiveScan
local pinataScan
local chickenScan
local fishGeneration = 0
local bountyGeneration = 0
local loopGeneration = 0
local panelSignature = ''
local appliedPlacement = ''
local teamColors = getgenv().aeroTeamColors
local ripeColor = Color3.fromRGB(95, 255, 125)
local growingColor = Color3.fromRGB(255, 205, 70)
local guessColor = Color3.fromRGB(190, 190, 190)
local textColor = Color3.new(1, 1, 1)
local levelColor = Color3.fromRGB(255, 214, 10)
local outlineColor = Color3.fromRGB(255, 60, 60)

local names = {
	beehive = true,
	beekeeper_chroma_beehive = true,
	beekeeper_meadow_beehive = true,
}
local fishNames = {
	fish_iron = 'Iron Fish',
	fish_diamond = 'Diamond Fish',
	fish_emerald = 'Emerald Fish',
	fish_special = 'Special Fish',
	fish_gold = 'Gold Fish',
}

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

local function displayName(player)
	if not player then
		return 'Unknown'
	end
	return LuciaDisplayName and LuciaDisplayName.Enabled and player.DisplayName or player.Name
end

local function teamName(player)
	return player and player.Team and player.Team.Name or 'Unknown'
end

local function ownerId(object)
	if not object then
		return nil
	end

	local id = object:GetAttribute('PlacedByUserId') or object:GetAttribute('PlacerId')

	if id == nil and object:IsA('Model') and object.PrimaryPart then
		id = object.PrimaryPart:GetAttribute('PlacedByUserId') or object.PrimaryPart:GetAttribute('PlacerId')
	end

	if id == nil and object.Parent and object.Parent:IsA('Model') then
		id = object.Parent:GetAttribute('PlacedByUserId') or object.Parent:GetAttribute('PlacerId')
	end

	return tonumber(id)
end

local function candy(pinata)
	return tonumber(pinata:GetAttribute('Coin')) or 0
end

local function pinataOwner(pinata)
	local id = ownerId(pinata) or ownerId(pinata.Parent)
	return id and playersService:GetPlayerByUserId(id) or nil
end

local function ignorePinata(pinata)
	if not LuciaIgnoreTeammates.Enabled then
		return false
	end

	local id = ownerId(pinata) or ownerId(pinata.Parent)
	local owner = id and playersService:GetPlayerByUserId(id)

	return id == lplr.UserId or owner ~= nil and owner.Team == lplr.Team
end

local function addPinata(object)
	if not object:IsA('BasePart') or object.Name ~= 'pinata' or pinatas[object] then
		return
	end
	if ignorePinata(object) then
		return
	end

	pinatas[object] = {
		amount = candy(object),
		placed = tick(),
		owner = pinataOwner(object),
	}
end

local function stopLucia()
	if pinataScan then
		pinataScan.cancelled = true
		pinataScan = nil
	end

	disconnect(pinataConnections)
	table.clear(pinatas)
end

local function startLucia()
	stopLucia()

	pinataScan = scanDescendants(workspace, addPinata)

	bind(pinataConnections, workspace.DescendantAdded, function(object)
		if object:IsA('BasePart') and object.Name == 'pinata' then
			task.delay(0.2, function()
				if KitSpy.Enabled and LuciaToggle.Enabled and object.Parent then
					addPinata(object)
				end
			end)
		end
	end)

	local ok, remote = pcall(function()
		return ctx.bedwars.Client:Get('PiggyBankPop')
	end)

	if ok and remote then
		local connected, event = pcall(function()
			return remote:Connect(function(data)
				if not KitSpy.Enabled or not LuciaToggle.Enabled then
					return
				end

				local player = data.awardedPlayer

				if not player or LuciaIgnoreTeammates.Enabled and (player == lplr or player.Team == lplr.Team) then
					return
				end

				local success, rewards = pcall(function()
					local util = require(replicatedStorage.TS.games.bedwars.kit.kits['piggy-bank']['piggy-bank-util']).PiggyBankUtil

					return util:getRewardsFromCoins(data.coins)
				end)

				if not success or type(rewards) ~= 'table' then
					return
				end

				local amounts = { iron = 0, diamond = 0, emerald = 0 }

				for _, reward in rewards do
					if amounts[reward.itemType] then
						amounts[reward.itemType] += reward.amount or 0
					end
				end

				notif(
					'KitSpy',
					string.format(
						'%s (%s) opened their pinata: %d iron, %d diamond, %d emerald',
						displayName(player),
						teamName(player),
						amounts.iron,
						amounts.diamond,
						amounts.emerald
					),
					8
				)

				for part, entry in pinatas do
					if entry.owner == player then
						pinatas[part] = nil
					end
				end
			end)
		end)

		if connected and event then
			table.insert(pinataConnections, event)
		end
	end

	local elapsed = 0

	bind(pinataConnections, runService.Heartbeat, function(dt)
		elapsed += dt
		if elapsed < 0.1 then
			return
		end
		elapsed = 0

		for part, entry in pinatas do
			if not part.Parent then
				if entry.owner and tick() - entry.placed > 2 then
					notif('KitSpy', displayName(entry.owner) .. ' (' .. teamName(entry.owner) .. ') broke their pinata', 5)
				end

				pinatas[part] = nil
			else
				if not entry.owner then
					entry.owner = pinataOwner(part)
				end

				if ignorePinata(part) then
					pinatas[part] = nil
					continue
				end

				local amount = candy(part)

				if amount > entry.amount and entry.owner then
					notif(
						'KitSpy',
						string.format('%s deposited %d candy (now %d)', displayName(entry.owner), amount - entry.amount, amount),
						5
					)
				end

				entry.amount = amount
			end
		end
	end)
end

local function stopFisherman()
	fishGeneration += 1
	disconnect(fishConnections)
end

local function startFisherman()
	stopFisherman()
	local generation = fishGeneration

	ctx.bedwars.Client:WaitFor(ctx.remotes.FishCaught):andThen(function(remote)
		if generation ~= fishGeneration or not KitSpy.Enabled or not FishermanToggle.Enabled then
			return
		end

		bind(fishConnections, remote, function(data)
			if not KitSpy.Enabled or not FishermanToggle.Enabled then
				return
			end

			local player = data.catchingPlayer
			if not player then
				return
			end

			if FishermanIgnoreTeammates.Enabled and player.Team == lplr.Team then
				return
			end

			local fish = fishNames[tostring(data.dropData and data.dropData.fishModel)] or 'Unknown Fish'
			local totals = {}
			local order = {}

			for _, item in data.dropData and data.dropData.drops or {} do
				local name = tostring(item.itemType or 'unknown')

				if totals[name] == nil then
					totals[name] = 0
					table.insert(order, name)
				end

				totals[name] += tonumber(item.amount) or 0
			end

			local items = {}

			for _, name in order do
				table.insert(items, name .. ' x' .. math.ceil(totals[name] * 1.4))
			end

			notif('KitSpy', displayName(player) .. ' caught ' .. fish .. (#items > 0 and ' | Loot: ' .. table.concat(items, ', ') or ''), 8)
		end)
	end)
end

local function isTeammate(player)
	if player == lplr then
		return true
	end
	local mine = lplr:GetAttribute('Team')
	local theirs = player:GetAttribute('Team')
	if mine ~= nil and theirs ~= nil then
		return tostring(mine) == tostring(theirs)
	end
	return player.Team ~= nil and player.Team == lplr.Team
end

local function stopBounty()
	bountyGeneration += 1
	disconnect(bountyConnections)
	table.clear(bounties)
end

local function startBounty()
	stopBounty()
	local generation = bountyGeneration

	ctx.bedwars.Client:WaitFor(ctx.remotes.BountyHunterTargetChanged):andThen(function(remote)
		if generation ~= bountyGeneration or not KitSpy.Enabled or not BountyHunterToggle.Enabled then
			return
		end

		bind(bountyConnections, remote, function(data)
			if not KitSpy.Enabled or not BountyHunterToggle.Enabled then
				return
			end

			local hunter = data.hunter
			if not hunter then
				return
			end
			if BountyIgnoreTeammates.Enabled and isTeammate(hunter) then
				return
			end

			bounties[hunter] = {
				target = data.newTargetUserId,
				reward = data.reward,
			}

			if not BountyTargetToggle.Enabled then
				return
			end

			local target = data.newTargetUserId and playersService:GetPlayerByUserId(data.newTargetUserId)

			notif('KitSpy', displayName(hunter) .. (target and ' is hunting ' .. displayName(target) or ' lost their target'), 8)
		end)
	end)

	bind(bountyConnections, vapeEvents.EntityDeathEvent.Event, function(data)
		if not KitSpy.Enabled or not BountyHunterToggle.Enabled or not BountyLootToggle.Enabled then
			return
		end

		local killer = playersService:GetPlayerFromCharacter(data.fromEntity)
		local victim = playersService:GetPlayerFromCharacter(data.entityInstance)
		local record = killer and bounties[killer]

		if not record or not victim or record.target ~= victim.UserId then
			return
		end

		local reward = record.reward or {}

		notif(
			'KitSpy',
			string.format(
				'%s bounty killed %s | Loot: iron x%d, emerald x%d',
				displayName(killer),
				displayName(victim),
				reward.iron or 0,
				reward.emerald or 0
			),
			8
		)

		bounties[killer] = nil
	end)
end

local kinds = {
	beehive = { order = 1, name = 'hive', icons = { 'beehive' } },
	chicken_egg_block = { order = 3, name = 'egg' },
	chicken = { order = 4, name = 'chicken', icons = { 'chicken_deploy' } },
	carrot = { order = 5, name = 'carrot' },
	melon = { order = 6, name = 'watermelon' },
	pumpkin = { order = 7, name = 'pumpkin' },
	green_present = { order = 8, name = 'green present', icons = { 'green_present' } },
	red_present = { order = 9, name = 'red present', icons = { 'red_present' } },
	silver_present = { order = 10, name = 'silver present', icons = { 'silver_present' } },
}
local santaKinds = { green_present = true, red_present = true, silver_present = true }
local tierNames = { [0] = 'leather', [1] = 'iron', [2] = 'diamond', [3] = 'emerald', [4] = 'void' }
local placements = {
	['Top Left'] = { Vector2.new(0, 0), 0, 8, 0, 8 },
	['Top Center'] = { Vector2.new(0.5, 0), 0.5, 0, 0, 8 },
	['Top Right'] = { Vector2.new(1, 0), 1, -8, 0, 8 },
	['Left'] = { Vector2.new(0, 0.5), 0, 8, 0.5, 0 },
	['Right'] = { Vector2.new(1, 0.5), 1, -8, 0.5, 0 },
	['Bottom Left'] = { Vector2.new(0, 1), 0, 8, 1, -8 },
	['Bottom Center'] = { Vector2.new(0.5, 1), 0.5, 0, 1, -8 },
	['Bottom Right'] = { Vector2.new(1, 1), 1, -8, 1, -8 },
}
local chipWidth = 62
local chipGap = 4
local chipHeight = 34
local perRow = 3

local function make(class, props, parent)
	local object = Instance.new(class)
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local compactUI = make('ScreenGui', {
	Name = 'KitSpyCompactUI',
	Enabled = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10,
	ResetOnSpawn = false,
}, vape.gui)

local mainFrame = make('Frame', {
	Name = 'MainFrame',
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 8, 0.5, 0),
	Size = UDim2.fromOffset(0, 0),
	AutomaticSize = Enum.AutomaticSize.XY,
	BackgroundColor3 = Color3.fromRGB(20, 20, 20),
	BackgroundTransparency = 0.3,
	BorderSizePixel = 0,
}, compactUI)
make('UICorner', { CornerRadius = UDim.new(0, 8) }, mainFrame)
local scaler = make('UIScale', { Scale = 1 }, mainFrame)
make('UIPadding', {
	PaddingLeft = UDim.new(0, 5),
	PaddingRight = UDim.new(0, 5),
	PaddingTop = UDim.new(0, 4),
	PaddingBottom = UDim.new(0, 4),
}, mainFrame)
make('UIListLayout', {
	Padding = UDim.new(0, 5),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, mainFrame)

local function rich(color)
	return string.format('rgb(%d,%d,%d)', math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

local function S(value)
	local scale = ESPScale and ESPScale.Value or 1
	return math.max(1, math.floor(value * scale + 0.5))
end

local function ownerTeam(owner)
	if not owner then
		return nil
	end
	local player = playersService:GetPlayerByUserId(owner)
	local team = player and player:GetAttribute('Team')
	if team ~= nil then
		ownerTeams[owner] = tonumber(team) or team
	end
	return ownerTeams[owner]
end

local function isMine(team, owner)
	if owner == lplr.UserId then
		return true
	end
	local mine = lplr:GetAttribute('Team')
	return mine ~= nil and team ~= nil and tostring(mine) == tostring(team)
end

local function colorOfTeam(team)
	local entry = team ~= nil and teamColors[tonumber(team)]
	return entry and entry.color or Color3.fromRGB(200, 200, 200)
end

local function nameOfTeam(team)
	local entry = team ~= nil and teamColors[tonumber(team)]
	return entry and entry.name or 'unknown'
end

local function nameOfOwner(owner)
	local player = owner and playersService:GetPlayerByUserId(owner)
	if not player then
		return owner and 'player' or 'unknown'
	end
	return displayName(player)
end

local function iconOf(kind)
	if kitPlots.kinds[kind] then
		return kitPlots.iconOf(kind)
	end
	local cached = iconCache[kind]
	if cached then
		return cached
	end
	for _, name in kinds[kind].icons do
		local ok, icon = pcall(ctx.bedwars.getIcon, { itemType = name }, true)
		if ok and type(icon) == 'string' and icon ~= '' then
			iconCache[kind] = icon
			return icon
		end
	end
	return ''
end

local function partOf(object)
	if not object then
		return nil
	end
	if object:IsA('BasePart') then
		return object
	end
	if object:IsA('Model') then
		return object.PrimaryPart or object:FindFirstChildWhichIsA('BasePart', true)
	end
	return object:FindFirstChildWhichIsA('BasePart', true)
end

local readyWord = kitPlots.readyWord
local timerWord = kitPlots.timerWord

local function destroyGui(record)
	if record.gui then
		record.gui:Destroy()
		record.gui = nil
		record.refs = nil
	end
end

kitPlots.listen('KitSpy', { onRelease = destroyGui })

local function kitOn(kind)
	if kind == 'chicken_egg_block' or kind == 'chicken' then
		return TaliyahToggle.Enabled
	end
	return CropsToggle.Enabled
end

local function ignoring(kind)
	if kind == 'chicken_egg_block' or kind == 'chicken' then
		return TaliyahIgnoreTeammates.Enabled
	end
	return CropsIgnoreTeammates.Enabled
end

local function visibleFor(kind, owner)
	if not kitOn(kind) then
		return false
	end
	if not ignoring(kind) then
		return true
	end
	return not isMine(ownerTeam(owner), owner)
end

local function hivePart(hive)
	if hive:IsA('BasePart') then
		return hive
	end

	if hive:IsA('Model') then
		return hive.PrimaryPart or hive:FindFirstChildWhichIsA('BasePart', true)
	end

	return nil
end

local function isHive(hive)
	if not hive:IsA('Model') and not hive:IsA('BasePart') then
		return false
	end
	return collectionService:HasTag(hive, 'beehive')
end

local function hideHive(hive)
	if not BeehiveIgnoreTeammates.Enabled then
		return false
	end
	local owner = ownerId(hive)
	return isMine(ownerTeam(owner), owner)
end

local function canonicalHive(hive)
	return hive
end

local function readHive(record)
	local hive = record.hive
	local part = hivePart(hive)
	if part then
		record.part = part
	end
	record.owner = ownerId(hive)
	local level = hive:GetAttribute('Level')
	if level == nil and part then
		level = part:GetAttribute('Level')
	end
	record.level = tonumber(level) or 0
end

local function removeHive(hive)
	local record = hives[hive]
	if not record then
		return
	end
	hives[hive] = nil
	destroyGui(record)
end

local function addHive(hive)
	hive = canonicalHive(hive)

	if not KitSpy.Enabled or not BeehiveToggle.Enabled then
		return
	end
	if hives[hive] or not hive:IsDescendantOf(workspace) or not isHive(hive) or hideHive(hive) then
		return
	end

	if not hivePart(hive) then
		task.delay(0.2, function()
			if KitSpy.Enabled and BeehiveToggle.Enabled and hive.Parent then
				addHive(hive)
			end
		end)
		return
	end

	hiveSeq += 1
	local record = { hive = hive, id = hiveSeq }
	readHive(record)
	hives[hive] = record
end

local function stopHives()
	if hiveScan then
		hiveScan.cancelled = true
		hiveScan = nil
	end

	disconnect(hiveConnections)

	for hive in hives do
		removeHive(hive)
	end
end

local function startHives()
	stopHives()

	local function check(object)
		if KitSpy.Enabled and BeehiveToggle.Enabled and isHive(object) then
			addHive(object)
		end
	end

	for _, object in collectionService:GetTagged('beehive') do
		check(object)
	end

	hiveScan = scanDescendants(workspace, check)

	bind(hiveConnections, collectionService:GetInstanceAddedSignal('beehive'), function(object)
		task.defer(check, object)
	end)

	bind(hiveConnections, collectionService:GetInstanceRemovedSignal('beehive'), function(object)
		if not object:IsDescendantOf(workspace) then
			removeHive(canonicalHive(object))
		end
	end)

	bind(hiveConnections, workspace.DescendantAdded, function(object)
		if names[object.Name:lower()] then
			task.defer(check, object)
		end
	end)

	bind(hiveConnections, workspace.DescendantRemoving, function(object)
		if hives[object] then
			removeHive(object)
		end
	end)
end

local function tierOf(object, part)
	local tier
	local level
	for _, holder in { object, part } do
		local ok, attrs = pcall(function()
			return holder:GetAttributes()
		end)
		if ok then
			for key, value in attrs do
				local lower = key:lower()
				if not tier and lower:find('tier', 1, true) then
					if type(value) == 'number' then
						tier = { rank = value, text = tierNames[value] or tostring(value) }
					else
						tier = { rank = -1, text = tostring(value):lower() }
					end
				elseif not level and lower:find('level', 1, true) and type(value) == 'number' then
					level = { rank = value, text = 'lv ' .. value }
				end
			end
		end
	end
	return tier or level
end

local function readChicken(record)
	local object = record.object
	local part = partOf(object)
	if part then
		record.part = part
	end
	local owner = tonumber(object:GetAttribute('PlacedByUserId'))
	record.owner = owner ~= 0 and owner or nil
	record.tier = tierOf(object, part or object)
end

local function removeChicken(object)
	local record = chickens[object]
	if not record then
		return
	end
	chickens[object] = nil
	destroyGui(record)
end

local function addChicken(object)
	if chickens[object] or object:GetAttribute('MonsterType') ~= 'chicken' then
		return
	end
	if not partOf(object) then
		task.delay(0.2, function()
			if KitSpy.Enabled and TaliyahToggle.Enabled and object.Parent then
				addChicken(object)
			end
		end)
		return
	end
	local record = { object = object }
	readChicken(record)
	chickens[object] = record
end

local function stopChickens()
	if chickenScan then
		chickenScan.cancelled = true
		chickenScan = nil
	end
	disconnect(chickenConnections)
	for object in chickens do
		removeChicken(object)
	end
end

local function startChickens()
	stopChickens()

	for _, object in collectionService:GetTagged('Monster') do
		addChicken(object)
	end

	bind(chickenConnections, collectionService:GetInstanceAddedSignal('Monster'), function(object)
		task.delay(0.2, function()
			if KitSpy.Enabled and TaliyahToggle.Enabled and object.Parent then
				addChicken(object)
			end
		end)
	end)

	bind(chickenConnections, collectionService:GetInstanceRemovedSignal('Monster'), removeChicken)
end

local function readChimney(record)
	local part = record.part
	local present = part:GetAttribute('ClaimPresent')
	record.present = santaKinds[present] and present or nil
	record.claimed = part:GetAttribute('IsClaimed') == true
	record.owner = tonumber(part:GetAttribute('ClaimPlayerId'))
	record.tier = tonumber(part:GetAttribute('EffectTier')) or 1
end

local function chimneyVisible(record)
	if not SantaToggle.Enabled or not record.claimed or not record.present then
		return false
	end
	if not SantaIgnoreTeammates.Enabled then
		return true
	end
	local team = ownerTeam(record.owner)
	if team == nil then
		team = record.part:GetAttribute('ClaimPlayerTeamId')
	end
	return not isMine(team, record.owner)
end

local function removeChimney(object)
	local record = chimneys[object]
	if not record then
		return
	end
	chimneys[object] = nil
	destroyGui(record)
end

local function addChimney(object)
	if chimneys[object] or not object:IsA('BasePart') then
		return
	end
	local record = { part = object }
	readChimney(record)
	chimneys[object] = record
end

local function stopChimneys()
	disconnect(chimneyConnections)
	for object in chimneys do
		removeChimney(object)
	end
end

local function startChimneys()
	stopChimneys()

	for _, object in collectionService:GetTagged('SantaChimney') do
		addChimney(object)
	end

	bind(chimneyConnections, collectionService:GetInstanceAddedSignal('SantaChimney'), addChimney)
	bind(chimneyConnections, collectionService:GetInstanceRemovedSignal('SantaChimney'), removeChimney)
end

local function buildChimneyGui(record)
	local gui = make('BillboardGui', {
		Name = 'KitSpy_chimney',
		Adornee = record.part,
		AlwaysOnTop = true,
		StudsOffsetWorldSpace = Vector3.new(0, 3, 0),
		Size = UDim2.fromOffset(S(70), S(50)),
	}, espFolder)
	make('Highlight', {
		Adornee = record.part,
		DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
		FillTransparency = 1,
		OutlineColor = outlineColor,
		OutlineTransparency = 0,
	}, gui)
	local frame = make('Frame', {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(S(30), S(30)),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, gui)
	make('UICorner', { CornerRadius = UDim.new(0, S(6)) }, frame)
	make('ImageLabel', {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.82, 0.82),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Image = iconOf(record.present),
	}, frame)
	local count = make('TextLabel', {
		Position = UDim2.new(0.5, S(18), 0, S(6)),
		Size = UDim2.fromOffset(S(24), S(18)),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = S(13),
		TextColor3 = textColor,
		TextStrokeTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = '',
	}, gui)
	local level = make('TextLabel', {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, S(32)),
		Size = UDim2.new(1, 0, 0, S(14)),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = S(12),
		TextColor3 = levelColor,
		TextStrokeTransparency = 0.4,
		Text = '',
	}, gui)
	record.gui = gui
	record.refs = { count = count, level = level, countText = '', levelText = '' }
end

local function updateChimneyGui(record, owned)
	if not ESP.Enabled or not record.part or not chimneyVisible(record) then
		destroyGui(record)
		return
	end
	if not record.gui then
		buildChimneyGui(record)
	end
	local refs = record.refs
	local countText = 'x' .. tostring(owned[record.owner] or 1)
	local levelText = 'lvl ' .. tostring(record.tier)
	if refs.countText ~= countText then
		refs.countText = countText
		refs.count.Text = countText
	end
	if refs.levelText ~= levelText then
		refs.levelText = levelText
		refs.level.Text = levelText
	end
end

local function syncGrowth()
	if KitSpy.Enabled and (TaliyahToggle.Enabled or CropsToggle.Enabled) then
		kitPlots.acquire('KitSpy')
	else
		kitPlots.release('KitSpy')
	end

	if KitSpy.Enabled and TaliyahToggle.Enabled then
		if #chickenConnections == 0 then
			startChickens()
		end
	else
		stopChickens()
	end
end

local function hiveFill()
	local hue = BeehiveColor and BeehiveColor.Hue or 0
	local sat = BeehiveColor and BeehiveColor.Sat or 0
	local val = BeehiveColor and BeehiveColor.Value or 1
	local opacity = BeehiveColor and BeehiveColor.Opacity or 0.5
	local visible = BeehiveBackground and BeehiveBackground.Enabled
	return Color3.fromHSV(hue, sat, val), visible and 1 - opacity or 1
end

local function styleHives()
	local color, transparency = hiveFill()

	for _, record in hives do
		if record.refs then
			record.refs.frame.BackgroundColor3 = color
			record.refs.frame.BackgroundTransparency = transparency
		end
	end
end

local function buildHiveGui(record)
	local color, transparency = hiveFill()
	local gui = make('BillboardGui', {
		Name = 'beehive-spy',
		Size = UDim2.fromOffset(S(120), S(40)),
		StudsOffsetWorldSpace = Vector3.new(0, 4, 0),
		AlwaysOnTop = true,
		Adornee = record.part,
	}, espFolder)
	local frame = make('Frame', {
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		BackgroundColor3 = color,
		BackgroundTransparency = transparency,
	}, gui)
	make('UICorner', { CornerRadius = UDim.new(0, S(6)) }, frame)
	local owner = make('TextLabel', {
		Name = 'OwnerName',
		Position = UDim2.fromOffset(0, -S(17)),
		Size = UDim2.new(1, 0, 0, S(17)),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextColor3 = textColor,
		TextStrokeTransparency = 0.4,
		TextSize = S(12),
	}, gui)
	make('ImageLabel', {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(S(22), S(22)),
		Position = UDim2.new(0, S(6), 0.5, -S(11)),
		Image = iconOf('beehive'),
	}, frame)
	local level = make('TextLabel', {
		Name = 'Level',
		Size = UDim2.new(0, S(35), 1, 0),
		Position = UDim2.new(1, -S(38), 0, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextColor3 = textColor,
		TextStrokeTransparency = 0.4,
		TextSize = S(16),
	}, frame)
	record.gui = gui
	record.refs = { frame = frame, owner = owner, level = level, ownerText = '', levelText = '' }
end

local function updateHiveGui(record)
	if not ESP.Enabled or not record.owner then
		destroyGui(record)
		return
	end
	if not record.gui then
		buildHiveGui(record)
	end
	if record.gui.Adornee ~= record.part then
		record.gui.Adornee = record.part
	end
	local refs = record.refs
	local ownerText = nameOfOwner(record.owner)
	local levelText = tostring(record.level)
	if refs.ownerText ~= ownerText then
		refs.ownerText = ownerText
		refs.owner.Text = ownerText
	end
	if refs.levelText ~= levelText then
		refs.levelText = levelText
		refs.level.Text = levelText
	end
end

local function buildCropGui(plot)
	local gui = make('BillboardGui', {
		Name = 'KitSpy_' .. plot.type,
		Adornee = plot.part,
		AlwaysOnTop = true,
		StudsOffsetWorldSpace = Vector3.new(0, 2.8, 0),
		Size = UDim2.fromOffset(S(64), S(56)),
	}, espFolder)
	local frame = make('Frame', {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(S(34), S(34)),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, gui)
	make('UICorner', { CornerRadius = UDim.new(0, S(6)) }, frame)
	local icon = make('ImageLabel', {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.82, 0.82),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Image = iconOf(plot.type),
	}, frame)
	local track = make('Frame', {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, S(38)),
		Size = UDim2.fromOffset(S(34), S(3)),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, gui)
	make('UICorner', { CornerRadius = UDim.new(1, 0) }, track)
	local fill = make('Frame', {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = growingColor,
		BorderSizePixel = 0,
	}, track)
	make('UICorner', { CornerRadius = UDim.new(1, 0) }, fill)
	local label = make('TextLabel', {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, S(43)),
		Size = UDim2.new(1, 0, 0, S(13)),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = S(12),
		TextColor3 = growingColor,
		TextStrokeTransparency = 0.4,
		Text = '',
	}, gui)
	plot.gui = gui
	plot.refs = { icon = icon, fill = fill, label = label, text = '', ripe = nil }
end

local function updateCropGui(plot, now)
	if not ESP.Enabled or not plot.part or not visibleFor(plot.type, plot.owner) then
		destroyGui(plot)
		return
	end
	if not plot.gui then
		buildCropGui(plot)
	end
	if plot.gui.Adornee ~= plot.part then
		plot.gui.Adornee = plot.part
	end
	local refs = plot.refs
	local text
	local exact = true
	if plot.ripe then
		text = readyWord(plot.type)
	else
		trackStage(plot, now)
		local left
		left, exact = remaining(plot, now)
		text = timerWord(plot.type, left)
	end
	if refs.text ~= text then
		refs.text = text
		refs.label.Text = text
	end
	local guess = not plot.ripe and not exact
	if refs.ripe ~= plot.ripe or refs.guess ~= guess then
		refs.ripe = plot.ripe
		refs.guess = guess
		local color = plot.ripe and ripeColor or growingColor
		refs.label.TextColor3 = guess and guessColor or color
		refs.fill.BackgroundColor3 = color
		refs.icon.ImageTransparency = plot.ripe and 0 or 0.4
	end
	refs.fill.Size = UDim2.fromScale(progress(plot, now), 1)
end

local function buildChickenGui(record)
	local gui = make('BillboardGui', {
		Name = 'KitSpy_chicken',
		Adornee = record.part,
		AlwaysOnTop = true,
		StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0),
		Size = UDim2.fromOffset(S(90), S(48)),
	}, espFolder)
	local frame = make('Frame', {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(S(30), S(30)),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, gui)
	make('UICorner', { CornerRadius = UDim.new(0, S(6)) }, frame)
	make('ImageLabel', {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.82, 0.82),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Image = iconOf('chicken'),
	}, frame)
	local label = make('TextLabel', {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, S(32)),
		Size = UDim2.new(1, 0, 0, S(14)),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = S(12),
		TextColor3 = textColor,
		TextStrokeTransparency = 0.4,
		Text = '',
	}, gui)
	record.gui = gui
	record.refs = { label = label, text = '' }
end

local function updateChickenGui(record)
	if not ESP.Enabled or not record.part or not visibleFor('chicken', record.owner) then
		destroyGui(record)
		return
	end
	if not record.gui then
		buildChickenGui(record)
	end
	if record.gui.Adornee ~= record.part then
		record.gui.Adornee = record.part
	end
	local text = nameOfOwner(record.owner)
	if record.tier then
		text = text .. ' ' .. record.tier.text
	end
	if record.refs.text ~= text then
		record.refs.text = text
		record.refs.label.Text = text
	end
end

local function aggregate(now)
	local teams = {}
	local function bucket(owner)
		local team = ownerTeam(owner)
		local key = team ~= nil and tostring(team) or 'unknown'
		local entry = teams[key]
		if not entry then
			entry = { team = team, key = key, kinds = {} }
			teams[key] = entry
		end
		return entry
	end
	local function slotOf(entry, kind)
		local slot = entry.kinds[kind]
		if not slot then
			slot = { total = 0, ripe = 0, growing = 0, unknown = 0, nextLeft = nil, level = 0, kind = nil, tier = nil, tierRank = -2 }
			entry.kinds[kind] = slot
		end
		return slot
	end

	for _, plot in crops do
		if plot.part and visibleFor(plot.type, plot.owner) then
			local slot = slotOf(bucket(plot.owner), plot.type)
			slot.total += 1
			if plot.ripe then
				slot.ripe += 1
			else
				slot.growing += 1
				trackStage(plot, now)
				local left = remaining(plot, now)
				if left then
					if not slot.nextLeft or left < slot.nextLeft then
						slot.nextLeft = left
					end
				else
					slot.unknown += 1
				end
			end
		end
	end

	local hiveList = {}
	for _, record in hives do
		if record.part and record.owner and not hideHive(record.hive) then
			table.insert(hiveList, record)
		end
	end
	table.sort(hiveList, function(a, b)
		return a.id < b.id
	end)
	for _, record in hiveList do
		local entry = bucket(record.owner)
		entry.hiveCount = (entry.hiveCount or 0) + 1
		local slot = slotOf(entry, string.format('beehive%03d', entry.hiveCount))
		slot.kind = 'beehive'
		slot.total = 1
		slot.level = record.level
	end

	for _, record in chickens do
		if record.part and visibleFor('chicken', record.owner) then
			local slot = slotOf(bucket(record.owner), 'chicken')
			slot.total += 1
			if record.tier and record.tier.rank > slot.tierRank then
				slot.tierRank = record.tier.rank
				slot.tier = record.tier.text
			end
		end
	end

	for _, record in chimneys do
		if record.part and chimneyVisible(record) then
			local slot = slotOf(bucket(record.owner), record.present)
			slot.total += 1
			slot.level = math.max(slot.level, record.tier)
		end
	end

	local list = {}
	for _, entry in teams do
		table.insert(list, entry)
	end
	table.sort(list, function(a, b)
		return (tonumber(a.team) or 99) < (tonumber(b.team) or 99)
	end)
	return list
end

local function sortedKinds(entry)
	local list = {}
	for name in entry.kinds do
		table.insert(list, name)
	end
	table.sort(list, function(a, b)
		local kindA = entry.kinds[a].kind or a
		local kindB = entry.kinds[b].kind or b
		if kindA ~= kindB then
			return kinds[kindA].order < kinds[kindB].order
		end
		return a < b
	end)
	return list
end

local function signatureOf(list)
	if #list == 0 then
		return 'empty'
	end
	local parts = {}
	for _, entry in list do
		table.insert(parts, entry.key)
		for _, name in sortedKinds(entry) do
			table.insert(parts, name)
		end
	end
	return table.concat(parts, '|')
end

local function cell(parent, props)
	props.BackgroundTransparency = 1
	props.RichText = true
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.Font = props.Font or Enum.Font.GothamBold
	props.TextSize = props.TextSize or 12
	props.Text = props.Text or ''
	return make('TextLabel', props, parent)
end

local function clearPanel()
	for _, child in mainFrame:GetChildren() do
		if child:IsA('Frame') then
			child:Destroy()
		end
	end
	table.clear(panelRefs)
	panelSignature = ''
	compactUI.Enabled = false
end

local function rebuildPanel(list)
	for _, child in mainFrame:GetChildren() do
		if child:IsA('Frame') then
			child:Destroy()
		end
	end
	table.clear(panelRefs)

	if #list == 0 then
		local empty = make('Frame', {
			Name = 'Empty',
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(110, 14),
			LayoutOrder = 1,
		}, mainFrame)
		cell(empty, {
			Size = UDim2.fromScale(1, 1),
			TextColor3 = textColor,
			Text = 'nothing to show yet',
		})
		return
	end

	for index, entry in list do
		local refs = { kinds = {} }
		panelRefs[entry.key] = refs
		local names = sortedKinds(entry)
		local columns = math.min(#names, perRow)
		local rows = math.ceil(#names / perRow)
		local width = math.max(100, columns * (chipWidth + chipGap) - chipGap)

		local block = make('Frame', {
			Name = 'Team',
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(width, 18 + rows * (chipHeight + chipGap) - chipGap),
			LayoutOrder = index,
		}, mainFrame)

		cell(block, {
			Position = UDim2.fromOffset(1, 0),
			Size = UDim2.new(1, -1, 0, 16),
			TextColor3 = colorOfTeam(entry.team),
			Text = nameOfTeam(entry.team),
		})

		for order, name in names do
			local column = (order - 1) % perRow
			local row = math.floor((order - 1) / perRow)
			local chip = make('Frame', {
				Position = UDim2.fromOffset(column * (chipWidth + chipGap), 18 + row * (chipHeight + chipGap)),
				Size = UDim2.fromOffset(chipWidth, chipHeight),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.92,
				BorderSizePixel = 0,
			}, block)
			make('UICorner', { CornerRadius = UDim.new(0, 6) }, chip)
			local base = entry.kinds[name].kind or name
			if base == 'beehive' then
				make('ImageLabel', {
					Position = UDim2.fromOffset((chipWidth - 24) / 2, 5),
					Size = UDim2.fromOffset(24, 24),
					BackgroundTransparency = 1,
					ScaleType = Enum.ScaleType.Fit,
					Image = iconOf(base),
				}, chip)
				refs.kinds[name] = {
					chip = chip,
					count = cell(chip, {
						Position = UDim2.fromOffset((chipWidth - 24) / 2, 5),
						Size = UDim2.fromOffset(24, 24),
						TextColor3 = Color3.new(1, 1, 1),
						TextSize = 14,
						TextXAlignment = Enum.TextXAlignment.Center,
						TextStrokeTransparency = 0,
						ZIndex = 2,
					}),
					timer = cell(chip, {
						Position = UDim2.fromOffset(0, 21),
						Size = UDim2.fromOffset(chipWidth, 12),
						TextColor3 = textColor,
						TextSize = 11,
						TextXAlignment = Enum.TextXAlignment.Center,
					}),
					text = {},
					tint = nil,
				}
			else
				make('ImageLabel', {
					Position = UDim2.fromOffset(5, 3),
					Size = UDim2.fromOffset(20, 20),
					BackgroundTransparency = 1,
					ScaleType = Enum.ScaleType.Fit,
					Image = iconOf(base),
				}, chip)
				refs.kinds[name] = {
					chip = chip,
					count = cell(chip, {
						Position = UDim2.fromOffset(28, 3),
						Size = UDim2.fromOffset(32, 20),
						TextColor3 = textColor,
					}),
					timer = cell(chip, {
						Position = UDim2.fromOffset(5, 21),
						Size = UDim2.fromOffset(chipWidth - 8, 12),
						TextColor3 = textColor,
						TextSize = 11,
					}),
					text = {},
					tint = nil,
				}
			end
		end
	end
end

local function setText(ref, key, label, text)
	if ref.text[key] ~= text then
		ref.text[key] = text
		label.Text = text
	end
end

local function paint(entry, refs)
	for name, slot in entry.kinds do
		local ref = refs.kinds[name]
		if ref then
			local countText
			local timerText
			local tint = false
			if slot.kind == 'beehive' then
				countText = tostring(slot.level)
				timerText = ''
			elseif santaKinds[name] then
				countText = tostring(slot.total)
				timerText = string.format('<font color="%s">lvl %d</font>', rich(levelColor), slot.level)
			elseif name == 'chicken' then
				countText = tostring(slot.total)
				timerText = string.format('<font color="%s">%s</font>', rich(growingColor), slot.tier or 'chickens')
			else
				tint = slot.ripe > 0
				countText =
					string.format('<font color="%s">%d</font>/%d', tint and rich(ripeColor) or rich(textColor), slot.ripe, slot.total)
				if slot.growing == 0 then
					timerText = string.format('<font color="%s">%s</font>', rich(ripeColor), readyWord(name))
				else
					timerText = string.format('<font color="%s">%s</font>', rich(growingColor), timerWord(name, slot.nextLeft))
				end
			end
			setText(ref, 'count', ref.count, countText)
			setText(ref, 'timer', ref.timer, timerText)
			if ref.tint ~= tint then
				ref.tint = tint
				ref.chip.BackgroundColor3 = tint and ripeColor or Color3.new(1, 1, 1)
				ref.chip.BackgroundTransparency = tint and 0.82 or 0.92
			end
		end
	end
end

local function place()
	local choice = Position.Value
	local spec = placements[choice] or placements['Left']
	local offset = spec[3]
	local generator = vape.gui:FindFirstChild('GeneratorCompactUI')
	if choice == 'Bottom Right' and generator and generator.Enabled then
		offset = offset - 128
	end
	local camera = workspace.CurrentCamera
	local screen = camera and camera.ViewportSize
	if not screen or screen.Y <= 0 then
		screen = compactUI.AbsoluteSize
	end
	local width = screen and screen.X or 1440
	local height = screen and screen.Y or 900
	local factor = math.clamp(height / 800, 0.9, 1.3)
	local size = mainFrame.AbsoluteSize
	if size and size.X > 0 and size.Y > 0 and scaler.Scale > 0 then
		local naturalX = size.X / scaler.Scale
		local naturalY = size.Y / scaler.Scale
		factor = math.min(factor, width * 0.3 / naturalX, height * 0.4 / naturalY)
	end
	if math.abs(scaler.Scale - factor) > 0.005 then
		scaler.Scale = factor
	end
	local signature = choice .. ':' .. offset
	if signature ~= appliedPlacement then
		appliedPlacement = signature
		mainFrame.AnchorPoint = spec[1]
		mainFrame.Position = UDim2.new(spec[2], offset, spec[4], spec[5])
	end
end

local function update()
	local now = os.clock()

	for key, plot in crops do
		if plot.part and not plot.part.Parent then
			detach(plot.part)
		end
		if not plot.part and plot.goneAt and now - plot.goneAt > 1.5 then
			dropPlot(key)
		end
	end

	for _, plot in crops do
		updateCropGui(plot, now)
	end

	for hive, record in hives do
		if not hive:IsDescendantOf(workspace) or hideHive(hive) then
			removeHive(hive)
		else
			readHive(record)
			updateHiveGui(record)
		end
	end

	for object, record in chickens do
		if not object:IsDescendantOf(workspace) then
			removeChicken(object)
		else
			readChicken(record)
			updateChickenGui(record)
		end
	end

	local owned = {}
	for object, record in chimneys do
		if not object:IsDescendantOf(workspace) then
			removeChimney(object)
		else
			readChimney(record)
			if record.claimed and record.owner then
				owned[record.owner] = (owned[record.owner] or 0) + 1
			end
		end
	end

	for _, record in chimneys do
		updateChimneyGui(record, owned)
	end

	if Compact.Enabled then
		compactUI.Enabled = true
		place()
		local list = aggregate(now)
		local signature = signatureOf(list)
		if signature ~= panelSignature then
			panelSignature = signature
			rebuildPanel(list)
		end
		for _, entry in list do
			local refs = panelRefs[entry.key]
			if refs then
				paint(entry, refs)
			end
		end
	else
		compactUI.Enabled = false
	end
end

local function restyle()
	if not KitSpy or not KitSpy.Enabled then
		return
	end
	panelSignature = ''
	for _, plot in crops do
		destroyGui(plot)
	end
	for _, record in hives do
		destroyGui(record)
	end
	for _, record in chickens do
		destroyGui(record)
	end
	for _, record in chimneys do
		destroyGui(record)
	end
	update()
end

local function applyVisibility()
	if not ESP or not Compact then
		return
	end
	if ESPScale and ESPScale.Object then
		ESPScale.Object.Visible = ESP.Enabled
	end
	if Position and Position.Object then
		Position.Object.Visible = Compact.Enabled
	end
end

local function startLoop()
	loopGeneration += 1
	local token = loopGeneration

	task.spawn(function()
		while KitSpy.Enabled and loopGeneration == token do
			local ok, err = pcall(update)
			if not ok then
				ctx.core.diagnostics:report('Loop', 'KitSpy', err, 'update')
			end
			task.wait(ok and UPDATE_SECONDS or UPDATE_ERROR_SECONDS)
		end
	end)
end

local function stopAll()
	loopGeneration += 1
	stopHives()
	stopLucia()
	stopFisherman()
	stopBounty()
	kitPlots.release('KitSpy')
	stopChickens()
	stopChimneys()
	clearPanel()
end

KitSpy = vape.Categories.Kits:CreateModule({
	Name = 'KitSpy',
	Tooltip = 'shows information about other players using certain kits',
	Function = function(enabled)
		if enabled then
			if BeehiveToggle.Enabled then
				startHives()
			end
			if LuciaToggle.Enabled then
				startLucia()
			end
			if FishermanToggle.Enabled then
				startFisherman()
			end
			if BountyHunterToggle.Enabled then
				startBounty()
			end
			if SantaToggle.Enabled then
				startChimneys()
			end
			syncGrowth()
			startLoop()
		else
			stopAll()
		end
	end,
})

BeehiveToggle = KitSpy:CreateToggle({
	Name = 'Beehive',
	Tooltip = 'shows beehives with how many bees are inside',
	Function = function(enabled)
		if BeehiveBackground and BeehiveBackground.Object then
			BeehiveBackground.Object.Visible = enabled
		end

		if BeehiveColor and BeehiveColor.Object then
			BeehiveColor.Object.Visible = enabled and BeehiveBackground.Enabled
		end

		if BeehiveIgnoreTeammates and BeehiveIgnoreTeammates.Object then
			BeehiveIgnoreTeammates.Object.Visible = enabled
		end

		if KitSpy.Enabled then
			if enabled then
				startHives()
			else
				stopHives()
			end
		end
	end,
})

BeehiveBackground = KitSpy:CreateToggle({
	Name = 'Beehive Background',
	Default = true,
	Darker = true,
	Visible = false,
	Function = function(enabled)
		if BeehiveColor and BeehiveColor.Object then
			BeehiveColor.Object.Visible = enabled and BeehiveToggle.Enabled
		end
		styleHives()
	end,
})

BeehiveColor = KitSpy:CreateColorSlider({
	Name = 'Beehive Color',
	DefaultValue = 0,
	DefaultOpacity = 0.5,
	Darker = true,
	Visible = false,
	Function = styleHives,
})

BeehiveIgnoreTeammates = KitSpy:CreateToggle({
	Name = 'Beehive Ignore Teammates',
	Default = true,
	Darker = true,
	Visible = false,
	Tooltip = 'hides hives that belong to your team gng',
	Function = function()
		if KitSpy and KitSpy.Enabled and BeehiveToggle and BeehiveToggle.Enabled then
			startHives()
		end
	end,
})

LuciaToggle = KitSpy:CreateToggle({
	Name = 'Lucia',
	Function = function(enabled)
		if LuciaIgnoreTeammates and LuciaIgnoreTeammates.Object then
			LuciaIgnoreTeammates.Object.Visible = enabled
		end

		if KitSpy.Enabled then
			if enabled then
				startLucia()
			else
				stopLucia()
			end
		end
	end,
})

LuciaIgnoreTeammates = KitSpy:CreateToggle({
	Name = 'Lucia Ignore Teammates',
	Default = true,
	Darker = true,
	Visible = false,
	Function = function()
		if KitSpy and KitSpy.Enabled and LuciaToggle and LuciaToggle.Enabled then
			startLucia()
		end
	end,
})

FishermanToggle = KitSpy:CreateToggle({
	Name = 'Fisherman',
	Function = function(enabled)
		if FishermanIgnoreTeammates and FishermanIgnoreTeammates.Object then
			FishermanIgnoreTeammates.Object.Visible = enabled
		end

		if KitSpy.Enabled then
			if enabled then
				startFisherman()
			else
				stopFisherman()
			end
		end
	end,
})

FishermanIgnoreTeammates = KitSpy:CreateToggle({
	Name = 'Fisherman Ignore Teammates',
	Default = true,
	Darker = true,
	Visible = false,
})

BountyHunterToggle = KitSpy:CreateToggle({
	Name = 'Bounty Hunter',
	Function = function(enabled)
		if BountyTargetToggle and BountyTargetToggle.Object then
			BountyTargetToggle.Object.Visible = enabled
		end

		if BountyLootToggle and BountyLootToggle.Object then
			BountyLootToggle.Object.Visible = enabled
		end

		if BountyIgnoreTeammates and BountyIgnoreTeammates.Object then
			BountyIgnoreTeammates.Object.Visible = enabled
		end

		if KitSpy.Enabled then
			if enabled then
				startBounty()
			else
				stopBounty()
			end
		end
	end,
})

BountyTargetToggle = KitSpy:CreateToggle({
	Name = 'Bounty Hunter Target',
	Default = true,
	Darker = true,
	Visible = false,
})

BountyLootToggle = KitSpy:CreateToggle({
	Name = 'Bounty Hunter Loot',
	Default = true,
	Darker = true,
	Visible = false,
})

BountyIgnoreTeammates = KitSpy:CreateToggle({
	Name = 'Bounty Hunter Ignore Teammates',
	Default = true,
	Darker = true,
	Visible = false,
	Tooltip = 'skips bounty messages when the hunter is on your team',
})

TaliyahToggle = KitSpy:CreateToggle({
	Name = 'Taliyah',
	Tooltip = 'shows enemy taliyah eggs with a hatch timer and their chickens',
	Function = function(enabled)
		if TaliyahIgnoreTeammates and TaliyahIgnoreTeammates.Object then
			TaliyahIgnoreTeammates.Object.Visible = enabled
		end

		if KitSpy.Enabled then
			syncGrowth()
			restyle()
		end
	end,
})

TaliyahIgnoreTeammates = KitSpy:CreateToggle({
	Name = 'Taliyah Ignore Teammates',
	Default = true,
	Darker = true,
	Visible = false,
	Function = restyle,
})

CropsToggle = KitSpy:CreateToggle({
	Name = 'Crops',
	Tooltip = 'shows enemy carrots, watermelons and pumpkins with a ripe timer',
	Function = function(enabled)
		if CropsIgnoreTeammates and CropsIgnoreTeammates.Object then
			CropsIgnoreTeammates.Object.Visible = enabled
		end

		if KitSpy.Enabled then
			syncGrowth()
			restyle()
		end
	end,
})

CropsIgnoreTeammates = KitSpy:CreateToggle({
	Name = 'Crops Ignore Teammates',
	Default = true,
	Darker = true,
	Visible = false,
	Function = restyle,
})

SantaToggle = KitSpy:CreateToggle({
	Name = 'Santa',
	Tooltip = 'shows enemy santa chimneys with the present, level and how many they own',
	Function = function(enabled)
		if SantaIgnoreTeammates and SantaIgnoreTeammates.Object then
			SantaIgnoreTeammates.Object.Visible = enabled
		end

		if KitSpy.Enabled then
			if enabled then
				startChimneys()
			else
				stopChimneys()
			end
			restyle()
		end
	end,
})

SantaIgnoreTeammates = KitSpy:CreateToggle({
	Name = 'Santa Ignore Teammates',
	Default = true,
	Darker = true,
	Visible = false,
	Tooltip = 'hides chimneys that belong to your team gng',
	Function = restyle,
})

ESP = KitSpy:CreateToggle({
	Name = 'ESP',
	Default = true,
	Tooltip = 'shows hives, eggs, chickens, crops and chimneys in the world',
	Function = function()
		applyVisibility()
		restyle()
	end,
})

ESPScale = KitSpy:CreateSlider({
	Name = 'ESP Scale',
	Min = 0.5,
	Max = 2,
	Default = 1,
	Decimal = 10,
	Darker = true,
	Visible = false,
	Function = restyle,
})

Compact = KitSpy:CreateToggle({
	Name = 'Compact',
	Default = false,
	Tooltip = 'adds a small panel for every team with their hives (bees inside on each), eggs, chickens and crops',
	Function = function()
		applyVisibility()
		restyle()
	end,
})

Position = KitSpy:CreateDropdown({
	Name = 'Position',
	List = { 'Left', 'Right', 'Top Left', 'Top Center', 'Top Right', 'Bottom Left', 'Bottom Center', 'Bottom Right' },
	Default = 'Left',
	Visible = false,
	Darker = true,
	Tooltip = 'pick where the panel chills on ur screen',
	Function = function()
		appliedPlacement = ''
		restyle()
	end,
})

LuciaDisplayName = KitSpy:CreateToggle({
	Name = 'Display Name',
	Default = false,
	Tooltip = 'shows display names instead of usernames in every kitspy message',
})

task.defer(function()
	if not KitSpy then
		return
	end

	for _, values in
		{
			{ BeehiveToggle, BeehiveBackground, BeehiveColor, BeehiveIgnoreTeammates },
			{ LuciaToggle, LuciaIgnoreTeammates },
			{ FishermanToggle, FishermanIgnoreTeammates },
			{ BountyHunterToggle, BountyTargetToggle, BountyLootToggle, BountyIgnoreTeammates },
			{ TaliyahToggle, TaliyahIgnoreTeammates },
			{ CropsToggle, CropsIgnoreTeammates },
			{ SantaToggle, SantaIgnoreTeammates },
		}
	do
		for index = 2, #values do
			local child = values[index]

			if child and child.Object then
				child.Object.Visible = values[1].Enabled and (child ~= BeehiveColor or BeehiveBackground.Enabled)
			end
		end
	end

	applyVisibility()
end)

vape:Clean(function()
	stopAll()
	compactUI:Destroy()
	espFolder:Destroy()
end)
