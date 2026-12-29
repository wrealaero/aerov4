local ctx = ...
local Client = ctx.Client
local Knit = ctx.Knit
local OldGet = ctx.OldGet
local getNetManaged = ctx.getNetManaged
local getReach = ctx.getReach
local notif = ctx.notif
local replicatedStorage = ctx.replicatedStorage
local safeGetProto = ctx.safeGetProto
local store = ctx.store
local vape = ctx.vape

local controllers = Knit.Controllers

local remoteNames = {
	AfkStatus = function()
		return safeGetProto(controllers.AfkController.KnitStart, 1)
	end,
	AttackEntity = function()
		return controllers.SwordController.sendServerRequest
	end,
	BeePickup = function()
		return controllers.BeeNetController.trigger
	end,
	ConsumeItem = function()
		return safeGetProto(controllers.ConsumeController.onEnable, 1)
	end,
	ConsumeSoul = function()
		return controllers.GrimReaperController.consumeSoul
	end,
	DropItem = function()
		return controllers.ItemDropController.dropItemInHand
	end,
	EquipItem = function()
		return safeGetProto(require(replicatedStorage.TS.entity.entities['inventory-entity']).InventoryEntity.equipItem, 3)
	end,
	FireProjectile = function()
		return safeGetProto(controllers.ProjectileController.launchProjectileWithValues, 2)
	end,
	GuitarHeal = function()
		return controllers.GuitarController.performHeal
	end,
	PickupItem = function()
		return controllers.ItemDropController.checkForPickup
	end,
	SummonerClawAttack = function()
		return controllers.SummonerClawHandController.attack
	end,
	WarlockTarget = function()
		return safeGetProto(controllers.WarlockStaffController.KnitStart, 2)
	end,
}

local preDumped = {
	ConsumeItem = 'ConsumeItem',
	WarlockTarget = 'WarlockLinkTarget',
	BeePickup = 'PickUpBee',
	ConsumeSoul = 'ConsumeGrimReaperSoul',
	DropItem = 'DropItem',
	AfkStatus = 'AfkInfo',
	GuitarHeal = 'PlayGuitar',
	PickupItem = 'PickupItemDrop',
	SummonerClawAttack = 'SummonerClawAttackRequest',
	EquipItem = 'SetInvItem',
	ActivateGravestone = 'ActivateGravestone',
	CollectCollectableEntity = 'CollectCollectableEntity',
	DefenderRequestPlaceBlock = 'DefenderRequestPlaceBlock',
	Harvest = 'CropHarvest',
	DepositCoins = 'DepositCoins',
	BedwarsPurchaseItem = 'BedwarsPurchaseItem',
	BedBreakEffectTriggered = 'BedBreakEffectTriggered',
	BloodAssassinSelectContract = 'BloodAssassinSelectContract',
	Mimic = 'MimicBlock',
	StyxPortal = 'UseStyxPortalFromClient',
	StyxExitPortal = 'StyxOpenExitPortalFromServer',
	StyxSpawnExitPortal = 'StyxSpawnExitPortalFromServer',
	StyxSpawnEntrancePortal = 'StyxSpawnEntrancePortalFromServer',
	TryOpenStyxPortalExit = 'StyxTryOpenExitPortalFromClient',
	TeleportToLobby = 'TeleportToLobby',
	FishCaught = 'FishCaught',
	BountyHunterTargetChanged = 'BountyHunterTargetChanged',
	SpawnRaven = 'SpawnRaven',
	PaladinAbilityRequest = 'PaladinAbilityRequest',
	OwlActionAbilities = 'OwlActionAbilities',
	DrillAttack = 'DrillAttack',
	UpgradeFrostyHammer = 'UpgradeFrostyHammer',
	UpgradeFlamethrower = 'UpgradeFlamethrower',
	TryBlockKick = 'TryBlockKick',
	Ranks = 'FetchRanks',
	ResearchEnchant = 'EnchantTableResearch',
	DropDroneItem = 'DropDroneItem',
	AttemptFireOasisProjectiles = 'AttemptFireOasisProjectiles',
	WinEffectTriggered = 'WinEffectTriggered',
	ExtractFromDrill = 'ExtractFromDrill',
	HannahPromptTrigger = 'HannahPromptTrigger',
	DragonFlap = 'DragonFlap',
	DragonBreath = 'DragonBreath',
	LearnElementTome = 'LearnElementTome',
	RequestMoveSlime = 'RequestMoveSlime',
	SummonOwl = 'SummonOwl',
	RemoveOwl = 'RemoveOwl',
	OwlFireProjectile = 'OwlFireProjectile',
	OwlAiming = 'OwlAiming',
	MimicBlockPickPocketPlayer = 'MimicBlockPickPocketPlayer',
	DestroyPetrifiedPlayer = 'DestroyPetrifiedPlayer',
	FishFound = 'FishFound',
}

