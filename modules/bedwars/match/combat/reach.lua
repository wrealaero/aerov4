local ctx = ...
local entitylib = ctx.entitylib
local getReach = ctx.getReach
local lplr = ctx.lplr
local newRun = ctx.newRun
local replicatedStorage = ctx.replicatedStorage
local sortmethods = ctx.sortmethods
local store = ctx.store
local vape = ctx.vape
local Attack
local Mine
local oldAttackReach
local oldMineReach
local oldRegionTarget
local oldSwingAtMouse
local lastExtendedAt = 0
local SwordReach
local MineReach
local AirReach
local AirReachChance

local DEFAULT_SWORD_REACH = 14.4

local function setSwordReach(value)
	local constants = ctx.bedwars.CombatConstant
	if not constants then
		return
	end
	if oldAttackReach == nil then
		oldAttackReach = constants.RAYCAST_SWORD_CHARACTER_DISTANCE
	end
	constants.RAYCAST_SWORD_CHARACTER_DISTANCE = value
end

local function restoreSwordReach()
	local constants = ctx.bedwars.CombatConstant
	if constants and oldAttackReach then
		constants.RAYCAST_SWORD_CHARACTER_DISTANCE = oldAttackReach
	end
	oldAttackReach = nil
end

local function extendedSwordSwing()
	if not ctx.Reach.Enabled or not SwordReach.Enabled or not entitylib.isAlive then
		return
	end
	local held = store.hand and store.hand.tool
	local metadata = held and ctx.bedwars.ItemMeta[held.Name]
	local sword = metadata and metadata.sword
	if not sword or sword.chargedAttack then
		return
	end
	local controller = ctx.bedwars.SwordController
	if not controller or controller.disableSwingState then
		return
	end
	local character = lplr.Character
	local root = character and character.PrimaryPart
	if not root then
		return
	end
	local nativeRange = getReach(held)
	if type(nativeRange) ~= 'number' or nativeRange <= 0 then
		nativeRange = 14.4
	end
	if Attack.Value <= nativeRange then
		return
	end
	local target = entitylib.EntityPosition({
		Origin = root.Position,
		Range = Attack.Value,
		Wallcheck = true,
		Part = 'RootPart',
		Players = true,
		NPCs = true,
		Sort = sortmethods.Cursor,
	})
	local targetRoot = target and target.RootPart
	local targetChar = target and target.Character
	if not targetRoot or not targetChar or not targetChar.Parent then
		return
	end
	local targetPosition = targetRoot.Position
	local difference = targetPosition - root.Position
	local distance = difference.Magnitude
	if distance <= nativeRange + 0.05 or distance > Attack.Value then
		return
	end
	if AirReach and AirReach.Enabled then
		local humanoid = targetChar:FindFirstChildWhichIsA('Humanoid')
		local airborne = (humanoid and humanoid.FloorMaterial == Enum.Material.Air) or math.abs(targetRoot.AssemblyLinearVelocity.Y) > 3

		if airborne and math.random(1, 100) > AirReachChance.Value then
			return
		end
	end
	local active = character:GetAttribute('StatusEffect_fury_potion')
	local fury = (type(active) == 'number' and active > workspace:GetServerTimeNow()) or active == true

	local delayTime = math.max(0.11, (sword.attackSpeed or 0.3) * (fury and 0.8 or 1))
	local now = os.clock()
	if now - lastExtendedAt < delayTime then
		return
	end
	local direction = difference.Unit
	local shifted = root.Position + direction * math.max(distance - nativeRange + 0.001, 0)
	local weapon = held
	local inventory = replicatedStorage:FindFirstChild('Inventories')
	local equippedInventory = inventory and inventory:FindFirstChild(lplr.Name)
	local replicatedWeapon = equippedInventory and equippedInventory:FindFirstChild(held.Name)
	if replicatedWeapon then
		weapon = replicatedWeapon
	end

	local payload = {
		weapon = weapon,
		chargedAttack = { chargeRatio = 0 },
		entityInstance = targetChar,
		validate = {
			raycast = {
				cameraPosition = { value = ctx.gameCamera.CFrame.Position },
				cursorDirection = { value = direction },
			},
			targetPosition = { value = targetPosition },
			selfPosition = { value = shifted },
		},
	}

	local ok = pcall(function()
		local remote = ctx.bedwars.Client:Get(ctx.remotes.AttackEntity or 'SwordHit')
		if remote.instance and remote.instance.FireServer then
			remote.instance:FireServer(payload)
		else
			remote:SendToServer(payload)
		end
	end)

	if ok then
		lastExtendedAt = now
		store.attackReach = math.floor(distance * 100) / 100
		store.attackReachUpdate = tick() + 1
	end
