local ctx = ...
local collection = ctx.collection
local collectionService = ctx.collectionService
local entitylib = ctx.entitylib
local getItem = ctx.getItem
local getNetManaged = ctx.getNetManaged
local getPlacedBlock = ctx.getPlacedBlock
local isAboveVoid = ctx.isAboveVoid
local isHoldingItem = ctx.isHoldingItem
local lplr = ctx.lplr
local newRun = ctx.newRun
local playersService = ctx.playersService
local replicatedStorage = ctx.replicatedStorage
local sortmethods = ctx.sortmethods
local store = ctx.store
local vape = ctx.vape
local AutoKit
local Legit
local Targets
local Toggles = {}
local Running = {}
local netFolder
local abilityRemote

local function getNet(name)
	if not netFolder then
		pcall(function()
			netFolder = getNetManaged()
		end)
	end
	return netFolder and netFolder:FindFirstChild(name)
end

local function useAbility(name, data)
	if not abilityRemote then
		pcall(function()
			abilityRemote = replicatedStorage['events-@easy-games/game-core:shared/game-core-networking@getEvents.Events'].useAbility
		end)
	end
	if abilityRemote then
		pcall(function()
			if data ~= nil then
				abilityRemote:FireServer(name, data)
			else
				abilityRemote:FireServer(name)
			end
		end)
	end
end

local function range(legit, blatant)
	return Legit.Enabled and legit or blatant
end

local function NewSession()
	local Session = { Tasks = {}, Active = true }

	function Session:Clean(Task)
		table.insert(self.Tasks, Task)
		return Task
	end

	function Session:Stop()
		self.Active = false
		if self.Thread and coroutine.status(self.Thread) ~= 'dead' then
			pcall(task.cancel, self.Thread)
		end
		for i = #self.Tasks, 1, -1 do
			local Task = self.Tasks[i]
			pcall(function()
				if type(Task) == 'function' then
					Task()
				elseif typeof(Task) == 'RBXScriptConnection' then
					Task:Disconnect()
				elseif typeof(Task) == 'Instance' then
					Task:Destroy()
				elseif type(Task) == 'table' then
					if Task.Disconnect then
						Task:Disconnect()
					elseif Task.Destroy then
						Task:Destroy()
					end
				end
			end)
		end
		table.clear(self.Tasks)
	end

	return Session
end

local function findTarget(dist, extra)
	if not entitylib.isAlive then
		return nil
	end
	local options = {
		Range = dist,
		Part = 'RootPart',
		Players = Targets.Players.Enabled,
		NPCs = Targets.NPCs.Enabled,
		Wallcheck = Targets.Walls.Enabled or nil,
		Sort = sortmethods.Distance,
	}
	for k, v in extra or {} do
		options[k] = v
	end
	return entitylib.EntityPosition(options)
end

local function KitCollection(Session, Tag, Range, Callback)
	local Objects = type(Tag) == 'table' and Tag or collection(Tag, Session)
	repeat
		if entitylib.isAlive then
			local here = entitylib.character.RootPart.Position
			for _, v in Objects do
				if not Session.Active then
					break
				end
				local part = typeof(v) == 'Instance'
					and (v:IsA('BasePart') and v or (v:IsA('Model') and (v.PrimaryPart or v:FindFirstChildWhichIsA('BasePart', true))))
				if part and part.Parent and (part.Position - here).Magnitude <= Range() then
					local ok, err = pcall(Callback, v, part)
					if not ok and Session.LastError ~= tostring(err) then
						Session.LastError = tostring(err)
						ctx.core.diagnostics:report('runtime', 'AutoKit', err)
					end
				end
			end
		end
		task.wait(0.1)
	until not Session.Active
end

local function sameTeam(plr)
	local mine = lplr:GetAttribute('Team')
	local theirs = plr:GetAttribute('Team')
	if mine ~= nil and theirs ~= nil then
		return mine == theirs
	end
	return lplr.Team ~= nil and plr.Team == lplr.Team
end

