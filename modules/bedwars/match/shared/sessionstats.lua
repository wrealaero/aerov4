local ctx = ...
local lplr = ctx.lplr
local playersService = ctx.playersService
local replicatedStorage = ctx.replicatedStorage
local sessioninfo = ctx.sessioninfo
local store = ctx.store
local vape = ctx.vape
local vapeEvents = ctx.vapeEvents

local kills = sessioninfo:AddItem('Kills')

local beds = sessioninfo:AddItem('Beds')

local wins = sessioninfo:AddItem('Wins')

local games = sessioninfo:AddItem('Games')

local mapname = 'unknown'

sessioninfo:AddItem('Map', 0, function()
	return mapname
end, false)

task.delay(1, function()
	games:Increment()
end)

task.spawn(function()
	repeat
		task.wait(0.25)
	until store.matchState ~= 0 or vape.Loaded == nil
	if vape.Loaded == nil then
		return
	end
	pcall(function()
		local map = workspace:WaitForChild('Map', 30)
		local worlds = map and map:WaitForChild('Worlds', 30)
		local world
		for _ = 1, 40 do
			world = worlds and worlds:GetChildren()[1]
			if world or vape.Loaded == nil then
				break
			end
			task.wait(0.25)
		end
		if world then
			mapname = string.gsub(string.split(world.Name, '_')[2] or world.Name, '-', '')
		end
	end)
end)

vape:Clean(vapeEvents.BedwarsBedBreak.Event:Connect(function(bedTable)
	if bedTable.player and bedTable.player.UserId == lplr.UserId then
		beds:Increment()
	end
end))

vape:Clean(vapeEvents.MatchEndEvent.Event:Connect(function(winTable)
	if (ctx.bedwars.Store:getState().Game.myTeam or {}).id == winTable.winningTeamId or lplr.Neutral then
		wins:Increment()
	end
end))

vape:Clean(vapeEvents.EntityDeathEvent.Event:Connect(function(deathTable)
	local killer = playersService:GetPlayerFromCharacter(deathTable.fromEntity)
	local killed = playersService:GetPlayerFromCharacter(deathTable.entityInstance)
	if killer == lplr and killed and killed ~= lplr then
		kills:Increment()
	end
end))

pcall(function()
	ctx.bedwars.Shop = require(replicatedStorage.TS.games.bedwars.shop['bedwars-shop']).BedwarsShop
	ctx.bedwars.ShopItems = ctx.bedwars.Shop.ShopItems
	ctx.bedwars.Shop.getShopItem('iron_sword', lplr)
	store.shopLoaded = true
end)
