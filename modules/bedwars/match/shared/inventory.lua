local ctx = ...
local lplr = ctx.lplr
local replicatedStorage = ctx.replicatedStorage
local store = ctx.store
local vapeEvents = ctx.vapeEvents

local function safeGetProto(func, index)
	if type(func) ~= 'function' then
		return nil
	end
	if debug.getproto then
		local ok, proto = pcall(debug.getproto, func, index)
		if ok and type(proto) == 'function' then
			return proto
		end
	end
	return nil
end

ctx.inventoryDebounce = false

local function fireInventoryChanged()
	if ctx.inventoryDebounce then
		return
	end
	ctx.inventoryDebounce = true
	task.spawn(function()
		task.wait()
		vapeEvents.InventoryChanged:Fire()
		ctx.inventoryDebounce = false
	end)
end

local function invItems()
	local inv = store.inventory
	inv = inv and inv.inventory
	return (inv and inv.items) or {}
end

local function getItem(itemName, inv)
	for slot, item in (inv or invItems()) do
		if item.itemType == itemName then
			return item, slot
		end
	end
	return nil
end

local function getSword()
	local bestSword = nil
	local bestSwordSlot = nil
	local bestSwordDamage = 0
	for slot, item in invItems() do
		local meta = ctx.bedwars.ItemMeta[item.itemType]
		local swordMeta = meta and meta.sword
		if swordMeta then
			local swordDamage = swordMeta.damage or 0
			if swordDamage > bestSwordDamage then
				bestSword, bestSwordSlot, bestSwordDamage = item, slot, swordDamage
			end
		end
	end
	return bestSword, bestSwordSlot
end

local function getTool(breakType)
	local bestTool = nil
	local bestToolSlot = nil
	local bestToolDamage = 0
	for slot, item in invItems() do
		local meta = ctx.bedwars.ItemMeta[item.itemType]
		local toolMeta = meta and meta.breakBlock
		if toolMeta then
			local toolDamage = toolMeta[breakType] or 0
			if toolDamage > bestToolDamage then
				bestTool, bestToolSlot, bestToolDamage = item, slot, toolDamage
			end
		end
	end
	return bestTool, bestToolSlot
end

local function getWool()
	for _, item in invItems() do
		if item.itemType:find('wool') then
			return item.itemType, item.amount
		end
	end
end

local function getItemSkinMeta(skin)
	if ctx.itemSkinMetaFn == nil then
		ctx.itemSkinMetaFn = false
		pcall(function()
			for _, m in replicatedStorage.TS.games.bedwars['item-skin']:GetDescendants() do
				if m:IsA('ModuleScript') then
					local ok, res = pcall(require, m)
					if ok and type(res) == 'table' and type(res.getItemSkinMeta) == 'function' then
						ctx.itemSkinMetaFn = res.getItemSkinMeta
						break
					end
				end
			end
		end)
	end
	if not ctx.itemSkinMetaFn then
		return nil
	end
	local ok, res = pcall(ctx.itemSkinMetaFn, skin)
	return ok and res or nil
end

local skinSoundBackup = {}

local function applySkinSounds(itemType, skin)
	local meta = ctx.bedwars.ItemMeta and ctx.bedwars.ItemMeta[itemType]
	if not meta then
		return
	end
	local backup = skinSoundBackup[itemType]
	if backup then
		for _, v in backup do
			v[1][v[2]] = v[3]
		end
		skinSoundBackup[itemType] = nil
	end
	local skinmeta = skin and getItemSkinMeta(skin)
	if type(skinmeta) ~= 'table' then
		return
	end
	local saved = {}
	for section, data in skinmeta do
		local target = meta[section]
		if type(data) == 'table' and type(target) == 'table' then
			for key, val in data do
				if type(key) == 'string' and key:lower():find('sound') then
					table.insert(saved, { target, key, target[key] })
					target[key] = val
				end
			end
		end
	end
	if #saved > 0 then
		skinSoundBackup[itemType] = saved
	end
end

local function hotbarSwitch(slot)
	if slot and store.inventory.hotbarSlot ~= slot then
		local changed = false
		local conn = vapeEvents.InventoryChanged.Event:Once(function()
			changed = true
		end)
		ctx.bedwars.Store:dispatch({
			type = 'InventorySelectHotbarSlot',
			slot = slot,
		})
		local timeout = os.clock() + 0.5
		repeat
			task.wait()
		until changed or os.clock() > timeout
		conn:Disconnect()
		return true
	end
	return false
end

local function getHotbar(tool)
	for i, v in (store.inventory.hotbar or {}) do
		if v.item and v.item.tool == tool then
			return i - 1
		end
	end
	return nil
end

getgenv().getHotbar = getHotbar

local function switchItem(tool, delayTime)
	if not tool or not tool.Parent then
		return
	end
	local hand = lplr.Character and lplr.Character:FindFirstChild('HandInvItem')
	if hand and hand.Value ~= tool then
		task.spawn(function()
			ctx.bedwars.Client:Get(ctx.remotes.EquipItem):CallServerAsync({ hand = tool })
		end)
		hand.Value = tool
		delayTime = delayTime or 0.05
		if delayTime > 0 then
			task.wait(delayTime)
		end
		return true
	end
end

ctx.applySkinSounds = applySkinSounds
ctx.fireInventoryChanged = fireInventoryChanged
ctx.getHotbar = getHotbar
ctx.getItem = getItem
ctx.getItemSkinMeta = getItemSkinMeta
ctx.getSword = getSword
ctx.getTool = getTool
ctx.getWool = getWool
ctx.hotbarSwitch = hotbarSwitch
ctx.invItems = invItems
ctx.safeGetProto = safeGetProto
ctx.switchItem = switchItem
