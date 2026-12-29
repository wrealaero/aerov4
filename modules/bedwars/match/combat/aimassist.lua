local ctx = ...
local balloonGravity = ctx.balloonGravity
local entitylib = ctx.entitylib
local getSortList = ctx.getSortList
local guiBlocked = ctx.guiBlocked
local inputService = ctx.inputService
local isEnemy = ctx.isEnemy
local isFirstPerson = ctx.isFirstPerson
local prediction = ctx.prediction
local runService = ctx.runService
local sortmethods = ctx.sortmethods
local splashAimPoint = ctx.splashAimPoint
local store = ctx.store
local targetinfo = ctx.targetinfo
local vape = ctx.vape
local AimAssist
local Targets
local Sort
local AimSpeed
local Smoothness
local SmoothnessToggle
local Distance
local AngleSlider
local KillauraTarget
local ClickAim
local GUICheck
local ChatCheck
local AimPart
local PriorityMode
local WorkWithProjectiles
local projRayCheck = RaycastParams.new()
projRayCheck.FilterType = Enum.RaycastFilterType.Include

local function getHeldProjectileMeta()
	local tool = store.hand and store.hand.tool
	local itemMeta = tool and ctx.bedwars.ItemMeta[tool.Name]
	local source = itemMeta and itemMeta.projectileSource
	if not source or not source.projectileType then
		return nil
	end
	local ammo = tool.Name
	if source.ammoItemTypes and #source.ammoItemTypes > 0 then
		ammo = nil
		for _, item in store.inventory.inventory.items do
			if table.find(source.ammoItemTypes, item.itemType) then
				ammo = item.itemType
				break
			end
		end
	end
	if not ammo then
		return nil
	end
	local projType = source.projectileType
	local ok = true
	if type(projType) == 'function' then
		ok, projType = pcall(projType, ammo)
	end
	local projMeta = ok and projType and ctx.bedwars.ProjectileMeta[projType]
	if projMeta and type(projMeta.launchVelocity) == 'number' then
		return projMeta
	end
	return nil
end
local lockedTarget = nil
local lastValidTarget = nil
local lastValidTime = 0
local GRACE_PERIOD = 0.15
local lastLook = nil
local lastLookAt = 0
local flickUntil = 0
local FLICK_ANGLE = math.rad(0.6)
local FLICK_PAUSE = 0.12
local DEADZONE = math.rad(0.4)

local function getAimStrength(speedVal, smoothVal)
	local n = math.clamp((speedVal - 1) / 19, 0, 1)
	local alpha = 0.02 * 50 ^ n
	local maxDeg = n >= 1 and math.huge or 120 * 12 ^ n
	if smoothVal then
		local smoothFactor = math.max(1 - ((smoothVal - 1) / 9) * 0.85, 0.05)
		alpha = alpha * smoothFactor
		maxDeg = maxDeg * smoothFactor
	end
	return math.min(alpha, 1), maxDeg, n
end

local function getClosestPartToCursor(character)
	local mousePos = inputService.TouchEnabled and (ctx.gameCamera.ViewportSize / 2) or inputService:GetMouseLocation()
	local mouseRay = ctx.gameCamera:ViewportPointToRay(mousePos.X, mousePos.Y, 0)
	local bestAngle = math.huge
	local bestPart = nil
	local partNames = {
		'Head',
		'UpperTorso',
		'LowerTorso',
		'HumanoidRootPart',
		'LeftUpperArm',
		'RightUpperArm',
		'LeftLowerArm',
		'RightLowerArm',
		'LeftUpperLeg',
		'RightUpperLeg',
		'LeftLowerLeg',
		'RightLowerLeg',
		'LeftFoot',
		'RightFoot',
		'LeftHand',
		'RightHand',
	}
	for _, partName in partNames do
		local part = character:FindFirstChild(partName)
		if part then
			local dirToPart = (part.Position - mouseRay.Origin).Unit
			local angle = math.acos(math.clamp(mouseRay.Direction:Dot(dirToPart), -1, 1))
			if angle < bestAngle then
				bestAngle = angle
				bestPart = part
			end
		end
	end
	return bestPart
end

