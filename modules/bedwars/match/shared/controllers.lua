local ctx = ...
local lplr = ctx.lplr
local prediction = ctx.prediction
local replicatedStorage = ctx.replicatedStorage

local KnitInit

local Knit

local KNIT_TIMEOUT = 120

local knitDeadline = os.clock() + KNIT_TIMEOUT

repeat
	KnitInit, Knit = pcall(function()
		return debug.getupvalue(require(lplr.PlayerScripts.TS.knit).setup, 9)
	end)
	if not KnitInit then
		if os.clock() > knitDeadline then
			error('knit did not become available in ' .. KNIT_TIMEOUT .. 's, the executor may not support debug.getupvalue')
		end
		task.wait()
	end
until KnitInit

while not debug.getupvalue(Knit.Start, 1) do
	if os.clock() > knitDeadline then
		error('knit did not finish starting in ' .. KNIT_TIMEOUT .. 's')
	end
	task.wait()
end

local Flamework = require(replicatedStorage['rbxts_include']['node_modules']['@flamework'].core.out).Flamework

local InventoryUtil = require(replicatedStorage.TS.inventory['inventory-util']).InventoryUtil

local Client = require(replicatedStorage.TS.remotes).default.Client

local OldGet = Client.Get

local loaders = {
	RankMeta = function()
		return require(replicatedStorage.TS.rank['rank-meta']).RankMeta
	end,
	BalanceFile = function()
		return require(replicatedStorage.TS.balance['balance-file']).BalanceFile
	end,
	ClientSyncEvents = function()
		return require(lplr.PlayerScripts.TS['client-sync-events']).ClientSyncEvents
	end,
	SyncEventPriority = function()
		return require(replicatedStorage.rbxts_include.node_modules['@easy-games']['sync-event'].out)
	end,
	AbilityId = function()
		return require(replicatedStorage.TS.ability['ability-id']).AbilityId
	end,
	IdUtil = function()
		return require(replicatedStorage.TS.util['id-util']).IdUtil
	end,
	BlockSelector = function()
		return require(
			game:GetService('ReplicatedStorage').rbxts_include.node_modules['@easy-games']['block-engine'].out.client.select['block-selector']
		).BlockSelector
	end,
	KnockbackUtilInstance = function()
		return replicatedStorage.TS.damage['knockback-util']
	end,
	BedwarsKitSkin = function()
		return require(replicatedStorage.TS.games.bedwars['kit-skin']['bedwars-kit-skin-meta']).BedwarsKitSkinMeta
	end,
	KitController = function()
		return Knit.Controllers.KitController
	end,
	FishermanUtil = function()
		return require(replicatedStorage.TS.games.bedwars.kit.kits.fisherman['fisherman-util']).FishermanUtil
	end,
	FishMeta = function()
		return require(replicatedStorage.TS.games.bedwars.kit.kits.fisherman['fish-meta'])
	end,
	MatchHistoryApp = function()
		return require(lplr.PlayerScripts.TS.controllers.global['match-history'].ui['match-history-moderation-app']).MatchHistoryModerationApp
	end,
	BlockSelectorMode = function()
		return require(
			game:GetService('ReplicatedStorage').rbxts_include.node_modules['@easy-games']['block-engine'].out.client.select['block-selector']
		).BlockSelectorMode
	end,
	EntityUtil = function()
		return require(game:GetService('ReplicatedStorage').TS.entity['entity-util']).EntityUtil
	end,
	GamePlayer = function()
		return require(replicatedStorage.TS.player['game-player'])
	end,
	OfflinePlayerUtil = function()
		return require(replicatedStorage.TS.player['offline-player-util'])
	end,
	PlayerUtil = function()
		return require(replicatedStorage.TS.player['player-util'])
	end,
	KKKnitController = function()
		return require(lplr.PlayerScripts.TS.lib.knit['knit-controller'])
	end,
	AbilityController = function()
		return Flamework.resolveDependency('@easy-games/game-core:client/controllers/ability/ability-controller@AbilityController')
	end,
	CooldownController = function()
		return Flamework.resolveDependency('@easy-games/game-core:client/controllers/cooldown/cooldown-controller@CooldownController')
	end,
	CooldownIDS = function()
		return require(replicatedStorage.TS.cooldown['cooldown-id']).CooldownId
	end,
	AnimationType = function()
		return require(replicatedStorage.TS.animation['animation-type']).AnimationType
	end,
	AnimationUtil = function()
		return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out['shared'].util['animation-util']).AnimationUtil
	end,
	AppController = function()
		return require(
			replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out.client.controllers['app-controller']
		).AppController
	end,
	BedBreakEffectMeta = function()
		return require(replicatedStorage.TS.locker['bed-break-effect']['bed-break-effect-meta']).BedBreakEffectMeta
	end,
	BedwarsKitMeta = function()
		return require(replicatedStorage.TS.games.bedwars.kit['bedwars-kit-meta']).BedwarsKitMeta
	end,
	BlockBreaker = function()
		return Knit.Controllers.BlockBreakController.blockBreaker
	end,
	BlockController = function()
		return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['block-engine'].out).BlockEngine
	end,
	BlockEngine = function()
		return require(lplr.PlayerScripts.TS.lib['block-engine']['client-block-engine']).ClientBlockEngine
	end,
	BlockPlacer = function()
		return require(
			replicatedStorage['rbxts_include']['node_modules']['@easy-games']['block-engine'].out.client.placement['block-placer']
		).BlockPlacer
	end,
	BowConstantsTable = function()
		return (Knit.Controllers.ProjectileController and Knit.Controllers.ProjectileController.enableBeam)
				and debug.getupvalue(Knit.Controllers.ProjectileController.enableBeam, 5)
			or {}
	end,
	ClickHold = function()
		return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out.client.ui.lib.util['click-hold']).ClickHold
	end,
	ClientConstructor = function()
		return require(replicatedStorage['rbxts_include']['node_modules']['@rbxts'].net.out.client)
	end,
	ClientDamageBlock = function()
		return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['block-engine'].out.shared.remotes).BlockEngineRemotes.Client
	end,
	CombatConstant = function()
		return require(replicatedStorage.TS.combat['combat-constant']).CombatConstant
	end,
	SharedConstants = function()
		return require(replicatedStorage.TS['shared-constants']).CpsConstants
	end,
	DamageIndicator = function()
		return Knit.Controllers.DamageIndicatorController.spawnDamageIndicator
	end,
	DefaultKillEffect = function()
		return require(lplr.PlayerScripts.TS.controllers.global.locker['kill-effect'].effects['default-kill-effect'])
	end,
	EmoteType = function()
		return require(replicatedStorage.TS.locker.emote['emote-type']).EmoteType
	end,
	EmoteMeta = function()
		return require(replicatedStorage.TS.locker.emote['emote-meta']).EmoteMeta
	end,
	GameAnimationUtil = function()
		return require(replicatedStorage.TS.animation['animation-util']).GameAnimationUtil
	end,
	NotificationController = function()
		return Flamework.resolveDependency('@easy-games/game-core:client/controllers/notification-controller@NotificationController')
	end,
	MatchHistoryController = function()
		return require(lplr.PlayerScripts.TS.controllers.global['match-history']['match-history-controller'])
	end,
	PlayerProfileUIController = function()
		return require(lplr.PlayerScripts.TS.controllers.global['player-profile']['player-profile-ui-controller'])
	end,
	HudAliveCount = function()
		return require(lplr.PlayerScripts.TS.controllers.global['top-bar'].ui.game['hud-alive-player-counts']).HudAlivePlayerCounts
	end,
	KillEffectMeta = function()
		return require(replicatedStorage.TS.locker['kill-effect']['kill-effect-meta']).KillEffectMeta
	end,
	KillFeedController = function()
		return Flamework.resolveDependency('client/controllers/game/kill-feed/kill-feed-controller@KillFeedController')
	end,
	KnockbackUtil = function()
		return require(replicatedStorage.TS.damage['knockback-util']).KnockbackUtil
	end,
	MageKitUtil = function()
		return require(replicatedStorage.TS.games.bedwars.kit.kits.mage['mage-kit-util']).MageKitUtil
	end,
	NametagController = function()
		return Knit.Controllers.NametagController
	end,
	PartyController = function()
		return Flamework.resolveDependency('@easy-games/lobby:client/controllers/party-controller@PartyController')
	end,
	ProjectileMeta = function()
		return require(replicatedStorage.TS.projectile['projectile-meta']).ProjectileMeta
	end,
	QueryUtil = function()
		return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out).GameQueryUtil
	end,
	QueueCard = function()
		return require(lplr.PlayerScripts.TS.controllers.global.queue.ui['queue-card']).QueueCard
	end,
	QueueMeta = function()
		return require(replicatedStorage.TS.game['queue-meta']).QueueMeta
	end,
	Roact = function()
		return require(replicatedStorage['rbxts_include']['node_modules']['@rbxts']['roact'].src)
	end,
	RuntimeLib = function()
		return require(replicatedStorage['rbxts_include'].RuntimeLib)
	end,
	SoundList = function()
		return require(replicatedStorage.TS.sound['game-sound']).GameSound
	end,
	SoundManager = function()
		return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out).SoundManager
	end,
	Store = function()
		return require(lplr.PlayerScripts.TS.ui.store).ClientStore
	end,
	TeamUpgradeMeta = function()
		return debug.getupvalue(
			require(replicatedStorage.TS.games.bedwars['team-upgrade']['team-upgrade-meta']).getTeamUpgradeMetaForQueue,
			2
		) or {}
	end,
	UILayers = function()
		return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out).UILayers
	end,
	VisualizerUtils = function()
		return require(lplr.PlayerScripts.TS.lib.visualizer['visualizer-utils']).VisualizerUtils
	end,
	WeldTable = function()
		return require(replicatedStorage.TS.util['weld-util']).WeldUtil
	end,
	WinEffectMeta = function()
		return require(replicatedStorage.TS.locker['win-effect']['win-effect-meta']).WinEffectMeta
	end,
	ZapNetworking = function()
		return require(lplr.PlayerScripts.TS.lib.network)
	end,
	ItemMeta = function()
		local fn = require(replicatedStorage.TS.item['item-meta']).getItemMeta
		for i = 1, 6 do
			local v = debug.getupvalue(fn, i)
			if type(v) == 'table' and next(v) then
				return v
			end
		end
	end,
}

