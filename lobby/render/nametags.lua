local ctx = ...
local loopId = 0
local entitylib = ctx.entitylib
local lplr = ctx.lplr
local playersService = ctx.playersService
local replicatedStorage = ctx.replicatedStorage
local runService = ctx.runService
local tryRequire = ctx.tryRequire
local vape = ctx.vape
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
	{ name = 'PotSerpent', attr = 'StatusEffect_serpents_touch_potion', item = 'serpents_touch_potion', timed = true },
	{ name = 'PotFury', attr = 'StatusEffect_fury_potion', item = 'fury_potion', timed = true },
	{ name = 'PotInvis', attr = 'StatusEffect_invisibility', item = 'invisibility_potion', timed = true },
	{ name = 'PotJump', attr = 'JumpBoost', item = 'jump_potion', timed = false },
	{ name = 'PotPie', attr = 'SpeedPieBuff', item = 'speed_pie', timed = false },
}
local function potionActive(char, def)
	if not char then
		return false
	end
	local val = char:GetAttribute(def.attr)
	if val == nil then
		return false
	end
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
local Strings = {}
local Sizes = {}
local Reference = {}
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
local inventoryCache = setmetatable({}, { __mode = 'k' })
local function getInventory(plr)
	local entry = inventoryCache[plr]
	local now = os.clock()
	if entry and now - entry.time < 0.2 then
		return entry.inventory
	end
	local inventory = ctx.bedwars.getInventory(plr)
	inventoryCache[plr] = { inventory = inventory, time = now }
	return inventory
