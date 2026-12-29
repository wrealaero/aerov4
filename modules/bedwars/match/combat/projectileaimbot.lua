local ctx = ...
local entitylib = ctx.entitylib
local getSortList = ctx.getSortList
local getTargetGravity = ctx.getTargetGravity
local inputService = ctx.inputService
local isFirstPerson = ctx.isFirstPerson
local isHeadshotShot = ctx.isHeadshotShot
local lplr = ctx.lplr
local notif = ctx.notif
local prediction = ctx.prediction
local runService = ctx.runService
local solveShot = ctx.solveShot
local sortmethods = ctx.sortmethods
local splashAimPoint = ctx.splashAimPoint
local store = ctx.store
local targetinfo = ctx.targetinfo
local vape = ctx.vape
local watchTargets = ctx.watchTargets
local ProjectileAimbot
local Targets
local FOV
local Range
local OtherProjectiles
local Blacklist
local SortMethod
local skidPAChargePercent
local DesirePAWorkMode
local rayCheck = RaycastParams.new()
rayCheck.FilterType = Enum.RaycastFilterType.Include
local _rayMap = nil
local function refreshRayCheck()
	local map = workspace:FindFirstChild('Map')
	if map ~= _rayMap or not map or not map.Parent then
		_rayMap = map
		if map and map.Parent then
			rayCheck.FilterDescendantsInstances = { map }
		else
			rayCheck.FilterType = Enum.RaycastFilterType.Exclude
			rayCheck.FilterDescendantsInstances = { lplr.Character, ctx.gameCamera }
			return
		end
		rayCheck.FilterType = Enum.RaycastFilterType.Include
	end
end
refreshRayCheck()
local old
local installed
local math_sqrt = math.sqrt
local math_rad = math.rad
local math_cos = math.cos
local math_clamp = math.clamp
local math_min = math.min
local math_max = math.max
local wasHovering = false
local _paVelHistory = {}
local CustomPredictions
local PredictHorizontal
local PredictVertical
local PAFOVCircle
local AutoCharge
local paFOVCircleDrawing = nil
local paFOVCircleConnection = nil
local paCircleShown
local paCircleX
local paCircleY
local paCircleRadius

local function runPAFOVCircle(call)
	if paFOVCircleConnection then
		paFOVCircleConnection:Disconnect()
		paFOVCircleConnection = nil
	end
	if paFOVCircleDrawing then
		paFOVCircleDrawing:Destroy()
		paFOVCircleDrawing = nil
	end
	if not call then
		return
	end

	paFOVCircleDrawing = Instance.new('Frame')
	paCircleShown = nil
	paCircleX = nil
	paCircleY = nil
	paCircleRadius = nil
	paFOVCircleDrawing.Name = 'PAFOVCircle'
	paFOVCircleDrawing.BackgroundTransparency = 1
	paFOVCircleDrawing.AnchorPoint = Vector2.new(0.5, 0.5)
	paFOVCircleDrawing.Visible = false
	local stroke = Instance.new('UIStroke')
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Parent = paFOVCircleDrawing
	local corner = Instance.new('UICorner')
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = paFOVCircleDrawing
	local outline = Instance.new('Frame')
	outline.BackgroundTransparency = 1
	outline.AnchorPoint = Vector2.new(0.5, 0.5)
	outline.Position = UDim2.fromScale(0.5, 0.5)
	outline.Size = UDim2.new(1, 4, 1, 4)
	outline.Parent = paFOVCircleDrawing
	local outlineStroke = Instance.new('UIStroke')
	outlineStroke.Thickness = 1
	outlineStroke.Color = Color3.fromRGB(0, 0, 0)
	outlineStroke.Transparency = 0.35
	outlineStroke.Parent = outline
	local outlineCorner = Instance.new('UICorner')
	outlineCorner.CornerRadius = UDim.new(1, 0)
	outlineCorner.Parent = outline
	paFOVCircleDrawing.Parent = vape.gui

	paFOVCircleConnection = runService.RenderStepped:Connect(function()
		if not paFOVCircleDrawing then
			return
		end
		if not FOV or not FOV.Value then
			paCircleShown = false
			paFOVCircleDrawing.Visible = false
			return
		end

		local shouldShow = false
		if PAFOVCircle and PAFOVCircle.Enabled and ProjectileAimbot and ProjectileAimbot.Enabled then
			local tool = store.hand and store.hand.tool
			local itemType = tool and tool.Name or ''
			local itemMeta = ctx.bedwars.ItemMeta and ctx.bedwars.ItemMeta[itemType]
			if store.owlAiming or itemType == 'owl_orb' then
				shouldShow = true
			elseif itemMeta and itemMeta.projectileSource then
				local src = itemMeta.projectileSource
				local isArrow = src.ammoItemTypes and table.find(src.ammoItemTypes, 'arrow')
				local isHeadhunter = itemType:find('headhunter')
				if isArrow or isHeadhunter then
					shouldShow = true
				elseif OtherProjectiles and OtherProjectiles.Enabled then
					local projectileType = src.projectileType
							and (type(src.projectileType) == 'function' and src.projectileType('arrow') or src.projectileType)
						or ''
					local blacklisted = false
					for _, black in ipairs(Blacklist and Blacklist.ListEnabled or {}) do
						if tostring(projectileType):find(black) then
							blacklisted = true
							break
						end
					end
					if not blacklisted then
						shouldShow = true
					end
				end
			end
		end

		if paCircleShown ~= shouldShow then
			paCircleShown = shouldShow
			paFOVCircleDrawing.Visible = shouldShow
		end

		if shouldShow then
			local mousePos
			if inputService.TouchEnabled then
				mousePos = ctx.gameCamera.ViewportSize / 2
			else
				local mp = inputService:GetMouseLocation()
				mousePos = Vector2.new(mp.X, mp.Y)
			end
			if paCircleX ~= mousePos.X or paCircleY ~= mousePos.Y then
				paCircleX = mousePos.X
				paCircleY = mousePos.Y
				paFOVCircleDrawing.Position = UDim2.fromOffset(mousePos.X, mousePos.Y)
			end
			if paCircleRadius ~= FOV.Value then
				paCircleRadius = FOV.Value
				paFOVCircleDrawing.Size = UDim2.fromOffset(FOV.Value * 2, FOV.Value * 2)
			end
		end
	end)