local loaded = {}

for name, loader in loaders do
	local ok, res = pcall(loader)
	if ok then
		loaded[name] = res
	else
		ctx.core.diagnostics:report('Startup', 'bedwars.' .. name, res, 'library load')
	end
end

loaded.ItemMeta = loaded.ItemMeta or {}

loaded.BowConstantsTable = loaded.BowConstantsTable or {}

loaded.TeamUpgradeMeta = loaded.TeamUpgradeMeta or {}

loaded.Client = Client

loaded.Knit = Knit

loaded.getIcon = function(item, showinv)
	local itemmeta = ctx.bedwars.ItemMeta[item.itemType]
	return itemmeta and showinv and itemmeta.image or ''
end

loaded.getInventory = function(plr)
	local suc, res = pcall(InventoryUtil.getInventory, plr)
	return suc and res or {
		items = {},
		armor = {},
	}
end

ctx.bedwars = setmetatable(loaded, {
	__index = function(self, ind)
		rawset(self, ind, Knit.Controllers[ind])
		return rawget(self, ind)
	end,
})

getgenv().bedwars = ctx.bedwars

prediction.Raycast = function(origin, direction, params)
	return ctx.bedwars.QueryUtil:raycast(origin, direction, params)
end

ctx.Client = Client
ctx.Knit = Knit
ctx.OldGet = OldGet