end
local remotes = { Ranks = 'FetchRanks' }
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
	['none'] = 'rbxassetid://16493320215',
	['random'] = 'rbxassetid://79773209697352',
	['cowgirl'] = 'rbxassetid://9155462968',
	['davey'] = 'rbxassetid://9155464612',
	['warlock'] = 'rbxassetid://15186338366',
	['ember'] = 'rbxassetid://9630017904',
	['black_market_trader'] = 'rbxassetid://18922642482',
	['yeti'] = 'rbxassetid://9166205917',
	['scarab'] = 'rbxassetid://137137517627492',
	['defender'] = 'rbxassetid://131690429591874',
	['cactus'] = 'rbxassetid://104436517801089',
	['oasis'] = 'rbxassetid://120283205213823',
	['berserker'] = 'rbxassetid://90258047545241',
	['sword_shield'] = 'rbxassetid://131690429591874',
	['airbender'] = 'rbxassetid://74712750354593',
	['gun_blade'] = 'rbxassetid://138231219644853',
	['frost_hammer_kit'] = 'rbxassetid://11838567073',
	['spider_queen'] = 'rbxassetid://95237509752482',
	['archer'] = 'rbxassetid://9224796984',
	['axolotl'] = 'rbxassetid://9155466713',
	['baker'] = 'rbxassetid://9155463919',
	['barbarian'] = 'rbxassetid://9166207628',
	['builder'] = 'rbxassetid://9155463708',
	['necromancer'] = 'rbxassetid://11343458097',
	['cyber'] = 'rbxassetid://9507126891',
	['sorcerer'] = 'rbxassetid://97940108361528',
	['bigman'] = 'rbxassetid://9155467211',
	['spirit_assassin'] = 'rbxassetid://10406002412',
	['farmer_cletus'] = 'rbxassetid://9155466936',
	['ice_queen'] = 'rbxassetid://9155466204',
	['grim_reaper'] = 'rbxassetid://9155467410',
	['spirit_gardener'] = 'rbxassetid://132108376114488',
	['hannah'] = 'rbxassetid://10726577232',
	['shielder'] = 'rbxassetid://9155464114',
	['summoner'] = 'rbxassetid://18922378956',
	['glacial_skater'] = 'rbxassetid://84628060516931',
	['dragon_sword'] = 'rbxassetid://16215630104',
	['lumen'] = 'rbxassetid://9630018371',
	['flower_bee'] = 'rbxassetid://101569742252812',
	['jellyfish'] = 'rbxassetid://18129974852',
	['melody'] = 'rbxassetid://9155464915',
	['mimic'] = 'rbxassetid://14783283296',
	['miner'] = 'rbxassetid://9166208461',
	['nazar'] = 'rbxassetid://18926951849',
	['seahorse'] = 'rbxassetid://11902552560',
	['elk_master'] = 'rbxassetid://15714972287',
	['rebellion_leader'] = 'rbxassetid://18926409564',
	['void_hunter'] = 'rbxassetid://122370766273698',
	['taliyah'] = 'rbxassetid://13989437601',
	['angel'] = 'rbxassetid://9166208240',
	['harpoon'] = 'rbxassetid://18250634847',
	['void_walker'] = 'rbxassetid://78915127961078',
	['spirit_summoner'] = 'rbxassetid://95760990786863',
	['triple_shot'] = 'rbxassetid://9166208149',
	['void_knight'] = 'rbxassetid://73636326782144',
	['regent'] = 'rbxassetid://9166208904',
	['vulcan'] = 'rbxassetid://9155465543',
	['owl'] = 'rbxassetid://12509401147',
	['dasher'] = 'rbxassetid://9155467645',
	['disruptor'] = 'rbxassetid://11596993583',
	['wizard'] = 'rbxassetid://13353923546',
	['aery'] = 'rbxassetid://9155463221',
	['agni'] = 'rbxassetid://17024640133',
	['alchemist'] = 'rbxassetid://9155462512',
	['spearman'] = 'rbxassetid://9166207341',
	['beekeeper'] = 'rbxassetid://9312831285',
	['falconer'] = 'rbxassetid://17022941869',
	['bounty_hunter'] = 'rbxassetid://9166208649',
	['blood_assassin'] = 'rbxassetid://12520290159',
	['battery'] = 'rbxassetid://10159166528',
	['steam_engineer'] = 'rbxassetid://15380413567',
	['vesta'] = 'rbxassetid://9568930198',
	['beast'] = 'rbxassetid://9155465124',
	['dino_tamer'] = 'rbxassetid://9872357009',
	['drill'] = 'rbxassetid://12955100280',
	['elektra'] = 'rbxassetid://13841413050',
	['fisherman'] = 'rbxassetid://9166208359',
	['queen_bee'] = 'rbxassetid://12671498918',
	['card'] = 'rbxassetid://13841410580',
	['frosty'] = 'rbxassetid://9166208762',
	['gingerbread_man'] = 'rbxassetid://9155464364',
	['ghost_catcher'] = 'rbxassetid://9224802656',
	['tinker'] = 'rbxassetid://17025762404',
	['ignis'] = 'rbxassetid://13835258938',
	['oil_man'] = 'rbxassetid://9166206259',
	['jade'] = 'rbxassetid://9166306816',
	['dragon_slayer'] = 'rbxassetid://10982192175',
	['paladin'] = 'rbxassetid://11202785737',
	['pinata'] = 'rbxassetid://10011261147',
	['merchant'] = 'rbxassetid://9872356790',
	['metal_detector'] = 'rbxassetid://9378298061',
	['slime_tamer'] = 'rbxassetid://15379766168',
	['nyoka'] = 'rbxassetid://17022941410',
	['midnight'] = 'rbxassetid://9155462763',
	['pyro'] = 'rbxassetid://9155464770',
	['raven'] = 'rbxassetid://9166206554',
	['santa'] = 'rbxassetid://9166206101',
	['sheep_herder'] = 'rbxassetid://9155465730',
	['smoke'] = 'rbxassetid://9155462247',
	['spirit_catcher'] = 'rbxassetid://9166207943',
	['star_collector'] = 'rbxassetid://9872356516',
	['styx'] = 'rbxassetid://17014536631',
	['block_kicker'] = 'rbxassetid://15382536098',
	['trapper'] = 'rbxassetid://9166206875',
	['hatter'] = 'rbxassetid://12509388633',
	['ninja'] = 'rbxassetid://15517037848',
	['jailor'] = 'rbxassetid://11664116980',
	['warrior'] = 'rbxassetid://9166207008',
	['mage'] = 'rbxassetid://10982191792',
	['void_dragon'] = 'rbxassetid://10982192753',
	['cat'] = 'rbxassetid://15350740470',
	['wind_walker'] = 'rbxassetid://9872355499',
	['skeleton'] = 'rbxassetid://120123419412119',
	['winter_lady'] = 'rbxassetid://83274578564074',
	['soul_broker'] = 'rbxassetid://130409166262430',
}

local function getTeamColor(ent)
	local plr = ent and ent.Player
	if not plr then
		return nil
	end
	local theirTeam = tonumber(plr:GetAttribute('Team'))
	if not theirTeam then
		return nil
	end
	local myTeam = tonumber(lplr:GetAttribute('Team'))
	if myTeam and myTeam == theirTeam then
		return nil
	end
	local colors = getgenv().aeroTeamColors
	local entry = colors and colors[theirTeam]
	return entry and entry.color
end
local udim2fromOffset = UDim2.fromOffset