local function isEntValid(ent)
	if not ent or not ent.RootPart or not ent.Character or not ent.Character.Parent then
		return false
	end
	if not entitylib.isAlive or not entitylib.character or not entitylib.character.RootPart then
		return false
	end
	local hum = ent.Character:FindFirstChildOfClass('Humanoid')
	if not hum or hum.Health <= 0 then
		return false
	end
	local dist = (ent.RootPart.Position - entitylib.character.RootPart.Position).Magnitude
	if dist > Distance.Value then
		return false
	end
	if not isEnemy(ent) then
		return false
	end
	return true
end

local function isInAngle(ent)
	if not ent or not ent.RootPart then
		return false
	end
	if not entitylib.character or not entitylib.character.RootPart then
		return false
	end
	local delta = (ent.RootPart.Position - entitylib.character.RootPart.Position)
	local localFacing = entitylib.character.RootPart.CFrame.LookVector * Vector3.new(1, 0, 1)
	local flatDelta = delta * Vector3.new(1, 0, 1)
	if flatDelta.Magnitude <= 0.001 then
		return false
	end
	local angle = math.acos(math.clamp(localFacing:Dot(flatDelta.Unit), -1, 1))
	return angle < math.rad(AngleSlider.Value / 2)
end

AimAssist = vape.Categories.Combat:CreateModule({
	Name = 'AimAssist',
	Function = function(callback)
		if callback then
			lockedTarget = nil
			lastValidTarget = nil
			lastValidTime = 0
			lastLook = nil
			flickUntil = 0
			local aimBindName = 'vapeAimAssist'
			AimAssist:Clean(function()
				pcall(function()
					runService:UnbindFromRenderStep(aimBindName)
				end)
			end)
			local function aimStep(dt)
				if not entitylib.isAlive or not entitylib.character or not entitylib.character.RootPart then
					lockedTarget = nil
					return
				end

				local projMeta
				local validWeapon = store.hand.toolType == 'sword'
				if WorkWithProjectiles and WorkWithProjectiles.Enabled and not validWeapon then
					projMeta = getHeldProjectileMeta()
					validWeapon = projMeta ~= nil
				end
				if not validWeapon then
					lockedTarget = nil
					return
				end

				if ClickAim and ClickAim.Enabled and projMeta then
					if not inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
						return
					end
				elseif ClickAim and ClickAim.Enabled then
					local sc = ctx.bedwars.SwordController
					local lastAttack = sc and rawget(sc, 'lastAttack')
					if not lastAttack or (workspace:GetServerTimeNow() - lastAttack) >= 0.4 then
						return
					end
				end

				if not isFirstPerson() then
					return
				end
				if GUICheck and GUICheck.Enabled then
					if guiBlocked() then
						lockedTarget = nil
						return
					end
				end
				if ChatCheck and ChatCheck.Enabled and inputService:GetFocusedTextBox() then
					lockedTarget = nil
					return
				end

				local ent = nil

				if KillauraTarget and KillauraTarget.Enabled then
					local ka = store.KillauraTarget
					if ka and ka.RootPart and ka.Character and ka.Character.Parent then
						local hum = ka.Character:FindFirstChildOfClass('Humanoid')
						local dist = ka.RootPart
							and entitylib.character
							and entitylib.character.RootPart
							and (ka.RootPart.Position - entitylib.character.RootPart.Position).Magnitude
						if hum and hum.Health > 0 and dist and dist <= Distance.Value then
							ent = ka
						end
					end
				else
					if PriorityMode and PriorityMode.Enabled and lockedTarget then
						if isEntValid(lockedTarget) and isInAngle(lockedTarget) then
							ent = lockedTarget
						else
							lockedTarget = nil
						end
					end

					if not ent then
						local found = entitylib.EntityPosition({
							Range = Distance.Value,
							Part = 'RootPart',
							Wallcheck = Targets.Walls.Enabled,
							Players = Targets.Players.Enabled,
							NPCs = Targets.NPCs.Enabled,
							Sort = sortmethods[Sort.Value],
						})

						if found then
							lastValidTarget = found
							lastValidTime = tick()
							ent = found
						elseif lastValidTarget and (tick() - lastValidTime) < GRACE_PERIOD then
							local hum = lastValidTarget.Character and lastValidTarget.Character:FindFirstChildOfClass('Humanoid')
							if hum and hum.Health > 0 and lastValidTarget.Character.Parent and isInAngle(lastValidTarget) then
								ent = lastValidTarget
							else
								lastValidTarget = nil
							end
						end

						if ent and PriorityMode and PriorityMode.Enabled then
							lockedTarget = ent
						end
					end
				end

				if not ent then
					return
				end

				if not (KillauraTarget and KillauraTarget.Enabled) then
					if not isEntValid(ent) then
						if PriorityMode and PriorityMode.Enabled then
							lockedTarget = nil
						end
						lastValidTarget = nil
						return
					end
					if not isInAngle(ent) then
						if PriorityMode and PriorityMode.Enabled then
							lockedTarget = nil
						end
						return
					end
				end

				targetinfo.Targets[ent] = tick() + 1

				local aimPosition
				if AimPart.Value == 'Head' then
					local head = ent.Character and ent.Character:FindFirstChild('Head')
					aimPosition = head and head.Position or ent.RootPart.Position
				elseif AimPart.Value == 'Torso' then
					local torso = ent.Character and (ent.Character:FindFirstChild('UpperTorso') or ent.Character:FindFirstChild('Torso'))
					aimPosition = torso and torso.Position or ent.RootPart.Position
				elseif AimPart.Value == 'Closest' then
					local closest = ent.Character and getClosestPartToCursor(ent.Character)
					aimPosition = closest and closest.Position or ent.RootPart.Position
				else
					aimPosition = ent.RootPart.Position
				end

				if projMeta then
					local heldName = store.hand and store.hand.tool and store.hand.tool.Name or ''
					if heldName:find('fireball') then
						aimPosition = splashAimPoint(ent.RootPart, ent.HipHeight) or aimPosition
					end
					local projSpeed = projMeta.launchVelocity
					local gravity = tonumber(projMeta.gravitationalAcceleration) or 196.2
					if gravity < 1 then
						gravity = 0
					end
					local playerGravity = workspace.Gravity
					local balloons = ent.Character and ent.Character:GetAttribute('InflatedBalloons')
					if balloons and balloons > 0 then
						playerGravity = balloonGravity(balloons, ent.Character)
					end
					local rawVel = ent.RootPart.AssemblyLinearVelocity
					local tHum = ent.Character and ent.Character:FindFirstChildOfClass('Humanoid')
					local airborne = (tHum and tHum.FloorMaterial == Enum.Material.Air) or math.abs(rawVel.Y) > 3
					local map = workspace:FindFirstChild('Map')
					if map then
						projRayCheck.FilterDescendantsInstances = { map }
					end
					local bow = ctx.bedwars.BowConstantsTable or {}
					local launchPos = entitylib.character.RootPart.Position
					pcall(function()
						local native = ctx.bedwars.ProjectileController:getLaunchPosition(store.hand.tool)
						if typeof(native) == 'Vector3' then
							launchPos = native
						end
					end)
					launchPos += Vector3.new(0, 2, 0)
					local spawnPos = prediction.GetSpawnPosition(launchPos, aimPosition, bow.RelX or 0.8, bow.RelY or -0.6, bow.RelZ or 0)
					local calc = prediction.SolveTrajectory(
						spawnPos,
						projSpeed,
						gravity,
						aimPosition,
						rawVel,
						playerGravity,
						ent.HipHeight,
						ent.Jumping and 42.6 or nil,
						projRayCheck,
						airborne,
						ent.RootPart.Position,
						ent.RootPart,
						nil,
						true
					)
					if calc and (calc - spawnPos).Magnitude > 0.01 then
						local shotDir = (calc - spawnPos).Unit
						local camPos = ctx.gameCamera.CFrame.Position
						local reach = (camPos - launchPos).Magnitude * (bow.CameraMultiplier or 10)
						local fromCam = launchPos - camPos
						local along = fromCam:Dot(shotDir)
						local disc = along * along - (fromCam:Dot(fromCam) - reach * reach)
						if disc >= 0 then
							local ahead = launchPos + shotDir * (-along + math.sqrt(disc))
							local unit = (ahead - camPos).Unit
							local lift = bow.YTargetOffset or 0.05
							local k = lift * unit.Y
							local scale = k + math.sqrt(math.max(k * k - lift * lift + 1, 0))
							local look = unit * scale - Vector3.new(0, lift, 0)
							if look.Magnitude > 0.01 then
								aimPosition = camPos + look.Unit * 100
							end
						end
					end
				end

				local camCFrame = ctx.gameCamera.CFrame
				local look = camCFrame.LookVector
				local toTarget = aimPosition - camCFrame.Position
				if toTarget.Magnitude < 0.001 then
					return
				end
				toTarget = toTarget.Unit
				local errAngle = math.acos(math.clamp(look:Dot(toTarget), -1, 1))
				local smoothVal = (SmoothnessToggle and SmoothnessToggle.Enabled and Smoothness) and Smoothness.Value or nil
				local alpha, maxDeg, power = getAimStrength(AimSpeed.Value, smoothVal)
				local now = tick()
				if lastLook and now - lastLookAt < 0.1 then
					local prevErr = math.acos(math.clamp(lastLook:Dot(toTarget), -1, 1))
					if errAngle - prevErr > FLICK_ANGLE then
						flickUntil = now + FLICK_PAUSE * (1 - power)
					end
				end
				lastLook = look
				lastLookAt = now
				if now < flickUntil or errAngle < math.max(DEADZONE * (1 - power), 0.0001) then
					return
				end

				alpha = 1 - (1 - alpha) ^ (dt * 60)
				local weight = 1 - 0.6 * (1 - power) * math.clamp(errAngle / math.rad(40), 0, 1)
				local step = math.min(errAngle * alpha * weight, math.rad(maxDeg) * dt)
				local targetCFrame = CFrame.lookAt(camCFrame.Position, aimPosition)
				ctx.gameCamera.CFrame = camCFrame:Lerp(targetCFrame, math.clamp(step / errAngle, 0, 1))
				lastLook = ctx.gameCamera.CFrame.LookVector
			end
			runService:BindToRenderStep(aimBindName, Enum.RenderPriority.Camera.Value + 1, function(dt)
				local ok, err = pcall(aimStep, dt)
				if not ok then
					lockedTarget = nil
					lastValidTarget = nil
					ctx.core.diagnostics:report('module', 'AimAssist', tostring(err))
				end
			end)
		else
			lockedTarget = nil
			lastValidTarget = nil
		end
	end,
	Tooltip = 'aa with smooth tracking',
})