local AutoKitFunctions = {
	trapper = function(Session)
		local traps = setmetatable({}, { __mode = 'k' })
		local nextBoom = 0
		local function isExplosive(trap)
			local kind = tostring(trap:GetAttribute('trapType') or trap:GetAttribute('TrapType') or trap:GetAttribute('Type') or ''):lower()
			return kind:find('explosive', 1, true)
				or trap.Name:lower():find('explosive', 1, true)
				or trap:FindFirstChild('explosive_trap', true)
		end
		local function isMine(trap)
			local owner = tonumber(
				trap:GetAttribute('PlacedByUserId')
					or trap:GetAttribute('OwnerUserId')
					or trap:GetAttribute('PlayerUserId')
					or trap:GetAttribute('ownerId')
			)
			if owner then
				return owner == lplr.UserId
			end
			local team = trap:GetAttribute('TrapperTeamId') or trap:GetAttribute('TeamId')
			return team ~= nil and tostring(team) == tostring(lplr:GetAttribute('Team'))
		end
		local function radiusOf(trap)
			for _, name in { 'TriggerRadius', 'DetonationRadius', 'ExplosionRadius', 'ActivationRadius', 'Radius' } do
				local value = tonumber(trap:GetAttribute(name))
				if value and value > 0 then
					return value
				end
			end
			local best = 0
			for _, part in trap:GetDescendants() do
				if part:IsA('BasePart') then
					local name = part.Name:lower()
					if
						name:find('radius', 1, true)
						or name:find('range', 1, true)
						or name:find('circle', 1, true)
						or name:find('trigger', 1, true)
						or name:find('hitbox', 1, true)
					then
						best = math.max(best, math.max(part.Size.X, part.Size.Z) / 2)
					end
				end
			end
			return best > 0 and best or 8
		end
		local function track(trap)
			task.wait()
			if trap.Parent and isExplosive(trap) and isMine(trap) then
				traps[trap] = true
			end
		end
		Session:Clean(collectionService:GetInstanceAddedSignal('trapper_trap'):Connect(track))
		Session:Clean(collectionService:GetInstanceRemovedSignal('trapper_trap'):Connect(function(trap)
			traps[trap] = nil
		end))
		for _, trap in collectionService:GetTagged('trapper_trap') do
			task.spawn(track, trap)
		end
		repeat
			if tick() >= nextBoom then
				for trap in traps do
					local part = trap.Parent
						and (trap:IsA('BasePart') and trap or trap.PrimaryPart or trap:FindFirstChildWhichIsA('BasePart', true))
					if not part then
						traps[trap] = nil
						continue
					end
					local reach = radiusOf(trap)
					for _, plr in playersService:GetPlayers() do
						local root = plr ~= lplr
							and not sameTeam(plr)
							and plr.Character
							and plr.Character:FindFirstChild('HumanoidRootPart')
						local hum = root and plr.Character:FindFirstChildOfClass('Humanoid')
						if hum and hum.Health > 0 and (root.Position - part.Position).Magnitude <= reach then
							nextBoom = tick() + 0.25
							useAbility('trapper_detonate')
							break
						end
					end
					if tick() < nextBoom then
						break
					end
				end
			end
			task.wait(0.03)
		until not Session.Active
	end,

	jellyfish = function(Session)
		local jellies = collection('jellyfish', Session, function(list, obj)
			task.delay(0, function()
				if obj:GetAttribute('PlacedByUserId') == lplr.UserId then
					table.insert(list, obj)
				end
			end)
		end)
		repeat
			if entitylib.isAlive and ctx.bedwars.AbilityController:canUseAbility('electrify_jellyfish') then
				for _, jelly in jellies do
					if jelly.PrimaryPart and findTarget(range(14, 18), { Origin = jelly.PrimaryPart.Position, Wallcheck = nil }) then
						ctx.bedwars.AbilityController:useAbility('electrify_jellyfish')
						break
					end
				end
			end
			task.wait(0.1)
		until not Session.Active
	end,

	tinker = function(Session)
		local abilityNames = {
			'hephaestus_self_repair',
			'tinker_self_repair',
			'hephaestus_repair',
			'tinker_repair',
			'HEPHAESTUS_SELF_REPAIR',
			'TINKER_SELF_REPAIR',
			'HEPHAESTUS_REPAIR',
			'TINKER_REPAIR',
			'self_repair',
			'SELF_REPAIR',
			'shield_repair',
			'SHIELD_REPAIR',
			'kit_repair',
			'KIT_REPAIR',
		}
		local repairingUntil = 0
		local function kitShield(char)
			local best = 0
			for name, value in char:GetAttributes() do
				if
					name:find('Shield')
					and type(value) == 'number'
					and value > best
					and name ~= 'Shield_POTION'
					and name ~= 'TotalShield'
				then
					best = value
				end
			end
			return best
		end
		local function repair()
			local names = table.clone(abilityNames)
			for _, obj in { lplr.Character, lplr } do
				if obj then
					for _, value in obj:GetAttributes() do
						if type(value) == 'string' and value:lower():find('repair') and not table.find(names, value) then
							table.insert(names, 1, value)
						end
					end
				end
			end
			for _, name in names do
				local ok, can = pcall(ctx.bedwars.AbilityController.canUseAbility, ctx.bedwars.AbilityController, name)
				if ok and can then
					pcall(ctx.bedwars.AbilityController.useAbility, ctx.bedwars.AbilityController, name)
					return true
				end
			end
			return false
		end
		local function attackUnlocked()
			return not Legit.Enabled and tick() < repairingUntil
		end
		local oldClicking = ctx.bedwars.SwordController.isClickingTooFast
		ctx.bedwars.SwordController.isClickingTooFast = function(self, ...)
			if attackUnlocked() then
				return false
			end
			return oldClicking(self, ...)
		end
		Session:Clean(function()
			ctx.bedwars.SwordController.isClickingTooFast = oldClicking
		end)
		local function watchStun(char)
			if not char then
				return
			end
			Session:Clean(char:GetAttributeChangedSignal('StunnedUntilTime'):Connect(function()
				local value = char:GetAttribute('StunnedUntilTime')
				if attackUnlocked() and value and value > workspace:GetServerTimeNow() then
					pcall(function()
						char:SetAttribute('StunnedUntilTime', 0)
					end)
				end
			end))
		end
		watchStun(lplr.Character)
		Session:Clean(lplr.CharacterAdded:Connect(watchStun))
		local maxShield = 0
		local lastRepair = 0
		local wasAlive = false
		repeat
			task.wait(0.1)
			local char = entitylib.isAlive and lplr.Character
			if not char then
				maxShield, wasAlive = 0, false
				continue
			end
			local current = kitShield(char)
			if not wasAlive or current > maxShield then
				maxShield = current
			end
			wasAlive = true
			if maxShield > 0 and current <= maxShield * 0.5 and tick() - lastRepair >= 6 and repair() then
				lastRepair = tick()
				repairingUntil = tick() + 2
			end
		until not Session.Active
	end,

	soul_broker = function(Session)
		local linked = {}
		repeat
			local ent = findTarget(range(14, 60))
			local count = 0
			for _ in linked do
				count += 1
			end
			if ent and ent.Character and count < 8 and not linked[ent.Character] then
				local char = ent.Character
				useAbility('soul_link')
				task.wait(0.1)
				local remote = getNet('AttemptSoulLink')
				local ok, result = pcall(function()
					return remote:InvokeServer(char)
				end)
				if ok and type(result) == 'table' and result.result then
					linked[char] = true
					Session:Clean(char.AncestryChanged:Connect(function()
						if not char.Parent then
							linked[char] = nil
						end
					end))
				end
			end
			task.wait(0.3)
		until not Session.Active
	end,

	warrior = function(Session)
		repeat
			if (lplr:GetAttribute('Grit') or 0) >= 100 and findTarget(range(14, 40)) then
				useAbility('warrior_strike')
			end
			task.wait(0.1)
		until not Session.Active
	end,

	builder = function(Session)
		local fortified = {}
		local shapes = {}
		local function pyramid(size)
			if shapes[size] then
				return shapes[size]
			end
			local list = {}
			for h = size, 0, -1 do
				for w = h, 0, -1 do
					table.insert(list, Vector3.new(w, size - h, (h + 1) - w) * 3)
					table.insert(list, Vector3.new(-w, size - h, (h + 1) - w) * 3)
					table.insert(list, Vector3.new(w, size - h, -(h - w)) * 3)
					table.insert(list, Vector3.new(-w, size - h, -(h - w)) * 3)
				end
			end
			shapes[size] = list
			return list
		end
		repeat
			local team = lplr:GetAttribute('Team')
			local bedCFrame
			for _, bed in collectionService:GetTagged('bed') do
				if team and bed.Parent and bed:GetAttribute('Team' .. team .. 'NoBreak') then
					bedCFrame = bed:IsA('BasePart') and bed.CFrame or bed:GetPivot()
					break
				end
			end
			local remote = getNet('FortifyBlock')
			if bedCFrame and remote then
				for layer = 1, 3 do
					local sent = false
					for _, offset in pyramid(layer) do
						if not Session.Active then
							break
						end
						local block, rounded = getPlacedBlock((bedCFrame * CFrame.new(offset)).Position)
						if block and block.Name ~= 'bed' and fortified[tostring(rounded)] ~= block then
							pcall(function()
								remote:FireServer(rounded)
							end)
							fortified[tostring(rounded)] = block
							sent = true
							task.wait(0.05)
						end
					end
					if sent then
						break
					end
				end
			end
			task.wait(0.1)
		until not Session.Active
	end,

	dragon_slayer = function(Session)
		local controller = ctx.bedwars.DragonSlayerController
		local oldPunch = controller and controller.playPunchAnimation
		local punchOk, Maid, AnimUtil, Players, AnimType, Run = false, nil, nil, nil, nil, nil
		if oldPunch and debug.getupvalue then
			punchOk, Maid, AnimUtil, Players, AnimType, Run = pcall(function()
				return debug.getupvalue(oldPunch, 1),
					debug.getupvalue(oldPunch, 2),
					debug.getupvalue(oldPunch, 3),
					debug.getupvalue(oldPunch, 4),
					debug.getupvalue(oldPunch, 6)
			end)
		end
		if punchOk and Maid and AnimUtil and Players and AnimType and Run then
			controller.playPunchAnimation = function(self, look)
				if Legit.Enabled then
					return oldPunch(self, look)
				end
				local maid = Maid.new()
				local track = AnimUtil:playAnimation(Players.LocalPlayer, AnimType.DRAGON_SLAYER_PUNCH)
				maid:GiveTask(function()
					if track then
						track:Stop()
					end
				end)
				maid:GiveTask(Run.Heartbeat:Connect(function()
					local char = Players.LocalPlayer.Character
					if not (char and char.PrimaryPart) then
						maid:DoCleaning()
						return
					end
					char:PivotTo(CFrame.new(char:GetPrimaryPartCFrame().Position) * look)
				end))
				task.delay(0.46, function()
					maid:DoCleaning()
				end)
				return maid
			end
			Session:Clean(function()
				controller.playPunchAnimation = oldPunch
			end)
		end
		local cooldown = {}
		repeat
			local punched = false
			if entitylib.isAlive and controller and controller.dragonEmblems then
				local here = entitylib.character.RootPart.Position
				local list = {}
				for model, emblem in controller.dragonEmblems do
					if emblem.stackCount >= 3 and model.PrimaryPart and (here - model.PrimaryPart.Position).Magnitude <= range(14, 18) then
						table.insert(list, model)
					end
				end
				table.sort(list, function(a, b)
					return (here - a.PrimaryPart.Position).Magnitude < (here - b.PrimaryPart.Position).Magnitude
				end)
				for _, model in list do
					if not Session.Active then
						break
					end
					if
						not cooldown[model]
						and ctx.bedwars.AbilityController:canUseAbility('dragon_slayer_punch', { disableBlockedAbilityAlert = true })
					then
						if Legit.Enabled then
							task.wait(1)
						end
						cooldown[model] = true
						task.delay(0.4, function()
							cooldown[model] = nil
						end)
						local char = lplr.Character
						if char and char.PrimaryPart and model.PrimaryPart then
							local from = char:GetPivot().Position
							local look = CFrame.new(from, model.PrimaryPart.Position * Vector3.new(1, 0, 1) + Vector3.new(0, from.Y, 0))
							char:PivotTo(look)
							pcall(function()
								controller:playPunchAnimation(look - look.Position)
							end)
							useAbility('dragon_slayer_punch')
							punched = true
							task.wait(0.2)
						end
					end
				end
			end
			task.wait(punched and 0.15 or 0.1)
		until not Session.Active
	end,

	spirit_gardener = function(Session)
		local gardener = ctx.bedwars.SpiritGardenerController
		local oldCharge = gardener and gardener.disableActionsOnCharge
		local chargeOk, SyncEvents = false, nil
		if oldCharge and debug.getupvalue then
			chargeOk, SyncEvents = pcall(debug.getupvalue, oldCharge, 3)
		end
		if chargeOk and SyncEvents then
			gardener.disableActionsOnCharge = function(self, maid, character)
				if Legit.Enabled or character ~= lplr.Character then
					return oldCharge(self, maid, character)
				end
				local Knit = ctx.bedwars.KnitClient
				Knit.Controllers.SwordController:toggleSwordSwing(true)
				Knit.Controllers.BlockPlacementController:disableBlockPlacer()
				local block = SyncEvents.BeginProjectileTargeting:connect(function(event)
					event:setCancelled(true)
				end)
				local jump = Knit.Controllers.JumpHeightController:getJumpModifier():addModifier({ jumpHeightMultiplier = 0 })
				maid:GiveTask(function()
					Knit.Controllers.SwordController:toggleSwordSwing(false)
					Knit.Controllers.BlockPlacementController:enableBlockPlacer()
					block:Destroy()
					jump.Destroy()
				end)
			end
			Session:Clean(function()
				gardener.disableActionsOnCharge = oldCharge
			end)
		end
		local seeds = ctx.bedwars.SpiritGardenerSeedController
		local oldPickup = seeds and seeds.checkForPickup
		if oldPickup then
			seeds.checkForPickup = function(self)
				local char = lplr.Character
				if not char or not char.PrimaryPart then
					return nil
				end
				local here = char.PrimaryPart.Position
				for _, kind in self:validCollectableEntityTypes() do
					for _, orb in collectionService:GetTagged(kind) do
						local spawned = orb:GetAttribute('SpawnTime')
						if spawned and workspace:GetServerTimeNow() - spawned >= 1 and (here - orb:GetPivot().Position).Magnitude <= 12 then
							self:collectEntity(lplr, orb, kind)
						end
					end
				end
			end
			Session:Clean(function()
				seeds.checkForPickup = oldPickup
			end)
			pcall(function()
				seeds:listenToPickup()
			end)
		end
		repeat
			local watered = false
			if entitylib.isAlive then
				local here = entitylib.character.RootPart.Position
				for _, flower in collectionService:GetTagged('SpiritGardenerFlower') do
					if
						flower:IsA('Model')
						and flower.PrimaryPart
						and flower:GetAttribute('PlacedByUserId') == lplr.UserId
						and not flower:GetAttribute('HasFullyGrown')
						and (here - flower.PrimaryPart.Position).Magnitude <= range(14, 20)
					then
						useAbility('spirit_gardener_water')
						watered = true
						break
					end
				end
			end
			task.wait(watered and 0.6 or 0.5)
		until not Session.Active
	end,

	hannah = function(Session)
		KitCollection(Session, 'HannahExecuteInteraction', function()
			return range(28, 30)
		end, function(victim, part)
			if not Legit.Enabled and isAboveVoid(part.Position) then
				return
			end
			local remote = ctx.bedwars.Client:Get(ctx.remotes.HannahPromptTrigger).instance
			if remote:InvokeServer({ user = lplr, victimEntity = victim }) then
				local icon = victim:FindFirstChild('Hannah Execution Icon')
				if icon then
					icon:Destroy()
				end
			end
			task.wait(0.05)
		end)
	end,

	mimic = function(Session)
		repeat
			if entitylib.isAlive and Targets.Players.Enabled then
				local here = entitylib.character.RootPart.Position
				for _, ent in entitylib.List do
					if not Session.Active then
						break
					end
					if
						ent.Targetable
						and ent.Player
						and ent.Character
						and ent.RootPart
						and (ent.RootPart.Position - here).Magnitude <= range(14, 18)
						and collectionService:HasTag(ent.Character, 'MimicBLockPickPocketPlayer')
					then
						if not Targets.Walls.Enabled or not entitylib.Wallcheck(here, ent.RootPart.Position, true, ent) then
							pcall(function()
								ctx.bedwars.Client:Get(ctx.remotes.MimicBlockPickPocketPlayer).instance:InvokeServer(ent.Player)
							end)
							task.wait(0.5)
						end
					end
				end
			end
			task.wait(0.1)
		until not Session.Active
	end,

	spirit_assassin = function(Session)
		KitCollection(Session, 'EvelynnSoul', function()
			return range(14, 150)
		end, function(spirit)
			ctx.bedwars.SpiritAssassinController:useSpirit(lplr, spirit)
			task.wait(0.1)
		end)
	end,

	void_dragon = function(Session)
		local dragon = ctx.bedwars.VoidDragonController
		local oldFlap = dragon and dragon.flapWings
		if oldFlap then
			dragon.flapWings = function(self, ...)
				local result = oldFlap(self, ...)
				if not Legit.Enabled and result ~= false and self.inDragonForm then
					self.SpeedMaid:GiveTask(ctx.bedwars.SprintController:getMovementStatusModifier():addModifier({
						blockSprint = true,
						constantSpeedMultiplier = 2,
					}))
				end
				return result
			end
			Session:Clean(function()
				dragon.flapWings = oldFlap
			end)
		end
		repeat
			if dragon and dragon.inDragonForm and findTarget(range(14, 60)) then
				local remote = getNet('DragonBreath')
				if remote then
					pcall(function()
						remote:FireServer({ player = lplr })
					end)
				end
				task.wait(1)
			end
			task.wait(0.1)
		until not Session.Active
	end,

	cactus = function(Session)
		repeat
			if ctx.bedwars.AbilityController:canUseAbility('cactus_fire') and findTarget(range(14, 40)) then
				pcall(function()
					ctx.bedwars.AbilityController:useAbility('cactus_fire')
				end)
				task.wait(0.5)
			end
			task.wait(0.1)
		until not Session.Active
	end,

	card = function(Session)
		repeat
			if ctx.bedwars.AbilityController:canUseAbility('CARD_THROW') then
				local ent = findTarget(12)
				if ent and ent.Character then
					useAbility('CARD_THROW', { targetEntityInstance = ent.Character })
					task.wait(0.5)
				end
			end
			task.wait(0.1)
		until not Session.Active
	end,

	mage = function(Session)
		KitCollection(Session, 'ElementTome', function()
			return range(14, 30)
		end, function(tome)
			local secret = tome:GetAttribute('TomeSecret')
			if not secret then
				return
			end
			pcall(function()
				ctx.bedwars.GameAnimationUtil:playAnimation(lplr, ctx.bedwars.AnimationType.PUNCH)
			end)
			pcall(function()
				ctx.bedwars.ViewmodelController:playAnimation(ctx.bedwars.AnimationType.FP_USE_ITEM)
			end)
			local result = ctx.bedwars.Client:Get(ctx.remotes.LearnElementTome).instance:InvokeServer({ secret = secret })
			if type(result) == 'table' and result.success then
				tome:Destroy()
				task.wait(0.5)
			end
		end)
	end,

	warlock = function(Session)
		local last
		repeat
			if entitylib.isAlive and store.hand.tool and store.hand.tool.Name == 'warlock_staff' then
				local dist = range(10, 20)
				if last then
					local hum = last:FindFirstChildOfClass('Humanoid')
					local root = last:FindFirstChild('HumanoidRootPart')
					if
						not last.Parent
						or not hum
						or hum.Health <= 0
						or not root
						or (root.Position - entitylib.character.RootPart.Position).Magnitude > dist
					then
						last = nil
					end
				end
				if not last then
					local ent = findTarget(dist)
					if ent and ent.Character then
						last = ent.Character
						pcall(function()
							ctx.bedwars.AbilityController:useAbility('WARLOCK_LINK')
						end)
						task.wait(0.1)
						pcall(function()
							ctx.bedwars.Client:Get(ctx.remotes.WarlockTarget):CallServer({ target = last })
						end)
					end
				end
			else
				last = nil
			end
			task.wait(0.3)
		until not Session.Active
	end,

	drill = function(Session)
		local useDrill = getNet('PlayerUseDrillController')
		local drillAttack = getNet('DrillAttack')
		local lastShot = 0
		local function release()
			pcall(function()
				local Knit = ctx.bedwars.KnitClient
				local tablet = Knit.Controllers.DrillTabletController
				if tablet then
					if tablet.sessionMaid then
						tablet.sessionMaid:DoCleaning()
					end
					tablet.enabled = false
					tablet.lastAttackTime = 0
				end
				local item = Knit.Controllers.DrillItemController
				if item and item.sessionMaid then
					item.sessionMaid:DoCleaning()
				end
				ctx.gameCamera.CameraSubject = entitylib.character and entitylib.character.Humanoid or ctx.gameCamera.CameraSubject
				ctx.gameCamera.CameraType = Enum.CameraType.Custom
			end)
		end
		local drills = {}
		ctx.scanDescendants(workspace, function(obj)
			if obj.Name == 'Drill' and obj:IsA('Model') then
				drills[obj] = true
			end
		end, Session)
		Session:Clean(workspace.DescendantAdded:Connect(function(obj)
			if obj:IsA('Model') and obj.Name == 'Drill' then
				drills[obj] = true
			end
		end))
		repeat
			local acted = false
			if entitylib.isAlive and useDrill and drillAttack and tick() - lastShot >= 0.3 then
				for drill in drills do
					if not drill.Parent then
						drills[drill] = nil
						continue
					end
					if drill:GetAttribute('PlacedByUserId') == lplr.UserId then
						local head = drill:FindFirstChild('Head') or drill.PrimaryPart or drill:FindFirstChildWhichIsA('BasePart')
						local ent = head and findTarget(range(14, 18), { Origin = head.Position })
						if ent and ent.RootPart then
							pcall(function()
								useDrill:InvokeServer({ drill = drill })
							end)
							release()
							pcall(function()
								drillAttack:FireServer({ targetPosition = ent.RootPart.Position })
							end)
							pcall(function()
								useDrill:InvokeServer({})
							end)
							release()
							lastShot = tick()
							acted = true
							break
						end
					end
				end
			end
			task.wait(acted and 0.05 or 0.15)
		until not Session.Active
	end,

	ghost_catcher = function(Session)
		KitCollection(Session, 'ghost', function()
			return range(14, 30)
		end, function(ghost)
			if Legit.Enabled and not isHoldingItem({ 'vacuum' }) then
				return
			end
			local id = ghost:GetAttribute('Id')
				or ghost:GetAttribute('id')
				or ghost:GetAttribute('CollectableId')
				or tonumber(ghost.Name:match('%d+'))
			local remote = getNet('CollectCollectableEntity')
			if id and remote then
				remote:FireServer({ id = id })
				task.wait(0.1)
			end
		end)
	end,

	rebellion_leader = function(Session)
		repeat
			local hum = entitylib.isAlive and entitylib.character.Humanoid
			if hum and hum.MaxHealth > 0 and hum.Health / hum.MaxHealth <= 0.5 then
				useAbility('rebellion_shield')
				if lplr:GetAttribute('LeaderAuraType') ~= 'healing' then
					useAbility('rebellion_aura_swap')
				end
			end
			task.wait(0.1)
		until not Session.Active
	end,

	miner = function(Session)
		KitCollection(Session, 'petrified-player', function()
			return range(6, 10)
		end, function(rock)
			local id = rock:GetAttribute('PetrifyId') or rock:GetAttribute('petrifyId')
			if id then
				ctx.bedwars.Client:Get(ctx.remotes.DestroyPetrifiedPlayer):SendToServer({ petrifyId = id })
			end
		end)
	end,

	dragon_sword = function(Session)
		repeat
			local ent = findTarget(range(14, 18))
			local remote = getNet('DragonSwordFire')
			if ent and ent.Character and remote then
				pcall(function()
					remote:FireServer({ target = ent.Character })
				end)
				task.wait(0.5)
			end
			task.wait(0.1)
		until not Session.Active
	end,

	ice_queen = function(Session)
		repeat
			if entitylib.isAlive then
				local here = entitylib.character.RootPart.Position
				for _, ent in entitylib.List do
					local allowed = ent.Player and Targets.Players.Enabled or not ent.Player and Targets.NPCs.Enabled
					if
						allowed
						and ent.Targetable
						and ent.Character
						and ent.RootPart
						and (ent.RootPart.Position - here).Magnitude <= range(14, 60)
						and (ent.Character:GetAttribute('IceQueenStacks') or 0) >= 4
					then
						if not Targets.Walls.Enabled or not entitylib.Wallcheck(here, ent.RootPart.Position, true, ent) then
							useAbility('ice_queen')
							task.wait(0.5)
							break
						end
					end
				end
			end
			task.wait(0.1)
		until not Session.Active
	end,

	styx = function(Session)
		local entrance = nil
		local exit = ''
		local function enemyClose()
			if not entitylib.isAlive then
				return false
			end
			local here = entitylib.character.RootPart.Position
			for _, ent in entitylib.List do
				if ent.Targetable and ent.RootPart and (ent.RootPart.Position - here).Magnitude <= 10 then
					return true
				end
			end
			return false
		end
		Session:Clean(ctx.bedwars.Client:Get(ctx.remotes.StyxSpawnEntrancePortal):Connect(function(data)
			if data.entrancePortalData.player == lplr then
				entrance = data.entrancePortalData
			end
		end))
		Session:Clean(ctx.bedwars.Client:Get(ctx.remotes.StyxSpawnExitPortal):Connect(function(data)
			exit = data.exitPortalData.uuid
			task.spawn(function()
				repeat
					task.wait(0.1)
				until not Session.Active or enemyClose()
				if Session.Active and exit ~= '' then
					pcall(function()
						getNet('StyxTryOpenExitPortalFromClient'):InvokeServer(exit)
					end)
				end
			end)
		end))
		Session:Clean(ctx.bedwars.Client:Get(ctx.remotes.StyxExitPortal):Connect(function()
			if entrance then
				task.wait(0.1)
				ctx.bedwars.Client:Get(ctx.remotes.StyxPortal):SendToServer({ entrancePortalData = entrance })
			end
		end))
	end,

	sorcerer = function(Session)
		KitCollection(Session, 'alchemy_crystal', function()
			return 10
		end, function(crystal)
			local id = crystal:GetAttribute('Id')
				or crystal:GetAttribute('id')
				or crystal:GetAttribute('CollectableId')
				or tonumber(crystal.Name:match('%d+'))
			local remote = getNet('CollectCollectableEntity')
			if id and remote then
				pcall(function()
					ctx.bedwars.GameAnimationUtil:playAnimation(lplr.Character, ctx.bedwars.AnimationType.PUNCH)
				end)
				pcall(function()
					ctx.bedwars.ViewmodelController:playAnimation(ctx.bedwars.AnimationType.FP_USE_ITEM)
				end)
				remote:FireServer({ id = id, collectableName = 'AlchemyCrystal' })
				task.wait(0.1)
			end
		end)
	end,

	hatter = function(Session)
		local app = lplr.PlayerGui:WaitForChild('NotificationApp', 10)
		if not app or not Session.Active then
			return
		end
		Session:Clean(app.DescendantAdded:Connect(function(obj)
			if obj:IsA('TextLabel') and obj.Text:lower():find('teleport') then
				task.spawn(function()
					task.wait(0.05)
					for _ = 1, 10 do
						if not Session.Active then
							break
						end
						if ctx.bedwars.AbilityController:canUseAbility('HATTER_TELEPORT') then
							ctx.bedwars.AbilityController:useAbility('HATTER_TELEPORT')
							break
						end
						task.wait(0.05)
					end
				end)
			end
		end))
	end,

	necromancer = function(Session)
		KitCollection(Session, 'Gravestone', function()
			return range(12, 40)
		end, function(grave)
			local secret = grave:GetAttribute('GravestoneSecret')
			if not secret then
				return
			end
			local result = ctx.bedwars.Client:Get(ctx.remotes.ActivateGravestone).instance:InvokeServer({
				skeletonData = {
					armorType = grave:GetAttribute('ArmorType'),
					weaponType = grave:GetAttribute('SwordType'),
					associatedPlayerUserId = grave:GetAttribute('GravestonePlayerUserId'),
				},
				secret = secret,
				position = grave:GetAttribute('GravestonePosition'),
			})
			if type(result) == 'table' and result.success then
				local controller = ctx.bedwars.Knit.Controllers.NecromancerController
				if controller then
					pcall(function()
						controller:useGravestone(lplr, grave)
					end)
				end
			end
			task.wait(0.1)
		end)
	end,

	midnight = function(Session)
		repeat
			if ctx.bedwars.AbilityController:canUseAbility('midnight') and findTarget(range(14, 40)) then
				pcall(function()
					ctx.bedwars.AbilityController:useAbility('midnight')
				end)
				task.wait(0.5)
			end
			task.wait(0.1)
		until not Session.Active
	end,

	defender = function(Session)
		repeat
			local controller = entitylib.isAlive and ctx.bedwars.Knit.Controllers.DefenderKitController
			if controller and controller.currentSchematic then
				for blockPos, blockType in controller.currentSchematic do
					if not Session.Active or not entitylib.isAlive then
						break
					end
					pcall(function()
						local mode = ctx.bedwars.Store:getState().Kit.defenderScannerMode
						if mode == 'upgrade' then
							controller:requestScannerAction(blockPos, 'upgrade', blockType)
						elseif mode == 'refund' then
							controller:requestScannerAction(blockPos, 'refund')
						else
							controller:requestPlaceDefenderBlock(blockPos)
						end
					end)
					task.wait(0.05)
				end
			end
			task.wait(0.1)
		until not Session.Active
	end,

	block_kicker = function(Session)
		repeat
			if entitylib.isAlive then
				local blocks = (lplr.Character and lplr.Character:GetAttribute('BlockKickerKit_BlockCount'))
					or lplr:GetAttribute('BlockKickerKit_BlockCount')
					or 0
				if blocks <= 0 and ctx.bedwars.AbilityController:canUseAbility('BLOCK_STOMP') then
					pcall(function()
						ctx.bedwars.AbilityController:useAbility('BLOCK_STOMP')
					end)
					task.wait(0.8)
				end
			end
			task.wait(0.1)
		until not Session.Active
	end,

	jailor = function(Session)
		KitCollection(Session, 'jailor_soul', function()
			return range(14, 40)
		end, function(soul)
			ctx.bedwars.JailorController:collectEntity(lplr, soul, 'JailorSoul')
			task.wait(0.1)
		end)
	end,

	grim_reaper = function(Session)
		repeat
			local controller = ctx.bedwars.GrimReaperController
			local char = entitylib.isAlive and lplr.Character
			local health = char and char:GetAttribute('Health')
			local maxHealth = char and char:GetAttribute('MaxHealth')
			if
				controller
				and controller.soulsByPosition
				and health
				and maxHealth
				and health <= maxHealth / 4
				and not char:GetAttribute('GrimReaperChannel')
			then
				local here = entitylib.character.RootPart.Position
				for _, soul in controller.soulsByPosition do
					if not Session.Active then
						break
					end
					local part = typeof(soul) == 'Instance' and (soul:IsA('BasePart') and soul or soul.PrimaryPart)
					local secret = part and soul:GetAttribute('GrimReaperSoulSecret')
					if secret and (here - part.Position).Magnitude <= range(14, 150) then
						pcall(function()
							ctx.bedwars.Client:Get(ctx.remotes.ConsumeSoul):CallServer({ secret = secret })
						end)
						task.wait(0.1)
					end
				end
			end
			task.wait(0.1)
		until not Session.Active
	end,

	gun_blade = function(Session)
		repeat
			local ent = findTarget(range(10, 40))
			local remote = getNet('HandGunFireRequest')
			if ent and ent.RootPart and remote then
				local dir = (ent.RootPart.Position - entitylib.character.RootPart.Position).Unit
				pcall(function()
					remote:InvokeServer({ lookVector = dir })
				end)
				useAbility('hand_gun')
			end
			task.wait()
		until not Session.Active
	end,

	sheep_herder = function(Session)
		local tame = ctx.bedwars.Client:GetNamespace('SheepHerder'):Get('TameSheep')
		repeat
			local model = workspace:FindFirstChild('SheepModel')
			if entitylib.isAlive and model then
				local here = entitylib.character.RootPart.Position
				for _, sheep in model:GetChildren() do
					if not Session.Active then
						break
					end
					if sheep.PrimaryPart and (not Legit.Enabled or (here - sheep.PrimaryPart.Position).Magnitude <= 14) then
						task.wait(0.1)
						tame:SendToServer(sheep.SheepData.Value)
					end
				end
			end
			task.wait(0.1)
		until not Session.Active
	end,
	santa = function(Session)
		local backoff = {}
		local function mine(chimney)
			return chimney:GetAttribute('IsClaimed') == true and chimney:GetAttribute('ClaimPlayerId') == lplr.UserId
		end
		local function call(name, id)
			local ok, res = pcall(function()
				return ctx.bedwars.Client:Get(name):CallServer(id)
			end)
			if not ok then
				local remote = getNet(name)
				ok, res = pcall(function()
					return remote:InvokeServer(id)
				end)
			end
			return ok and type(res) == 'table' and res.isSuccess == true
		end
		repeat
			if entitylib.isAlive then
				local here = entitylib.character.RootPart.Position
				local limit = range(10, math.huge)
				local list = {}
				local owned = 0
				for _, chimney in collectionService:GetTagged('SantaChimney') do
					if chimney.Parent and chimney:IsA('BasePart') then
						table.insert(list, chimney)
						if mine(chimney) then
							owned += 1
						end
					end
				end
				table.sort(list, function(a, b)
					local function rank(chimney)
						if not chimney:GetAttribute('IsClaimed') then
							return 0
						end
						return chimney:GetAttribute('Effect') == 'Defend' and 1 or 2
					end
					local ra = rank(a)
					local rb = rank(b)
					if ra ~= rb then
						return ra < rb
					end
					return (a.Position - here).Magnitude < (b.Position - here).Magnitude
				end)
				for _, chimney in list do
					if not Session.Active then
						break
					end
					local id = chimney:GetAttribute('ChimneyID')
					local present = chimney:GetAttribute('ClaimPresent')
					if
						id
						and (backoff[id] or 0) <= os.clock()
						and present
						and getItem(present)
						and (chimney.Position - here).Magnitude <= limit
					then
						if not chimney:GetAttribute('IsClaimed') then
							if owned < 3 then
								local success = call('ClaimChimney', id)
								backoff[id] = os.clock() + (success and 0.4 or 3)
								if success then
									owned += 1
								end
							end
						elseif mine(chimney) then
							local success = call('UpgradeChimney', id)
							backoff[id] = os.clock() + (success and 0.4 or 5)
						end
					end
				end
			end
			task.wait(0.15)
		until not Session.Active
	end,
}