local chainsawKeys = { 'WOOD_TINKER_MECH', 'IRON_TINKER_MECH', 'DIAMOND_TINKER_MECH', 'EMERALD_TINKER_MECH', 'VOID_TINKER_MECH' }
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
		local midC = Color3.fromHSV(HealthColorMid.Hue, HealthColorMid.Sat, HealthColorMid.Value)
		local lowC = Color3.fromHSV(HealthColorLow.Hue, HealthColorLow.Sat, HealthColorLow.Value)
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
	return 'rgb(' .. math.floor(c.R * 255) .. ',' .. math.floor(c.G * 255) .. ',' .. math.floor(c.B * 255) .. ')'
end

local function healthRich(ent)
	local hp, shield = splitHealth(ent)
	local text = '<font color="' .. getHealthColorStr(ent) .. '">' .. hp .. '</font>'
	if shield > 0 then
		text = text .. ' <font color="rgb(255,255,255)">' .. shield .. '</font>'
	end
	return text
end

local function healthPlain(ent)
	local hp, shield = splitHealth(ent)
	return shield > 0 and (hp .. ' +' .. shield) or tostring(hp)
end

local enchantImageMap = nil
local function buildEnchantMap()
	if enchantImageMap then
		return enchantImageMap
	end
	enchantImageMap = {}
	task.spawn(function()
		if vape.ThreadFix then
			setthreadidentity(8)
		end
		local ok, meta = pcall(function()
			return require(game:GetService('ReplicatedStorage').TS.enchant['enchant-meta'])
		end)
		if not ok or not meta then
			return
		end
		for _, subMeta in pairs({ meta.EnchantMeta, meta.ToolEnchantMeta, meta.ArmorEnchantMeta }) do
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
	if not char then
		return ''
	end
	local map = buildEnchantMap()
	for attr, val in pairs(char:GetAttributes()) do
		if attr:sub(1, 13) == 'StatusEffect_' and type(val) == 'number' and val < 0 then
			local effectName = attr:sub(14)
			if not effectName:find('stacks') then
				local img = map[effectName]
				if img and img ~= '' then
					return img
				end
			end
		end
	end
	return ''
end

local function getBossDisplayName(ent)
	if not ent.NPC or not ent.Character then
		return nil
	end
	local char = ent.Character
	if char:GetAttribute('BossType') == 'Bhaa' then
		return 'Bhaa'
	end
	if char.Name:lower() == 'bhaa' then
		return 'Bhaa'
	end
	if char:FindFirstChild('BhaaModel') or char:FindFirstChild('BhaaHead') then
		return 'Bhaa'
	end
	if char.Name == 'Titan' then
		return 'Titan'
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
	if not Targets.Players.Enabled and ent.Player then
		return false
	end
	local isBoss = ent.NPC and ent.Character and getBossDisplayName(ent) ~= nil
	if isBoss then
		if not Boss.Enabled then
			return false
		end
	else
		if not Targets.NPCs.Enabled and ent.NPC then
			return false
		end
		if
			Teammates.Enabled
			and (ent.Player and lplr:GetAttribute('Team') and ent.Player:GetAttribute('Team') == lplr:GetAttribute('Team'))
			and not ent.Friend
		then
			return false
		end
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
	image.Image = ctx.bedwars.getIcon({ itemType = itemType }, true)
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
		armor[6] and armor[6].itemType or '',
	}, '|')
end