end
local airReachState = false
local airReachRolled = false
local _airReachThread

ctx.Reach = vape.Categories.Combat:CreateModule({
	Name = 'Reach',
	Function = function(callback)
		local aeroAlive = newRun(ctx.Reach)
		if callback then
			if ctx.bedwars.SwordController and not oldSwingAtMouse then
				oldSwingAtMouse = ctx.bedwars.SwordController.swingSwordAtMouse

				if type(oldSwingAtMouse) == 'function' then
					ctx.bedwars.SwordController.swingSwordAtMouse = function(self, ...)
						if tick() - (self.lastSwing or 0) >= 0.111111111 then
							local swung, swingErr = pcall(extendedSwordSwing)
							if not swung then
								ctx.core.diagnostics:report('runtime', 'Reach', swingErr, 'extended swing')
							end
						end

						return oldSwingAtMouse(self, ...)
					end
				end
			end

			if ctx.bedwars.SwordController and not oldRegionTarget then
				oldRegionTarget = ctx.bedwars.SwordController.getTargetInRegion
				ctx.bedwars.SwordController.getTargetInRegion = function(self, range, ...)
					local cur = ctx.bedwars.CombatConstant and ctx.bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE
					if SwordReach.Enabled and type(range) == 'number' and cur and cur > (oldAttackReach or 14.4) then
						range = math.max(range, cur - 2)
					end
					return oldRegionTarget(self, range, ...)
				end
			end
			if SwordReach and SwordReach.Enabled then
				task.spawn(function()
					repeat
						task.wait(0.1)
					until (ctx.bedwars.CombatConstant and ctx.bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE)
						or not ctx.Reach.Enabled
					if not ctx.Reach.Enabled or not SwordReach.Enabled then
						return
					end
					setSwordReach(Attack.Value + 2)
				end)
			end

			task.spawn(function()
				repeat
					task.wait(0.1)
				until ctx.bedwars.BlockBreakController or not ctx.Reach.Enabled
				if not ctx.Reach.Enabled or not MineReach or not MineReach.Enabled then
					return
				end

				pcall(function()
					local blockBreaker = ctx.bedwars.BlockBreakController:getBlockBreaker()
					if blockBreaker then
						oldMineReach = oldMineReach or blockBreaker:getRange()
						blockBreaker:setRange(Mine.Value)
					end
				end)
			end)

			local _reachLoopThread = task.spawn(function()
				while aeroAlive() do
					task.wait(5)
					if not ctx.Reach.Enabled then
						break
					end
					if
						SwordReach.Enabled
						and not (AirReach and AirReach.Enabled)
						and ctx.bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE ~= Attack.Value + 2
					then
						setSwordReach(Attack.Value + 2)
					end
					if MineReach.Enabled then
						pcall(function()
							local blockBreaker = ctx.bedwars.BlockBreakController:getBlockBreaker()
							if blockBreaker and blockBreaker:getRange() ~= Mine.Value then
								oldMineReach = oldMineReach or blockBreaker:getRange()
								blockBreaker:setRange(Mine.Value)
							end
						end)
					end
				end
			end)
			airReachRolled = false
			_airReachThread = task.spawn(function()
				local function step()
					if not AirReach or not AirReach.Enabled or not SwordReach.Enabled then
						airReachRolled = false
					else
						local ent = store.KillauraTarget
						local tchar = ent and ent.Character
						local hum = tchar and tchar:FindFirstChildOfClass('Humanoid')
						local inAir = false
						if hum then
							inAir = hum.FloorMaterial == Enum.Material.Air
							if not inAir then
								local st = hum:GetState()
								inAir = st == Enum.HumanoidStateType.Jumping or st == Enum.HumanoidStateType.Freefall
							end
							if not inAir then
								local root = tchar.PrimaryPart
								local vy = root and root.AssemblyLinearVelocity.Y or 0
								inAir = math.abs(vy) > 3
							end
						end
						if not inAir then
							airReachRolled = false
							setSwordReach(Attack.Value + 2)
						else
							if not airReachRolled then
								airReachRolled = true
								airReachState = math.random(1, 100) <= AirReachChance.Value
							end
							setSwordReach(airReachState and (Attack.Value + 2) or (oldAttackReach or DEFAULT_SWORD_REACH))
						end
					end
				end
				while aeroAlive() do
					task.wait(0.05)
					if not ctx.Reach.Enabled then
						break
					end
					local ok, err = pcall(step)
					if not ok then
						ctx.core.diagnostics:report('module', 'Reach', tostring(err))
						task.wait(1)
					end
				end
			end)
			ctx.Reach:Clean(function()
				if _airReachThread then
					pcall(task.cancel, _airReachThread)
					_airReachThread = nil
				end
				airReachRolled = false
			end)
			ctx.Reach:Clean(function()
				if _reachLoopThread then
					pcall(task.cancel, _reachLoopThread)
					_reachLoopThread = nil
				end
			end)
		else
			if oldSwingAtMouse and ctx.bedwars.SwordController then
				ctx.bedwars.SwordController.swingSwordAtMouse = oldSwingAtMouse
				oldSwingAtMouse = nil
			end

			if oldRegionTarget then
				if ctx.bedwars.SwordController then
					ctx.bedwars.SwordController.getTargetInRegion = oldRegionTarget
				end
				oldRegionTarget = nil
			end
			restoreSwordReach()

			if oldMineReach then
				pcall(function()
					local blockBreaker = ctx.bedwars.BlockBreakController:getBlockBreaker()
					if blockBreaker then
						blockBreaker:setRange(oldMineReach)
					end
				end)
			end

			oldMineReach = nil
		end
	end,
	Tooltip = 'increases reach for attacking, mining',
})

