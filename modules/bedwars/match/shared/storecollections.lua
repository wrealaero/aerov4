local ctx = ...
local collection = ctx.collection
local collectionService = ctx.collectionService
local lplr = ctx.lplr
local store = ctx.store
local vape = ctx.vape

store.blocks = collection('block', vape)

store.shop = collection({ 'BedwarsItemShop', 'TeamUpgradeShopkeeper' }, vape, function(tab, obj)
	for _, entry in tab do
		if entry.RootPart == obj then
			entry.Id = obj.Name
			entry.Shop = obj:HasTag('BedwarsItemShop')
			entry.Upgrades = obj:HasTag('TeamUpgradeShopkeeper')
			return
		end
	end
	table.insert(tab, {
		Id = obj.Name,
		RootPart = obj,
		Shop = obj:HasTag('BedwarsItemShop'),
		Upgrades = obj:HasTag('TeamUpgradeShopkeeper'),
	})
end, function(tab, obj)
	local active = obj:IsDescendantOf(game)
	local shop = active and obj:HasTag('BedwarsItemShop')
	local upgrades = active and obj:HasTag('TeamUpgradeShopkeeper')
	for i = #tab, 1, -1 do
		local entry = tab[i]
		if entry.RootPart == obj then
			if shop or upgrades then
				entry.Shop = shop
				entry.Upgrades = upgrades
			else
				table.remove(tab, i)
			end
			break
		end
	end
end)

store.enchant = collection({ 'enchant-table', 'broken-enchant-table' }, vape, nil, function(tab, obj, tag)
	if obj:HasTag('enchant-table') and tag == 'broken-enchant-table' then
		return
	end
	local ind = table.find(tab, obj)
	if ind then
		table.remove(tab, ind)
	end
end)

store.chestTeamCache = setmetatable({}, { __mode = 'k' })

function store.getChestTeam(chest)
	if not chest then
		return nil
	end
	local cached = store.chestTeamCache[chest]
	if cached then
		return cached
	end
	local pos = chest:IsA('BasePart') and chest.Position or (chest:IsA('Model') and chest:GetPivot().Position)
	if not pos then
		return nil
	end
	local best
	local bestDist
	for _, tag in { 'bed', 'BedwarsItemShop', 'TeamUpgradeShopkeeper' } do
		for _, thing in collectionService:GetTagged(tag) do
			local part = thing:IsA('BasePart') and thing or thing:FindFirstChildWhichIsA('BasePart', true)
			local team = thing:GetAttribute('TeamId') or thing:GetAttribute('Team')
			if part and team ~= nil and team ~= '' then
				local dist = (part.Position - pos).Magnitude
				if not bestDist or dist < bestDist then
					best, bestDist = tostring(team), dist
				end
			end
		end
	end
	if best and bestDist <= 150 then
		store.chestTeamCache[chest] = best
		return best
	end
	return nil
end

function store.isMyTeamChest(chest)
	local team = store.getChestTeam(chest)
	local mine = lplr:GetAttribute('Team')
	return team ~= nil and mine ~= nil and team == tostring(mine)
end