local function applyEquipment(nametag, plr, inventory)
	local armor = inventory.armor or {}
	local handItem = inventory.hand
	local chestImage = ctx.bedwars.getIcon(armor[5] or { itemType = '' }, true)
	if plr:GetAttribute('PlayingAsKits') == 'tinker' then
		local mechImage = getChainsawImage(plr:GetAttribute('TinkerMachineLevel'))
		if mechImage ~= '' then
			chestImage = mechImage
		end
	end
	if nametag.Hand then
		nametag.Hand.Image = ctx.bedwars.getIcon(handItem or { itemType = '' }, true)
		if nametag.Hand.Amt then
			local amount = handItem and handItem.amount
			nametag.Hand.Amt.Text = (amount and amount > 1) and tostring(amount) or ''
		end
	end
	if nametag.Helmet then
		nametag.Helmet.Image = ctx.bedwars.getIcon(armor[4] or { itemType = '' }, true)
	end
	if nametag.Chestplate then
		nametag.Chestplate.Image = chestImage
	end
	if nametag.Boots then
		nametag.Boots.Image = ctx.bedwars.getIcon(armor[6] or { itemType = '' }, true)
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
		if Reference[ent] then
			Removed.Normal(ent)
		end
		for oldEnt in Reference do
			if
				oldEnt ~= ent
				and (not oldEnt.Character or not oldEnt.Character.Parent or (oldEnt.Player and ent.Player and oldEnt.Player == ent.Player))
			then
				Removed.Normal(oldEnt)
			end
		end
		if not shouldShow(ent) then
			return
		end

		Strings[ent] = getBaseName(ent)

		if Health.Enabled then
			Strings[ent] = Strings[ent] .. ' ' .. healthRich(ent)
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
				local vkRoman = { 'I', 'II', 'III', 'IV', 'V' }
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
					if not KitTracker.Enabled then
						ktLabel.Text = ''
						return
					end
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
						local count = (char and char:GetAttribute('BlockKickerKit_BlockCount'))
							or ent.Player:GetAttribute('BlockKickerKit_BlockCount')
							or 0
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
						local tier = ent.Player:GetAttribute('Summoner_ClawLevel') or 0
						if not tier or tier == 0 then
							ktLabel.Text = ''
							return
						end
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
							if not kitTrackerConnections[ent] then
								kitTrackerConnections[ent] = {}
							end
							task.spawn(function()
								table.insert(
									kitTrackerConnections[ent],
									ctx.bedwars.Client:Get('Airbender_UseTornadoFromServer'):Connect(function(p12)
										if not KitTracker.Enabled then
											ktLabel.Text = ''
											return
										end
										if p12.tornadoData.owner == ent.Player then
											ktLabel.Text = '【 🌪️ 】'
										end
									end)
								)
								table.insert(
									kitTrackerConnections[ent],
									ctx.bedwars.Client:Get('Airbender_EndTornadoFromServer'):Connect(function(p13)
										if not KitTracker.Enabled then
											ktLabel.Text = ''
											return
										end
										if p13.tornadoData.owner == ent.Player then
											ktLabel.Text = ''
										end
									end)
								)
							end)
						end
					elseif playerKit == 'hatter' then
						ktLabel.Text = ''
						ktLabel.TextColor3 = Color3.fromRGB(45, 15, 80)
						if not ktEventsBound then
							ktEventsBound = true
							if not kitTrackerConnections[ent] then
								kitTrackerConnections[ent] = {}
							end
							task.spawn(function()
								if vape.ThreadFix then
									setthreadidentity(8)
								end
								table.insert(
									kitTrackerConnections[ent],
									ctx.bedwars.Client:OnEvent('HatterUseTeleport', function(p14)
										if vape.ThreadFix then
											setthreadidentity(8)
										end
										if not KitTracker.Enabled then
											ktLabel.Text = ''
											return
										end
										local dtc = p14.arriveTime - workspace:GetServerTimeNow() + 0.05
										if p14.hatterPlayer == ent.Player then
											ktLabel.Text = '【 🎩 】'
											task.wait(dtc)
											if vape.ThreadFix then
												setthreadidentity(8)
											end
											ktLabel.Text = ''
										else
											ktLabel.Text = ''
										end
									end)
								)
							end)
						end
					elseif playerKit == 'black_market_trader' then
						ktLabel.Text = ''
						ktLabel.TextColor3 = Color3.fromRGB(30, 10, 60)
						if not ktEventsBound then
							ktEventsBound = true
							if not kitTrackerConnections[ent] then
								kitTrackerConnections[ent] = {}
							end
							task.spawn(function()
								table.insert(
									kitTrackerConnections[ent],
									ctx.bedwars.Client:Get('BlackMarketPlaceShop'):Connect(function(p15)
										if not KitTracker.Enabled then
											ktLabel.Text = ''
											return
										end
										if p15.shopOwnerUserId == ent.Player.UserId then
											ktLabel.Text = '【 🏪 】'
										end
									end)
								)
								local worldFolder = getWorldFolder()
								if not worldFolder then
									return
								end
								local blocks = worldFolder:WaitForChild('Blocks', math.huge)
								table.insert(
									kitTrackerConnections[ent],
									blocks.ChildAdded:Connect(function(obj)
										if obj.Name == 'black_market_shop' and obj:GetAttribute('PlacedByUserId') == ent.Player.UserId then
											addShopBillboard(obj, ent, 'shadow_coin')
										end
									end)
								)
							end)
						end
					elseif playerKit == 'wizard' then
						ktLabel.TextColor3 = Color3.fromRGB(100, 70, 220)
						local tier = getStaffTier(ent.Player, 'wizard_staff')
						if not tier or tier < 0 then
							ktLabel.Text = ''
							return
						end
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
							if not kitTrackerConnections[ent] then
								kitTrackerConnections[ent] = {}
							end
							task.spawn(function()
								if vape.ThreadFix then
									setthreadidentity(8)
								end
								table.insert(
									kitTrackerConnections[ent],
									ctx.bedwars.Client:OnEvent('ValidatedMimicBlock', function(p14)
										if not KitTracker.Enabled then
											ktLabel.Text = ''
											return
										end
										if vape.ThreadFix then
											setthreadidentity(8)
										end
										if p14.player == ent.Player then
											ktLabel.Text = '【 👔 】'
										else
											ktLabel.Text = ''
										end
									end)
								)
								local val = workspace:FindFirstChild('DisguisedPlayerBlock_' .. ent.Player.UserId) ~= nil
								if val then
									ktLabel.Text = '【 👔 】'
								end
							end)
						end
					elseif playerKit == 'disruptor' then
						ktLabel.TextColor3 = Color3.fromRGB(40, 180, 140)
						if not ktEventsBound then
							ktEventsBound = true
							if not kitTrackerConnections[ent] then
								kitTrackerConnections[ent] = {}
							end
							task.spawn(function()
								local worldFolder = getWorldFolder()
								if not worldFolder then
									return
								end
								local blocks = worldFolder:WaitForChild('Blocks', math.huge)
								table.insert(
									kitTrackerConnections[ent],
									blocks.ChildAdded:Connect(function(obj)
										if obj.Name == 'satellite_dish' and obj:GetAttribute('PlacedByUserId') == ent.Player.UserId then
											addShopBillboard(obj, ent, 'satellite_dish')
										end
									end)
								)
							end)
						end
						ktLabel.Text = '【 '
							.. (ent.Player:GetAttribute('DisruptorTarget') and ent.Player:GetAttribute('DisruptorTarget') .. ' Team' or 'Unknown Team')
							.. ' 】'
					elseif playerKit == 'winter_lady' then
						ktLabel.TextColor3 = Color3.fromRGB(200, 225, 255)
						local tier = getStaffTier(ent.Player, 'frost_staff')
						if not tier or tier < 0 then
							ktLabel.Text = ''
							return
						end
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
					if not kitTrackerConnections[ent] then
						kitTrackerConnections[ent] = {}
					end
					table.insert(
						kitTrackerConnections[ent],
						ent.Character.AttributeChanged:Connect(function(attr)
							if attr == 'BlockKickerKit_BlockCount' or attr == 'StatusEffect_powdered_stacks' then
								updateKtLabel()
							end
						end)
					)
					table.insert(
						kitTrackerConnections[ent],
						ent.Player.AttributeChanged:Connect(function(attr)
							if
								attr == 'DisruptorTarget'
								or attr == 'DisruptorActivation'
								or attr == 'AeryStacks'
								or attr == 'VoidKnightTier'
								or attr == 'PaladinStartTime'
								or attr == 'Summoner_ClawLevel'
								or attr == 'Grit'
							then
								updateKtLabel()
							end
						end)
					)
					table.insert(
						kitTrackerConnections[ent],
						ent.Character.ChildAdded:Connect(function(child)
							if child.Name == 'elk' or string.find(child.Name, 'wizard_staff') or string.find(child.Name, 'frost_staff') then
								updateKtLabel()
							end
						end)
					)
					table.insert(
						kitTrackerConnections[ent],
						ent.Character.ChildRemoved:Connect(function(child)
							if
								child
								and (
									child.Name == 'elk'
									or string.find(child.Name, 'wizard_staff')
									or string.find(child.Name, 'frost_staff')
								)
							then
								updateKtLabel()
							end
						end)
					)
					table.insert(
						kitTrackerConnections[ent],
						workspace.ChildAdded:Connect(function(child)
							if child and child.Name:sub(1, 20) == 'DisguisedPlayerBlock' then
								updateKtLabel()
							end
						end)
					)
					table.insert(
						kitTrackerConnections[ent],
						workspace.ChildRemoved:Connect(function(child)
							if child and child.Name:sub(1, 20) == 'DisguisedPlayerBlock' then
								updateKtLabel()
							end
						end)
					)
				end
				if not kitTrackerConnections[ent] then
					kitTrackerConnections[ent] = {}
				end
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
				if not (NameTags.Enabled and Loot.Enabled and nametag and nametag.Parent and ent.Player) then
					return
				end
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
							ic.Image = ctx.bedwars.getIcon({ itemType = nm }, true)
							if ic.Amt then
								ic.Amt.Text = tostring(c)
							end
						else
							ic.Image = ''
							if ic.Amt then
								ic.Amt.Text = ''
							end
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
				if not ent.Player then
					return
				end
				if not (NameTags.Enabled and Equipment.Enabled and nametag and nametag.Parent) then
					return
				end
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
				kitIcon.Image = kitImage or kitImageIds['none']
				kitCache[ent] = kitImage or kitImageIds['none']
			else
				kitIcon.Image = kitImageIds['none']
				kitCache[ent] = kitImageIds['none']
			end
		end

		if DeviceIcon and DeviceIcon.Enabled and ent.Player then
			local function getPlayerDevice(plr)
				local val = tostring(plr:GetAttribute('UserInputType') or 'Unknown'):upper()
				if val == 'MOBILE' then
					return 'Mobile'
				elseif val == 'GAMEPAD' or val == 'CONTROLLER' then
					return 'Controller'
				else
					return 'PC'
				end
			end
			local deviceType = getPlayerDevice(ent.Player)
			if deviceType then
				local deviceEmoji = { Mobile = '📱', PC = '🖥', Controller = '🎮', Unknown = '❔' }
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
				if not NameTags.Enabled then
					return
				end
				if vape.ThreadFix then
					setthreadidentity(8)
				end
				local plr = playersService:GetPlayerFromCharacter(ent.Character)
				if not plr then
					return
				end
				if not rankIcon or not rankIcon.Parent then
					return
				end

				local ok, success, data = pcall(function()
					return ctx.bedwars.Client:Get(remotes.Ranks):CallServerAsync({ plr.UserId }):await()
				end)

				if vape.ThreadFix then
					setthreadidentity(8)
				end

				if ok and success and type(data) == 'table' then
					local division = data[1] and data[1].rankDivision
					if division and ctx.bedwars.RankMeta and ctx.bedwars.RankMeta[division] then
						if rankIcon and rankIcon.Parent then
							rankIcon.Image = ctx.bedwars.RankMeta[division].image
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
			gloopIcon.Image = ctx.bedwars.getIcon({ itemType = 'glue_projectile' }, true)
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
			if gloopConnections[ent] then
				gloopConnections[ent]:Disconnect()
			end
			gloopConnections[ent] = ent.Character.AttributeChanged:Connect(function(attr)
				if attr ~= 'GlueSlow' then
					return
				end
				local val = ent.Character:GetAttribute('GlueSlow')
				if val ~= nil and val ~= 0 then
					gloopIcon.Visible = true
					if gloopTimer then
						task.cancel(gloopTimer)
					end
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
			if enchantConnections[ent] then
				enchantConnections[ent]:Disconnect()
			end
			enchantConnections[ent] = ent.Character.AttributeChanged:Connect(function(attr)
				if attr:sub(1, 13) ~= 'StatusEffect_' then
					return
				end
				local val = ent.Character:GetAttribute(attr)
				if type(val) ~= 'number' then
					return
				end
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
		if not shouldShow(ent) then
			return
		end
		if Reference[ent] then
			return
		end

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
		if Health.Enabled then
			built = built .. ' ' .. healthPlain(ent)
		end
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

		Reference[ent] = { Text = text, BG = bg }
		charCache[ent] = ent.Character
	end,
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
					pcall(function()
						c:Disconnect()
					end)
				end
				kitTrackerConnections[ent] = nil
			end
			if billboardCache[ent] then
				for _, b in ipairs(billboardCache[ent]) do
					pcall(function()
						b:Destroy()
					end)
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
					pcall(function()
						b:Destroy()
					end)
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
	end,
}

local Updated = {
	Normal = function(ent)
		local nametag = Reference[ent]
		if not nametag then
			return
		end

		local now = tick()
		if lastUpdate[ent] and (now - lastUpdate[ent]) < 0.2 then
			return
		end
		lastUpdate[ent] = now

		Sizes[ent] = nil
		Strings[ent] = getBaseName(ent)

		if Health.Enabled then
			Strings[ent] = Strings[ent] .. ' ' .. healthRich(ent)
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
			if vape.ThreadFix then
				setthreadidentity(8)
			end
			Sizes[ent] = nil
			Strings[ent] = getBaseName(ent)

			if Health.Enabled then
				Strings[ent] = Strings[ent] .. ' ' .. healthPlain(ent)
				nametag.Text.Color = getHealthColor(ent)
			end

			if Distance.Enabled then
				Strings[ent] = '[%s] ' .. Strings[ent]
				nametag.Text.Text = entitylib.isAlive
						and string_format(
							Strings[ent],
							math_floor((entitylib.character.RootPart.Position - ent.RootPart.Position).Magnitude)
						)
					or Strings[ent]
			else
				nametag.Text.Text = Strings[ent]
			end

			if ShowKits.Enabled and ent.Player then
				local kit = ent.Player:GetAttribute('PlayingAsKits')
				if kit then
					local kitName = kit:gsub('_', ' '):gsub('^%l', string.upper)
					nametag.Text.Text = nametag.Text.Text .. ' (' .. kitName .. ')'
				end
			end

			nametag.BG.Size = vector2new(nametag.Text.TextBounds.X + 8, nametag.Text.TextBounds.Y + 7)
			if not Health.Enabled then
				nametag.Text.Color = getTeamColor(ent) or color3fromHSV(Color.Hue, Color.Sat, Color.Value)
			end
		end
	end,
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
	end,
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
			if not nametag.Visible or not headVis then
				continue
			end
			nametag.Position = udim2fromOffset(headPos.X, headPos.Y)

			if Health.Enabled and (frameCounter % 2 == 0) then
				local hp = healthRich(ent)
				if healthCache[ent] ~= hp then
					healthCache[ent] = hp
					local baseName = getBaseName(ent)
					Strings[ent] = baseName .. ' ' .. hp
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
									ic.Image = ctx.bedwars.getIcon({ itemType = nm }, true)
									if ic.Amt then
										ic.Amt.Text = tostring(c)
									end
								else
									ic.Image = ''
									if ic.Amt then
										ic.Amt.Text = ''
									end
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
						local want = potionActive(char, def) and ctx.bedwars.getIcon({ itemType = def.item }, true) or ''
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
					local meta = ctx.bedwars.BedwarsKitMeta and kit and ctx.bedwars.BedwarsKitMeta[kit]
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
						if child:IsA('GuiObject') then
							child.Visible = false
						end
					end
				end
				continue
			end
			if nametag:GetAttribute('DeadHidden') then
				nametag:SetAttribute('DeadHidden', nil)
				for _, child in nametag:GetChildren() do
					if child:IsA('GuiObject') then
						child.Visible = true
					end
				end
			end
			if DistanceCheck.Enabled then
				local distance = entitylib.isAlive and (entitylib.character.RootPart.Position - ent.RootPart.Position).Magnitude
					or math_huge
				if distance < DistanceLimit.ValueMin or distance > DistanceLimit.ValueMax then
					nametag.Text.Visible = false
					nametag.BG.Visible = false
					continue
				end
			end

			local headPos, headVis = gameCamera:WorldToViewportPoint(ent.RootPart.Position + vector3new(0, ent.HipHeight + 1, 0))
			nametag.Text.Visible = headVis
			nametag.BG.Visible = headVis
			if not headVis then
				continue
			end
			if skipFrame then
				continue
			end

			if Health.Enabled then
				nametag.Text.Color = getHealthColor(ent)
				local hp = healthPlain(ent)
				if healthCache[ent] ~= hp then
					healthCache[ent] = hp
					local baseName = getBaseName(ent)
					local built = baseName .. ' ' .. hp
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
	end,
}

NameTags = vape.Categories.Render:CreateModule({
	Name = 'NameTags',
	Function = function(callback)
		loopId += 1
		local myLoop = loopId
		if callback then
			methodused = StreamProof.Enabled and 'Drawing' or 'Normal'
			frameCounter = 0

			if Removed[methodused] then
				NameTags:Clean(entitylib.Events.EntityRemoved:Connect(Removed[methodused]))
			end

			if Added[methodused] then
				for _, v in entitylib.List do
					if Reference[v] then
						Removed[methodused](v)
					end
					pcall(Added[methodused], v)
				end
				task.spawn(function()
					task.wait(1)
					if not NameTags.Enabled then
						return
					end
					for _, v in entitylib.List do
						if Reference[v] then
							Removed[methodused](v)
						end
						pcall(Added[methodused], v)
					end
				end)
				NameTags:Clean(entitylib.Events.EntityAdded:Connect(function(ent)
					task.spawn(function()
						task.wait(0.5)
						if not NameTags.Enabled then
							return
						end
						if not ent.Character or not ent.Character.Parent then
							if Reference[ent] then
								Removed[methodused](ent)
							end
							return
						end
						if Reference[ent] then
							Removed[methodused](ent)
						end
						pcall(Added[methodused], ent)
					end)
				end))
				NameTags:Clean(playersService.PlayerAdded:Connect(function(p)
					NameTags:Clean(p.CharacterAdded:Connect(function()
						task.delay(0.3, function()
							if not NameTags.Enabled then
								return
							end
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
					while NameTags.Enabled and myLoop == loopId do
						task.wait(0.5)
						if not NameTags.Enabled then
							break
						end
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
					pcall(function()
						b:Destroy()
					end)
				end
			end
			billboardCache = {}
		end
	end,
	Tooltip = 'renders nametags on entities through walls.',
})

local function restart()
	if NameTags.Enabled then
		NameTags:Toggle()
		NameTags:Toggle()
	end
end

Targets = NameTags:CreateTargets({
	Players = true,
	Function = restart,
})

FontOption = NameTags:CreateFont({
	Name = 'Font',
	Blacklist = 'Arial',
	Function = restart,
})

Color = NameTags:CreateColorSlider({
	Name = 'Player Color',
	Function = function(hue, sat, val)
		if NameTags.Enabled and ColorFunc[methodused] then
			ColorFunc[methodused](hue, sat, val)
		end
	end,
})

Scale = NameTags:CreateSlider({
	Name = 'Scale',
	Function = restart,
	Default = 1,
	Min = 0.1,
	Max = 1.5,
	Decimal = 10,
})

Background = NameTags:CreateSlider({
	Name = 'Transparency',
	Function = restart,
	Default = 0.5,
	Min = 0,
	Max = 1,
	Decimal = 10,
})

Health = NameTags:CreateToggle({
	Name = 'Health',
	Function = function(callback)
		HealthColorToggle.Object.Visible = callback
		HealthColorFull.Object.Visible = callback and HealthColorToggle.Enabled
		HealthColorMid.Object.Visible = callback and HealthColorToggle.Enabled
		HealthColorLow.Object.Visible = callback and HealthColorToggle.Enabled
		restart()
	end,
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
	end,
})

HealthColorFull = NameTags:CreateColorSlider({
	Name = 'Full HP Color',
	Darker = true,
	Visible = false,
	DefaultHue = 0.4,
	DefaultSat = 0.89,
	DefaultValue = 0.75,
	Function = restart,
})

HealthColorMid = NameTags:CreateColorSlider({
	Name = 'Mid HP Color',
	Darker = true,
	Visible = false,
	DefaultHue = 0.15,
	DefaultSat = 0.89,
	DefaultValue = 0.75,
	Function = restart,
})

HealthColorLow = NameTags:CreateColorSlider({
	Name = 'Low HP Color',
	Darker = true,
	Visible = false,
	DefaultHue = 0,
	DefaultSat = 0.89,
	DefaultValue = 0.75,
	Function = restart,
})

Distance = NameTags:CreateToggle({
	Name = 'Distance',
	Function = restart,
})

Loot = NameTags:CreateToggle({
	Name = 'Loot',
	Tooltip = 'shows how much iron/diamond/emerald they got',
	Function = restart,
})
Potions = NameTags:CreateToggle({
	Name = 'Potions',
	Tooltip = 'shows if they popped serpent, fury, invis, jump or speed pie',
	Function = restart,
})
Equipment = NameTags:CreateToggle({
	Name = 'Equipment',
	Function = restart,
})

ShowKits = NameTags:CreateToggle({
	Name = 'Show Kits',
	Function = restart,
})

KitTracker = NameTags:CreateToggle({
	Name = 'Kit Tracker',
	Tooltip = 'shows stats for certain kits on a player',
	Function = restart,
})

Rank = NameTags:CreateToggle({
	Name = 'Rank',
	Function = restart,
})

DeviceIcon = NameTags:CreateToggle({
	Name = 'Device Icon',
	Tooltip = 'shows what device the player is using',
	Function = restart,
})

GloopIndicator = NameTags:CreateToggle({
	Name = 'Gloop',
	Default = true,
	Tooltip = 'shows when a player is glooped and not glooped anymore',
	Function = restart,
})

Enchant = NameTags:CreateToggle({
	Name = 'Enchant',
	Tooltip = 'shows the player current enchant',
	Default = true,
	Function = restart,
})

DisplayName = NameTags:CreateToggle({
	Name = 'Use Displayname',
	Function = restart,
	Default = true,
})

Teammates = NameTags:CreateToggle({
	Name = 'Priority Only',
	Function = restart,
	Default = true,
})

StreamProof = NameTags:CreateToggle({
	Name = 'Stream Proof',
	Default = false,
	Tooltip = 'uses drawing api so its stream proof if u record within roblox (text only, no icons)',
	Function = restart,
})

Boss = NameTags:CreateToggle({
	Name = 'Boss',
	Tooltip = 'nametags for titan and bhaa (really good if u use health too!!)',
	Function = restart,
})

DistanceCheck = NameTags:CreateToggle({
	Name = 'Distance Check',
	Function = function(callback)
		DistanceLimit.Object.Visible = callback
	end,
})

DistanceLimit = NameTags:CreateTwoSlider({
	Name = 'Player Distance',
	Min = 0,
	Max = 256,
	DefaultMin = 0,
	DefaultMax = 64,
	Darker = true,
	Visible = false,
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