SwordReach = ctx.Reach:CreateToggle({
	Name = 'Sword Reach',
	Default = true,
	Function = function(v)
		if Attack then
			Attack.Object.Visible = v
		end
		if ctx.Reach.Enabled then
			if v then
				setSwordReach(Attack.Value + 2)
			else
				restoreSwordReach()
			end
		end
	end,
})

Attack = ctx.Reach:CreateSlider({
	Name = 'Attack Range',
	Darker = true,
	Visible = true,
	Min = 0,
	Max = 20,
	Default = 18,
	Function = function(val)
		if ctx.Reach.Enabled and SwordReach and SwordReach.Enabled then
			setSwordReach(val + 2)
		end
	end,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
})

AirReach = ctx.Reach:CreateToggle({
	Name = 'Air Reach',
	Default = false,
	Tooltip = 'puts ur reach back to normal when they in the air so it looks legit',
	Function = function(v)
		if AirReachChance then
			AirReachChance.Object.Visible = v
		end
		if not v and ctx.Reach.Enabled and SwordReach and SwordReach.Enabled then
			setSwordReach(Attack.Value + 2)
		end
	end,
})

AirReachChance = ctx.Reach:CreateSlider({
	Name = 'Air Reach Chance',
	Min = 0,
	Max = 100,
	Default = 50,
	Suffix = '%',
	Darker = true,
	Visible = false,
	Tooltip = 'how often u still get reach while they jumpin',
})

MineReach = ctx.Reach:CreateToggle({
	Name = 'Mine Reach',
	Default = false,
	Function = function(v)
		if Mine then
			Mine.Object.Visible = v
		end
		if ctx.Reach.Enabled then
			pcall(function()
				local blockBreaker = ctx.bedwars.BlockBreakController:getBlockBreaker()
				if blockBreaker then
					if v then
						oldMineReach = oldMineReach or blockBreaker:getRange()
						blockBreaker:setRange(Mine.Value)
					elseif oldMineReach then
						blockBreaker:setRange(oldMineReach)
					end
				end
			end)
		end
	end,
})

Mine = ctx.Reach:CreateSlider({
	Name = 'Mine Range',
	Darker = true,
	Visible = false,
	Min = 0,
	Max = 30,
	Default = 18,
	Function = function(val)
		if ctx.Reach.Enabled then
			pcall(function()
				local blockBreaker = ctx.bedwars.BlockBreakController:getBlockBreaker()
				if blockBreaker then
					blockBreaker:setRange(val)
				end
			end)
		end
	end,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
})