local knownFixes = {
	FireProjectile = 'ProjectileFire',
	AttackEntity = 'SwordHit',
}

local function dumpRemote(func)
	local ok, consts = pcall(debug.getconstants, func)
	if not ok or type(consts) ~= 'table' then
		return ''
	end
	local ind = table.find(consts, 'Client')
	local name = ind and consts[ind + 1]
	return type(name) == 'string' and name or ''
end

for name, value in preDumped do
	ctx.remotes[name] = value
end

for name, getter in remoteNames do
	local ok, value = pcall(getter)
	local remote = ''
	if ok and type(value) == 'string' then
		remote = value
	elseif ok and type(value) == 'function' then
		remote = dumpRemote(value)
	end
	ctx.remotes[name] = remote ~= '' and remote or preDumped[name] or ''
end

local net = getNetManaged(false)

if net then
	if net:FindFirstChild('SwordHit') then
		ctx.remotes.AttackEntity = 'SwordHit'
	end
	for name, value in ctx.remotes do
		if value == '' or not net:FindFirstChild(value) then
			local fix = knownFixes[name] or preDumped[name]
			if fix and net:FindFirstChild(fix) then
				ctx.remotes[name] = fix
			end
		end
	end
end

getgenv().remotes = ctx.remotes

task.spawn(function()
	while shared.vape == vape and not vape.Loaded do
		task.wait(0.1)
	end
	if shared.vape ~= vape then
		return
	end
	for name in remoteNames do
		if ctx.remotes[name] == '' then
			notif('aerov4', 'couldnt grab remote ' .. name:lower() .. ' so some stuff might not work rn', 10, 'alert')
		end
	end
end)

Client.Get = function(self, remoteName, ...)
	local call = OldGet(self, remoteName, ...)

	if remoteName == 'SwordHit' or remoteName == ctx.remotes.AttackEntity then
		return {
			instance = call.instance,
			SendToServer = function(_, attackTable, ...)
				if (store.KillauraTarget or tick() - (store.kaTargetAt or 0) < 0.2) and not store.kaSending then
					return
				end
				local validate = type(attackTable) == 'table' and attackTable.validate
				if validate and validate.selfPosition and validate.targetPosition then
					local selfpos = validate.selfPosition.value
					local targetpos = validate.targetPosition.value
					local dist = (selfpos - targetpos).Magnitude
					store.attackReach = (dist * 100) // 1 / 100
					store.attackReachUpdate = tick() + 1

					local serverReach = getReach(attackTable.weapon) - 0.001
					if (ctx.Reach.Enabled or ctx.HitBoxes.Enabled) and dist > serverReach then
						validate.raycast = validate.raycast or {}
						validate.selfPosition.value += CFrame.lookAt(selfpos, targetpos).LookVector * (dist - serverReach)
					end
				end
				return call:SendToServer(attackTable, ...)
			end,
		}
	elseif remoteName == 'OwlAiming' then
		return {
			instance = call.instance,
			SendToServer = function(_, data, ...)
				store.owlAiming = type(data) == 'table' and data.starting == true
				return call:SendToServer(data, ...)
			end,
		}
	elseif
		ctx.TrapDisabler
		and ctx.TrapDisabler.Enabled
		and (
			remoteName == 'StepOnSnapTrap' and ctx.TrapSnap.Enabled
			or remoteName == 'TriggerInvisibleLandmine' and ctx.TrapMine.Enabled
			or remoteName == 'StepOnTeleportBlock' and ctx.TrapTeleport.Enabled
			or remoteName == 'StepOnVoidPortal' and ctx.TrapPortal.Enabled
		)
	then
		return { instance = call.instance, SendToServer = function() end }
	end

	return call
end

vape:Clean(function()
	if Client.Get ~= OldGet then
		Client.Get = OldGet
	end
end)