local Tooltips = {
	santa = 'legit = claims and upgrades chimneys within 10 studs, off = from anywhere, only with the right present',
	jellyfish = 'legit = shocks enemies 14 studs from ur jelly, off = 18 studs',
	tinker = 'repairs ur shield at 50%, legit = just repairs, off = also lets u attack while repairing',
	soul_broker = 'legit = links enemies within 14 studs, off = 60 studs',
	warrior = 'legit = strikes enemies within 14 studs, off = 40 studs',
	dragon_slayer = 'legit = punches within 14 studs with a delay and normal slow, off = 18 studs, no delay, no slow',
	spirit_gardener = 'legit = waters flowers within 14 studs with normal slow, off = 20 studs with no slow',
	hannah = 'legit = executes within 28 studs, off = 30 studs and skips anyone over the void',
	mimic = 'legit = pickpockets within 14 studs, off = 18 studs',
	spirit_assassin = 'legit = uses spirits within 14 studs, off = 150 studs',
	void_dragon = 'legit = breathes on enemies within 14 studs with normal flying, off = 60 studs with fast fly',
	cactus = 'legit = shoots enemies within 14 studs, off = 40 studs',
	mage = 'legit = learns tomes within 14 studs, off = 30 studs',
	warlock = 'legit = links enemies within 10 studs, off = 20 studs',
	drill = 'legit = ur drill shoots enemies within 14 studs, off = 18 studs',
	ghost_catcher = 'legit = catches ghosts within 14 studs with ur vacuum out, off = 30 studs any time',
	miner = 'legit = frees petrified players within 6 studs, off = 10 studs',
	dragon_sword = 'legit = fires at enemies within 14 studs, off = 18 studs',
	ice_queen = 'legit = freezes enemies within 14 studs, off = 60 studs',
	necromancer = 'legit = raises gravestones within 12 studs, off = 40 studs',
	midnight = 'legit = uses nyx with enemies within 14 studs, off = 40 studs',
	jailor = 'legit = grabs souls within 14 studs, off = 40 studs',
	grim_reaper = 'legit = eats souls within 14 studs, off = 150 studs',
	gun_blade = 'legit = shoots enemies within 10 studs, off = 40 studs',
	sheep_herder = 'legit = tames sheep within 14 studs, off = any distance',
}

