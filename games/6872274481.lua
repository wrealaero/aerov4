-- bedwars lobby

local run = function(func)
	local ok, err = xpcall(func, function(e)
		return tostring(e)..'\n'..debug.traceback()
	end)
	if not ok then
		warn('aerov4 lobby module failed: '..tostring(err))
	end
end
local cloneref = cloneref or function(obj) return obj end
local playersService = cloneref(game:GetService('Players'))
local replicatedStorage = cloneref(game:GetService('ReplicatedStorage'))
local inputService = cloneref(game:GetService('UserInputService'))
local tweenService = cloneref(game:GetService('TweenService'))
local runService = cloneref(game:GetService('RunService'))
local lplr = playersService.LocalPlayer
local vape = shared.vape
local entitylib = vape.Libraries.entity
local sessioninfo = vape.Libraries.sessioninfo
local bedwars = {}

local function notif(...)
	return vape:CreateNotification(...)
end

local function formatNumber(n)
	local text = tostring(math.floor(n)):reverse():gsub('(%d%d%d)', '%1,'):reverse()
	return (text:gsub('^,', ''))
end

local function tryRequire(func)
	local ok, res = pcall(func)
	return ok and res or nil
end

local rankList, rankByName = {}, {}
do
	pcall(function()
		local meta = require(replicatedStorage.TS.rank['rank-meta']).RankMeta
		for i = 0, 24 do
			local m = meta[i]
			if m and m.name then
				local pretty = m.name:sub(1, 1) .. m.name:sub(2):lower()
				rankList[#rankList + 1] = pretty
				rankByName[pretty] = {
					name = pretty,
					shown = m.name,
					image = m.image,
					color = m.color,
					noLimit = m.noRPLimit == true
				}
			end
		end
	end)
	if #rankList == 0 then
		rankList[1] = 'Nightmare'
		rankByName.Nightmare = {name = 'Nightmare', shown = 'NIGHTMARE', color = Color3.fromRGB(87, 0, 173), noLimit = true}
	end
end

local placement = {count = 0, saved = nil}
local function placementOff(on)
	local util = tryRequire(function()
		return require(replicatedStorage.TS.rank['rank-util']).RankUtil
	end)
	if not util then return end
	if on then
		placement.count += 1
		if placement.count == 1 then
			placement.saved = util.NUM_PROVISIONAL_MATCHES
			pcall(function()
				util.NUM_PROVISIONAL_MATCHES = 0
			end)
		end
	else
		placement.count = math.max(0, placement.count - 1)
		if placement.count == 0 and placement.saved ~= nil then
			local saved = placement.saved
			placement.saved = nil
			pcall(function()
				util.NUM_PROVISIONAL_MATCHES = saved
			end)
		end
	end
end

local function leaderboardText(real, value)
	value = math.floor(value)
	local shown = value > 0 and formatNumber(value) or 'Not on leaderboard'
	local out, count = real:gsub('(<font color="[^"]*">)[^<]*(</font>)', '%1' .. shown .. '%2', 1)
	if count == 0 then
		out = 'Leaderboard Rank: ' .. shown
	end
	return out
end

local function rankProps(key, entry, rp)
	if key == 'image' then
		return entry.image and {Image = entry.image} or nil
	elseif key == 'name' then
		return {Text = entry.shown}
	elseif key == 'rp' then
		if entry.noLimit then
			return {Visible = true, Text = '<b><font color="#ffffff">' .. rp .. ' RP</font></b>'}
		end
		return {Visible = true, Text = '<b><font color="#ffffff">' .. rp .. ' RP</font></b> / 100'}
	elseif key == 'holder' then
		return {Visible = not entry.noLimit}
	elseif key == 'bar' then
		return {Size = UDim2.new(math.clamp(rp / 100, 0, 1), 0, 1, 0), BackgroundColor3 = entry.color}
	end
	return nil
end

local spoofWatch = {
	image = {'Image'}, name = {'Text'}, lb = {'Text'}, rp = {'Text', 'Visible'},
	holder = {'Visible'}, bar = {'Size', 'BackgroundColor3'},
	level = {'Text'}, wins = {'Text'}, beds = {'Text'}, kills = {'Text'}
}

local function newHooks(compute)
	local hooked = setmetatable({}, {__mode = 'k'})
	local api = {}

	local function apply(obj)
		local data = hooked[obj]
		if not data or not obj.Parent then return end
		local props = compute(data.key, data.real)
		for prop, real in data.real do
			local want = props and props[prop]
			if want == nil then
				want = real
			end
			data.mine[prop] = want
			if obj[prop] ~= want then
				pcall(function()
					obj[prop] = want
				end)
			end
		end
	end

	function api.add(obj, key)
		if hooked[obj] or not spoofWatch[key] then return end
		local data = {key = key, real = {}, mine = {}, conns = {}}
		hooked[obj] = data
		for _, prop in spoofWatch[key] do
			data.real[prop] = obj[prop]
			table.insert(data.conns, obj:GetPropertyChangedSignal(prop):Connect(function()
				local current = obj[prop]
				if current == data.mine[prop] then return end
				data.real[prop] = current
				apply(obj)
			end))
		end
		apply(obj)
	end

	function api.refresh()
		for obj in hooked do
			apply(obj)
		end
	end

	function api.clear()
		for obj, data in hooked do
			for _, conn in data.conns do
				conn:Disconnect()
			end
			hooked[obj] = nil
			if obj.Parent then
				for prop, real in data.real do
					pcall(function()
						obj[prop] = real
					end)
				end
			end
		end
	end

	return api
end

run(function()
	local KnitInit, Knit
	repeat
		KnitInit, Knit = pcall(function()
			return debug.getupvalue(require(lplr.PlayerScripts.TS.knit).setup, 9)
		end)
		if KnitInit then break end
		task.wait(0.1)
	until KnitInit

	if not debug.getupvalue(Knit.Start, 1) then
		repeat task.wait(0.1) until debug.getupvalue(Knit.Start, 1)
	end

	local Flamework = require(replicatedStorage['rbxts_include']['node_modules']['@flamework'].core.out).Flamework
	local InventoryUtil = require(replicatedStorage.TS.inventory['inventory-util']).InventoryUtil
	local Client = require(replicatedStorage.TS.remotes).default.Client

	bedwars = setmetatable({
		Client = Client,
		Store = require(lplr.PlayerScripts.TS.ui.store).ClientStore,
		AppController = tryRequire(function()
			return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out.client.controllers['app-controller']).AppController
		end),
		MatchHistoryApp = tryRequire(function()
			return require(lplr.PlayerScripts.TS.controllers.global['match-history'].ui['match-history-moderation-app']).MatchHistoryModerationApp
		end),
		BedwarsKitMeta = tryRequire(function()
			return require(replicatedStorage.TS.games.bedwars.kit['bedwars-kit-meta']).BedwarsKitMeta
		end),
		MilestoneRewards = tryRequire(function()
			return require(replicatedStorage.TS.milestones.milestones).MilestoneRewards
		end),
		QueueMeta = tryRequire(function()
			return require(replicatedStorage.TS.game['queue-meta']).QueueMeta
		end),
		RankMeta = tryRequire(function()
			return require(replicatedStorage.TS.rank['rank-meta']).RankMeta
		end),
		TitleTypes = tryRequire(function()
			return require(replicatedStorage.TS.locker.title['title-type']).TitleType
		end),
		CrateItemMeta = tryRequire(function()
			return debug.getupvalue(Flamework.resolveDependency('client/controllers/global/reward-crate/crate-controller@CrateController').onStart, 3)
		end),
		ItemMeta = tryRequire(function()
			return debug.getupvalue(require(replicatedStorage.TS.item['item-meta']).getItemMeta, 1)
		end) or {},

		getIcon = function(item, showinv)
			local itemmeta = bedwars.ItemMeta[item.itemType]
			return itemmeta and showinv and itemmeta.image or ''
		end,
		getInventory = function(plr)
			local suc, res = pcall(function()
				return InventoryUtil.getInventory(plr)
			end)
			return suc and res or {
				items = {},
				armor = {}
			}
		end
	}, {
		__index = function(self, ind)
			rawset(self, ind, Knit.Controllers[ind])
			return rawget(self, ind)
		end
	})

	vape:Clean(function()
		table.clear(bedwars)
	end)
end)

for _, v in {'AntiRagdoll', 'TriggerBot', 'SilentAim', 'AutoRejoin', 'Rejoin', 'Disabler', 'Timer', 'ServerHop', 'MouseTP', 'MurderMystery', 'NameTags', 'Killaura', 'AimAssist', 'AutoClicker', 'Reach', 'AntiFall', 'Fly', 'HitBoxes', 'LongJump', 'Speed', 'Swim', 'PlayerModel', 'Search', 'Waypoints', 'Blink', 'StaffDetector'} do
	vape:Remove(v)
end

run(function()
	local Sprint
	local old

	Sprint = vape.Categories.Combat:CreateModule({
		Name = 'Sprint',
		Function = function(callback)
			if callback then
				if inputService.TouchEnabled then pcall(function() lplr.PlayerGui.MobileUI['2'].Visible = false end) end
				old = bedwars.SprintController.stopSprinting
				bedwars.SprintController.stopSprinting = function(...)
					local call = old(...)
					bedwars.SprintController:startSprinting()
					return call
				end
				Sprint:Clean(entitylib.Events.LocalAdded:Connect(function() bedwars.SprintController:stopSprinting() end))
				bedwars.SprintController:stopSprinting()
			else
				if inputService.TouchEnabled then pcall(function() lplr.PlayerGui.MobileUI['2'].Visible = true end) end
				bedwars.SprintController.stopSprinting = old
				bedwars.SprintController:stopSprinting()
			end
		end,
		Tooltip = 'Sets your sprinting to true.'
	})
end)

run(function()
	local AutoGamble
	local SpawnRemote = bedwars.Client:GetNamespace('RewardCrate'):Get('SpawnRewardCrate')
	local OpenRemote = bedwars.Client:GetNamespace('RewardCrate'):Get('OpenRewardCrate')
	local crateTypes = {'level_up_crate', 'diamond_lucky_crate', 'afk_crate', 'murder_crate', 'kitskin_crate'}
	local loopId = 0

	local function getNextCrateId(skip)
		local active = bedwars.CrateAltarController and bedwars.CrateAltarController.activeCrates
		if type(active) ~= 'table' then return nil end
		for _, crateList in pairs(active) do
			if type(crateList) == 'table' then
				for _, crate in pairs(crateList) do
					if type(crate) == 'table' then
						local id = crate.attributes and crate.attributes.crateId
						if not id and crate.instance then
							local ok, a = pcall(function() return crate.instance:GetAttribute('crateId') end)
							if ok then id = a end
						end
						if id and not (skip and skip[id]) then
							return id
						end
					end
				end
			end
		end
		return nil
	end

	AutoGamble = vape.Categories.Minigames:CreateModule({
		Name = 'AutoGamble',
		Function = function(callback)
			loopId += 1
			if callback then
				pcall(function()
					AutoGamble:Clean(bedwars.Client:GetNamespace('RewardCrate'):Get('CrateOpened'):Connect(function(data)
						if data.openingPlayer == lplr then
							local tab = bedwars.CrateItemMeta and bedwars.CrateItemMeta[data.reward.itemType] or {displayName = data.reward.itemType or 'unknown'}
							notif('AutoGamble', 'Won '..tab.displayName, 5)
						end
					end))
				end)

				local myId = loopId
				task.spawn(function()
					local function alive()
						return AutoGamble.Enabled and myId == loopId
					end
					local opened = {}
					local spawnAltar = 1
					local knownType = nil
					repeat
						local crateId = getNextCrateId(opened)
						if crateId then
							opened[crateId] = true
							OpenRemote:SendToServer({ crateId = crateId })
							task.wait(1)
						else
							local list = knownType and {knownType} or crateTypes
							local spawned = false
							for _, ct in ipairs(list) do
								if not alive() then break end
								SpawnRemote:SendToServer({ altarId = spawnAltar, crateType = ct, useAltarUpgrade = false })
								for _ = 1, 12 do
									if not alive() then break end
									if getNextCrateId(opened) then
										knownType = ct
										spawned = true
										break
									end
									task.wait(0.2)
								end
								if spawned then break end
							end
							spawnAltar = spawnAltar == 1 and 0 or 1
							if not spawned then
								knownType = nil
								task.wait(0.5)
							end
						end
					until not alive()
				end)
			end
		end,
		Tooltip = 'auto opens whatever crate u own on whatever altar is open'
	})
end)

run(function()
	local ClanModule
	local ClanColor = Color3.new(1, 1, 1)
	local enabled = false
	local equipped
	local savedTags = {}
	local tagToggles = {}

	local function buildTag()
		if not equipped then return '' end
		local hex = string.format('#%02X%02X%02X',
			math.floor(ClanColor.R * 255 + 0.5),
			math.floor(ClanColor.G * 255 + 0.5),
			math.floor(ClanColor.B * 255 + 0.5)
		)
		return "<font color='"..hex.."'>"..equipped..'</font>'
	end

	local function updateClanTag()
		pcall(function()
			lplr:SetAttribute('ClanTag', enabled and buildTag() or '')
		end)
	end

	local function createTagToggles()
		for _, toggle in tagToggles do
			if toggle.Object then
				toggle.Object:Remove()
			end
		end
		table.clear(tagToggles)

		for i, tag in savedTags do
			tagToggles[i] = ClanModule:CreateToggle({
				Name = tag,
				Function = function(callback)
					if callback then
						equipped = tag
						for j, other in tagToggles do
							if j ~= i and other.Enabled then
								other:Toggle()
							end
						end
					elseif equipped == tag then
						equipped = nil
					end
					updateClanTag()
				end
			})
		end
	end

	ClanModule = vape.Categories.Minigames:CreateModule({
		Name = 'CustomClanTag',
		Function = function(callback)
			enabled = callback
			if callback then
				createTagToggles()
			end
			updateClanTag()
		end,
		Tooltip = 'click tags to equip or unequip them'
	})

	ClanModule:CreateColorSlider({
		Name = 'Tag Color',
		Function = function(hue, sat, val)
			ClanColor = Color3.fromHSV(hue, sat, val)
			updateClanTag()
		end
	})

	ClanModule:CreateTextList({
		Name = 'Clan Tags',
		Placeholder = 'Add tags here',
		Function = function(list)
			table.clear(savedTags)
			for _, tag in list do
				if tag and tag ~= '' then
					table.insert(savedTags, tag)
				end
			end
			createTagToggles()
		end
	})
end)

run(function()
	local ViewMatchHistory

	ViewMatchHistory = vape.Categories.Utility:CreateModule({
		Name = "MatchHistory",
		Function = function(callback)
			if callback then
				ViewMatchHistory:Toggle(false)
				local d = nil
				bedwars.MatchHistoryController:requestMatchHistory(lplr.Name):andThen(function(Data)
					if Data then
						bedwars.AppController:openApp({app = bedwars.MatchHistoryApp,appId = "MatchHistoryApp",},Data)
					end
				end)
			else
				return
			end
		end,
	})																								
end)

run(function()
	local TitleChanger
	local TitleList
	local original
	local titles = {}

	for _, title in pairs(bedwars.TitleTypes or {}) do
		if type(title) == 'string' then
			table.insert(titles, title)
		end
	end
	table.sort(titles)

	local function setTitle(title)
		if original == nil then
			original = lplr:GetAttribute('TitleType') or false
		end
		lplr:SetAttribute('TitleType', title)
	end

	TitleChanger = vape.Categories.Minigames:CreateModule({
		Name = 'TitleChanger',
		Function = function(callback)
			if callback then
				setTitle(TitleList.Value or '')
				task.spawn(function()
					task.wait(0.85)
					if TitleChanger.Enabled and lplr:GetAttribute('TitleType') ~= TitleList.Value then
						lplr:SetAttribute('TitleType', TitleList.Value or '')
					end
				end)
			elseif original ~= nil then
				lplr:SetAttribute('TitleType', original or nil)
				original = nil
			end
		end,
		Tooltip = 'client sided titles'
	})

	TitleList = TitleChanger:CreateDropdown({
		Name = 'Titles',
		List = titles,
		Function = function()
			if TitleChanger.Enabled then
				setTitle(TitleList.Value)
			end
		end
	})
end)