end

local paLockedTarget = nil
local paLockTime = 0
local paLeadStart = 0
local paVelSmooth = setmetatable({}, { __mode = 'k' })

local function paValidLock(originPos)
	local t = paLockedTarget
	if not t then
		return nil
	end
	if tick() - paLockTime > 0.4 then
		return nil
	end
	if not t.Character or not t.Character.Parent then
		return nil
	end
	if not t.RootPart or not t.RootPart.Parent then
		return nil
	end
	local hp = t.Humanoid and t.Humanoid.Health or t.Health
	if type(hp) == 'number' and hp <= 0 then
		return nil
	end
	if (t.RootPart.Position - originPos).Magnitude > Range.Value then
		return nil
	end
	local _, visible = ctx.gameCamera:WorldToViewportPoint(t.RootPart.Position)
	if not visible then
		return nil
	end
	return t
end

local function shouldPAWork()
	if not DesirePAWorkMode then
		return true
	end
	local inFirstPerson = isFirstPerson()
	if DesirePAWorkMode.Value == 'First Person' then
		return inFirstPerson
	elseif DesirePAWorkMode.Value == 'Third Person' then
		return not inFirstPerson
	end
	return true
end

local function isBlacklisted(projectileName)
	if not OtherProjectiles or not OtherProjectiles.Enabled then
		local isTurret = projectileName:find('turret') ~= nil or projectileName:find('vulcan') ~= nil
		return not projectileName:find('arrow') and not isTurret and not projectileName:find('owl')
	end
	for _, black in ipairs(Blacklist and Blacklist.ListEnabled or {}) do
		if projectileName:find(black) then
			return true
		end
	end
	return false
end