local function StopKits()
	for Kit, Session in Running do
		Running[Kit] = nil
		Session:Stop()
	end
end

local function EquippedKits()
	if type(store.equippedKits) == 'table' and #store.equippedKits > 0 then
		return store.equippedKits
	end
	return { store.equippedKit }
end

local function SyncKits()
	local Kits = EquippedKits()
	for Kit, Session in Running do
		if not table.find(Kits, Kit) or not Toggles[Kit].Enabled then
			Running[Kit] = nil
			Session:Stop()
		end
	end
	for _, Kit in Kits do
		if AutoKitFunctions[Kit] and Toggles[Kit] and Toggles[Kit].Enabled and not Running[Kit] then
			local Session = NewSession()
			Running[Kit] = Session
			Session.Thread = task.spawn(function()
				local ok, err = pcall(AutoKitFunctions[Kit], Session)
				if not ok then
					ctx.core.diagnostics:report('runtime', 'AutoKit.' .. Kit, err)
					task.wait(5)
					if Running[Kit] == Session then
						Running[Kit] = nil
						Session.Thread = nil
						Session:Stop()
					end
				end
			end)
		end
	end
end

AutoKit = vape.Categories.Kits:CreateModule({
	Name = 'AutoKit',
	Function = function(Callback)
		local aeroAlive = newRun(AutoKit)
		if Callback then
			AutoKit:Clean(StopKits)
			repeat
				if store.matchState ~= 0 then
					SyncKits()
				end
				task.wait(0.5)
			until not aeroAlive()
		else
			StopKits()
		end
	end,
	Tooltip = 'uses ur kit for u, works for every kit below when u have it equipped',
})
Legit = AutoKit:CreateToggle({
	Name = 'Legit',
	Default = true,
})
Targets = AutoKit:CreateTargets({
	Players = true,
	NPCs = true,
})

local function KitName(Kit)
	local Meta = ctx.bedwars.BedwarsKitMeta[Kit]
	return Meta and Meta.name or Kit
end

local SortTable = {}
for Kit in AutoKitFunctions do
	table.insert(SortTable, Kit)
end
table.sort(SortTable, function(A, B)
	return KitName(A) < KitName(B)
end)
for _, Kit in SortTable do
	Toggles[Kit] = AutoKit:CreateToggle({
		Name = KitName(Kit),
		Default = true,
		Tooltip = Tooltips[Kit],
		Function = function()
			if AutoKit.Enabled then
				SyncKits()
			end
		end,
	})
end
