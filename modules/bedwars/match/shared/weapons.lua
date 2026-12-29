local ctx = ...
local inputService = ctx.inputService
local store = ctx.store
local vape = ctx.vape

local function getReach(tool)
	local itemMeta = tool and ctx.bedwars.ItemMeta and ctx.bedwars.ItemMeta[tool.Name]
	return itemMeta and itemMeta.sword and itemMeta.sword.attackRange or 14.4
end

getgenv().getReach = getReach

local function isSword()
	return store.hand and store.hand.toolType == 'sword'
end

local function hasValidWeapon()
	if not store.hand or not store.hand.tool then
		return false
	end
	local toolType = store.hand.toolType
	if store.hand.tool.Name:lower():find('headhunter') then
		return true
	end
	return toolType == 'sword' or toolType == 'bow' or toolType == 'crossbow'
end

local function isHoldingItem(keywords, includeProjectileSource)
	if not store.hand or not store.hand.tool then
		return false
	end
	local toolName = store.hand.tool.Name
	local lowered = toolName:lower()
	for _, kw in keywords do
		if lowered:find(kw) then
			return true
		end
	end
	if includeProjectileSource then
		local meta = ctx.bedwars.ItemMeta[toolName]
		return meta and meta.projectileSource and true or false
	end
	return false
end

local function isHoldingPickaxe()
	return isHoldingItem({ 'pickaxe' })
end

local function guiBlocked()
	if ctx.bedwars.AppController:isLayerOpen(ctx.bedwars.UILayers.MAIN) then
		return true
	end
	if vape.IsGuiOpen and vape:IsGuiOpen() then
		return true
	end
	return false
end

local isMobile = inputService.TouchEnabled and not inputService.KeyboardEnabled and not inputService.MouseEnabled

local function getPickaxeSlot()
	for i, v in store.inventory.hotbar do
		local meta = v.item and ctx.bedwars.ItemMeta[v.item.itemType]
		if meta and meta.breakBlock then
			return i - 1
		end
	end
	return nil
end

ctx.getPickaxeSlot = getPickaxeSlot
ctx.getReach = getReach
ctx.guiBlocked = guiBlocked
ctx.hasValidWeapon = hasValidWeapon
ctx.isHoldingItem = isHoldingItem
ctx.isHoldingPickaxe = isHoldingPickaxe
ctx.isMobile = isMobile
ctx.isSword = isSword