ProjectileAimbot = vape.Categories.Blatant:CreateModule({
	Name = 'ProjectileAimbot',
	Function = function(callback)
		if callback then
			local silent = vape.Modules.SilentAim
			if vape.Loaded and silent and silent.Enabled then
				silent:Toggle(false)
				notif('ProjectileAimbot', 'turned off SilentAim, they cant both run at once gng', 4)
			end
			if PAFOVCircle then
				runPAFOVCircle(PAFOVCircle.Enabled)
			end
			ProjectileAimbot:Clean(watchTargets())
			if not installed then
				old = ctx.bedwars.ProjectileController.calculateImportantLaunchValues
				local original = old
				local function solve(...)
					local self, projmeta, worldmeta, origin, shootpos = ...
					local originPos = entitylib.isAlive
							and (shootpos or (entitylib.character and entitylib.character.RootPart and entitylib.character.RootPart.Position))
						or Vector3.zero
					if not originPos then
						return original(...)
					end

					local plr = entitylib.EntityMouse({
						Part = 'RootPart',
						Range = FOV.Value,
						Players = Targets.Players.Enabled,
						NPCs = (Targets.NPCs and Targets.NPCs.Enabled) or false,
						Wallcheck = Targets.Walls.Enabled,
						Sort = sortmethods[SortMethod.Value or 'Cursor'],
						Origin = originPos,
					})
					if plr and plr ~= paLockedTarget then
						paLeadStart = tick()
					end
					if plr then
						paLockedTarget = plr
						paLockTime = tick()
					end

					if not plr then
						paLockedTarget = nil
						paLeadStart = 0
						wasHovering = false
						return original(...)
					end

					if not shouldPAWork() then
						wasHovering = false
						return original(...)
					end

					local targetBodyPart = plr.RootPart
					local headTool = (typeof(origin) == 'Instance' and origin) or (store.hand and store.hand.tool)
					local headPart = plr.Character and plr.Character:FindFirstChild('Head')
					if headPart and isHeadshotShot(headTool, projmeta.projectile) then
						targetBodyPart = headPart
					end
					if not targetBodyPart then
						wasHovering = false
						return original(...)
					end
					local dist = (targetBodyPart.Position - originPos).Magnitude
					if dist > Range.Value then
						wasHovering = false
						return original(...)
					end
					local pos = shootpos or self:getLaunchPosition(origin)
					if not pos then
						wasHovering = false
						return original(...)
					end
					local projectileName = projmeta.projectile or ''
					if isBlacklisted(projectileName) then
						wasHovering = false
						return original(...)
					end
					refreshRayCheck()
					local meta = projmeta:getProjectileMeta()
					local overrides

					if meta.getProjectileOverridesFunction then
						pcall(function()
							overrides = meta.getProjectileOverridesFunction(lplr)
						end)
					end

					overrides = type(overrides) == 'table' and overrides or {}

					local predictionLifetime = tonumber(overrides.predictionLifetimeOverride) or tonumber(meta.predictionLifetimeSec)
					local normalLifetime = tonumber(overrides.lifetimeOverride) or tonumber(meta.lifetimeSec) or 3
					local lifetime = worldmeta and (predictionLifetime or normalLifetime) or normalLifetime
					local gravityMultiplier = tonumber(projmeta.gravityMultiplier) or 1
					local gravity = (tonumber(meta.gravitationalAcceleration) or 196.2) * gravityMultiplier

					local toolMeta = origin and ctx.bedwars.ItemMeta[origin.Name]
					local sourceMeta = toolMeta and toolMeta.projectileSource
					local maxDraw = tonumber(sourceMeta and sourceMeta.maxStrengthChargeSec)
						or tonumber(sourceMeta and sourceMeta.maxDrawDurationSeconds)
						or (tostring(projmeta.projectile):find('arrow') and 0.65 or 0.8)

					local paMinScalar = tonumber(sourceMeta and sourceMeta.minStrengthScalar) or 1
					local baseSpeed = tonumber(overrides.launchVelocityOverride) or tonumber(meta.launchVelocity) or 100
					local nativeValues = original(...)
					local projSpeed
					local customDrawDuration
					local offsetpos

					if nativeValues and typeof(nativeValues.positionFrom) == 'Vector3' then
						offsetpos = nativeValues.positionFrom
					else
						local safeOffset = projmeta.fromPositionOffset

						if typeof(safeOffset) ~= 'Vector3' then
							safeOffset = Vector3.new(0, 2, 0)
						end

						offsetpos = pos + safeOffset
					end

					if nativeValues and type(nativeValues.gravitationalAcceleration) == 'number' then
						gravity = nativeValues.gravitationalAcceleration
					end

					if AutoCharge.Enabled then
						local drawPct = math.clamp(skidPAChargePercent.Value / 100, 0, 1)

						projSpeed = baseSpeed * (paMinScalar + (1 - paMinScalar) * drawPct)
						customDrawDuration = maxDraw * drawPct
					else
						if
							nativeValues
							and typeof(nativeValues.initialVelocity) == 'Vector3'
							and nativeValues.initialVelocity.Magnitude > 0
						then
							projSpeed = nativeValues.initialVelocity.Magnitude
						else
							local liveDraw = tonumber(projmeta.drawDurationSeconds) or 0
							local livePct = maxDraw > 0 and math.clamp(liveDraw / maxDraw, 0, 1) or 0

							projSpeed = baseSpeed * (paMinScalar + (1 - paMinScalar) * livePct)
						end

						customDrawDuration = nativeValues and tonumber(nativeValues.drawDurationSeconds)
							or tonumber(projmeta.drawDurationSeconds)
							or 0
					end
					local playerGravity = getTargetGravity(plr)
					local rawVel = plr.RootPart.AssemblyLinearVelocity or plr.RootPart.Velocity or Vector3.zero
					local aimTarget = targetBodyPart.Position
					if tostring(projmeta.projectile):find('fireball') then
						aimTarget = splashAimPoint(plr.RootPart, plr.HipHeight) or aimTarget
					end
					local solverVelocity = projmeta.projectile == 'telepearl' and Vector3.zero or rawVel
					local tAirborne = (plr.Humanoid and plr.Humanoid.FloorMaterial == Enum.Material.Air) or math.abs(rawVel.Y) > 0.01
					local tJump = plr.Jumping and 42.6 or nil
					local horizLead = 1
					local vertLead = 1
					if CustomPredictions and CustomPredictions.Enabled and projmeta.projectile ~= 'telepearl' then
						horizLead = PredictHorizontal.Value / 100
						vertLead = PredictVertical.Value / 100
					end
					if horizLead ~= 1 or vertLead ~= 1 then
						solverVelocity =
							Vector3.new(solverVelocity.X * horizLead, solverVelocity.Y * vertLead, solverVelocity.Z * horizLead)
					end

					local leadAlpha = nil
					local launchOrigin = offsetpos
					local solveOrigin = offsetpos
					local calc, _, flightTime = prediction.SolveTrajectory(
						solveOrigin,
						projSpeed,
						gravity,
						aimTarget,
						solverVelocity,
						playerGravity,
						plr.HipHeight,
						tJump,
						rayCheck,
						tAirborne,
						plr.RootPart.Position,
						plr.RootPart,
						nil,
						true,
						leadAlpha
					)

					if calc then
						local bow = ctx.bedwars.BowConstantsTable or {}
						local rel = sourceMeta and sourceMeta.relativeOverride
						local rx = bow.RelX or 0.8
						local ry = bow.RelY or -0.6
						local rz = bow.RelZ or 0
						if type(rel) == 'table' then
							rx, ry, rz = rel.relX or 0, rel.relY or 0, rel.relZ or 0
						end
						local shot = {
							plr = plr,
							origin = solveOrigin,
							speed = projSpeed,
							gravity = gravity,
							velocity = solverVelocity,
							playerGravity = playerGravity,
							rayCheck = rayCheck,
							airborne = tAirborne,
							jump = tJump,
							leadAlpha = leadAlpha,
							rx = rx,
							ry = ry,
							rz = rz,
						}
						local function aimFrom(offset)
							local point = aimTarget + (typeof(offset) == 'Vector3' and offset or Vector3.new(0, offset, 0))
							local c1, f1, s1 = solveShot(shot, point)
							return c1, f1, s1
						end
						local c0, f0, s0 = aimFrom(0)
						if c0 and f0 then
							calc, flightTime = c0, f0
							if
								not worldmeta
								and not prediction.IsTrajectoryClear(s0, (c0 - solveOrigin).Unit * projSpeed, gravity, f0 * 0.97, rayCheck)
							then
								local los = (aimTarget - solveOrigin) * Vector3.new(1, 0, 1)
								local side = los.Magnitude > 0.01 and Vector3.new(-los.Z, 0, los.X).Unit or Vector3.new(1, 0, 0)
								local up = Vector3.new(0, 1, 0)
								for _, offset in
									{
										up * 0.8,
										up * -0.8,
										side * 0.9,
										side * -0.9,
										up * 1.6,
										up * -1.6,
										side * 0.9 + up * 1.2,
										side * -0.9 + up * 1.2,
										up * 2.1,
										up * -2.4,
										side * 0.9 - up * 1.2,
										side * -0.9 - up * 1.2,
									}
								do
									local c3, f3, s3 = aimFrom(offset)
									if
										c3
										and f3
										and prediction.IsTrajectoryClear(
											s3,
											(c3 - solveOrigin).Unit * projSpeed,
											gravity,
											f3 * 0.97,
											rayCheck
										)
									then
										calc, flightTime = c3, f3
										break
									end
								end
							end
						end
					end
					local returnDist = tonumber(overrides.returnDistanceOverride) or tonumber(meta.returnDistance)
					if calc and flightTime and flightTime <= lifetime and (not returnDist or projSpeed * flightTime <= returnDist - 2) then
						paLockedTarget = plr
						paLockTime = tick()

						if targetinfo and targetinfo.Targets then
							targetinfo.Targets[plr] = tick() + 1
						end

						wasHovering = false
						return {
							initialVelocity = CFrame.lookAt(solveOrigin, calc).LookVector * projSpeed,
							positionFrom = launchOrigin,
							deltaT = lifetime,
							gravitationalAcceleration = gravity,
							drawDurationSeconds = customDrawDuration,
						}
					end
					wasHovering = false
					return original(...)
				end
				installed = function(...)
					if not ProjectileAimbot.Enabled then
						return original(...)
					end
					local ok, result = pcall(solve, ...)
					if ok then
						return result
					end
					ctx.core.diagnostics:report('module', 'ProjectileAimbot', tostring(result))
					return original(...)
				end
				ctx.bedwars.ProjectileController.calculateImportantLaunchValues = installed
			end
		else
			if installed and ctx.bedwars.ProjectileController.calculateImportantLaunchValues == installed then
				ctx.bedwars.ProjectileController.calculateImportantLaunchValues = old
				installed = nil
				old = nil
			end
			paLockedTarget = nil
			paLeadStart = 0
			wasHovering = false
			table.clear(_paVelHistory)
			runPAFOVCircle(false)
		end
	end,
	Tooltip = 'helps your shitty ass aim',
})