run(function()
	local NameTags
	local StreamProof
	local Targets
	local Color
	local Background
	local DisplayName
	local Health
	local HealthColorToggle
	local HealthColorFull
	local HealthColorMid
	local HealthColorLow
	local Distance
	local Equipment
	local Loot
	local Potions
	local potionDefs = {
		{name = 'PotSerpent', attr = 'StatusEffect_serpents_touch_potion', item = 'serpents_touch_potion', timed = true},
		{name = 'PotFury', attr = 'StatusEffect_fury_potion', item = 'fury_potion', timed = true},
		{name = 'PotInvis', attr = 'StatusEffect_invisibility', item = 'invisibility_potion', timed = true},
		{name = 'PotJump', attr = 'JumpBoost', item = 'jump_potion', timed = false},
		{name = 'PotPie', attr = 'SpeedPieBuff', item = 'speed_pie', timed = false}
	}
	local function potionActive(char, def)
		if not char then return false end
		local val = char:GetAttribute(def.attr)
		if val == nil then return false end
		if def.timed then
			return type(val) == 'number' and val > workspace:GetServerTimeNow()
		end
		return val ~= false and val ~= 0
	end
	local Boss
	local ShowKits
	local KitTracker
	local Rank
	local DeviceIcon
	local GloopIndicator
	local Enchant
	local Scale
	local FontOption
	local Teammates
	local DistanceCheck
	local DistanceLimit
	local Strings, Sizes, Reference = {}, {}, {}
	local Folder = Instance.new('Folder')
	Folder.Parent = vape.gui
	local methodused
	local Removed
	local Loop
	local lastUpdate = {}
	local kitCache = {}
	local lootCache = {}
	local equipmentCache = {}
	local enchantCache = {}
	local healthCache = {}
	local charCache = {}
	local enchantConnections = {}
	local gloopConnections = {}
	local kitTrackerConnections = {}
	local billboardCache = {}
	local tick = tick
	local math_floor = math.floor
	local math_round = math.round
	local math_huge = math.huge
	local string_format = string.format
	local vector2new = Vector2.new
	local vector3new = Vector3.new
	local color3fromHSV = Color3.fromHSV
	local color3new = Color3.new
	local gameCamera = workspace.CurrentCamera
	local getfontsize = vape.Libraries.getfontsize
	local inventoryCache = setmetatable({}, {__mode = 'k'})
	local function getInventory(plr)
		local entry = inventoryCache[plr]
		local now = os.clock()
		if entry and now - entry.time < 0.2 then
			return entry.inventory
		end
		local inventory = bedwars.getInventory(plr)
		inventoryCache[plr] = {inventory = inventory, time = now}
		return inventory
	end
	local remotes = {Ranks = 'FetchRanks'}
	local BedwarsImageId = tryRequire(function()
		return require(replicatedStorage.TS.image['image-id']).BedwarsImageId
	end) or {}

	local function getShieldAttribute(char)
		local total = char:GetAttribute('TotalShield')
		if type(total) == 'number' then
			return math.max(total, 0)
		end
		local returned = 0
		for name, val in char:GetAttributes() do
			if name:find('Shield') and type(val) == 'number' and val > 0 then
				returned += val
			end
		end
		return returned
	end

	local function removeTags(str)
		str = str:gsub('<br%s*/>', '\n')
		return (str:gsub('<[^<>]->', ''))
	end

	local function getWorldFolder()
		local map = workspace:FindFirstChild('Map')
		local worlds = map and map:FindFirstChild('Worlds')
		return worlds and worlds:GetChildren()[1]
	end

	local function addBlur(parent)
		local blur = Instance.new('ImageLabel')
		blur.Name = 'Blur'
		blur.Size = UDim2.new(1, 89, 1, 52)
		blur.Position = UDim2.fromOffset(-48, -31)
		blur.BackgroundTransparency = 1
		blur.Image = getcustomasset('aerov4/assets/new/blur.png')
		blur.ScaleType = Enum.ScaleType.Slice
		blur.SliceCenter = Rect.new(52, 31, 261, 502)
		blur.Parent = parent
		return blur
	end

	local kitImageIds = {
		['none'] = "rbxassetid://16493320215",
		["random"] = "rbxassetid://79773209697352",
		["cowgirl"] = "rbxassetid://9155462968",
		["davey"] = "rbxassetid://9155464612",
		["warlock"] = "rbxassetid://15186338366",
		["ember"] = "rbxassetid://9630017904",
		["black_market_trader"] = "rbxassetid://18922642482",
		["yeti"] = "rbxassetid://9166205917",
		["scarab"] = "rbxassetid://137137517627492",
		["defender"] = "rbxassetid://131690429591874",
		["cactus"] = "rbxassetid://104436517801089",
		["oasis"] = "rbxassetid://120283205213823",
		["berserker"] = "rbxassetid://90258047545241",
		["sword_shield"] = "rbxassetid://131690429591874",
		["airbender"] = "rbxassetid://74712750354593",
		["gun_blade"] = "rbxassetid://138231219644853",
		["frost_hammer_kit"] = "rbxassetid://11838567073",
		["spider_queen"] = "rbxassetid://95237509752482",
		["archer"] = "rbxassetid://9224796984",
		["axolotl"] = "rbxassetid://9155466713",
		["baker"] = "rbxassetid://9155463919",
		["barbarian"] = "rbxassetid://9166207628",
		["builder"] = "rbxassetid://9155463708",
		["necromancer"] = "rbxassetid://11343458097",
		["cyber"] = "rbxassetid://9507126891",
		["sorcerer"] = "rbxassetid://97940108361528",
		["bigman"] = "rbxassetid://9155467211",
		["spirit_assassin"] = "rbxassetid://10406002412",
		["farmer_cletus"] = "rbxassetid://9155466936",
		["ice_queen"] = "rbxassetid://9155466204",
		["grim_reaper"] = "rbxassetid://9155467410",
		["spirit_gardener"] = "rbxassetid://132108376114488",
		["hannah"] = "rbxassetid://10726577232",
		["shielder"] = "rbxassetid://9155464114",
		["summoner"] = "rbxassetid://18922378956",
		["glacial_skater"] = "rbxassetid://84628060516931",
		["dragon_sword"] = "rbxassetid://16215630104",
		["lumen"] = "rbxassetid://9630018371",
		["flower_bee"] = "rbxassetid://101569742252812",
		["jellyfish"] = "rbxassetid://18129974852",
		["melody"] = "rbxassetid://9155464915",
		["mimic"] = "rbxassetid://14783283296",
		["miner"] = "rbxassetid://9166208461",
		["nazar"] = "rbxassetid://18926951849",
		["seahorse"] = "rbxassetid://11902552560",
		["elk_master"] = "rbxassetid://15714972287",
		["rebellion_leader"] = "rbxassetid://18926409564",
		["void_hunter"] = "rbxassetid://122370766273698",
		["taliyah"] = "rbxassetid://13989437601",
		["angel"] = "rbxassetid://9166208240",
		["harpoon"] = "rbxassetid://18250634847",
		["void_walker"] = "rbxassetid://78915127961078",
		["spirit_summoner"] = "rbxassetid://95760990786863",
		["triple_shot"] = "rbxassetid://9166208149",
		["void_knight"] = "rbxassetid://73636326782144",
		["regent"] = "rbxassetid://9166208904",
		["vulcan"] = "rbxassetid://9155465543",
		["owl"] = "rbxassetid://12509401147",
		["dasher"] = "rbxassetid://9155467645",
		["disruptor"] = "rbxassetid://11596993583",
		["wizard"] = "rbxassetid://13353923546",
		["aery"] = "rbxassetid://9155463221",
		["agni"] = "rbxassetid://17024640133",
		["alchemist"] = "rbxassetid://9155462512",
		["spearman"] = "rbxassetid://9166207341",
		["beekeeper"] = "rbxassetid://9312831285",
		["falconer"] = "rbxassetid://17022941869",
		["bounty_hunter"] = "rbxassetid://9166208649",
		["blood_assassin"] = "rbxassetid://12520290159",
		["battery"] = "rbxassetid://10159166528",
		["steam_engineer"] = "rbxassetid://15380413567",
		["vesta"] = "rbxassetid://9568930198",
		["beast"] = "rbxassetid://9155465124",
		["dino_tamer"] = "rbxassetid://9872357009",
		["drill"] = "rbxassetid://12955100280",
		["elektra"] = "rbxassetid://13841413050",
		["fisherman"] = "rbxassetid://9166208359",
		["queen_bee"] = "rbxassetid://12671498918",
		["card"] = "rbxassetid://13841410580",
		["frosty"] = "rbxassetid://9166208762",
		["gingerbread_man"] = "rbxassetid://9155464364",
		["ghost_catcher"] = "rbxassetid://9224802656",
		["tinker"] = "rbxassetid://17025762404",
		["ignis"] = "rbxassetid://13835258938",
		["oil_man"] = "rbxassetid://9166206259",
		["jade"] = "rbxassetid://9166306816",
		["dragon_slayer"] = "rbxassetid://10982192175",
		["paladin"] = "rbxassetid://11202785737",
		["pinata"] = "rbxassetid://10011261147",
		["merchant"] = "rbxassetid://9872356790",
		["metal_detector"] = "rbxassetid://9378298061",
		["slime_tamer"] = "rbxassetid://15379766168",
		["nyoka"] = "rbxassetid://17022941410",
		["midnight"] = "rbxassetid://9155462763",
		["pyro"] = "rbxassetid://9155464770",
		["raven"] = "rbxassetid://9166206554",
		["santa"] = "rbxassetid://9166206101",
		["sheep_herder"] = "rbxassetid://9155465730",
		["smoke"] = "rbxassetid://9155462247",
		["spirit_catcher"] = "rbxassetid://9166207943",
		["star_collector"] = "rbxassetid://9872356516",
		["styx"] = "rbxassetid://17014536631",
		["block_kicker"] = "rbxassetid://15382536098",
		["trapper"] = "rbxassetid://9166206875",
		["hatter"] = "rbxassetid://12509388633",
		["ninja"] = "rbxassetid://15517037848",
		["jailor"] = "rbxassetid://11664116980",
		["warrior"] = "rbxassetid://9166207008",
		["mage"] = "rbxassetid://10982191792",
		["void_dragon"] = "rbxassetid://10982192753",
		["cat"] = "rbxassetid://15350740470",
		["wind_walker"] = "rbxassetid://9872355499",
		['skeleton'] = "rbxassetid://120123419412119",
		['winter_lady'] = "rbxassetid://83274578564074",
		['soul_broker'] = 'rbxassetid://130409166262430'
	}

	local function getTeamColor(ent)
		local plr = ent and ent.Player
		if not plr then return nil end
		local theirTeam = tonumber(plr:GetAttribute('Team'))
		if not theirTeam then return nil end
		local myTeam = tonumber(lplr:GetAttribute('Team'))
		if myTeam and myTeam == theirTeam then return nil end
		local colors = getgenv().aeroTeamColors
		local entry = colors and colors[theirTeam]
		return entry and entry.color
	end
	local udim2fromOffset = UDim2.fromOffset

	local chainsawKeys = {'WOOD_TINKER_MECH', 'IRON_TINKER_MECH', 'DIAMOND_TINKER_MECH', 'EMERALD_TINKER_MECH', 'VOID_TINKER_MECH'}
	local function getChainsawImage(level)
		local key = type(level) == 'number' and chainsawKeys[level]
		return key and BedwarsImageId[key] or ''
	end

	local function splitHealth(ent)
		local shield = ent.Character and getShieldAttribute(ent.Character) or 0
		return math.round((ent.Health or 0) - shield), math.round(shield)
	end

	local function getHealthColor(ent)
		local hp = splitHealth(ent)
		local ratio = math.clamp(hp / (ent.MaxHealth and ent.MaxHealth > 0 and ent.MaxHealth or 1), 0, 1)
		if HealthColorToggle and HealthColorToggle.Enabled then
			local fullC = Color3.fromHSV(HealthColorFull.Hue, HealthColorFull.Sat, HealthColorFull.Value)
			local midC  = Color3.fromHSV(HealthColorMid.Hue,  HealthColorMid.Sat,  HealthColorMid.Value)
			local lowC  = Color3.fromHSV(HealthColorLow.Hue,  HealthColorLow.Sat,  HealthColorLow.Value)
			if ratio >= 0.5 then
				return fullC:Lerp(midC, (1 - ratio) / 0.5)
			else
				return midC:Lerp(lowC, (0.5 - ratio) / 0.5)
			end
		else
			if ratio >= 0.7 then
				return Color3.fromRGB(0, 255, 0)
			elseif ratio >= 0.3 then
				return Color3.fromRGB(255, 255, 0)
			elseif ratio >= 0.1 then
				return Color3.fromRGB(255, 165, 0)
			else
				return Color3.fromRGB(255, 0, 0)
			end
		end
	end

	local function getHealthColorStr(ent)
		local c = getHealthColor(ent)
		return 'rgb('..math.floor(c.R*255)..','..math.floor(c.G*255)..','..math.floor(c.B*255)..')'
	end

	local function healthRich(ent)
		local hp, shield = splitHealth(ent)
		local text = '<font color="'..getHealthColorStr(ent)..'">'..hp..'</font>'
		if shield > 0 then
			text = text..' <font color="rgb(255,255,255)">'..shield..'</font>'
		end
		return text
	end

	local function healthPlain(ent)
		local hp, shield = splitHealth(ent)
		return shield > 0 and (hp..' +'..shield) or tostring(hp)
	end

	local enchantImageMap = nil
	local function buildEnchantMap()
		if enchantImageMap then return enchantImageMap end
		enchantImageMap = {}
		task.spawn(function()
			if vape.ThreadFix then setthreadidentity(8) end
			local ok, meta = pcall(function()
				return require(game:GetService('ReplicatedStorage').TS.enchant['enchant-meta'])
			end)
			if not ok or not meta then return end
			for _, subMeta in pairs({meta.EnchantMeta, meta.ToolEnchantMeta, meta.ArmorEnchantMeta}) do
				if type(subMeta) == 'table' then
					for _, v in pairs(subMeta) do
						if type(v) == 'table' and v.statusEffect and v.image then
							enchantImageMap[v.statusEffect] = v.image
						end
					end
				end
			end
		end)
		return enchantImageMap
	end

	local function getActiveEnchantImage(char)
		if not char then return '' end
		local map = buildEnchantMap()
		for attr, val in pairs(char:GetAttributes()) do
			if attr:sub(1, 13) == 'StatusEffect_' and type(val) == 'number' and val < 0 then
				local effectName = attr:sub(14)
				if not effectName:find('stacks') then
					local img = map[effectName]
					if img and img ~= '' then return img end
				end
			end
		end
		return ''
	end

	local function getBossDisplayName(ent)
		if not ent.NPC or not ent.Character then return nil end
		local char = ent.Character
		if char:GetAttribute("BossType") == "Bhaa" then
			return "Bhaa"
		end
		if char.Name:lower() == "bhaa" then
			return "Bhaa"
		end
		if char:FindFirstChild("BhaaModel") or char:FindFirstChild("BhaaHead") then
			return "Bhaa"
		end
		if char.Name == "Titan" then
			return "Titan"
		end
		return nil
	end

	local function getBaseName(ent)
		if ent.Player then
			return DisplayName.Enabled and ent.Player.DisplayName or ent.Player.Name
		end
		return getBossDisplayName(ent) or (ent.Character and ent.Character.Name) or ''
	end

	local function shouldShow(ent)
		if not Targets.Players.Enabled and ent.Player then return false end
		local isBoss = ent.NPC and ent.Character and getBossDisplayName(ent) ~= nil
		if isBoss then
			if not Boss.Enabled then return false end
		else
			if not Targets.NPCs.Enabled and ent.NPC then return false end
			if Teammates.Enabled and (ent.Player and lplr:GetAttribute('Team') and ent.Player:GetAttribute('Team') == lplr:GetAttribute('Team')) and (not ent.Friend) then return false end
		end
		return true
	end

	local function addShopBillboard(obj, ent, itemType)
		local billboard = Instance.new('BillboardGui')
		billboard.Parent = obj
		billboard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
		billboard.Size = UDim2.fromOffset(36, 36)
		billboard.AlwaysOnTop = true
		billboard.ClipsDescendants = false
		local blur = addBlur(billboard)
		blur.Visible = Background.Value < 1
		local image = Instance.new('ImageLabel')
		image.Size = UDim2.fromOffset(36, 36)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.BackgroundColor3 = Color3.new()
		image.BackgroundTransparency = 0.85
		image.BorderSizePixel = 0
		image.Image = bedwars.getIcon({itemType = itemType}, true)
		image.Parent = billboard
		local corner = Instance.new('UICorner')
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = image
		billboardCache[ent] = billboardCache[ent] or {}
		table.insert(billboardCache[ent], billboard)
	end

	local function getEquipKey(inventory)
		local armor = inventory.armor or {}
		return table.concat({
			inventory.hand and inventory.hand.itemType or '',
			armor[4] and armor[4].itemType or '',
			armor[5] and armor[5].itemType or '',
			armor[6] and armor[6].itemType or ''
		}, '|')
	end

	local function applyEquipment(nametag, plr, inventory)
		local armor = inventory.armor or {}
		local handItem = inventory.hand
		local chestImage = bedwars.getIcon(armor[5] or {itemType = ''}, true)
		if plr:GetAttribute('PlayingAsKits') == 'tinker' then
			local mechImage = getChainsawImage(plr:GetAttribute('TinkerMachineLevel'))
			if mechImage ~= '' then
				chestImage = mechImage
			end
		end
		if nametag.Hand then
			nametag.Hand.Image = bedwars.getIcon(handItem or {itemType = ''}, true)
			if nametag.Hand.Amt then
				local amount = handItem and handItem.amount
				nametag.Hand.Amt.Text = (amount and amount > 1) and tostring(amount) or ''
			end
		end
		if nametag.Helmet then
			nametag.Helmet.Image = bedwars.getIcon(armor[4] or {itemType = ''}, true)
		end
		if nametag.Chestplate then
			nametag.Chestplate.Image = chestImage
		end
		if nametag.Boots then
			nametag.Boots.Image = bedwars.getIcon(armor[6] or {itemType = ''}, true)
		end
	end

	local function getStaffTier(plr, needle)
		local inventory = getInventory(plr)
		for _, item in inventory and inventory.items or {} do
			local itemType = item.itemType or ''
			if itemType:lower():find(needle, 1, true) then
				return tonumber(itemType:sub(-1)) or 1
			end
		end
		return nil
	end

	local Added = {
		Normal = function(ent)
			if Reference[ent] then Removed.Normal(ent) end
			for oldEnt in Reference do
				if oldEnt ~= ent and (not oldEnt.Character or not oldEnt.Character.Parent or (oldEnt.Player and ent.Player and oldEnt.Player == ent.Player)) then
					Removed.Normal(oldEnt)
				end
			end
			if not shouldShow(ent) then return end

			Strings[ent] = getBaseName(ent)

			if Health.Enabled then
				Strings[ent] = Strings[ent]..' '..healthRich(ent)
			end

			if Distance.Enabled then
				Strings[ent] = '[%s] ' .. Strings[ent]
			end
			local textSize = 14 * Scale.Value
			local fontFace = FontOption.Value
			local size = getfontsize(removeTags(Strings[ent]), textSize, fontFace, vector2new(100000, 100000))
			local nametag = Instance.new('TextLabel')
			nametag.Name = ent.Player and ent.Player.Name or ent.Character.Name
			nametag.Size = udim2fromOffset(size.X + 8, size.Y + 7)
			nametag.AnchorPoint = vector2new(0.5, 1)
			nametag.BackgroundColor3 = color3new()
			nametag.BackgroundTransparency = Background.Value
			nametag.BorderSizePixel = 0
			nametag.Visible = false
			nametag.Text = Strings[ent]
			nametag.TextColor3 = getTeamColor(ent) or color3fromHSV(Color.Hue, Color.Sat, Color.Value)
			nametag.RichText = true
			nametag.TextSize = textSize
			nametag.FontFace = fontFace
			nametag.Parent = Folder

			if KitTracker and KitTracker.Enabled and ent.Player then
			  pcall(function()
				local vkRoman = {'I','II','III','IV','V'}
				local ktLabel = Instance.new('TextLabel')
				ktLabel.Name = 'KitTrackerLabel'
				ktLabel.BackgroundTransparency = 1
				ktLabel.TextScaled = false
				ktLabel.TextSize = 13
				ktLabel.FontFace = FontOption.Value
				ktLabel.RichText = true
				ktLabel.AnchorPoint = Vector2.new(1, 0.5)
				ktLabel.Position = UDim2.new(0, -2, 0.5, 0)
				ktLabel.Size = UDim2.new(0, 40, 1, 0)
				ktLabel.ZIndex = 2
				ktLabel.Parent = nametag

				local stroke = Instance.new('UIStroke')
				stroke.Color = Color3.new(0, 0, 0)
				stroke.Thickness = 1.5
				stroke.Parent = ktLabel

				local ktEventsBound = false
				local function updateKtLabel()
					if not KitTracker.Enabled then ktLabel.Text = '' return end
					local playerKit = ent.Player:GetAttribute('PlayingAsKits') or 'none'
					if playerKit == 'void_knight' then
						local tier = ent.Player:GetAttribute('VoidKnightTier') or 0
						if tier > 0 then
							ktLabel.Text = '【' .. (vkRoman[tier] or tostring(tier)) .. '】'
							ktLabel.TextColor3 = Color3.fromRGB(180, 80, 255)
						else
							ktLabel.Text = ''
						end
					elseif playerKit == 'block_kicker' then
						local char = ent.Character
						local count = (char and char:GetAttribute('BlockKickerKit_BlockCount')) or ent.Player:GetAttribute('BlockKickerKit_BlockCount') or 0
						ktLabel.Text = count > 0 and '【' .. tostring(count) .. '】' or ''
						ktLabel.TextColor3 = Color3.fromRGB(100, 210, 100)
					elseif playerKit == 'elk_master' then
						local char = ent.Character
						local isMounted = char and char:FindFirstChild('elk') ~= nil
						if isMounted then
							ktLabel.Text = '【🦌】'
							ktLabel.TextColor3 = Color3.fromRGB(160, 220, 80)
						else
							ktLabel.Text = ''
						end
					elseif playerKit == 'summoner' then
						local tier = ent.Player:GetAttribute("Summoner_ClawLevel") or 0
						if not tier or tier == 0 then ktLabel.Text = '' return end
						ktLabel.Text = '【 ' .. (vkRoman[tier] or tostring(tier)) .. ' 】'
						ktLabel.TextColor3 = Color3.fromRGB(191, 0, 255)
					elseif playerKit == 'paladin' then
						ktLabel.Text = '【 🪽 】'
						ktLabel.TextColor3 = Color3.fromRGB(255, 242, 150)
					elseif playerKit == 'davey' then
						local tier = ent.Character and ent.Character:GetAttribute('StatusEffect_powdered_stacks') or 0
						if tier > 0 then
							ktLabel.Text = '【 ' .. tostring(tier) .. ' 】'
						else
							ktLabel.Text = ''
						end
						ktLabel.TextColor3 = Color3.fromRGB(255, 105, 130)
					elseif playerKit == 'airbender' then
						ktLabel.Text = ''
						ktLabel.TextColor3 = Color3.fromRGB(255, 200, 80)
						if not ktEventsBound then
							ktEventsBound = true
							if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
							task.spawn(function()
								table.insert(kitTrackerConnections[ent], bedwars.Client:Get("Airbender_UseTornadoFromServer"):Connect(function(p12)
									if not KitTracker.Enabled then ktLabel.Text = '' return end
									if p12.tornadoData.owner == ent.Player then
										ktLabel.Text = '【 🌪️ 】'
									end
								end))
								table.insert(kitTrackerConnections[ent], bedwars.Client:Get("Airbender_EndTornadoFromServer"):Connect(function(p13)
									if not KitTracker.Enabled then ktLabel.Text = '' return end
									if p13.tornadoData.owner == ent.Player then
										ktLabel.Text = ''
									end
								end))
							end)
						end
					elseif playerKit == 'hatter' then
						ktLabel.Text = ''
						ktLabel.TextColor3 = Color3.fromRGB(45, 15, 80)
						if not ktEventsBound then
							ktEventsBound = true
							if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
							task.spawn(function()
								if vape.ThreadFix then setthreadidentity(8) end
								table.insert(kitTrackerConnections[ent], bedwars.Client:OnEvent("HatterUseTeleport", function(p14)
									if vape.ThreadFix then setthreadidentity(8) end
									if not KitTracker.Enabled then ktLabel.Text = '' return end
									local dtc = p14.arriveTime - workspace:GetServerTimeNow() + 0.05
									if p14.hatterPlayer == ent.Player then
										ktLabel.Text = '【 🎩 】'
										task.wait(dtc)
										if vape.ThreadFix then setthreadidentity(8) end
										ktLabel.Text = ''
									else
										ktLabel.Text = ''
									end
								end))
							end)
						end
					elseif playerKit == 'black_market_trader' then
						ktLabel.Text = ''
						ktLabel.TextColor3 = Color3.fromRGB(30, 10, 60)
						if not ktEventsBound then
							ktEventsBound = true
							if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
							task.spawn(function()
								table.insert(kitTrackerConnections[ent], bedwars.Client:Get("BlackMarketPlaceShop"):Connect(function(p15)
									if not KitTracker.Enabled then ktLabel.Text = '' return end
									if p15.shopOwnerUserId == ent.Player.UserId then
										ktLabel.Text = '【 🏪 】'
									end
								end))
								local worldFolder = getWorldFolder()
								if not worldFolder then return end
								local blocks = worldFolder:WaitForChild("Blocks", math.huge)
								table.insert(kitTrackerConnections[ent], blocks.ChildAdded:Connect(function(obj)
									if obj.Name == 'black_market_shop' and obj:GetAttribute('PlacedByUserId') == ent.Player.UserId then
										addShopBillboard(obj, ent, 'shadow_coin')
									end
								end))
							end)
						end
					elseif playerKit == 'wizard' then
						ktLabel.TextColor3 = Color3.fromRGB(100, 70, 220)
						local tier = getStaffTier(ent.Player, 'wizard_staff')
						if not tier or tier < 0 then ktLabel.Text = '' return end
						ktLabel.Text = '【' .. (vkRoman[tier] or tostring(tier)) .. '】'
					elseif playerKit == 'aery' then
						ktLabel.TextColor3 = Color3.fromRGB(130, 210, 255)
						local stacks = ent.Player:GetAttribute('AeryStacks') or 0
						ktLabel.Text = '【' .. tostring(stacks) .. '】'
					elseif playerKit == 'mimic' then
						ktLabel.TextColor3 = Color3.fromRGB(180, 210, 60)
						ktLabel.Text = ''
						if not ktEventsBound then
							ktEventsBound = true
							if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
							task.spawn(function()
								if vape.ThreadFix then setthreadidentity(8) end
								table.insert(kitTrackerConnections[ent], bedwars.Client:OnEvent("ValidatedMimicBlock", function(p14)
									if not KitTracker.Enabled then ktLabel.Text = '' return end
									if vape.ThreadFix then setthreadidentity(8) end
									if p14.player == ent.Player then
										ktLabel.Text = '【 👔 】'
									else
										ktLabel.Text = ''
									end
								end))
								local val = workspace:FindFirstChild('DisguisedPlayerBlock_' .. ent.Player.UserId) ~= nil
								if val then ktLabel.Text = '【 👔 】' end
							end)
						end
					elseif playerKit == 'disruptor' then
						ktLabel.TextColor3 = Color3.fromRGB(40, 180, 140)
						if not ktEventsBound then
							ktEventsBound = true
							if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
							task.spawn(function()
								local worldFolder = getWorldFolder()
								if not worldFolder then return end
								local blocks = worldFolder:WaitForChild("Blocks", math.huge)
								table.insert(kitTrackerConnections[ent], blocks.ChildAdded:Connect(function(obj)
									if obj.Name == 'satellite_dish' and obj:GetAttribute('PlacedByUserId') == ent.Player.UserId then
										addShopBillboard(obj, ent, 'satellite_dish')
									end
								end))
							end)
						end
						ktLabel.Text = '【 ' .. (ent.Player:GetAttribute('DisruptorTarget') and ent.Player:GetAttribute('DisruptorTarget') .. ' Team' or 'Unknown Team') .. ' 】'
					elseif playerKit == 'winter_lady' then
						ktLabel.TextColor3 = Color3.fromRGB(200, 225, 255)
						local tier = getStaffTier(ent.Player, 'frost_staff')
						if not tier or tier < 0 then ktLabel.Text = '' return end
						ktLabel.Text = '【' .. (vkRoman[tier] or tostring(tier)) .. '】'
					elseif playerKit == 'warrior' then
						ktLabel.TextColor3 = Color3.fromRGB(220, 60, 60)
						local grit = ent.Player:GetAttribute('Grit') or 0
						ktLabel.Text = '【 ' .. tostring(grit) .. '/100】'
					else
						ktLabel.Text = ''
					end
				end

				updateKtLabel()

				if ent.Character then
					if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
					table.insert(kitTrackerConnections[ent], ent.Character.AttributeChanged:Connect(function(attr)
						if attr == 'BlockKickerKit_BlockCount' or attr == 'StatusEffect_powdered_stacks' then
							updateKtLabel()
						end
					end))
					table.insert(kitTrackerConnections[ent], ent.Player.AttributeChanged:Connect(function(attr)
						if attr == 'DisruptorTarget' or attr == 'DisruptorActivation'
						or attr == 'AeryStacks' or attr == 'VoidKnightTier'
						or attr == 'PaladinStartTime' or attr == 'Summoner_ClawLevel'
						or attr == 'Grit' then
							updateKtLabel()
						end
					end))
					table.insert(kitTrackerConnections[ent], ent.Character.ChildAdded:Connect(function(child)
						if child.Name == 'elk' or string.find(child.Name, "wizard_staff") or string.find(child.Name, "frost_staff") then
							updateKtLabel()
						end
					end))
					table.insert(kitTrackerConnections[ent], ent.Character.ChildRemoved:Connect(function(child)
						if child and (child.Name == 'elk' or string.find(child.Name, "wizard_staff") or string.find(child.Name, "frost_staff")) then
							updateKtLabel()
						end
					end))
					table.insert(kitTrackerConnections[ent], workspace.ChildAdded:Connect(function(child)
						if child and child.Name:sub(1, 20) == 'DisguisedPlayerBlock' then
							updateKtLabel()
						end
					end))
					table.insert(kitTrackerConnections[ent], workspace.ChildRemoved:Connect(function(child)
						if child and child.Name:sub(1, 20) == 'DisguisedPlayerBlock' then
							updateKtLabel()
						end
					end))
				end
				if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
				table.insert(kitTrackerConnections[ent], ent.Player:GetAttributeChangedSignal('PlayingAsKits'):Connect(updateKtLabel))
			  end)
			end

			if Potions.Enabled then
				local baseX = Loot.Enabled and 45 or -39
				for i, def in potionDefs do
					local iconSc = Scale.Value
					local Icon = Instance.new('ImageLabel')
					Icon.Name = def.name
					Icon.Size = udim2fromOffset(26 * iconSc, 26 * iconSc)
					Icon.Position = udim2fromOffset((baseX + ((i - 1) * 28)) * iconSc, (Equipment.Enabled and -58 or -30) * iconSc)
					Icon.BackgroundTransparency = 1
					Icon.Image = ''
					Icon.Parent = nametag
				end
			end

			if Loot.Enabled then
				local lootDefs = { LootIron = 'iron', LootDiamond = 'diamond', LootEmerald = 'emerald' }
				for i, v in { 'LootIron', 'LootDiamond', 'LootEmerald' } do
					local iconSc = Scale.Value
					local Icon = Instance.new('ImageLabel')
					Icon.Name = v
					Icon.Size = udim2fromOffset(26 * iconSc, 26 * iconSc)
					Icon.Position = udim2fromOffset((-39 + ((i - 1) * 28)) * iconSc, (Equipment.Enabled and -58 or -30) * iconSc)
					Icon.BackgroundTransparency = 1
					Icon.Image = ''
					Icon.Parent = nametag
					local amt = Instance.new('TextLabel')
					amt.Name = 'Amt'
					amt.AnchorPoint = Vector2.new(0, 1)
					amt.Position = UDim2.new(0, 0, 1, 0)
					amt.Size = UDim2.new(0, 26 * iconSc, 0, 10 * iconSc)
					amt.BackgroundTransparency = 1
					amt.Text = ''
					amt.TextColor3 = Color3.fromRGB(255, 255, 255)
					amt.TextStrokeTransparency = 0.4
					amt.TextSize = 9 * iconSc
					amt.Font = Enum.Font.GothamBold
					amt.TextXAlignment = Enum.TextXAlignment.Center
					amt.TextYAlignment = Enum.TextYAlignment.Bottom
					amt.Parent = Icon
				end

				local function applyLootIcons()
					if not (NameTags.Enabled and Loot.Enabled and nametag and nametag.Parent and ent.Player) then return end
					local inventory = getInventory(ent.Player)
					local counts = { iron = 0, diamond = 0, emerald = 0 }
					for _, it in inventory.items or {} do
						if counts[it.itemType] ~= nil then
							counts[it.itemType] = counts[it.itemType] + (it.amount or 0)
						end
					end
					for slot, nm in lootDefs do
						local ic = nametag:FindFirstChild(slot)
						if ic then
							local c = counts[nm]
							if c > 0 then
								ic.Image = bedwars.getIcon({ itemType = nm }, true)
								if ic.Amt then ic.Amt.Text = tostring(c) end
							else
								ic.Image = ''
								if ic.Amt then ic.Amt.Text = '' end
							end
						end
					end
				end

				applyLootIcons()
			end

			if Equipment.Enabled then
				for i, v in { 'Hand', 'Helmet', 'Chestplate', 'Boots' } do
					local Icon = Instance.new('ImageLabel')
					Icon.Name = v
					local iconSc = Scale.Value
					Icon.Size = udim2fromOffset(30 * iconSc, 30 * iconSc)
					Icon.Position = udim2fromOffset((-60 + (i * 30)) * iconSc, -30 * iconSc)
					Icon.BackgroundTransparency = 1
					Icon.Image = ''
					Icon.Parent = nametag
					if v == 'Hand' then
						local amt = Instance.new('TextLabel')
						amt.Name = 'Amt'
						amt.AnchorPoint = Vector2.new(0, 1)
						amt.Position = UDim2.new(0, 0, 1, 0)
						amt.Size = UDim2.new(0, 14 * iconSc, 0, 10 * iconSc)
						amt.BackgroundTransparency = 1
						amt.Text = ''
						amt.TextColor3 = Color3.fromRGB(255, 255, 255)
						amt.TextStrokeTransparency = 0.4
						amt.TextSize = 10 * iconSc
						amt.Font = Enum.Font.GothamBold
						amt.TextXAlignment = Enum.TextXAlignment.Left
						amt.TextYAlignment = Enum.TextYAlignment.Bottom
						amt.Parent = Icon
					end
				end

				local function applyEquipmentIcons()
					if not ent.Player then return end
					if not (NameTags.Enabled and Equipment.Enabled and nametag and nametag.Parent) then return end
					applyEquipment(nametag, ent.Player, getInventory(ent.Player))
				end
				applyEquipmentIcons()

				if ent.Player then
					local attrConn = ent.Player:GetAttributeChangedSignal('TinkerMachineLevel'):Connect(function()
						if Equipment.Enabled and nametag and nametag.Parent then
							applyEquipmentIcons()
						end
					end)
					if not kitTrackerConnections[ent] then
						kitTrackerConnections[ent] = {}
					end
					table.insert(kitTrackerConnections[ent], attrConn)
				end
			end

			if ShowKits.Enabled and ent.Player then
				local kitIcon = Instance.new('ImageLabel')
				kitIcon.Name = 'KitIcon'
				kitIcon.Size = udim2fromOffset(30, 30)
				kitIcon.AnchorPoint = vector2new(0.5, 0)
				kitIcon.BackgroundTransparency = 1
				kitIcon.Image = ''

				if Equipment.Enabled then
					kitIcon.Position = udim2fromOffset(110, -30)
				else
					kitIcon.Position = UDim2.new(0.5, 0, 0, -35)
				end

				kitIcon.Parent = nametag

				local kit = ent.Player:GetAttribute('PlayingAsKits')
				if kit then
					local kitImage = kitImageIds[kit:lower()]
					kitIcon.Image = kitImage or kitImageIds["none"]
					kitCache[ent] = kitImage or kitImageIds["none"]
				else
					kitIcon.Image = kitImageIds["none"]
					kitCache[ent] = kitImageIds["none"]
				end
			end

			if DeviceIcon and DeviceIcon.Enabled and ent.Player then
				local function getPlayerDevice(plr)
					local val = tostring(plr:GetAttribute('UserInputType') or 'Unknown'):upper()
					if val == 'MOBILE' then return 'Mobile'
					elseif val == 'GAMEPAD' or val == 'CONTROLLER' then return 'Controller'
					else return 'PC' end
				end
				local deviceType = getPlayerDevice(ent.Player)
				if deviceType then
					local deviceEmoji = {Mobile = '📱', PC = '🖥', Controller = '🎮', Unknown = '❔'}
					local deviceLabel = Instance.new('TextLabel')
					deviceLabel.Name = 'DeviceIcon'
					deviceLabel.Size = udim2fromOffset(22, 22)
					deviceLabel.AnchorPoint = vector2new(0, 0)
					deviceLabel.Position = UDim2.new(1, 10, 0, -1)
					deviceLabel.BackgroundTransparency = 1
					deviceLabel.BorderSizePixel = 0
					deviceLabel.Text = deviceEmoji[deviceType] or ''
					deviceLabel.RichText = false
					deviceLabel.TextScaled = false
					deviceLabel.TextSize = 16
					deviceLabel.FontFace = Font.fromEnum(Enum.Font.Arial)
					deviceLabel.TextColor3 = Color3.new(1, 1, 1)
					deviceLabel.Parent = nametag
				end
			end

			if Rank.Enabled and ent.Player then
				local rankIcon = Instance.new('ImageLabel')
				rankIcon.Name = 'RankIcon'
				rankIcon.Size = udim2fromOffset(30, 30)
				rankIcon.Position = UDim2.new(1, (DeviceIcon and DeviceIcon.Enabled and 42 or 10), 0, -4)
				rankIcon.BackgroundTransparency = 1
				rankIcon.Image = ''
				rankIcon.Parent = nametag

				task.spawn(function()
					task.wait(math.random() * 0.5)
					if not NameTags.Enabled then return end
					if vape.ThreadFix then setthreadidentity(8) end
					local plr = playersService:GetPlayerFromCharacter(ent.Character)
					if not plr then return end
					if not rankIcon or not rankIcon.Parent then return end

					local ok, success, data = pcall(function()
						return bedwars.Client:Get(remotes.Ranks):CallServerAsync({ plr.UserId }):await()
					end)

					if vape.ThreadFix then setthreadidentity(8) end

					if ok and success and type(data) == "table" then
						local division = data[1] and data[1].rankDivision
						if division and bedwars.RankMeta and bedwars.RankMeta[division] then
							if rankIcon and rankIcon.Parent then
								rankIcon.Image = bedwars.RankMeta[division].image
							end
						end
					end
				end)
			end

			if GloopIndicator and GloopIndicator.Enabled and ent.Character then
				local gloopIcon = Instance.new('ImageLabel')
				gloopIcon.Name = 'GloopIcon'
				gloopIcon.Size = udim2fromOffset(24, 24)
				gloopIcon.BackgroundTransparency = 1
				gloopIcon.Image = bedwars.getIcon({itemType = 'glue_projectile'}, true)
				gloopIcon.Visible = false
				if Rank.Enabled and DeviceIcon and DeviceIcon.Enabled then
					gloopIcon.Position = UDim2.new(1, 74, 0, -2)
				elseif Rank.Enabled or (DeviceIcon and DeviceIcon.Enabled) then
					gloopIcon.Position = UDim2.new(1, 42, 0, -2)
				else
					gloopIcon.Position = UDim2.new(1, 10, 0, -2)
				end
				gloopIcon.Parent = nametag
				local gloopTimer = nil
				if gloopConnections[ent] then gloopConnections[ent]:Disconnect() end
				gloopConnections[ent] = ent.Character.AttributeChanged:Connect(function(attr)
					if attr ~= 'GlueSlow' then return end
					local val = ent.Character:GetAttribute('GlueSlow')
					if val ~= nil and val ~= 0 then
						gloopIcon.Visible = true
						if gloopTimer then task.cancel(gloopTimer) end
						gloopTimer = task.delay(10, function()
							gloopIcon.Visible = false
							gloopTimer = nil
						end)
					end
				end)
			end

			if Enchant.Enabled and ent.Player and ent.Character then
				local Icon = Instance.new('ImageLabel')
				Icon.Name = 'EnchantIcon'
				Icon.Size = udim2fromOffset(30, 30)
				Icon.Position = udim2fromOffset(-30, -4)
				Icon.BackgroundTransparency = 1
				Icon.Image = getActiveEnchantImage(ent.Character)
				Icon.Parent = nametag
				enchantCache[ent] = Icon.Image
				if enchantConnections[ent] then enchantConnections[ent]:Disconnect() end
				enchantConnections[ent] = ent.Character.AttributeChanged:Connect(function(attr)
					if attr:sub(1, 13) ~= 'StatusEffect_' then return end
					local val = ent.Character:GetAttribute(attr)
					if type(val) ~= 'number' then return end
					local newImage = getActiveEnchantImage(ent.Character)
					if enchantCache[ent] ~= newImage then
						Icon.Image = newImage
						enchantCache[ent] = newImage
					end
				end)
			end

			Reference[ent] = nametag
			charCache[ent] = ent.Character
			lastUpdate[ent] = 0
		end,

		Drawing = function(ent)
			if not shouldShow(ent) then return end
			if Reference[ent] then return end

			local bg = Drawing.new('Square')
			bg.Filled = true
			bg.Thickness = 0
			bg.Color = color3new(0, 0, 0)
			bg.Transparency = 1 - Background.Value
			bg.ZIndex = 1
			bg.Visible = false

			local text = Drawing.new('Text')
			text.Center = false
			text.Outline = true
			text.OutlineColor = color3new(0, 0, 0)
			text.Size = math_round(14 * Scale.Value)
			text.Font = 2
			text.Color = getTeamColor(ent) or color3fromHSV(Color.Hue, Color.Sat, Color.Value)
			text.ZIndex = 2
			text.Visible = false

			local baseName = getBaseName(ent)
			local built = baseName
			if Health.Enabled then built = built .. ' ' .. healthPlain(ent) end
			if ShowKits.Enabled and ent.Player then
				local kit = ent.Player:GetAttribute('PlayingAsKits')
				if kit then
					built = built .. ' (' .. (kit:gsub('_', ' '):gsub('^%l', string.upper)) .. ')'
				end
			end
			if Distance.Enabled then
				Strings[ent] = '[%s] ' .. built
			else
				Strings[ent] = built
				text.Text = built
				bg.Size = vector2new(text.TextBounds.X + 8, text.TextBounds.Y + 7)
			end

			Reference[ent] = {Text = text, BG = bg}
			charCache[ent] = ent.Character
		end
	}

	Removed = {
		Normal = function(ent)
			local v = Reference[ent]
			if v then
				Reference[ent] = nil
				Strings[ent] = nil
				Sizes[ent] = nil
				lastUpdate[ent] = nil
				kitCache[ent] = nil
				equipmentCache[ent] = nil
				lootCache[ent] = nil
				enchantCache[ent] = nil
				healthCache[ent] = nil
				charCache[ent] = nil
				if enchantConnections[ent] then
					enchantConnections[ent]:Disconnect()
					enchantConnections[ent] = nil
				end
				if gloopConnections[ent] then
					gloopConnections[ent]:Disconnect()
					gloopConnections[ent] = nil
				end
				if kitTrackerConnections[ent] then
					for _, c in ipairs(kitTrackerConnections[ent]) do
						pcall(function() c:Disconnect() end)
					end
					kitTrackerConnections[ent] = nil
				end
				if billboardCache[ent] then
					for _, b in ipairs(billboardCache[ent]) do
						pcall(function() b:Destroy() end)
					end
					billboardCache[ent] = nil
				end
				v:Destroy()
			end
		end,
		Drawing = function(ent)
			local v = Reference[ent]
			if v then
				Reference[ent] = nil
				Strings[ent] = nil
				Sizes[ent] = nil
				lastUpdate[ent] = nil
				kitCache[ent] = nil
				healthCache[ent] = nil
				charCache[ent] = nil
				if enchantConnections[ent] then
					enchantConnections[ent]:Disconnect()
					enchantConnections[ent] = nil
				end
				if gloopConnections[ent] then
					gloopConnections[ent]:Disconnect()
					gloopConnections[ent] = nil
				end
				if billboardCache[ent] then
					for _, b in ipairs(billboardCache[ent]) do
						pcall(function() b:Destroy() end)
					end
					billboardCache[ent] = nil
				end
				for _, obj in v do
					pcall(function()
						obj.Visible = false
						obj:Remove()
					end)
				end
			end
		end
	}

	local Updated = {
		Normal = function(ent)
			local nametag = Reference[ent]
			if not nametag then return end

			local now = tick()
			if lastUpdate[ent] and (now - lastUpdate[ent]) < 0.2 then return end
			lastUpdate[ent] = now

			Sizes[ent] = nil
			Strings[ent] = getBaseName(ent)

			if Health.Enabled then
				Strings[ent] = Strings[ent]..' '..healthRich(ent)
			end

			if Distance.Enabled then
				Strings[ent] = '[%s] ' .. Strings[ent]
			end

			if Equipment.Enabled and ent.Player then
				local inventory = getInventory(ent.Player)
				local equipKey = getEquipKey(inventory)
				if equipmentCache[ent] ~= equipKey then
					equipmentCache[ent] = equipKey
					applyEquipment(nametag, ent.Player, inventory)
				end
			end

			local size = getfontsize(removeTags(Strings[ent]), nametag.TextSize, nametag.FontFace, vector2new(100000, 100000))
			nametag.Size = udim2fromOffset(size.X + 8, size.Y + 7)
			nametag.Text = Strings[ent]
			nametag.TextColor3 = getTeamColor(ent) or color3fromHSV(Color.Hue, Color.Sat, Color.Value)
		end,

		Drawing = function(ent)
			local nametag = Reference[ent]
			if nametag then
				if vape.ThreadFix then setthreadidentity(8) end
				Sizes[ent] = nil
				Strings[ent] = getBaseName(ent)

				if Health.Enabled then
					Strings[ent] = Strings[ent]..' '..healthPlain(ent)
					nametag.Text.Color = getHealthColor(ent)
				end

				if Distance.Enabled then
					Strings[ent] = '[%s] ' .. Strings[ent]
					nametag.Text.Text = entitylib.isAlive and string_format(Strings[ent], math_floor((entitylib.character.RootPart.Position - ent.RootPart.Position).Magnitude)) or Strings[ent]
				else
					nametag.Text.Text = Strings[ent]
				end

				if ShowKits.Enabled and ent.Player then
					local kit = ent.Player:GetAttribute('PlayingAsKits')
					if kit then
						local kitName = kit:gsub("_", " "):gsub("^%l", string.upper)
						nametag.Text.Text = nametag.Text.Text .. ' (' .. kitName .. ')'
					end
				end

				nametag.BG.Size = vector2new(nametag.Text.TextBounds.X + 8, nametag.Text.TextBounds.Y + 7)
				if not Health.Enabled then
					nametag.Text.Color = getTeamColor(ent) or color3fromHSV(Color.Hue, Color.Sat, Color.Value)
				end
			end
		end
	}

	local ColorFunc = {
		Normal = function(hue, sat, val)
			local color = color3fromHSV(hue, sat, val)
			for i, v in Reference do
				v.TextColor3 = getTeamColor(i) or color
			end
		end,
		Drawing = function(hue, sat, val)
			local color = color3fromHSV(hue, sat, val)
			for i, v in Reference do
				if not Health.Enabled then
					v.Text.Color = getTeamColor(i) or color
				end
			end
		end
	}

	local frameCounter = 0
	Loop = {
		Normal = function()
			frameCounter = frameCounter + 1
			local skipVisCheck = frameCounter % 2 ~= 0
			local updateDistText = frameCounter % 3 == 0
			local updateEquipment = frameCounter % 30 == 0
			local forceEquip = frameCounter % 150 == 0
			local updateKit = frameCounter % 30 == 0
			local updateDistanceText = frameCounter % 6 == 0
			local myPos = entitylib.isAlive and entitylib.character.RootPart and entitylib.character.RootPart.Position

			for ent, nametag in Reference do
				if not ent.RootPart or not ent.Character or not ent.Character.Parent or (ent.Health ~= nil and ent.Health <= 0) then
					nametag.Visible = false
					continue
				end
				if DistanceCheck.Enabled then
					local distance = myPos and (myPos - ent.RootPart.Position).Magnitude or math_huge
					if distance < DistanceLimit.ValueMin or distance > DistanceLimit.ValueMax then
						nametag.Visible = false
						continue
					end
				end

				local headPos, headVis = gameCamera:WorldToViewportPoint(ent.RootPart.Position + vector3new(0, ent.HipHeight + 1, 0))
				if not skipVisCheck then
					nametag.Visible = headVis
				end
				if not nametag.Visible or not headVis then continue end
				nametag.Position = udim2fromOffset(headPos.X, headPos.Y)

				if Health.Enabled and (frameCounter % 2 == 0) then
					local hp = healthRich(ent)
					if healthCache[ent] ~= hp then
						healthCache[ent] = hp
						local baseName = getBaseName(ent)
						Strings[ent] = baseName..' '..hp
						if Distance.Enabled then
							Strings[ent] = '[%s] ' .. Strings[ent]
						else
							nametag.Text = Strings[ent]
							local size = getfontsize(removeTags(nametag.Text), nametag.TextSize, nametag.FontFace, vector2new(100000, 100000))
							nametag.Size = udim2fromOffset(size.X + 8, size.Y + 7)
						end
						Sizes[ent] = nil
					end
				end

				if Distance.Enabled and updateDistText then
					local mag = myPos and math_floor((myPos - ent.RootPart.Position).Magnitude) or 0
					if Sizes[ent] ~= mag then
						nametag.Text = string_format(Strings[ent], mag)
						if updateDistanceText then
							local size = getfontsize(removeTags(nametag.Text), nametag.TextSize, nametag.FontFace, vector2new(100000, 100000))
							nametag.Size = udim2fromOffset(size.X + 8, size.Y + 7)
						end
						Sizes[ent] = mag
					end
				end

				if Equipment.Enabled and (updateEquipment or forceEquip) and ent.Player then
					local inventory = getInventory(ent.Player)
					local equipKey = getEquipKey(inventory)
					local iconsBlank = nametag.Hand and nametag.Hand.Image == ''
					if equipmentCache[ent] ~= equipKey or forceEquip or (iconsBlank and equipKey ~= '|||') then
						equipmentCache[ent] = equipKey
						applyEquipment(nametag, ent.Player, inventory)
					end
				end

				if Loot.Enabled and (updateEquipment or forceEquip) and ent.Player and nametag.LootIron then
					local inv = getInventory(ent.Player)
					if inv and inv.items then
						local counts = { iron = 0, diamond = 0, emerald = 0 }
						for _, it in inv.items do
							local c = counts[it.itemType]
							if c then
								counts[it.itemType] = c + (it.amount or 0)
							end
						end
						local lootKey = counts.iron .. '|' .. counts.diamond .. '|' .. counts.emerald
						if lootCache[ent] ~= lootKey or forceEquip then
							lootCache[ent] = lootKey
							for slot, nm in { LootIron = 'iron', LootDiamond = 'diamond', LootEmerald = 'emerald' } do
								local ic = nametag:FindFirstChild(slot)
								if ic then
									local c = counts[nm]
									if c > 0 then
										ic.Image = bedwars.getIcon({ itemType = nm }, true)
										if ic.Amt then ic.Amt.Text = tostring(c) end
									else
										ic.Image = ''
										if ic.Amt then ic.Amt.Text = '' end
									end
								end
							end
						end
					end
				end

				if Potions.Enabled and (updateEquipment or forceEquip) then
					local char = ent.Character
					for _, def in potionDefs do
						local ic = nametag:FindFirstChild(def.name)
						if ic then
							local want = potionActive(char, def) and bedwars.getIcon({itemType = def.item}, true) or ''
							if ic.Image ~= want then
								ic.Image = want
							end
						end
					end
				end

				if ShowKits.Enabled and updateKit then
					local kitIcon = nametag:FindFirstChild('KitIcon')
					if kitIcon and ent.Player then
						local kit = ent.Player:GetAttribute('PlayingAsKits')
						local meta = bedwars.BedwarsKitMeta and kit and bedwars.BedwarsKitMeta[kit]
						local newKitImage = (meta and meta.renderImage) or kitImageIds[kit] or kitImageIds['none']
						if kitCache[ent] ~= newKitImage then
							kitIcon.Image = newKitImage
							kitCache[ent] = newKitImage
						end
					end
				end
			end
		end,

		Drawing = function()
			frameCounter = frameCounter + 1
			local skipFrame = frameCounter % 2 ~= 0

			for ent, nametag in Reference do
				if not ent.RootPart or (ent.Health ~= nil and ent.Health <= 0) then
					if not nametag:GetAttribute('DeadHidden') then
						nametag:SetAttribute('DeadHidden', true)
						for _, child in nametag:GetChildren() do
							if child:IsA('GuiObject') then child.Visible = false end
						end
					end
					continue
				end
				if nametag:GetAttribute('DeadHidden') then
					nametag:SetAttribute('DeadHidden', nil)
					for _, child in nametag:GetChildren() do
						if child:IsA('GuiObject') then child.Visible = true end
					end
				end
				if DistanceCheck.Enabled then
					local distance = entitylib.isAlive and (entitylib.character.RootPart.Position - ent.RootPart.Position).Magnitude or math_huge
					if distance < DistanceLimit.ValueMin or distance > DistanceLimit.ValueMax then
						nametag.Text.Visible = false
						nametag.BG.Visible = false
						continue
					end
				end

				local headPos, headVis = gameCamera:WorldToViewportPoint(ent.RootPart.Position + vector3new(0, ent.HipHeight + 1, 0))
				nametag.Text.Visible = headVis
				nametag.BG.Visible = headVis
				if not headVis then continue end
				if skipFrame then continue end

				if Health.Enabled then
					nametag.Text.Color = getHealthColor(ent)
					local hp = healthPlain(ent)
					if healthCache[ent] ~= hp then
						healthCache[ent] = hp
						local baseName = getBaseName(ent)
						local built = baseName..' '..hp
						if ShowKits.Enabled and ent.Player then
							local kit = ent.Player:GetAttribute('PlayingAsKits')
							if kit then
								built = built..' ('..(kit:gsub('_', ' '):gsub('^%l', string.upper))..')'
							end
						end
						if Distance.Enabled then
							Strings[ent] = '[%s] '..built
						else
							Strings[ent] = built
							nametag.Text.Text = built
							nametag.BG.Size = vector2new(nametag.Text.TextBounds.X + 8, nametag.Text.TextBounds.Y + 7)
						end
						Sizes[ent] = nil
					end
				end

				if Distance.Enabled then
					local mag = entitylib.isAlive and math_floor((entitylib.character.RootPart.Position - ent.RootPart.Position).Magnitude) or 0
					if Sizes[ent] ~= mag then
						nametag.Text.Text = string_format(Strings[ent], mag)
						nametag.BG.Size = vector2new(nametag.Text.TextBounds.X + 8, nametag.Text.TextBounds.Y + 7)
						Sizes[ent] = mag
					end
				end

				nametag.BG.Position = vector2new(headPos.X - (nametag.BG.Size.X / 2), headPos.Y - nametag.BG.Size.Y)
				nametag.Text.Position = nametag.BG.Position + vector2new(4, 3)
			end
		end
	}

	NameTags = vape.Categories.Render:CreateModule({
		Name = 'NameTags',
		Function = function(callback)
			if callback then
				methodused = StreamProof.Enabled and 'Drawing' or 'Normal'
				frameCounter = 0

				if Removed[methodused] then
					NameTags:Clean(entitylib.Events.EntityRemoved:Connect(Removed[methodused]))
				end

				if Added[methodused] then
					for _, v in entitylib.List do
						if Reference[v] then Removed[methodused](v) end
						pcall(Added[methodused], v)
					end
					task.spawn(function()
						task.wait(1)
						if not NameTags.Enabled then return end
						for _, v in entitylib.List do
							if Reference[v] then Removed[methodused](v) end
							pcall(Added[methodused], v)
						end
					end)
					NameTags:Clean(entitylib.Events.EntityAdded:Connect(function(ent)
						task.spawn(function()
							task.wait(0.5)
							if not NameTags.Enabled then return end
							if not ent.Character or not ent.Character.Parent then
								if Reference[ent] then Removed[methodused](ent) end
								return
							end
							if Reference[ent] then Removed[methodused](ent) end
							pcall(Added[methodused], ent)
						end)
					end))
					NameTags:Clean(playersService.PlayerAdded:Connect(function(p)
						NameTags:Clean(p.CharacterAdded:Connect(function()
							task.delay(0.3, function()
								if not NameTags.Enabled then return end
								for _, v in entitylib.List do
									if v.Player == p and not Reference[v] then
										pcall(Added[methodused], v)
									end
								end
							end)
						end))
					end))
				end

				if Updated[methodused] then
					NameTags:Clean(entitylib.Events.EntityUpdated:Connect(function(ent)
						local show = shouldShow(ent)
						if show and not Reference[ent] then
							pcall(Added[methodused], ent)
							return
						elseif not show and Reference[ent] then
							Removed[methodused](ent)
							return
						end
						if Reference[ent] and charCache[ent] ~= ent.Character then
							Removed[methodused](ent)
							pcall(Added[methodused], ent)
							return
						end
						Updated[methodused](ent)
					end))
					for _, v in entitylib.List do
						pcall(Updated[methodused], v)
					end
				end

				if ColorFunc[methodused] then
					NameTags:Clean(vape.Categories.Friends.ColorUpdate.Event:Connect(function()
						ColorFunc[methodused](Color.Hue, Color.Sat, Color.Value)
					end))
				end

				if Loop[methodused] then
					NameTags:Clean(runService.RenderStepped:Connect(Loop[methodused]))
				end

				if Added[methodused] then
					task.spawn(function()
						while NameTags.Enabled do
							task.wait(0.5)
							if not NameTags.Enabled then break end
							for _, v in entitylib.List do
								if v.Character and v.Character.Parent and shouldShow(v) then
									if not Reference[v] then
										pcall(Added[methodused], v)
									elseif charCache[v] ~= v.Character then
										Removed[methodused](v)
										pcall(Added[methodused], v)
									end
								end
							end
						end
					end)
				end
			else
				if Removed[methodused] then
					for i in Reference do
						Removed[methodused](i)
					end
				end
				lastUpdate = {}
				kitCache = {}
				equipmentCache = {}
				enchantCache = {}
				healthCache = {}
				enchantConnections = {}
				gloopConnections = {}
				kitTrackerConnections = {}
				for _, list in pairs(billboardCache) do
					for _, b in ipairs(list) do
						pcall(function() b:Destroy() end)
					end
				end
				billboardCache = {}
			end
		end,
		Tooltip = 'renders nametags on entities through walls.'
	})

	local function restart()
		if NameTags.Enabled then
			NameTags:Toggle()
			NameTags:Toggle()
		end
	end

	Targets = NameTags:CreateTargets({
		Players = true,
		Function = restart
	})

	FontOption = NameTags:CreateFont({
		Name = 'Font',
		Blacklist = 'Arial',
		Function = restart
	})

	Color = NameTags:CreateColorSlider({
		Name = 'Player Color',
		Function = function(hue, sat, val)
			if NameTags.Enabled and ColorFunc[methodused] then
				ColorFunc[methodused](hue, sat, val)
			end
		end
	})

	Scale = NameTags:CreateSlider({
		Name = 'Scale',
		Function = restart,
		Default = 1,
		Min = 0.1,
		Max = 1.5,
		Decimal = 10
	})

	Background = NameTags:CreateSlider({
		Name = 'Transparency',
		Function = restart,
		Default = 0.5,
		Min = 0,
		Max = 1,
		Decimal = 10
	})

	Health = NameTags:CreateToggle({
		Name = 'Health',
		Function = function(callback)
			HealthColorToggle.Object.Visible = callback
			HealthColorFull.Object.Visible = callback and HealthColorToggle.Enabled
			HealthColorMid.Object.Visible = callback and HealthColorToggle.Enabled
			HealthColorLow.Object.Visible = callback and HealthColorToggle.Enabled
			restart()
		end
	})

	HealthColorToggle = NameTags:CreateToggle({
		Name = 'Custom Health Colors',
		Darker = true,
		Visible = false,
		Function = function(callback)
			HealthColorFull.Object.Visible = callback
			HealthColorMid.Object.Visible = callback
			HealthColorLow.Object.Visible = callback
			restart()
		end
	})

	HealthColorFull = NameTags:CreateColorSlider({
		Name = 'Full HP Color',
		Darker = true,
		Visible = false,
		DefaultHue = 0.4,
		DefaultSat = 0.89,
		DefaultValue = 0.75,
		Function = restart
	})

	HealthColorMid = NameTags:CreateColorSlider({
		Name = 'Mid HP Color',
		Darker = true,
		Visible = false,
		DefaultHue = 0.15,
		DefaultSat = 0.89,
		DefaultValue = 0.75,
		Function = restart
	})

	HealthColorLow = NameTags:CreateColorSlider({
		Name = 'Low HP Color',
		Darker = true,
		Visible = false,
		DefaultHue = 0,
		DefaultSat = 0.89,
		DefaultValue = 0.75,
		Function = restart
	})

	Distance = NameTags:CreateToggle({
		Name = 'Distance',
		Function = restart
	})

	Loot = NameTags:CreateToggle({
		Name = 'Loot',
		Tooltip = 'shows how much iron/diamond/emerald they got',
		Function = restart
	})
	Potions = NameTags:CreateToggle({
		Name = 'Potions',
		Tooltip = 'shows if they popped serpent, fury, invis, jump or speed pie',
		Function = restart
	})
	Equipment = NameTags:CreateToggle({
		Name = 'Equipment',
		Function = restart
	})

	ShowKits = NameTags:CreateToggle({
		Name = 'Show Kits',
		Function = restart,
	})

	KitTracker = NameTags:CreateToggle({
		Name = 'Kit Tracker',
		Tooltip = 'shows stats for certain kits on a player',
		Function = restart
	})

	Rank = NameTags:CreateToggle({
		Name = 'Rank',
		Function = restart
	})

	DeviceIcon = NameTags:CreateToggle({
		Name = 'Device Icon',
		Tooltip = 'shows what device the player is using',
		Function = restart
	})

	GloopIndicator = NameTags:CreateToggle({
		Name = 'Gloop',
		Default = true,
		Tooltip = 'shows when a player is glooped and not glooped anymore',
		Function = restart
	})

	Enchant = NameTags:CreateToggle({
		Name = 'Enchant',
		Tooltip = 'shows the player current enchant',
		Default = true,
		Function = restart
	})

	DisplayName = NameTags:CreateToggle({
		Name = 'Use Displayname',
		Function = restart,
		Default = true
	})

	Teammates = NameTags:CreateToggle({
		Name = 'Priority Only',
		Function = restart,
		Default = true
	})

	StreamProof = NameTags:CreateToggle({
		Name = 'Stream Proof',
		Default = false,
		Tooltip = 'uses drawing api so its stream proof if u record within roblox (text only, no icons)',
		Function = restart
	})

	Boss = NameTags:CreateToggle({
		Name = 'Boss',
		Tooltip = 'nametags for titan and bhaa (really good if u use health too!!)',
		Function = restart
	})

	DistanceCheck = NameTags:CreateToggle({
		Name = 'Distance Check',
		Function = function(callback)
			DistanceLimit.Object.Visible = callback
		end
	})

	DistanceLimit = NameTags:CreateTwoSlider({
		Name = 'Player Distance',
		Min = 0,
		Max = 256,
		DefaultMin = 0,
		DefaultMax = 64,
		Darker = true,
		Visible = false
	})

	task.defer(function()
		if DistanceLimit and DistanceLimit.Object then
			DistanceLimit.Object.Visible = false
		end
		if HealthColorToggle and HealthColorToggle.Object then
			HealthColorToggle.Object.Visible = false
		end
		if HealthColorFull and HealthColorFull.Object then
			HealthColorFull.Object.Visible = false
		end
		if HealthColorMid and HealthColorMid.Object then
			HealthColorMid.Object.Visible = false
		end
		if HealthColorLow and HealthColorLow.Object then
			HealthColorLow.Object.Visible = false
		end
	end)
end)

