local ctx = ...
local applySkinSounds = ctx.applySkinSounds
local getItemSkinMeta = ctx.getItemSkinMeta
local getLocalKits = ctx.getLocalKits
local lplr = ctx.lplr
local replicatedStorage = ctx.replicatedStorage
local runService = ctx.runService
local store = ctx.store
local vape = ctx.vape
local vapeEvents = ctx.vapeEvents
local SkinChanger
local KitDropdown
local TypeDropdown
local Options = {}
local skins = {}
local families = {}
local groups = {}
local order = {}
local names = {}
local familyCategory = {}
local sounds = {}
local added = setmetatable({}, { __mode = 'k' })
local watching
local lasthand
local queued
local tiers = { leather = true, chainmail = true, wood = true, stone = true, gold = true, iron = true, diamond = true, emerald = true }
local categories = { 'swords', 'projectiles', 'tools', 'misc' }

local ItemSkinType = {}
pcall(function()
	ItemSkinType = require(replicatedStorage.TS.games.bedwars['item-skin']['item-skin-types']).ItemSkinType
end)

local viewmodelCtrl
local KitSkinCtrl
pcall(function()
	local knit = require(replicatedStorage.rbxts_include.node_modules['@easy-games'].knit.src).KnitClient
	viewmodelCtrl = knit.Controllers.InventoryViewmodelController
	KitSkinCtrl = knit.Controllers.KitSkinController
end)

local RESKIN_NAME = 'LOCAL_ITEM_RESKIN'
local state = {
	itemSkin = 'none',
	skinType = 'nightmare',
}
local TIER_LIST = { 'gold', 'platinum', 'diamond', 'emerald', 'nightmare' }

local ARCHER_BOW_ROT = CFrame.new(0, 0, 0) * CFrame.Angles(0, -52, math.rad(90))
local ARCHER_CROSSBOW_ROT = CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(0), math.rad(80), math.rad(0))
local ARCHER_HEADHUNTER_ROT = CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(0), 0)
local STAFF_ROT = CFrame.Angles(0, math.rad(90), 0)
local VIC_ROT = CFrame.new(0, -1.9, 0) * CFrame.Angles(0, math.rad(360), 0)
local TRIDENT_ROT = CFrame.new(0, 0.5, 0.05) * CFrame.Angles(0, math.rad(180), 0)
local LYLA_BOW_ROT = CFrame.new(0, 0, 0) * CFrame.Angles(30, -30, 183.56)
local LYLA_CROSSBOW_ROT = CFrame.Angles(math.rad(0), math.rad(180), math.rad(0))
local LYLA_HEADHUNTER_ROT = CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(0), 0)
local CANNON_HAND_SCALE = 0.34
local CANNON_PLACED_OFFSET = CFrame.new(0, -1.0, 0)
local CANNON_TOOL_NAME = 'cannon'

local CANNON_SKIN_NAMES = {
	['victorious cannon'] = {
		gold = 'cannon_gold_victorious',
		platinum = 'cannon_platinum_victorious',
		diamond = 'cannon_diamond_victorious',
		emerald = 'cannon_emerald_victorious',
		nightmare = 'cannon_nightmare_victorious',
	},
}
local CANNON_SOUND_NAMES = {
	gold = 'CANNON_FIRE_VICTORIOUS_NIGHTMARE',
	platinum = 'CANNON_FIRE_VICTORIOUS_NIGHTMARE',
	diamond = 'CANNON_FIRE_VICTORIOUS_DIAMOND',
	emerald = 'CANNON_FIRE_VICTORIOUS_EMERALD',
	nightmare = 'CANNON_FIRE_VICTORIOUS_NIGHTMARE',
}

local SKIN_OFFSETS = {}
for _, t in TIER_LIST do
	SKIN_OFFSETS[t .. '_victorious_flower_bow'] = LYLA_BOW_ROT
	SKIN_OFFSETS[t .. '_victorious_flower_crossbow'] = LYLA_CROSSBOW_ROT
	SKIN_OFFSETS[t .. '_victorious_flower_headhunter'] = LYLA_HEADHUNTER_ROT
	SKIN_OFFSETS['tactical_headhunter_victorious_' .. t] = ARCHER_HEADHUNTER_ROT
	SKIN_OFFSETS['wood_bow_victorious_' .. t] = ARCHER_BOW_ROT
	SKIN_OFFSETS['tactical_crossbow_victorious_' .. t] = ARCHER_CROSSBOW_ROT
	SKIN_OFFSETS['victorious_' .. t .. '_triton'] = TRIDENT_ROT
	for _, s in { '', '_2', '_3' } do
		SKIN_OFFSETS[t .. '_victorious_wizard_staff' .. s] = STAFF_ROT
	end
