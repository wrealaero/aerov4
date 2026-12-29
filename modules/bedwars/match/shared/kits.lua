local ctx = ...
local playersService = ctx.playersService
local store = ctx.store
local targetinfo = ctx.targetinfo

local function getLocalKits()
	local raw = playersService.LocalPlayer:GetAttribute('PlayingAsKits')
	local list = {}
	if type(raw) == 'string' then
		for kit in raw:gmatch('[%w_]+') do
			if kit ~= 'none' then
				table.insert(list, kit)
			end
		end
	end
	return list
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

local function resolvePlayerKitImage(player)
	local kit = player:GetAttribute('PlayingAsKits')
	if type(kit) ~= 'string' then
		return kitImageIds.none
	end

	kit = kit:lower()
	local meta = ctx.bedwars.BedwarsKitMeta and ctx.bedwars.BedwarsKitMeta[kit]
	return (meta and meta.renderImage) or kitImageIds[kit] or kitImageIds.none
end

targetinfo.GetIcons = function(ent)
	local plr = ent.Player
	if not plr then
		return nil
	end
	local inventory = store.inventories[plr]
	if not inventory and ctx.bedwars.getInventory then
		inventory = ctx.bedwars.getInventory(plr)
	end
	local gear, kit = {}
	if inventory then
		local armor = inventory.armor
		gear.hand = ctx.bedwars.getIcon(inventory.hand or { itemType = '' }, true)
		gear.helmet = ctx.bedwars.getIcon(armor and armor[4] or { itemType = '' }, true)
		gear.chest = ctx.bedwars.getIcon(armor and armor[5] or { itemType = '' }, true)
		gear.boots = ctx.bedwars.getIcon(armor and armor[6] or { itemType = '' }, true)
	end
	local kitname = plr:GetAttribute('PlayingAsKits')
	if type(kitname) == 'string' and kitname ~= '' and kitname ~= 'none' then
		kit = kitImageIds[kitname:lower()]
	end
	return gear, kit
end

ctx.getLocalKits = getLocalKits
ctx.kitImageIds = kitImageIds
ctx.resolvePlayerKitImage = resolvePlayerKitImage