run(function()
	local NightmareEmote
	local effect
	local anim
	local trackConnection

	local function stopEmote()
		if trackConnection then
			trackConnection:Disconnect()
			trackConnection = nil
		end
		if anim then
			anim:Stop()
			anim = nil
		end
		if effect then
			effect:Destroy()
			effect = nil
		end
	end

	NightmareEmote = vape.Categories.World:CreateModule({
		Name = 'NightmareEmote',
		Function = function(callback)
			if not callback then
				stopEmote()
				return
			end

			local character = lplr.Character
			local humanoid = character and (character:FindFirstChildOfClass('Humanoid') or character:WaitForChild('Humanoid', 5))
			local rootPart = character and (character.PrimaryPart or character:FindFirstChild('HumanoidRootPart'))
			if not (humanoid and rootPart) then
				NightmareEmote:Toggle()
				return
			end

			local queryUtil
			if shared.CheatEngineMode then
				queryUtil = {setQueryIgnored = function() end}
			else
				queryUtil = require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out).GameQueryUtil
			end

			effect = replicatedStorage:WaitForChild('Assets'):WaitForChild('Effects'):WaitForChild('NightmareEmote'):Clone()
			effect.Parent = workspace
			local model = effect

			for _, part in model:GetDescendants() do
				if part:IsA('BasePart') then
					queryUtil:setQueryIgnored(part, true)
					part.CanCollide = false
					part.Anchored = true
				end
			end

			local outer = model:FindFirstChild('Outer')
			if outer then
				tweenService:Create(outer, TweenInfo.new(1.5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), {
					Orientation = outer.Orientation + Vector3.new(0, 360, 0)
				}):Play()
			end

			local middle = model:FindFirstChild('Middle')
			if middle then
				tweenService:Create(middle, TweenInfo.new(12.5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), {
					Orientation = middle.Orientation + Vector3.new(0, -360, 0)
				}):Play()
			end

			local animation = Instance.new('Animation')
			animation.AnimationId = 'rbxassetid://9191822700'
			anim = humanoid:LoadAnimation(animation)
			anim:Play()

			local lastPosition = rootPart.Position
			local lastCheck = 0
			trackConnection = runService.RenderStepped:Connect(function()
				local now = tick()
				if now - lastCheck > 0.5 then
					lastCheck = now
					if not character.Parent or not rootPart.Parent or humanoid.Health <= 0 then
						NightmareEmote:Toggle()
						return
					end
				end

				local position = rootPart.Position
				if (position - lastPosition).Magnitude > 0.1 then
					NightmareEmote:Toggle()
					return
				end
				lastPosition = position

				model:SetPrimaryPartCFrame(rootPart.CFrame * CFrame.new(0, -3, 0))
			end)
			NightmareEmote:Clean(trackConnection)
		end,
		Tooltip = 'plays the nightmare emote, moving cancels it'
	})