Targets = AimAssist:CreateTargets({
	Players = true,
	Walls = true,
})

Sort = AimAssist:CreateDropdown({
	Name = 'Target Mode',
	List = getSortList({ 'Damage', 'Distance' }),
	Tooltip = 'prioritize targets',
})

AimPart = AimAssist:CreateDropdown({
	Name = 'Aim Part',
	List = { 'Torso', 'Head', 'Closest' },
	Default = 'Torso',
})

AimSpeed = AimAssist:CreateSlider({
	Name = 'Aim Speed',
	Min = 1,
	Max = 20,
	Default = 6,
	Decimal = 10,
	Tooltip = 'how hard aim assist pulls, 1 is a light nudge and 20 locks on',
})

Distance = AimAssist:CreateSlider({
	Name = 'Distance',
	Min = 1,
	Max = 30,
	Default = 25,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
})

AngleSlider = AimAssist:CreateSlider({
	Name = 'Max Angle',
	Min = 1,
	Max = 360,
	Default = 60,
})

SmoothnessToggle = AimAssist:CreateToggle({
	Name = 'Smoothness',
	Default = false,
	Tooltip = 'makes aim assist feels more legit',
	Function = function(callback)
		if Smoothness then
			Smoothness.Object.Visible = callback
		end
	end,
})