end
for _, d in { 'wood', 'stone', 'iron', 'diamond', 'emerald' } do
	SKIN_OFFSETS[d .. '_dao_victorious'] = VIC_ROT
end

local KIT_SKIN_MAP = {
	['victorious lyla'] = {
		gold = 'gold_victorious_lyla',
		platinum = 'platinum_victorious_lyla',
		diamond = 'diamond_victorious_lyla',
		emerald = 'emerald_victorious_lyla',
		nightmare = 'nightmare_victorious_lyla',
	},
	['victorious archer'] = {
		gold = 'archer_victorious_gold',
		platinum = 'archer_victorious_platinum',
		diamond = 'archer_victorious_diamond',
		emerald = 'archer_victorious_emerald',
		nightmare = 'archer_victorious_nightmare',
	},
	['victorious yuzi'] = { default = 'yuzi_victorious' },
	['victorious zeno'] = {
		gold = 'gold_victorious_wizard',
		platinum = 'platinum_victorious_wizard',
		diamond = 'diamond_victorious_wizard',
		emerald = 'emerald_victorious_wizard',
		nightmare = 'nightmare_victorious_wizard',
	},
	['victorious triton'] = {
		gold = 'victorious_gold_triton',
		platinum = 'victorious_platinum_triton',
		diamond = 'victorious_diamond_triton',
		emerald = 'victorious_emerald_triton',
		nightmare = 'victorious_nightmare_triton',
	},
	['victorious cannon'] = {
		gold = 'gold_victorious_davey',
		platinum = 'platinum_victorious_davey',
		diamond = 'diamond_victorious_davey',
		emerald = 'emerald_victorious_davey',
		nightmare = 'nightmare_victorious_davey',
	},
}

local SKIN_DATA = {
	['victorious lyla'] = function(t)
		return {
			flower_bow = t .. '_victorious_flower_bow',
			flower_crossbow = t .. '_victorious_flower_crossbow',
			flower_headhunter = t .. '_victorious_flower_headhunter',
		}
	end,
	['victorious archer'] = function(t)
		return {
			wood_bow = 'wood_bow_victorious_' .. t,
			tactical_crossbow = 'tactical_crossbow_victorious_' .. t,
			tactical_headhunter = 'tactical_headhunter_victorious_' .. t,
		}
	end,
	['victorious triton'] = function(t)
		return { harpoon = 'victorious_' .. t .. '_triton' }
	end,
	['victorious yuzi'] = function()
		return {
			wood_dao = 'wood_dao_victorious',
			stone_dao = 'stone_dao_victorious',
			iron_dao = 'iron_dao_victorious',
			diamond_dao = 'diamond_dao_victorious',
			emerald_dao = 'emerald_dao_victorious',
		}
	end,
	['victorious zeno'] = function(t)
		return {
			wizard_staff = t .. '_victorious_wizard_staff',
			wizard_staff_2 = t .. '_victorious_wizard_staff_2',
			wizard_staff_3 = t .. '_victorious_wizard_staff_3',
		}
	end,
}
local TIERED_SKINS = {
	['victorious lyla'] = true,
	['victorious archer'] = true,
	['victorious zeno'] = true,
	['victorious triton'] = true,
	['victorious cannon'] = true,
}

local active = {}
local hideList = {}
local hookConns = {}
local renderConn
local oldGetKitSkin
local oldFireCannon
local oldLaunchSelf
local fireWrapper
local launchWrapper
local soundsHooked = false
local soundsHookToken = 0
local refreshVersion = 0

local function vicOn()
	return SkinChanger and SkinChanger.Enabled and state.itemSkin ~= 'none'
end

local function isBlockItem(itemType)
	if not itemType then
		return false
	end
	local meta = ctx.bedwars.ItemMeta[itemType]
	return meta ~= nil and meta.block ~= nil
end

local function normalizeName(s)
	return s:lower():gsub('[_%s%-]', '')
end

local function isCannonSkin()
	return CANNON_SKIN_NAMES[state.itemSkin] ~= nil
end

local function getCannonSkinName()
	local tbl = CANNON_SKIN_NAMES[state.itemSkin]
	if not tbl then
		return nil
	end
	return tbl[state.skinType] or tbl.default
end

local function getCurrentMappings()
	local fn = SKIN_DATA[state.itemSkin]
	if not fn then
		return {}
	end
	local ok, res = pcall(fn, state.skinType)
	if ok and type(res) == 'table' then
		return res
	end
	return {}
end

local function getKitSkinValue()
	local m = KIT_SKIN_MAP[state.itemSkin]
	if not m then
		return nil
	end
	return m[state.skinType] or m.default
end

local function itemsFolder()
	return replicatedStorage:FindFirstChild('Items')
end

local function blocksFolder()
	local assets = replicatedStorage:FindFirstChild('Assets')
	return assets and assets:FindFirstChild('Blocks')