end)


run(function()
	local Headless
	local RemoveAccessories
	local headlessLoop
	local headAttachments = {
		HatAttachment = true,
		HairAttachment = true,
		FaceFrontAttachment = true,
		FaceCenterAttachment = true,
		FaceBackAttachment = true
	}

	local function setHandle(handle, transparency)
		handle.Transparency = transparency
		for _, obj in handle:GetChildren() do
			if obj:IsA('Decal') or obj:IsA('Texture') then
				obj.Transparency = transparency
			end
		end
	end

	local function setAccessories(char, transparency, onlyHead)
		for _, acc in char:GetChildren() do
			local handle = acc:IsA('Accessory') and acc:FindFirstChild('Handle')
			if handle then
				local valid = not onlyHead
				if onlyHead then
					for _, obj in handle:GetChildren() do
						if obj:IsA('Attachment') and headAttachments[obj.Name] then
							valid = true
							break
						end
					end
				end
				if valid then
					setHandle(handle, transparency)
				end
			end
		end
	end

	local function setHead(char, transparency)
		local head = char:FindFirstChild('Head')
		if not head then return end
		head.Transparency = transparency
		local face = head:FindFirstChild('face')
		if face and face:IsA('Decal') then
			face.Transparency = transparency
		end
	end

	local function applyHeadless(char)
		if not char then return end
		setHead(char, 1)
		if RemoveAccessories.Enabled then
			setAccessories(char, 1, true)
		end
	end

	Headless = vape.Categories.Utility:CreateModule({
		PerformanceModeBlacklisted = true,
		Name = 'Headless',
		Function = function(callback)
			if callback then
				Headless:Clean(lplr.CharacterAdded:Connect(applyHeadless))
				if headlessLoop then
					task.cancel(headlessLoop)
				end
				headlessLoop = task.spawn(function()
					while Headless.Enabled do
						applyHeadless(lplr.Character)
						task.wait(0.1)
					end
				end)
			else
				if headlessLoop then
					task.cancel(headlessLoop)
					headlessLoop = nil
				end
				local char = lplr.Character
				if char then
					setHead(char, 0)
					setAccessories(char, 0, false)
				end
			end
		end,
		Tooltip = 'free headless 2026'
	})

	RemoveAccessories = Headless:CreateToggle({
		Name = 'Remove Accessories',
		Function = function(callback)
			if not Headless.Enabled then return end
			if callback then
				applyHeadless(lplr.Character)
			elseif lplr.Character then
				setAccessories(lplr.Character, 0, true)
			end
		end
	})
end)


