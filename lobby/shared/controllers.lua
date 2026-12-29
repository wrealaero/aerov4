local ctx = ...
local lplr = ctx.lplr
local replicatedStorage = ctx.replicatedStorage
local tryRequire = ctx.tryRequire
local vape = ctx.vape

local KnitInit

local Knit

local KNIT_TIMEOUT = 120

local knitDeadline = os.clock() + KNIT_TIMEOUT

repeat
	KnitInit, Knit = pcall(function()
		return debug.getupvalue(require(lplr.PlayerScripts.TS.knit).setup, 9)
	end)
	if KnitInit then
		break
	end
	if os.clock() > knitDeadline then
		error('knit did not become available in ' .. KNIT_TIMEOUT .. 's, the executor may not support debug.getupvalue')
	end
	task.wait(0.1)
until KnitInit

if not debug.getupvalue(Knit.Start, 1) then
	repeat
		if os.clock() > knitDeadline then
			error('knit did not finish starting in ' .. KNIT_TIMEOUT .. 's')
		end
		task.wait(0.1)
	until debug.getupvalue(Knit.Start, 1)
end

local Flamework = require(replicatedStorage['rbxts_include']['node_modules']['@flamework'].core.out).Flamework

local InventoryUtil = require(replicatedStorage.TS.inventory['inventory-util']).InventoryUtil

local Client = require(replicatedStorage.TS.remotes).default.Client

ctx.bedwars = setmetatable({
	Client = Client,
	Store = require(lplr.PlayerScripts.TS.ui.store).ClientStore,
	AppController = tryRequire(function()
		return require(
			replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out.client.controllers['app-controller']
		).AppController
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
		return debug.getupvalue(
			Flamework.resolveDependency('client/controllers/global/reward-crate/crate-controller@CrateController').onStart,
			3
		)
	end),
	ItemMeta = tryRequire(function()
		return debug.getupvalue(require(replicatedStorage.TS.item['item-meta']).getItemMeta, 1)
	end) or {},

	getIcon = function(item, showinv)
		local itemmeta = ctx.bedwars.ItemMeta[item.itemType]
		return itemmeta and showinv and itemmeta.image or ''
	end,
	getInventory = function(plr)
		local suc, res = pcall(function()
			return InventoryUtil.getInventory(plr)
		end)
		return suc and res or {
			items = {},
			armor = {},
		}
	end,
}, {
	__index = function(self, ind)
		rawset(self, ind, Knit.Controllers[ind])
		return rawget(self, ind)
	end,
})

vape:Clean(function()
	table.clear(ctx.bedwars)
end)