end

local function firstBasePart(root)
	if root:IsA('BasePart') then
		return root
	end
	for _, d in root:GetDescendants() do
		if d:IsA('BasePart') then
			return d
		end
	end
	return nil
end

local function setNoCollide(model)
	local function strip(p)
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.Anchored = false
	end
	if model:IsA('BasePart') then
		strip(model)
	end
	for _, d in model:GetDescendants() do
		if d:IsA('BasePart') then
			strip(d)
		end
	end
end

local function weldAllTo(anchor, container)
	for _, d in container:GetDescendants() do
		if d:IsA('BasePart') and d ~= anchor then
			local wc = Instance.new('WeldConstraint')
			wc.Part0 = anchor
			wc.Part1 = d
			wc.Parent = anchor
		end
	end
end

local function getRigScale(root)
	local node = root
	local hum
	for _ = 1, 6 do
		if not node or node == workspace then
			break
		end
		hum = node:FindFirstChildOfClass('Humanoid')
		if hum then
			break
		end
		node = node.Parent
	end
	if not hum then
		return 1
	end
	local total = 0
	local count = 0
	for _, name in { 'BodyHeightScale', 'BodyWidthScale', 'BodyDepthScale' } do
		local v = hum:FindFirstChild(name)
		if v and v:IsA('NumberValue') and v.Value > 0 then
			total = total + v.Value
			count = count + 1
		end
	end
	if count == 0 then
		return 1
	end
	return math.clamp(total / count, 0.3, 3)
end

local function startRenderLoop()
	if renderConn then
		return
	end
	renderConn = runService.RenderStepped:Connect(function()
		for i = #hideList, 1, -1 do
			local p = hideList[i]
			if p and p.Parent then
				p.LocalTransparencyModifier = 1
			else
				table.remove(hideList, i)
			end
		end
	end)
end

local function stopRenderLoop()
	if renderConn then
		pcall(function()
			renderConn:Disconnect()
		end)
		renderConn = nil
	end
end