run(function()
	local AutoQueue
	local QueueType
	local Leave
	local queueIds = {}
	local queueList = {}
	local loopId = 0

	local function lobbyEvent(name)
		return replicatedStorage['events-@easy-games/lobby:shared/event/lobby-events@getEvents.Events'][name]
	end

	AutoQueue = vape.Categories.Utility:CreateModule({
		Name = 'Auto Queue',
		Function = function(callback)
			loopId += 1
			if not callback then
				lobbyEvent('leaveQueue'):FireServer()
				return
			end

			local myId = loopId
			task.spawn(function()
				repeat
					local party = bedwars.Store:getState().Party
					if party.leader.userId == lplr.UserId then
						local wanted = queueIds[QueueType.Value]
						if party.queueState == 2 and party.queueData and party.queueData.queueType ~= wanted then
							lobbyEvent('leaveQueue'):FireServer()
						elseif party.queueState < 2 then
							lobbyEvent('joinQueue'):FireServer({queueType = wanted})
							task.wait(1)
						end
					elseif Leave.Enabled then
						lobbyEvent('leaveParty'):FireServer()
					end
					task.wait(0.1)
				until not AutoQueue.Enabled or myId ~= loopId
			end)
		end,
		Tooltip = 'queues for the mode u pick and swaps queue if u change it'
	})

	for queueType, meta in bedwars.QueueMeta or {} do
		if not meta.disabled then
			queueIds[meta.title] = queueType
			table.insert(queueList, meta.title)
		end
	end
	table.sort(queueList)

	QueueType = AutoQueue:CreateDropdown({
		Name = 'Queue Type',
		List = queueList,
		Default = 'Duels (2v2)'
	})
	Leave = AutoQueue:CreateToggle({
		Name = 'Leave Party',
		Default = true
	})
end)