Targets = ProjectileAimbot:CreateTargets({
	Players = true,
	NPCs = true,
	Walls = true,
})

SortMethod = ProjectileAimbot:CreateDropdown({
	Name = 'Sort Method',
	List = getSortList({ 'Distance', 'Damage', 'Cursor' }),
	Default = 'Cursor',
})

DesirePAWorkMode = ProjectileAimbot:CreateDropdown({
	Name = 'PA Work Mode',
	List = { 'First Person', 'Third Person', 'Both' },
	Default = 'Both',
})

Range = ProjectileAimbot:CreateSlider({
	Name = 'Range',
	Min = 10,
	Max = 500,
	Default = 100,
})

FOV = ProjectileAimbot:CreateSlider({
	Name = 'FOV',
	Min = 1,
	Max = 1000,
	Default = 300,
})

PAFOVCircle = ProjectileAimbot:CreateToggle({
	Name = 'FOV Circle',
	Default = true,
	Function = function(call)
		runPAFOVCircle(call and ProjectileAimbot.Enabled)
	end,
})

OtherProjectiles = ProjectileAimbot:CreateToggle({
	Name = 'Other Projectiles',
	Default = true,
	Function = function(call)
		if Blacklist then
			Blacklist.Object.Visible = call
		end
	end,
})