local function hideDescendant(entry, d)
	if d:IsA('BasePart') then
		entry.parts[#entry.parts + 1] = { d, d.Transparency }
		d.Transparency = 1
		d.LocalTransparencyModifier = 1
		hideList[#hideList + 1] = d
	elseif d:IsA('Decal') or d:IsA('Texture') then
		entry.decals[#entry.decals + 1] = { d, d.Transparency }
		d.Transparency = 1
	end
end

local function hideOriginal(entry, root)
	for _, d in root:GetDescendants() do
		if not d:IsDescendantOf(entry.clone) then
			hideDescendant(entry, d)
		end
	end
end

local function detach(root)
	local entry = active[root]
	if not entry then
		return
	end
	active[root] = nil
	for _, c in entry.conns do
		pcall(function()
			c:Disconnect()
		end)
	end
	if entry.clone then
		pcall(function()
			entry.clone:Destroy()
		end)
	end
	for _, rec in entry.parts do
		local p = rec[1]
		local idx = table.find(hideList, p)
		if idx then
			table.remove(hideList, idx)
		end
		pcall(function()
			if p.Parent then
				p.Transparency = rec[2]
				p.LocalTransparencyModifier = 0
			end
		end)
	end
	for _, rec in entry.decals do
		local d = rec[1]
		pcall(function()
			if d.Parent then
				d.Transparency = rec[2]
			end
		end)
	end
end

local function detachAll()
	for root in active do
		detach(root)
	end
	table.clear(active)
	table.clear(hideList)
end

local function attachReskin(root, skinName, source, opts)
	if not root or not root.Parent then
		return
	end
	if active[root] or not source then
		return
	end
	opts = opts or {}

	local origHandle = root:FindFirstChild('Handle')
	if not (origHandle and origHandle:IsA('BasePart')) then
		origHandle = firstBasePart(root)
	end
	if not origHandle then
		return
	end

	local clone = source:Clone()
	clone.Name = RESKIN_NAME
	for _, d in clone:GetDescendants() do
		if d:IsA('LuaSourceContainer') then
			pcall(function()
				d:Destroy()
			end)
		end
	end
	setNoCollide(clone)

	local anchor
	local alignByPivot = false
	if clone:IsA('BasePart') then
		anchor = clone
	else
		local handle = clone:FindFirstChild('Handle')
		if handle and handle:IsA('BasePart') then
			anchor = handle
		else
			alignByPivot = true
			anchor = clone:IsA('Model') and clone.PrimaryPart or nil
			anchor = anchor or firstBasePart(clone)
		end
	end
	if not anchor then
		pcall(function()
			clone:Destroy()
		end)
		return
	end
	if clone:IsA('Model') and not clone.PrimaryPart then
		pcall(function()
			clone.PrimaryPart = anchor
		end)
	end

	local scale = (opts.scale or 1) * getRigScale(root)
	if clone:IsA('Model') and math.abs(scale - 1) > 0.001 then
		pcall(function()
			clone:ScaleTo(scale)
		end)
	end

	local entry = { clone = clone, parts = {}, decals = {}, conns = {} }
	active[root] = entry
	clone.Parent = root

	local offset = (SKIN_OFFSETS[skinName] or CFrame.identity) * (opts.offset or CFrame.identity)
	local target = origHandle.CFrame * offset
	pcall(function()
		if not clone:IsA('Model') then
			anchor.CFrame = target
		elseif alignByPivot then
			clone:PivotTo(target)
		else
			clone:PivotTo(target * anchor.CFrame:ToObjectSpace(clone:GetPivot()))
		end
	end)

	weldAllTo(anchor, clone)

	local weld = Instance.new('WeldConstraint')
	weld.Part0 = origHandle
	weld.Part1 = anchor
	weld.Parent = anchor

	hideOriginal(entry, root)
	startRenderLoop()

	entry.conns[#entry.conns + 1] = root.DescendantAdded:Connect(function(d)
		if entry.clone and entry.clone.Parent and d:IsDescendantOf(entry.clone) then
			return
		end
		hideDescendant(entry, d)
	end)
	entry.conns[#entry.conns + 1] = root.AncestryChanged:Connect(function(_, parent)
		if not parent then
			detach(root)
		end
	end)
end

local function track(conn)
	hookConns[#hookConns + 1] = conn
	return conn
end

local function clearHooks()
	for _, c in hookConns do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(hookConns)
end

local function deferCall(fn, ...)
	local args = table.pack(...)
	task.spawn(function()
		task.wait()
		fn(table.unpack(args, 1, args.n))
	end)
end

local function skinNameForChild(childName)
	local mappings = getCurrentMappings()
	local skinName = mappings[childName:lower()]
	if not skinName then
		local norm = normalizeName(childName)
		for k, v in mappings do
			if normalizeName(k) == norm then
				skinName = v
				break
			end
		end
	end
	return skinName
end

local function applyItem(child)
	if not vicOn() then
		return
	end
	if isCannonSkin() or not child or not child.Parent then
		return
	end
	if isBlockItem(child.Name) then
		return
	end
	local skinName = skinNameForChild(child.Name)
	if not skinName then
		return
	end
	local folder = itemsFolder()
	if not folder then
		return
	end
	attachReskin(child, skinName, folder:FindFirstChild(skinName))
end

local function applyCannon(child, placed)
	if not vicOn() then
		return
	end
	if not isCannonSkin() or not child or not child.Parent then
		return
	end
	if child.Name ~= CANNON_TOOL_NAME then
		return
	end
	local skinName = getCannonSkinName()
	if not skinName then
		return
	end
	local folder = blocksFolder()
	if not folder then
		return
	end
	attachReskin(child, skinName, folder:FindFirstChild(skinName), {
		offset = placed and CANNON_PLACED_OFFSET or CFrame.identity,
		scale = placed and 1 or CANNON_HAND_SCALE,
	})
end

local function applyProjectile(inst)
	if not vicOn() then
		return
	end
	if isCannonSkin() or not inst or not inst.Parent then
		return
	end
	if not inst:IsA('Model') or inst.Name ~= 'harpoon_projectile' then
		return
	end
	local shooter = inst:GetAttribute('ProjectileShooter')
	if not shooter or tostring(shooter) ~= tostring(lplr.UserId) then
		return
	end
	local skinName = getCurrentMappings().harpoon
	if not skinName then
		return
	end
	local folder = itemsFolder()
	if not folder then
		return
	end
	attachReskin(inst, skinName, folder:FindFirstChild(skinName))
end

local function hookItemContainer(container)
	if not container then
		return
	end
	for _, child in container:GetChildren() do
		deferCall(applyItem, child)
	end
	track(container.ChildAdded:Connect(function(child)
		deferCall(applyItem, child)
	end))
end

local function hookCannonContainer(container, placed)
	if not container then
		return
	end
	for _, child in container:GetChildren() do
		deferCall(applyCannon, child, placed)
	end
	track(container.ChildAdded:Connect(function(child)
		deferCall(applyCannon, child, placed)
	end))
end

local function hookViewmodel(vm)
	if not vm then
		return
	end
	if isCannonSkin() then
		hookCannonContainer(vm, false)
	else
		hookItemContainer(vm)
	end
end

local function hookCamera(cam)
	if not cam then
		return
	end
	local vm = cam:FindFirstChild('Viewmodel')
	if vm then
		hookViewmodel(vm)
	end
	track(cam.ChildAdded:Connect(function(child)
		if child.Name == 'Viewmodel' then
			deferCall(hookViewmodel, child)
		end
	end))
end

local function hookWorldCannons()
	local map = workspace:FindFirstChild('Map')
	if not map then
		return
	end
	local worlds = map:FindFirstChild('Worlds')
	if not worlds then
		return
	end
	local function hookWorld(world)
		local blocks = world:FindFirstChild('Blocks')
		if blocks then
			hookCannonContainer(blocks, true)
		end
	end
	for _, world in worlds:GetChildren() do
		hookWorld(world)
	end
	track(worlds.ChildAdded:Connect(function(world)
		deferCall(hookWorld, world)
	end))
end

local function hookProjectiles()
	track(workspace.DescendantAdded:Connect(function(inst)
		if inst.Name == 'harpoon_projectile' then
			deferCall(applyProjectile, inst)
		end
	end))
end

local function applyKitSkinHook()
	if not KitSkinCtrl then
		return
	end
	local val = getKitSkinValue()
	if not val then
		return
	end
	if not oldGetKitSkin then
		oldGetKitSkin = KitSkinCtrl.getKitSkin
	end
	local base = oldGetKitSkin
	KitSkinCtrl.getKitSkin = function(self, char)
		if char == lplr.Character then
			return val
		end
		return base(self, char)
	end
end

local function removeKitSkinHook()
	if KitSkinCtrl and oldGetKitSkin then
		KitSkinCtrl.getKitSkin = oldGetKitSkin
		oldGetKitSkin = nil
	end
end

local function hookCannonSounds()
	if soundsHooked then
		return
	end
	if not (ctx.bedwars and ctx.bedwars.CannonHandController) then
		return
	end
	soundsHooked = true
	soundsHookToken += 1
	local token = soundsHookToken
	oldFireCannon = ctx.bedwars.CannonHandController.fireCannon
	oldLaunchSelf = ctx.bedwars.CannonHandController.launchSelf

	local function replaceSound()
		if token ~= soundsHookToken or not soundsHooked then
			return
		end
		pcall(function()
			local pool = workspace:FindFirstChild('SoundPool')
			if pool then
				for _, v in pool:GetChildren() do
					if v:IsA('Sound') and v.SoundId == 'rbxassetid://7121064180' then
						v:Destroy()
					end
				end
			end
			local key = CANNON_SOUND_NAMES[state.skinType] or CANNON_SOUND_NAMES.nightmare
			if ctx.bedwars.SoundManager and ctx.bedwars.SoundList and ctx.bedwars.SoundList[key] then
				ctx.bedwars.SoundManager:playSound(ctx.bedwars.SoundList[key])
			end
		end)
	end

	local fireOriginal = oldFireCannon
	local launchOriginal = oldLaunchSelf
	if fireOriginal then
		fireWrapper = function(...)
			replaceSound()
			return fireOriginal(...)
		end
		ctx.bedwars.CannonHandController.fireCannon = fireWrapper
	end
	if launchOriginal then
		launchWrapper = function(...)
			replaceSound()
			return launchOriginal(...)
		end
		ctx.bedwars.CannonHandController.launchSelf = launchWrapper
	end
end

local function unhookCannonSounds()
	if soundsHooked and ctx.bedwars and ctx.bedwars.CannonHandController then
		local controller = ctx.bedwars.CannonHandController
		if oldFireCannon and controller.fireCannon == fireWrapper then
			controller.fireCannon = oldFireCannon
		end
		if oldLaunchSelf and controller.launchSelf == launchWrapper then
			controller.launchSelf = oldLaunchSelf
		end
	end
	oldFireCannon = nil
	oldLaunchSelf = nil
	fireWrapper = nil
	launchWrapper = nil
	soundsHooked = false
end

local function hookCharacter(char)
	if not char then
		return
	end
	local backpack = lplr:FindFirstChildOfClass('Backpack')
	if isCannonSkin() then
		hookCannonContainer(char, false)
		hookCannonContainer(backpack, false)
	else
		hookItemContainer(char)
		hookItemContainer(backpack)
	end
end

local soundItems = {}

local function applyKitSounds()
	for base, skin in getCurrentMappings() do
		applySkinSounds(base, skin)
		soundItems[base] = true
	end
end

local function clearKitSounds()
	for base in soundItems do
		applySkinSounds(base, nil)
	end
	table.clear(soundItems)
end

local function setup()
	if not vicOn() then
		return
	end
	applyKitSkinHook()
	applyKitSounds()
	hookCamera(workspace.CurrentCamera)
	track(workspace:GetPropertyChangedSignal('CurrentCamera'):Connect(function()
		if vicOn() then
			hookCamera(workspace.CurrentCamera)
		end
	end))
	if isCannonSkin() then
		hookCannonSounds()
		hookWorldCannons()
	else
		hookProjectiles()
	end
	hookCharacter(lplr.Character)
	track(lplr.CharacterAdded:Connect(function(char)
		task.spawn(function()
			task.wait(0.25)
			if not vicOn() then
				return
			end
			applyKitSkinHook()
			hookCharacter(char)
		end)
	end))
end

local function teardown()
	clearHooks()
	detachAll()
	stopRenderLoop()
	removeKitSkinHook()
	clearKitSounds()
	unhookCannonSounds()
end

local function refresh()
	if not (SkinChanger and SkinChanger.Enabled) then
		return
	end
	refreshVersion = refreshVersion + 1
	local version = refreshVersion
	teardown()
	task.defer(function()
		if version ~= refreshVersion then
			return
		end
		setup()
	end)
end

local function prettyName(text)
	return (tostring(text):gsub('_', ' '):lower())
end

local function itemCategory(itemType)
	local meta = ctx.bedwars.ItemMeta[itemType]
	if not meta then
		return 'misc'
	end
	if meta.sword then
		return 'swords'
	end
	if meta.projectileSource then
		return 'projectiles'
	end
	if meta.breakBlock then
		return 'tools'
	end
	return 'misc'
end

for _, v in ItemSkinType do
	local meta = getItemSkinMeta(v)
	local item = meta and meta.itemType and ctx.bedwars.ItemMeta[meta.itemType]
	if item and not item.block then
		local label = `_{v}_`
		for i in meta.itemType:gmatch('[^_]+') do
			label = label:gsub(`_{i}_`, '_')
		end
		label = label:gsub('^_+', ''):gsub('_+$', '')
		label = prettyName(label ~= '' and label or v)
		skins[meta.itemType] = skins[meta.itemType] or {}
		skins[meta.itemType][label] = v
	end
end

for i in skins do
	local family = i:gsub('_%d+$', '')
	local tier, base = family:match('^([^_]+)_(.+)$')
	family = tier and tiers[tier] and base or family
	if not groups[family] then
		groups[family] = {}
		table.insert(order, family)
		familyCategory[family] = itemCategory(i)
	end
	families[i] = family
	table.insert(groups[family], i)
end

for i, v in groups do
	names[i] = prettyName(#v > 1 and i or v[1])
end
table.sort(order, function(a, b)
	return names[a] < names[b]
end)

local familyKits = {}
pcall(function()
	local itemKits = {}
	for kit, meta in ctx.bedwars.BedwarsKitMeta do
		if type(meta) == 'table' and type(meta.kitItems) == 'table' then
			for _, entry in meta.kitItems do
				local itemType = type(entry) == 'table' and entry.itemType
				if type(itemType) == 'string' then
					itemKits[itemType] = itemKits[itemType] or {}
					itemKits[itemType][tostring(kit):lower()] = true
				end
			end
		end
	end
	for family, members in groups do
		local gated = true
		local allowed = {}
		for _, itemType in members do
			local owners = itemKits[itemType]
			local inShop = false
			if store.shopLoaded then
				local ok, found = pcall(ctx.bedwars.Shop.getShopItem, itemType, lplr)
				inShop = ok and found ~= nil
			end
			if not owners or inShop then
				gated = false
				break
			end
			for kit in owners do
				allowed[kit] = true
			end
		end
		if gated then
			familyKits[family] = allowed
		end
	end
end)

local function pickedSkin(itemType)
	if isBlockItem(itemType) then
		return nil
	end
	local family = SkinChanger.Enabled and families[itemType]
	if vicOn() and getCurrentMappings()[itemType] then
		return nil
	end
	local option = family and Options[family]
	local label = option and option.Value
	return label and skins[itemType] and skins[itemType][label] or nil
end

local function clearModel(accessory)
	local record = added[accessory]
	if not record then
		return
	end
	local handle = accessory:FindFirstChild('Handle')
	local template = replicatedStorage.Items:FindFirstChild(accessory.Name)
	for _, v in record.Parts do
		v:Destroy()
	end
	for _, v in handle and handle:GetChildren() or {} do
		local transparency = v:GetAttribute('SkinHidden')
		if transparency then
			v.Transparency = transparency
			v:SetAttribute('SkinHidden', nil)
		end
	end
	added[accessory] = nil
	if handle then
		if template and handle:IsA('MeshPart') and template.Handle:IsA('MeshPart') then
			handle:ApplyMesh(template.Handle)
		end
		handle.Size = record.Size
		local grip = handle:FindFirstChild('RightGripAttachment')
		if grip and record.Grip then
			grip.CFrame = record.Grip
		end
	end
end

local function applyModel(accessory)
	local model = pickedSkin(accessory.Name)
	local handle = accessory:FindFirstChild('Handle')
	local template = replicatedStorage.Items:FindFirstChild(model or '')
	if not handle or not template or added[accessory] then
		return
	end

	local grip = handle:FindFirstChild('RightGripAttachment')
	local templategrip = template.Handle:FindFirstChild('RightGripAttachment')
	local record = { Parts = {}, Size = handle.Size, Grip = grip and grip.CFrame or nil }
	added[accessory] = record

	for _, v in handle:GetChildren() do
		if v:IsA('BasePart') and v:GetAttribute('SkinHidden') == nil then
			v:SetAttribute('SkinHidden', v.Transparency)
			v.Transparency = 1
		end
	end

	if handle:IsA('MeshPart') and template.Handle:IsA('MeshPart') then
		handle:ApplyMesh(template.Handle)
	end
	handle.Size = template.Handle.Size
	if grip and templategrip then
		grip.CFrame = templategrip.CFrame
	end

	for _, v in template.Handle:GetChildren() do
		if v:IsA('BasePart') then
			local part = v:Clone()
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Massless = true
			part.CFrame = handle.CFrame * (template.Handle.CFrame:Inverse() * v.CFrame)
			part.Parent = handle
			local weld = Instance.new('WeldConstraint')
			weld.Part0 = handle
			weld.Part1 = part
			weld.Parent = part
			table.insert(record.Parts, part)
		end
	end
end

local function applySounds()
	for i in skins do
		local skin = pickedSkin(i) or false
		if sounds[i] ~= skin then
			sounds[i] = skin
			applySkinSounds(i, skin or nil)
		end
	end
end

local function applySkins()
	applySounds()

	local inventory = store.inventory.inventory
	local changed = false
	for _, v in inventory.items do
		if not isBlockItem(v.itemType) then
			local skin = pickedSkin(v.itemType)
			if v.itemSkin ~= skin then
				v.itemSkin = skin
				changed = true
			end
		end
	end

	local hand = inventory.hand and inventory.hand.itemType
	if isBlockItem(hand) then
		lasthand = hand
		return
	end

	if inventory.hand then
		local skin = pickedSkin(inventory.hand.itemType)
		if inventory.hand.itemSkin ~= skin then
			inventory.hand.itemSkin = skin
			changed = true
		end
	end

	if not changed and hand == lasthand then
		return
	end
	lasthand = hand

	if viewmodelCtrl then
		pcall(function()
			viewmodelCtrl:handleStore(ctx.bedwars.Store:getState())
		end)
	end
	if not lplr.Character then
		return
	end

	for _, v in lplr.Character:GetChildren() do
		if v:IsA('Accessory') and not isBlockItem(v.Name) then
			clearModel(v)
			applyModel(v)
		end
	end
end

local function queueSkins()
	if queued then
		return
	end
	queued = true
	task.defer(function()
		queued = false
		applySkins()
	end)
end

local function watchCharacter(char)
	if watching then
		watching:Disconnect()
	end
	watching = char.ChildAdded:Connect(function(v)
		if v:IsA('Accessory') and not isBlockItem(v.Name) and v:WaitForChild('Handle', 3) and SkinChanger.Enabled then
			applyModel(v)
		end
	end)
end

SkinChanger = vape.Categories.Render:CreateModule({
	Name = 'SkinChanger',
	Function = function(callback)
		if callback then
			SkinChanger:Clean(vapeEvents.InventoryChanged.Event:Connect(queueSkins))
			SkinChanger:Clean(vapeEvents.InventoryAmountChanged.Event:Connect(queueSkins))
			SkinChanger:Clean(lplr.CharacterAdded:Connect(function(char)
				lasthand = nil
				watchCharacter(char)
				task.spawn(function()
					for _ = 1, 10 do
						task.wait(0.4)
						if not SkinChanger.Enabled then
							return
						end
						applySkins()
					end
				end)
			end))
			if lplr.Character then
				watchCharacter(lplr.Character)
			end
			setup()
		else
			if watching then
				watching:Disconnect()
				watching = nil
			end
			teardown()
		end
		lasthand = nil
		applySkins()
	end,
	Tooltip = 'pick a skin for every item u got, victorious kit skins too, sounds too, only u can see it tho',
})

vape:Clean(function()
	teardown()
end)

local kitList = { 'none' }
local kitNames = {}
for name in SKIN_DATA do
	table.insert(kitNames, name)
end
for name in CANNON_SKIN_NAMES do
	if not SKIN_DATA[name] then
		table.insert(kitNames, name)
	end
end
table.sort(kitNames)
for _, name in kitNames do
	table.insert(kitList, name)
end

local VICTORIOUS_KIT = {
	['victorious lyla'] = 'flower_bee',
	['victorious archer'] = 'archer',
	['victorious triton'] = 'harpoon',
	['victorious yuzi'] = 'dasher',
	['victorious zeno'] = 'wizard',
	['victorious cannon'] = 'davey',
}

local function victoriousOn()
	return true
end

local function syncTypeVisibility()
	if TypeDropdown and TypeDropdown.Object then
		TypeDropdown.Object.Visible = victoriousOn() and TIERED_SKINS[state.itemSkin] == true
	end
end

local function victoriousList()
	local mine = {}
	for _, kit in getLocalKits() do
		mine[kit:lower()] = true
	end
	local equipped = tostring(store.equippedKit or ''):lower()
	if equipped ~= '' then
		mine[equipped] = true
	end
	local list = { 'none' }
	for _, name in kitList do
		local kit = VICTORIOUS_KIT[name]
		if kit and mine[kit] then
			table.insert(list, name)
		end
	end
	return list
end

local lastVicList
local function syncVictorious()
	if not KitDropdown or not KitDropdown.Object then
		return
	end
	local list = victoriousList()
	local key = table.concat(list, ',')
	if key ~= lastVicList then
		lastVicList = key
		KitDropdown:Change(list)
	end
	KitDropdown.Object.Visible = victoriousOn() and #list > 1
	syncTypeVisibility()
end

local function kitMatch(family)
	local allowed = familyKits[family]
	if not allowed then
		return true
	end
	for _, kit in getLocalKits() do
		if allowed[kit:lower()] then
			return true
		end
	end
	return false
end

local function ownedItems()
	local owned = {}
	local inv = store.inventory
	inv = type(inv) == 'table' and inv.inventory
	if type(inv) ~= 'table' then
		return owned
	end
	for _, list in { inv.items, inv.armor } do
		if type(list) == 'table' then
			for _, v in list do
				if type(v) == 'table' and type(v.itemType) == 'string' then
					owned[v.itemType] = true
				end
			end
		end
	end
	if type(inv.hand) == 'table' and type(inv.hand.itemType) == 'string' then
		owned[inv.hand.itemType] = true
	end
	return owned
end

local function familyOwned(family, owned)
	for _, itemType in groups[family] do
		if owned[itemType] then
			return true
		end
	end
	return false
end

local function syncFamilies()
	local owned = ownedItems()
	for family, option in Options do
		local show = familyOwned(family, owned) or (familyKits[family] ~= nil and kitMatch(family))
		if option.Object.Visible ~= show then
			option.Object.Visible = show
		end
	end
end

KitDropdown = SkinChanger:CreateDropdown({
	Name = 'victorious kit',
	List = { 'none' },
	Default = 'none',
	Visible = false,
	Tooltip = 'which victorious kit u want the skins from, none turns it off',
	Function = function(val)
		state.itemSkin = victoriousOn() and val or 'none'
		if TIERED_SKINS[state.itemSkin] then
			state.skinType = TypeDropdown and TypeDropdown.Value or state.skinType
		else
			state.skinType = 'default'
		end
		syncTypeVisibility()
		lasthand = nil
		refresh()
		if SkinChanger.Enabled then
			applySkins()
		end
	end,
})

TypeDropdown = SkinChanger:CreateDropdown({
	Name = 'skin type',
	List = { 'gold', 'platinum', 'diamond', 'emerald', 'nightmare' },
	Default = 'nightmare',
	Visible = false,
	Tooltip = 'which tier of the skin u want, nightmare is the hardest one',
	Function = function(val)
		if not TIERED_SKINS[state.itemSkin] then
			return
		end
		state.skinType = val
		refresh()
	end,
})

for _, category in categories do
	for _, family in order do
		if familyCategory[family] == category then
			local list = {}
			local seen = {}
			for _, itemType in groups[family] do
				for label in skins[itemType] do
					if not seen[label] then
						seen[label] = true
						table.insert(list, label)
					end
				end
			end
			table.sort(list)
			table.insert(list, 1, 'none')
			Options[family] = SkinChanger:CreateDropdown({
				Name = names[family],
				List = list,
				Darker = true,
				Visible = false,
				Function = function()
					if SkinChanger.Enabled then
						lasthand = nil
						applySkins()
					end
				end,
			})
		end
	end
end

task.defer(syncFamilies)
task.defer(syncVictorious)
pcall(function()
	vape:Clean(lplr:GetAttributeChangedSignal('PlayingAsKits'):Connect(syncFamilies))
end)
pcall(function()
	vape:Clean(lplr:GetAttributeChangedSignal('PlayingAsKits'):Connect(syncVictorious))
end)
pcall(function()
	vape:Clean(vapeEvents.InventoryChanged.Event:Connect(syncFamilies))
end)

task.spawn(function()
	for _ = 1, 24 do
		syncTypeVisibility()
		syncFamilies()
		syncVictorious()
		task.wait(0.25)
	end
end)