run(function()
	local RegionLock
	local AllowedRegions
	local readyGate = getgenv().aeroReadyGate or {Release = function() end}
	local lockLabel = 'next match'
	local knownRegion
	local fetchBusy = false
	local nextFetch = 0
	local warnedUnknown = false
	local shorthand = {
		AU = 'SEA', AUS = 'SEA', AUSTRALIA = 'SEA', NZ = 'SEA', OCE = 'SEA', OCEANIA = 'SEA',
		AS = 'SEA', ASIA = 'SEA', SG = 'SEA', SGP = 'SEA',
		US = 'NA', USA = 'NA', AMERICA = 'NA',
		EUROPE = 'EU', GB = 'EU', UK = 'EU'
	}

	local function normalize(text)
		text = tostring(text):gsub('%s+', ''):upper()
		return shorthand[text] or text
	end

	local function currentRegion()
		local okState, gameState = pcall(function()
			return bedwars.Store:getState().Game
		end)
		local fromStore = okState and type(gameState) == 'table' and gameState.serverRegion or nil
		if type(fromStore) == 'string' and fromStore ~= '' then
			knownRegion = fromStore
			return fromStore
		end
		if not knownRegion and not fetchBusy and os.clock() >= nextFetch then
			fetchBusy = true
			task.spawn(function()
				local okFetch, reply = pcall(function()
					return bedwars.Client:Get('FetchServerRegion'):CallServer()
				end)
				nextFetch = os.clock() + 5
				fetchBusy = false
				if okFetch and type(reply) == 'string' and reply ~= '' then
					knownRegion = reply
				end
			end)
		end
		return knownRegion
	end

	local function regionOk()
		if #AllowedRegions.ListEnabled == 0 then
			return true
		end
		local region = currentRegion()
		if not region then
			return false
		end
		region = normalize(region)
		for _, want in AllowedRegions.ListEnabled do
			want = normalize(want)
			if want ~= '' and region:sub(1, #want) == want then
				return true
			end
		end
		return false
	end

	RegionLock = vape.Categories.Utility:CreateModule({
		Name = 'RegionLock',
		Function = function(callback)
			if callback then
				readyGate.Claimed = true
				warnedUnknown = false
				repeat
					if not readyGate.Held then
						lockLabel = lplr:GetAttribute('PlayerConnected') and 'loaded' or 'next match'
					else
						local heldSince = readyGate.Started or os.clock()
						if regionOk() then
							lockLabel = knownRegion or 'any region'
							readyGate.Release()
						elseif knownRegion then
							lockLabel = 'wrong region ('..knownRegion..')'
						elseif os.clock() - heldSince >= 20 then
							if not warnedUnknown then
								warnedUnknown = true
								notif('RegionLock', 'couldnt read this server region so ur loadin in anyway', 8, 'warning')
							end
							lockLabel = 'unknown region'
							readyGate.Release()
						else
							lockLabel = 'finding region'
						end
					end
					task.wait(0.5)
				until not RegionLock.Enabled
			else
				readyGate.Release()
				lockLabel = 'loaded'
				readyGate.Claimed = false
			end
		end,
		ExtraText = function()
			return lockLabel
		end,
		Tooltip = 'keeps u outta matches that aint in the regions u picked bedwars only has NA,EU adn SEA n picks urs from ur account country so this only skips the odd server in another region'
	})

	AllowedRegions = RegionLock:CreateTextList({
		Name = 'Regions',
		Placeholder = 'NA / EU / SEA',
		Default = {'NA', 'EU', 'SEA'},
		Function = function()
			if not AllowedRegions then
				return
			end
			for i, v in AllowedRegions.List do
				AllowedRegions.List[i] = v:gsub('%s+', ''):upper()
			end
			for i, v in AllowedRegions.ListEnabled do
				AllowedRegions.ListEnabled[i] = v:gsub('%s+', ''):upper()
			end
		end,
		Tooltip = 'turn off the regions u dont want. AUS OCE AU n NZ count as SEA n US counts as NA. leavin them all on lets anything in'
	})

	task.spawn(function()
		repeat
			task.wait()
		until vape.Loaded ~= false
		if vape.Loaded and not readyGate.Claimed then
			readyGate.Release()
		end
	end)
end)

run(function()
	local StreamerMode
	local NameBox
	local HideMine
	local CustomName
	local Reveal
	local old, oldUsernames, levelMap = {}, {}, {}
	local updaterThread
	local revealed = false
	local restored = setmetatable({}, {__mode = 'k'})
	local hooked = setmetatable({}, {__mode = 'k'})
	local textClasses = {TextLabel = true, TextButton = true, TextBox = true}
	local needles = {}
	local minLength = math.huge
	local alias = 'hidden'
	local writing
	local playerClass
	local savedUsername, savedDisplay, savedTag, savedLevel
	local queued = false

	local function readAlias()
		local value = CustomName and CustomName.Enabled and NameBox and NameBox.Value
		if type(value) == 'string' and value ~= '' then
			return value
		end
		return 'hidden'
	end

	local function buildNeedles()
		table.clear(needles)
		minLength = math.huge
		local seen = {}
		for _, name in {lplr.Name, lplr.DisplayName} do
			if type(name) == 'string' and name ~= '' and not seen[name] then
				seen[name] = true
				minLength = math.min(minLength, #name)
				table.insert(needles, {
					plain = name:lower(),
					forms = {name, name:lower(), name:upper()}
				})
			end
		end
	end

	local function maskText(text)
		local out = text
		for _, needle in needles do
			for _, form in needle.forms do
				if form ~= '' and out:find(form, 1, true) then
					out = out:gsub((form:gsub('%W', '%%%0')), alias)
				end
			end
		end
		return out
	end

	local function keepText(object, value)
		writing = object
		object.Text = value
		writing = nil
	end

	local function watchText(object, apply)
		if hooked[object] then return end
		hooked[object] = object:GetPropertyChangedSignal('Text'):Connect(apply)
	end

	local function nearbyName(object)
		local parent = object.Parent
		for _ = 1, 3 do
			if not parent then return nil end
			local label = parent:FindFirstChild('PlayerName', true)
			if label then return label end
			parent = parent.Parent
		end
		return nil
	end

	local function blankLevel(object)
		if writing == object or not textClasses[object.ClassName] then return end
		if not object.Name:lower():find('level', 1, true) then return end
		local owner = nearbyName(object)
		if not owner or not owner.Text:find(alias, 1, true) then return end

		local function apply()
			if writing == object or not object.Parent then return end
			local text = object.Text
			if type(text) ~= 'string' or text == '' then return end
			if restored[object] == nil then
				restored[object] = text
			end
			keepText(object, '')
		end

		apply()
		watchText(object, apply)
	end

	local function sweepLevels(object)
		if not object then return end
		for _, child in object:GetDescendants() do
			blankLevel(child)
		end
	end

	local function maskObject(object)
		if not textClasses[object.ClassName] then return end

		local function apply()
			if writing == object or not object.Parent then return end
			local text = object.Text
			if type(text) ~= 'string' or #text < minLength then return end

			local lower = text:lower()
			local found = false
			for _, needle in needles do
				if lower:find(needle.plain, 1, true) then
					found = true
					break
				end
			end
			if not found then return end

			local masked = maskText(text)
			if masked == text then return end

			if restored[object] == nil then
				restored[object] = text
			end
			keepText(object, masked)
			watchText(object, apply)
			sweepLevels(object.Parent)
		end

		apply()
	end

	local function sweep(root)
		if not root then return end
		if vape.ThreadFix and setthreadidentity then
			pcall(setthreadidentity, 8)
		end

		StreamerMode:Clean(root.DescendantAdded:Connect(function(object)
			if not StreamerMode.Enabled then return end
			maskObject(object)
			blankLevel(object)
		end))

		local clock = os.clock()
		for _, object in root:GetDescendants() do
			maskObject(object)
			blankLevel(object)
			if os.clock() - clock > 0.002 then
				task.wait()
				if not StreamerMode.Enabled then return end
				clock = os.clock()
				if vape.ThreadFix and setthreadidentity then
					pcall(setthreadidentity, 8)
				end
			end
		end
	end

	local function findPlayerClass()
		if playerClass then return playerClass end
		pcall(function()
			local util = bedwars.GamePlayerUtil
			if not util then
				for _, module in replicatedStorage.TS:GetDescendants() do
					if module:IsA('ModuleScript') and module.Name:lower():find('game%-player%-util') then
						local ok, res = pcall(require, module)
						if ok and type(res) == 'table' and type(res.GamePlayerUtil) == 'table' then
							util = res.GamePlayerUtil
							break
						end
					end
				end
			end
			local holder = util and util.getGamePlayer and util.getGamePlayer(lplr)
			local meta = holder and getmetatable(holder)
			playerClass = meta and meta.__index or nil
		end)
		return playerClass
	end

	local function isMe(holder)
		local ok, player = pcall(function()
			return holder:getPlayer()
		end)
		return ok and player ~= nil and player.UserId == lplr.UserId
	end

	local function hookClass()
		local class = findPlayerClass()
		if not class or savedUsername then return end

		savedUsername, savedDisplay = class.getUsername, class.getDisplayName
		savedTag, savedLevel = class.getClanTag, class.getLevel

		class.getUsername = function(self, ...)
			return isMe(self) and alias or savedUsername(self, ...)
		end
		class.getDisplayName = function(self, ...)
			return isMe(self) and alias or savedDisplay(self, ...)
		end
		class.getClanTag = function(self, ...)
			return isMe(self) and '' or savedTag(self, ...)
		end
		class.getLevel = function(self, ...)
			return isMe(self) and -1 or savedLevel(self, ...)
		end
	end

	local function unhookClass()
		local class = playerClass
		if not class or not savedUsername then return end
		class.getUsername, class.getDisplayName = savedUsername, savedDisplay
		class.getClanTag, class.getLevel = savedTag, savedLevel
		savedUsername, savedDisplay, savedTag, savedLevel = nil, nil, nil, nil
	end

	local function reload()
		if queued or not StreamerMode or not StreamerMode.Enabled then return end
		queued = true
		task.delay(0.3, function()
			queued = false
			if StreamerMode.Enabled then
				StreamerMode:Toggle()
				StreamerMode:Toggle()
			end
		end)
	end

	local function startReveal()
		revealed = true
		for _, plr in playersService:GetPlayers() do
			if plr == lplr then continue end
			local disguiseName = plr:GetAttribute('DisguiseDisplayName')
			if disguiseName and disguiseName ~= '' then
				old[plr] = disguiseName
				plr:SetAttribute('DisguiseDisplayName', '')
			end
			local disguiseUsername = plr:GetAttribute('DisguiseUsername')
			if disguiseUsername and disguiseUsername ~= '' then
				oldUsernames[plr] = disguiseUsername
				plr:SetAttribute('DisguiseUsername', '')
			end
			local playerLevel = plr:GetAttribute('PlayerLevel')
			if playerLevel then
				levelMap[plr.Name] = playerLevel
			end
		end

		pcall(function()
			bedwars.StreamerModeController:updateNametags(true)
		end)

		updaterThread = task.spawn(function()
			while true do
				local tabList = lplr.PlayerGui:FindFirstChild('TabListScreenGui')
				if tabList then
					for _, desc in tabList:GetDescendants() do
						if desc:IsA('TextLabel') and desc.Name == 'PlayerLevel' and desc.Text:find('%[%?%]') then
							local nameLabel = desc.Parent:FindFirstChild('PlayerName')
							if nameLabel then
								local cleanName = nameLabel.Text:gsub('^@', ''):match('^%s*(.-)%s*$')
								for _, plr in playersService:GetPlayers() do
									if plr ~= lplr and (cleanName == plr.Name or cleanName == plr.DisplayName) then
										local realLevel = levelMap[plr.Name]
										if realLevel then
											desc.Text = '<font color="rgb(255,255,255)">['..tostring(realLevel)..']</font>'
										end
										break
									end
								end
							end
						end
					end
				end
				task.wait(0.3)
			end
		end)
	end

	local function stopReveal()
		if updaterThread then
			task.cancel(updaterThread)
			updaterThread = nil
		end
		if not revealed then return end
		revealed = false

		for plr, name in old do
			plr:SetAttribute('DisguiseDisplayName', name)
		end
		for plr, name in oldUsernames do
			plr:SetAttribute('DisguiseUsername', name)
		end
		table.clear(old)
		table.clear(oldUsernames)
		table.clear(levelMap)

		pcall(function()
			bedwars.StreamerModeController:updateNametags(true)
		end)

		task.spawn(function()
			local tabList = lplr.PlayerGui:FindFirstChild('TabListScreenGui')
			if tabList and tabList.Enabled then
				tabList.Enabled = false
				task.wait()
				tabList.Enabled = true
			end
		end)
	end

	StreamerMode = vape.Categories.Render:CreateModule({
		Name = 'StreamerMode',
		Function = function(callback)
			if callback and Reveal.Enabled then
				startReveal()
			end
			if callback and not HideMine.Enabled then
				return
			end
			if callback then
				buildNeedles()
				alias = readAlias()
				for _, needle in needles do
					for _, form in needle.forms do
						if form ~= '' and alias:find(form, 1, true) then
							alias = 'hidden'
						end
					end
				end

				hookClass()

				for _, root in {lplr:FindFirstChildOfClass('PlayerGui'), coreGui, gethui and gethui() or nil, lplr.Character} do
					sweep(root)
				end

				StreamerMode:Clean(lplr.CharacterAdded:Connect(function(char)
					if StreamerMode.Enabled then
						sweep(char)
					end
				end))
			else
				stopReveal()
				unhookClass()

				if vape.ThreadFix and setthreadidentity then
					pcall(setthreadidentity, 8)
				end

				for object, conn in hooked do
					pcall(function()
						conn:Disconnect()
					end)
				end
				table.clear(hooked)

				for object, text in restored do
					if object.Parent then
						keepText(object, text)
					end
				end
				writing = nil
				table.clear(restored)
			end
		end,
		Tooltip = 'hides ur name on ur screen so u can screenshare without leaking it, and can show who is hiding behind streamer mode',
		ExtraText = function()
			if HideMine and HideMine.Enabled then
				return readAlias()
			end
			return Reveal and Reveal.Enabled and 'reveal' or ''
		end
	})

	HideMine = StreamerMode:CreateToggle({
		Name = 'hide my name',
		Default = true,
		Function = function(callback)
			if CustomName then
				CustomName.Object.Visible = callback
			end
			if NameBox and CustomName then
				NameBox.Object.Visible = callback and CustomName.Enabled
			end
			reload()
		end
	})
	CustomName = StreamerMode:CreateToggle({
		Name = 'custom name',
		Darker = true,
		Function = function(callback)
			if NameBox then
				NameBox.Object.Visible = callback and HideMine.Enabled
			end
			reload()
		end
	})
	NameBox = StreamerMode:CreateTextBox({
		Name = 'name',
		Default = 'aerov4 is so tuff',
		Placeholder = 'type a name...',
		Darker = true,
		Visible = false,
		Function = reload
	})
	Reveal = StreamerMode:CreateToggle({
		Name = 'show hidden players',
		Tooltip = 'shows the real name and level of people using streamer mode',
		Function = reload
	})
end)

run(function()
	local Speed
	local Mode
	local Value
	local WallCheck
	local AutoJump
	local wallParams = RaycastParams.new()
	wallParams.FilterType = Enum.RaycastFilterType.Exclude
	wallParams.RespectCanCollide = true

	local function setWalk(speed)
		local ok = pcall(function()
			bedwars.SprintController:setSpeed(speed)
		end)
		if not ok and entitylib.isAlive then
			entitylib.character.Humanoid.WalkSpeed = speed
		end
	end

	local function resetWalk()
		local sprinting = false
		pcall(function()
			sprinting = bedwars.SprintController:isSprinting()
		end)
		setWalk(sprinting and 20 or 16)
	end

	Speed = vape.Categories.Blatant:CreateModule({
		Name = 'Speed',
		Function = function(callback)
			if callback then
				Speed:Clean(runService.PreSimulation:Connect(function(dt)
					if not entitylib.isAlive then return end
					local hum = entitylib.character.Humanoid
					local root = entitylib.character.RootPart
					local state = hum:GetState()
					if state == Enum.HumanoidStateType.Climbing then return end
					local dir = hum.MoveDirection

					if Mode.Value == 'CFrame' then
						local vel = root.AssemblyLinearVelocity
						local flat = Vector3.new(vel.X, 0, vel.Z).Magnitude
						local step = dir * math.max(Value.Value - flat, 0) * dt
						if WallCheck.Enabled and step.Magnitude > 0 then
							wallParams.FilterDescendantsInstances = {lplr.Character, workspace.CurrentCamera}
							wallParams.CollisionGroup = root.CollisionGroup
							local hit = workspace:Raycast(root.Position, step, wallParams)
							if hit then
								step = (hit.Position + hit.Normal) - root.Position
							end
						end
						root.CFrame += step
					else
						setWalk(Value.Value)
					end

					if AutoJump.Enabled and dir ~= Vector3.zero and (state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.Landed) then
						hum:ChangeState(Enum.HumanoidStateType.Jumping)
					end
				end))
			else
				resetWalk()
			end
		end,
		ExtraText = function()
			return Mode.Value
		end,
		Tooltip = 'makes u walk faster in the lobby'
	})
	Mode = Speed:CreateDropdown({
		Name = 'Method',
		List = {'Bedwars', 'CFrame'},
		Default = 'CFrame'
	})
	Value = Speed:CreateSlider({
		Name = 'Speed',
		Min = 1,
		Max = 23,
		Default = 23,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	WallCheck = Speed:CreateToggle({
		Name = 'Wall Check',
		Default = true
	})
	AutoJump = Speed:CreateToggle({
		Name = 'AutoJump',
		Tooltip = 'jumps for u while ur moving'
	})
end)

run(function()
	local LobbySpoofer
	local sections = {}
	local info = {
		LeaderboardSpoof = {toggle = 'leaderboard', prefix = 'leaderboard'},
		PlayerProfileSpoof = {toggle = 'profile', prefix = 'profile'},
		SetPlayerLevel = {toggle = 'player level', prefix = ''},
		SetPlayerWins = {toggle = 'player wins', prefix = ''},
		WinstreakSpoofer = {toggle = 'winstreak', prefix = 'winstreak'},
		StatsBoardSpoof = {toggle = 'stats board', prefix = 'stats'},
		LARPKits = {toggle = 'own kits', prefix = ''},
		LARPBedCoins = {toggle = 'bed coins', prefix = ''},
		NametagSpoof = {toggle = 'nametag', prefix = 'nametag'}
	}

	LobbySpoofer = vape.Categories.Minigames:CreateModule({
		Name = 'LobbySpoofer',
		Function = function()
			for _, s in sections do
				s.sync()
			end
		end,
		Tooltip = 'fake stuff in the lobby (client sided), turn on the spoofs u want then turn this on'
	})

	local function section(settings)
		local meta = info[settings.Name] or {toggle = settings.Name:lower(), prefix = settings.Name:lower()}
		local fn = settings.Function or function() end
		local s = {Enabled = false, Name = settings.Name, Connections = {}}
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
					pcall(function() conn:Disconnect() end)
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
					end
				})
			elseif type(callback) == 'function' then
				table.insert(self.Connections, {Disconnect = callback})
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
			end
		})

		s.toggle = LobbySpoofer:CreateToggle({
			Name = meta.toggle,
			Tooltip = settings.Tooltip,
			Function = function()
				paint()
				s.sync()
			end
		})
		table.insert(sections, s)
		return s
	end

	run(function()
		local LeaderboardSpoof
		local BoardDrop, PositionSlider, RankSlider, AmountSlider, ShowToggle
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
			if not rankMeta then return nil end
			local division = math.min(math.floor(points / 100), 24)
			local info = rankMeta[division]
			if not info then return nil end
			return {image = info.image, rankName = info.name, rankStatValue = points - division * 100}
		end

		local function dispatch()
			local store = bedwars.Store
			if not store then return end
			local key, ranked = boardKey()
			if not key then return end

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
				userId = lplr.UserId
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
				nextReset = board and board.nextReset or nil
			}
			if display then
				data.localStatRank = display
			end
			all[key] = data
			store:dispatch({type = 'UpdateAllLeaderboards', leaderboards = all})
		end

		local function schedule()
			if not LeaderboardSpoof.Enabled then return end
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
					if saved and bedwars.Store then
						bedwars.Store:dispatch({type = 'UpdateAllLeaderboards', leaderboards = saved})
					end
					saved = nil
				end
			end,
			Tooltip = 'puts u on the lobby leaderboards (client sided)'
		})

		BoardDrop = LeaderboardSpoof:CreateDropdown({
			Name = 'board',
			List = {'Ranked', 'Overall Wins', 'Monthly Wins', 'Top Gifters'},
			Default = 'Ranked',
			Function = function(value)
				showFor(value)
				schedule()
			end
		})
		PositionSlider = LeaderboardSpoof:CreateSlider({
			Name = 'position',
			Min = 1,
			Max = 200,
			Default = 1,
			Decimal = 1,
			Function = schedule
		})
		RankSlider = LeaderboardSpoof:CreateSlider({
			Name = 'rank points',
			Min = 0,
			Max = 3000,
			Default = 2400,
			Decimal = 1,
			Tooltip = '100 points per rank, 2400 and up is nightmare',
			Function = schedule
		})
		AmountSlider = LeaderboardSpoof:CreateSlider({
			Name = 'amount',
			Min = 0,
			Max = 50000,
			Default = 500,
			Decimal = 1,
			Visible = false,
			Function = schedule
		})
		ShowToggle = LeaderboardSpoof:CreateToggle({
			Name = 'show in list',
			Default = true,
			Function = schedule
		})
		task.defer(showFor, BoardDrop.Value)
	end)

	run(function()
		local PlayerProfileSpoof
		local RankDrop, RPSlider, LBSlider
		local placementActive = false

		local function viewingSelf()
			local ok, result = pcall(function()
				local data = bedwars.Store:getState().Lobby.currentlyViewingProfileData
				return data == nil or data.userId == lplr.UserId
			end)
			return not ok or result
		end

		local hooks = newHooks(function(key, real)
			if not PlayerProfileSpoof.Enabled or not viewingSelf() then return nil end
			local entry = rankByName[RankDrop.Value]
			if not entry then return nil end
			local rp = math.floor(RPSlider.Value)
			if not entry.noLimit then
				rp = math.clamp(rp, 0, 100)
			end
			if key == 'lb' then
				return {Text = leaderboardText(real.Text, LBSlider.Value)}
			end
			return rankProps(key, entry, rp)
		end)

		local function hookRow(nameLabel)
			if not PlayerProfileSpoof.Enabled or not nameLabel.Parent then return end
			local box = nameLabel.Parent
			local container = box.Parent
			local row = container and container.Parent
			if not row then return end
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
			Tooltip = 'fakes ur rank on ur profile, reopen the profile after turning it on (only u see it)'
		})

		RankDrop = PlayerProfileSpoof:CreateDropdown({
			Name = 'rank',
			List = rankList,
			Default = rankList[#rankList],
			Function = hooks.refresh
		})

		RPSlider = PlayerProfileSpoof:CreateSlider({
			Name = 'rp',
			Min = 0,
			Max = 1000,
			Decimal = 1,
			Default = 50,
			Tooltip = 'only emerald 4 and nightmare go past 100',
			Function = hooks.refresh
		})

		LBSlider = PlayerProfileSpoof:CreateSlider({
			Name = 'leaderboard rank',
			Min = 0,
			Max = 10000,
			Decimal = 1,
			Default = 1,
			Tooltip = '0 shows not on leaderboard',
			Function = hooks.refresh
		})
	end)

	run(function()
		local SetPlayerLevel
		local originalLevel = nil
		local customLevel = 1

		SetPlayerLevel = section({
			Name = "SetPlayerLevel",
			Function = function(state)
				if state then
					originalLevel = lplr:GetAttribute("PlayerLevel")
					lplr:SetAttribute("PlayerLevel", customLevel)
				else
					lplr:SetAttribute("PlayerLevel", originalLevel)
					originalLevel = nil
				end
			end,
			Tooltip = "Spoof your player level (client-sided)"
		})

		SetPlayerLevel:CreateSlider({
			Name = "Level",
			Min = 1,
			Max = 1000,
			Default = 1,
			Decimal = 1,
			Function = function(val)
				customLevel = math.floor(val)
				if SetPlayerLevel.Enabled then
					lplr:SetAttribute("PlayerLevel", customLevel)
				end
			end
		})
	end)

	run(function()
		local SetPlayerWins
		local originalWins = nil
		local customWins = 0
		local winsValue = nil

		local function findWinsValue()
			local leaderstats = lplr:FindFirstChild("leaderstats")
			if leaderstats then
				return leaderstats:FindFirstChild("Wins") or leaderstats:FindFirstChild("OverallWins")
			end
			return nil
		end

		local function applyWinsOverride()
			winsValue = findWinsValue()
			if winsValue and winsValue:IsA("IntValue") then
				if originalWins == nil then
					originalWins = winsValue.Value
				end
				winsValue.Value = customWins
			else
				notif("SetPlayerWins", "Could not find Wins value", 3)
			end
		end

		local function restoreWins()
			if winsValue and winsValue:IsA("IntValue") and originalWins ~= nil then
				winsValue.Value = originalWins
			end
			winsValue = nil
			originalWins = nil
		end

		SetPlayerWins = section({
			Name = "SetPlayerWins",
			Function = function(state)
				if state then
					applyWinsOverride()
					SetPlayerWins:Clean(lplr.ChildAdded:Connect(function(child)
						if child.Name == "leaderstats" and SetPlayerWins.Enabled then
							applyWinsOverride()
						end
					end))
				else
					restoreWins()
				end
			end,
			Tooltip = "Modify your wins in leaderstats (client‑sided)"
		})

		SetPlayerWins:CreateSlider({
			Name = "Wins",
			Min = 0,
			Max = 10000,
			Default = 0,
			Decimal = 1,
			Function = function(val)
				customWins = math.floor(val)
				if SetPlayerWins.Enabled and winsValue then
					winsValue.Value = customWins
				end
			end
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
			if not nametag then return end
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
			Tooltip = 'modifies or adds ur winstreak (client sided)'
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
			end
		})
	end)

	run(function()
		local StatsBoardSpoof
		local RankDrop, RPSlider, LBSlider, LevelSlider, WinsSlider, BedsSlider, KillsSlider
		local placementActive = false
		local queued = false

		local hooks = newHooks(function(key, real)
			if not StatsBoardSpoof.Enabled then return nil end
			local entry = rankByName[RankDrop.Value]
			if not entry then return nil end
			local rp = math.floor(RPSlider.Value)
			if not entry.noLimit then
				rp = math.clamp(rp, 0, 100)
			end
			if key == 'lb' then
				return {Text = leaderboardText(real.Text, LBSlider.Value)}
			elseif key == 'level' then
				return {Text = 'Player Level ' .. math.floor(LevelSlider.Value)}
			elseif key == 'wins' then
				return {Text = tostring(math.floor(WinsSlider.Value))}
			elseif key == 'beds' then
				return {Text = tostring(math.floor(BedsSlider.Value))}
			elseif key == 'kills' then
				return {Text = tostring(math.floor(KillsSlider.Value))}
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
			for _, name in {...} do
				obj = obj and obj:FindFirstChild(name)
			end
			return obj
		end

		local function scan()
			local gui = getBoard()
			local inner = child(gui, '1', '1')
			local scroll = inner and inner:FindFirstChild('AutoCanvasScrollingFrame')
			if not scroll then return false end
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
				kills = child(stats, '5', '5')
			}
			for key, obj in parts do
				hooks.add(obj, key)
			end
			return true
		end

		local function queueScan()
			if queued then return end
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
			Tooltip = 'fakes ur stats on the lobby stats board (only u see it)'
		})

		RankDrop = StatsBoardSpoof:CreateDropdown({
			Name = 'rank',
			List = rankList,
			Default = rankByName['Silver 3'] and 'Silver 3' or rankList[1],
			Function = hooks.refresh
		})
		RPSlider = StatsBoardSpoof:CreateSlider({
			Name = 'rp',
			Min = 0,
			Max = 1000,
			Decimal = 1,
			Default = 26,
			Tooltip = 'only emerald 4 and nightmare go past 100',
			Function = hooks.refresh
		})
		LBSlider = StatsBoardSpoof:CreateSlider({
			Name = 'leaderboard rank',
			Min = 0,
			Max = 100000,
			Decimal = 1,
			Default = 11469,
			Tooltip = '0 shows not on leaderboard',
			Function = hooks.refresh
		})
		LevelSlider = StatsBoardSpoof:CreateSlider({
			Name = 'level',
			Min = 1,
			Max = 200,
			Decimal = 1,
			Default = 40,
			Function = hooks.refresh
		})
		WinsSlider = StatsBoardSpoof:CreateSlider({
			Name = 'wins',
			Min = 0,
			Max = 50000,
			Decimal = 1,
			Default = 621,
			Function = hooks.refresh
		})
		BedsSlider = StatsBoardSpoof:CreateSlider({
			Name = 'bed breaks',
			Min = 0,
			Max = 50000,
			Decimal = 1,
			Default = 269,
			Function = hooks.refresh
		})
		KillsSlider = StatsBoardSpoof:CreateSlider({
			Name = 'final kills',
			Min = 0,
			Max = 100000,
			Decimal = 1,
			Default = 457,
			Function = hooks.refresh
		})
	end)

	run(function()
		local LARPKits
		local wanted = {}

		local function norm(text)
			return (tostring(text):lower():gsub('[^%w]', ''))
		end

		local function isWanted(kit)
			if next(wanted) == nil then return false end
			if wanted[norm(kit)] then return true end
			local meta = bedwars.BedwarsKitMeta and bedwars.BedwarsKitMeta[kit]
			return meta ~= nil and meta.name ~= nil and wanted[norm(meta.name)] == true
		end

		LARPKits = section({
			Name = 'LARPKits',
			Function = function(callback)
				if not callback then return end
				local controller = bedwars.UnlockController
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
			Tooltip = 'do u own it or not !!! (client sided, reopen the kit menu after changing the list)'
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
			end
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
			local pg = lplr:FindFirstChild("PlayerGui")
			if not pg then return nil end
			local sideGui = pg:FindFirstChild("LobbyHudSideGui")
			if not sideGui then return nil end
			local side = sideGui:FindFirstChild("LobbyHudSide")
			if not side then return nil end
			local currency = side:FindFirstChild("LobbyHudCurrency")
			if not currency then return nil end
			local inner = currency:FindFirstChild("LobbyHudCurrency")
			if not inner then return nil end
			local container = inner:FindFirstChild("Container")
			if not container then return nil end
			local amount = container:FindFirstChild("CurrencyAmount")
			if not amount then return nil end
			if not amount:IsA("TextLabel") then return nil end
			cachedLabel = amount
			return amount
		end

		local function updateCoins()
			if not LARPBedCoins or not LARPBedCoins.Enabled then return end
			local label = findLabel()
			if not label then return end
			if label ~= hookedLabel then
				if textConn then textConn:Disconnect() end
				hookedLabel = label
				realText = label.Text
				textConn = label:GetPropertyChangedSignal("Text"):Connect(function()
					if applying then return end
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
			Name = "LARPBedCoins",
			Tooltip = "larp ur bed coins",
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
			end
		})

		LARPBedCoins:CreateSlider({
			Name = "Coin Amount",
			Min = 0,
			Max = 1000000,
			Default = 0,
			Decimal = 1,
			Function = function(val)
				customAmount = math.floor(val)
				if LARPBedCoins.Enabled then updateCoins() end
			end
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
			Nightmare = 'NIGHTMARE_RANK'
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
			if not head then return nil end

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
			if not head then return nil end

			local original
			for _ = 1, 50 do
				original = findNametag(char)
				if original then break end
				task.wait(0.1)
			end
			if not original then return nil end

			local old = head:FindFirstChild('NSSpoofGui')
			if old then old:Destroy() end
			local clone = original:Clone()
			clone.Name = 'NSSpoofGui'
			clone.Adornee = head
			clone.Parent = head
			original.Enabled = false
			return clone
		end

		local function updateRank(spoof)
			local wanted = BedwarsImageId[rankKeys[RankList.Value]]
			if not wanted then return end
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
			if not head then return end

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
			if not spoof then return end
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
			Tooltip = 'swaps the rank icon on ur own nametag (client sided)'
		})

		RankList = NametagSpoof:CreateDropdown({
			Name = 'Rank',
			List = {'Bronze', 'Silver', 'Gold', 'Platinum', 'Diamond', 'Emerald', 'Nightmare'},
			Default = 'Nightmare',
			Function = function()
				if NametagSpoof.Enabled and lplr.Character then
					local head = lplr.Character:FindFirstChild('Head')
					local spoof = head and head:FindFirstChild('NSSpoofGui')
					if spoof then
						updateRank(spoof)
					end
				end
			end
		})
	end)
end)