Smoothness = AimAssist:CreateSlider({
	Name = 'Smoothness Amount',
	Min = 1,
	Max = 10,
	Default = 5,
	Visible = false,
})

PriorityMode = AimAssist:CreateToggle({
	Name = 'Priority Mode',
	Default = false,
	Tooltip = 'stays on one target until target is lost',
})

ClickAim = AimAssist:CreateToggle({
	Name = 'Click Aim',
	Default = true,
	Tooltip = 'only aims when clicking',
})

KillauraTarget = AimAssist:CreateToggle({
	Name = 'Use Killaura Target',
})

GUICheck = AimAssist:CreateToggle({
	Name = 'GUI check',
	Default = true,
	Tooltip = 'wont aim while a menu is open',
})

ChatCheck = AimAssist:CreateToggle({
	Name = 'Chat Check',
	Tooltip = 'wont aim while ur typin in chat',
})

WorkWithProjectiles = AimAssist:CreateToggle({
	Name = 'Work With Projectiles',
	Default = false,
	Tooltip = 'aims where they gonna be when ur holdin a bow or any projectile',
})

task.defer(function()
	if Smoothness and Smoothness.Object then
		Smoothness.Object.Visible = SmoothnessToggle and SmoothnessToggle.Enabled or false
	end
end)