Blacklist = ProjectileAimbot:CreateTextList({
	Name = 'Blacklist',
	Darker = true,
	Default = { 'telepearl', 'fireball' },
	Visible = OtherProjectiles.Enabled,
})

CustomPredictions = ProjectileAimbot:CreateToggle({
	Name = 'Custom Predictions',
	Default = false,
	Tooltip = 'lets u control how much it leads the target urself',
	Function = function(callback)
		if PredictHorizontal then
			PredictHorizontal.Object.Visible = callback
		end
		if PredictVertical then
			PredictVertical.Object.Visible = callback
		end
	end,
})
PredictHorizontal = ProjectileAimbot:CreateSlider({
	Name = 'Horizontal',
	Min = 0,
	Max = 300,
	Default = 100,
	Suffix = '%',
	Darker = true,
	Visible = false,
})
PredictVertical = ProjectileAimbot:CreateSlider({
	Name = 'Vertical',
	Min = 0,
	Max = 300,
	Default = 100,
	Suffix = '%',
	Darker = true,
	Visible = false,
})
AutoCharge = ProjectileAimbot:CreateToggle({
	Name = 'AutoCharge',
	Default = true,
	Function = function(v)
		if skidPAChargePercent and skidPAChargePercent.Object then
			skidPAChargePercent.Object.Visible = v
		end
	end,
})
skidPAChargePercent = ProjectileAimbot:CreateSlider({
	Name = 'Charge Percent',
	Min = 1,
	Max = 100,
	Default = 100,
})