run(function()
	local ClaimRewards, CratesOnly, Notify
	local confirmed = {}
	local warned = false
	local loopId = 0

	local function alreadyClaimed(claimed, id)
		return confirmed[id] or claimed[id] == true or table.find(claimed, id) ~= nil
	end

	local function claimAvailable()
		local rewards = bedwars.MilestoneRewards
		if type(rewards) ~= 'table' then
			if not warned then
				warned = true
				notif('ClaimRewards', 'reward data missing gng', 5)
			end
			return
		end

		local state = bedwars.Store:getState()
		local info = state and state.Bedwars
		if type(info) ~= 'table' then return end
		local level = tonumber(info.playerLevel) or 0
		local controller = bedwars.MilestonesController
		local claimed = controller and controller.milestoneRewardsClaimed

		if type(claimed) ~= 'table' then
			claimed = type(info.milestoneRewardsClaimed) == 'table' and info.milestoneRewardsClaimed or {}
		end

		for _, reward in pairs(rewards) do
			if not ClaimRewards.Enabled then break end

			if type(reward) == 'table' and reward.id ~= nil
				and (tonumber(reward.levelRequirement) or math.huge) <= level
				and (not CratesOnly.Enabled or reward.instantClaim == true)
				and not alreadyClaimed(claimed, reward.id) then

				local ok, result = pcall(function()
					return bedwars.Client:Get('ClaimMilestoneReward'):CallServer(reward.id)
				end)

				if ok and result then
					confirmed[reward.id] = true

					if Notify.Enabled then
						notif('ClaimRewards', 'claimed '..tostring(reward.description or reward.id):lower(), 5)
					end
				end

				task.wait(1)
			end
		end
	end

	ClaimRewards = vape.Categories.Utility:CreateModule({
		Name = 'ClaimRewards',
		Function = function(enabled)
			loopId += 1
			if not enabled then return end

			local myId = loopId
			task.spawn(function()
				while ClaimRewards.Enabled and myId == loopId do
					local ok, err = pcall(claimAvailable)

					if not ok and not warned then
						warned = true
						warn(err)
						notif('ClaimRewards', 'claim check failed gng', 5)
					end

					task.wait(5)
				end
			end)
		end,
		Tooltip = 'claims ur unlocked milestone rewards for u'
	})

	CratesOnly = ClaimRewards:CreateToggle({
		Name = 'crates only',
		Tooltip = 'only grab instant rewards like crates'
	})

	Notify = ClaimRewards:CreateToggle({
		Name = 'notify',
		Default = true,
		Tooltip = 'tells u what got claimed'
	})
end)

run(function()
	local DeviceSpoofer
	local Device
	local inputController, originalGetter, wrappedGetter, previousType
	local generation = 0

	local function controller()
		if bedwars.UserInputController then
			return bedwars.UserInputController
		end
		local knit = bedwars.Knit
		return knit and knit.Controllers and knit.Controllers.UserInputController
	end

	local function reportDevice(deviceType)
		if not deviceType or not bedwars.Client then return end
		local ok, remote = pcall(function()
			return bedwars.Client:Get('SendUserInputType')
		end)
		if ok and remote then
			pcall(function()
				remote:SendToServer({userInputType = deviceType})
			end)
		end
	end

	local function restore()
		generation += 1
		if inputController and wrappedGetter and inputController.getUserInputType == wrappedGetter then
			inputController.getUserInputType = originalGetter
		end
		if previousType then
			reportDevice(previousType)
		end
		inputController, originalGetter, wrappedGetter, previousType = nil, nil, nil, nil
	end

	DeviceSpoofer = vape.Categories.Utility:CreateModule({
		Name = 'DeviceSpoofer',
		Function = function(enabled)
			if not enabled then
				restore()
				return
			end

			restore()
			local current = controller()
			if not current or type(current.getUserInputType) ~= 'function' then
				notif('DeviceSpoofer', 'couldnt find the input controller so this cant run rn gng', 6, 'alert')
				task.defer(function()
					if DeviceSpoofer.Enabled then
						DeviceSpoofer:Toggle()
					end
				end)
				return
			end

			inputController = current
			originalGetter = current.getUserInputType
			local ok, deviceType = pcall(originalGetter, current)
			previousType = ok and type(deviceType) == 'string' and deviceType or nil

			local token = generation
			wrappedGetter = function(self, ...)
				if generation ~= token or not DeviceSpoofer.Enabled then
					return originalGetter(self, ...)
				end
				return string.upper(Device.Value)
			end

			current.getUserInputType = wrappedGetter
			reportDevice(string.upper(Device.Value))
		end,
		ExtraText = function()
			return Device and Device.Value or ''
		end,
		Tooltip = 'changes what device the game thinks ur on, mobile pc or gamepad'
	})

	Device = DeviceSpoofer:CreateDropdown({
		Name = 'Device',
		List = {'Mobile', 'PC', 'Gamepad'},
		Default = 'PC',
		Function = function(value)
			if DeviceSpoofer.Enabled then
				reportDevice(string.upper(value))
			end
		end
	})

	vape:Clean(restore)
end)
