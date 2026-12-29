local ctx = ...
local entitylib = ctx.entitylib
local getSortList = ctx.getSortList
local getTargetGravity = ctx.getTargetGravity
local getTargetVelocity = ctx.getTargetVelocity
local inputService = ctx.inputService
local isHeadshotShot = ctx.isHeadshotShot
local lplr = ctx.lplr
local notif = ctx.notif
local partTakesProjectiles = ctx.partTakesProjectiles
local prediction = ctx.prediction
local runService = ctx.runService
local shotBodyParts = ctx.shotBodyParts
local solveShot = ctx.solveShot
local sortmethods = ctx.sortmethods
local splashAimPoint = ctx.splashAimPoint
local store = ctx.store
local targetinfo = ctx.targetinfo
local vape = ctx.vape
local watchTargets = ctx.watchTargets
local SilentAim
local Targets
local SortMethod
local Range
local FOV
local SAFOVCircle
local OtherProjectiles
local Blacklist
local AutoCharge
local skidChargePercent
local rayCheck = RaycastParams.new()
rayCheck.FilterType = Enum.RaycastFilterType.Include
rayCheck.FilterDescendantsInstances = { workspace:FindFirstChild('Map') }
local namecall
local namecallHooked = false
local fovConn

local function getMousePosition()
	if inputService.TouchEnabled then
		return ctx.gameCamera.ViewportSize / 2
	end
	return inputService:GetMouseLocation()
end

local shotTool
local shotProj
local function getTargetPart(plr)
	local tool = (typeof(shotTool) == 'Instance' and shotTool) or (store.hand and store.hand.tool)
	local head = plr.Character and plr.Character:FindFirstChild('Head')
	if head and isHeadshotShot(tool, shotProj) then
		return head
	end
	return plr.RootPart
end

local function isBlacklisted(projType)
	local key = (projType == 'glue_trap' or projType == 'glue_projectile') and 'gloop' or projType
	if Blacklist and table.find(Blacklist.ListEnabled or Blacklist.Value or {}, key) then
		return true
	end
	return false
end

local fovDrawing
local circleShown
local circleX
local circleY
local circleRadius
local function isHoldingProjectile()
	local tool = store.hand and store.hand.tool
	local itemType = tool and tool.Name or ''
	local itemMeta = ctx.bedwars.ItemMeta and ctx.bedwars.ItemMeta[itemType]
	if not (itemMeta and itemMeta.projectileSource) then
		return false
	end
	local src = itemMeta.projectileSource
	local isArrow = src.ammoItemTypes and table.find(src.ammoItemTypes, 'arrow')
	local isHeadhunter = itemType:find('headhunter')
	if isArrow or isHeadhunter then
		return true
	end
	if OtherProjectiles and OtherProjectiles.Enabled then
		local projectileType = src.projectileType
				and (type(src.projectileType) == 'function' and src.projectileType('arrow') or src.projectileType)
			or ''
		for _, black in ipairs(Blacklist and Blacklist.ListEnabled or {}) do
			if tostring(projectileType):find(black) then
				return false
			end
		end
		return true
	end
	return false
end
local function runFOVCircle(state)
	if fovConn then
		fovConn:Disconnect()
		fovConn = nil
	end
	if fovDrawing then
		fovDrawing:Destroy()
		fovDrawing = nil
	end
	if not state then
		return
	end
	fovDrawing = Instance.new('Frame')
	circleShown = nil
	circleX = nil
	circleY = nil
	circleRadius = nil
	fovDrawing.Name = 'SAFOVCircle'
	fovDrawing.BackgroundTransparency = 1
	fovDrawing.AnchorPoint = Vector2.new(0.5, 0.5)
	fovDrawing.Visible = false
	local stroke = Instance.new('UIStroke')
	stroke.Thickness = 1
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Parent = fovDrawing
	local corner = Instance.new('UICorner')
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = fovDrawing
	fovDrawing.Parent = vape.gui
	fovConn = runService.RenderStepped:Connect(function()
		if not fovDrawing or not FOV or not FOV.Value then
			return
		end
		local shouldShow = SilentAim and SilentAim.Enabled and SAFOVCircle and SAFOVCircle.Enabled and isHoldingProjectile()
		if circleShown ~= shouldShow then
			circleShown = shouldShow
			fovDrawing.Visible = shouldShow
		end
		if shouldShow then
			local mousePos
			if inputService.TouchEnabled then
				mousePos = ctx.gameCamera.ViewportSize / 2
			else
				local mp = inputService:GetMouseLocation()
				mousePos = Vector2.new(mp.X, mp.Y)
			end
			if circleX ~= mousePos.X or circleY ~= mousePos.Y then
				circleX = mousePos.X
				circleY = mousePos.Y
				fovDrawing.Position = UDim2.fromOffset(mousePos.X, mousePos.Y)
			end
			if circleRadius ~= FOV.Value then
				circleRadius = FOV.Value
				fovDrawing.Size = UDim2.fromOffset(FOV.Value * 2, FOV.Value * 2)
			end
		end
	end)
end

local function solveSilent(args)
	local origin = args[4]
	local velocity = args[6]
	local projType = args[3]
	shotTool, shotProj = args[1], projType
	if typeof(origin) ~= 'Vector3' then
		origin = args[5]
	end
	if typeof(origin) ~= 'Vector3' or typeof(velocity) ~= 'Vector3' or type(projType) ~= 'string' then
		return
	end

	if (not OtherProjectiles.Enabled) and not projType:find('arrow') then
		return
	end

	if isBlacklisted(projType) then
		return
	end
	local meta = ctx.bedwars.ProjectileMeta[projType]
	if not meta then
		return
	end
	local projSpeed = velocity.Magnitude
	if projSpeed <= 0 then
		return
	end

	if AutoCharge and AutoCharge.Enabled then
		local sourceTool = args[1]
		local itemMeta = sourceTool and ctx.bedwars.ItemMeta[sourceTool.Name]
		local sourceMeta = itemMeta and itemMeta.projectileSource
		local overrides

		if meta.getProjectileOverridesFunction then
			pcall(function()
				overrides = meta.getProjectileOverridesFunction(lplr)
			end)
		end

		overrides = type(overrides) == 'table' and overrides or {}

		local baseSpeed = tonumber(overrides.launchVelocityOverride) or tonumber(meta.launchVelocity) or projSpeed
		local minScalar = tonumber(sourceMeta and sourceMeta.minStrengthScalar) or 1
		local chargeRatio = math.clamp(skidChargePercent.Value / 100, 0, 1)

		projSpeed = baseSpeed * (minScalar + (1 - minScalar) * chargeRatio)
	end

	local gravity = tonumber(meta.gravitationalAcceleration)
	if gravity == nil then
		gravity = 196.2
	end
	if gravity < 1 then
		gravity = 0
	end

	local plr = entitylib.EntityMouse({
		Part = 'RootPart',
		Range = FOV.Value,
		Players = Targets.Players.Enabled,
		NPCs = (Targets.NPCs and Targets.NPCs.Enabled) or false,
		Wallcheck = false,
		Sort = sortmethods[SortMethod.Value or 'Cursor'],
		Origin = origin,
	})
	if not plr then
		return
	end

	local targetBodyPart = getTargetPart(plr)
	if not targetBodyPart then
		return
	end
	local dist = (targetBodyPart.Position - origin).Magnitude
	if dist > Range.Value then
		return
	end
	local playerGravity = getTargetGravity(plr)
	local rawVel = getTargetVelocity(plr, projType)
	local aimTarget = targetBodyPart.Position
	if tostring(projType):find('fireball') then
		aimTarget = splashAimPoint(plr.RootPart, plr.HipHeight) or aimTarget
	end
	local _map = workspace:FindFirstChild('Map')
	if _map then
		rayCheck.FilterDescendantsInstances = { _map }
	end
	local lifetime = tonumber(meta.predictionLifetimeSec)
		or tonumber(meta.lifetimeSec)
		or (projSpeed > 0 and math.min(3, 120 / projSpeed) or 3)
	local spawnPos = origin
	local bow = ctx.bedwars.BowConstantsTable or {}
	local rx = bow.RelX or 0.8
	local ry = bow.RelY or -0.6
	local rz = bow.RelZ or 0
	local srcMeta = typeof(args[1]) == 'Instance' and ctx.bedwars.ItemMeta[args[1].Name]
	local rel = srcMeta and srcMeta.projectileSource and srcMeta.projectileSource.relativeOverride
	if type(rel) == 'table' then
		rx, ry, rz = rel.relX or 0, rel.relY or 0, rel.relZ or 0
	end
	local shot = {
		plr = plr,
		origin = spawnPos,
		speed = projSpeed,
		gravity = gravity,
		velocity = rawVel,
		playerGravity = playerGravity,
		rayCheck = rayCheck,
		rx = rx,
		ry = ry,
		rz = rz,
	}
	local function aimAt(point)
		return solveShot(shot, point)
	end
	local headOnly = tostring(projType):lower():find('headhunter', 1, true) ~= nil
		or (typeof(args[1]) == 'Instance' and args[1].Name:lower():find('headhunter', 1, true) ~= nil)
	local body = plr.Character
	local preferred = targetBodyPart
	if not preferred:IsA('BasePart') or not shotBodyParts[preferred.Name] then
		preferred = body and (body:FindFirstChild('UpperTorso') or body:FindFirstChild('Torso') or body:FindFirstChild('Head'))
	end
	local names = headOnly and { 'Head' }
		or {
			'Head',
			'UpperTorso',
			'Torso',
			'LeftUpperArm',
			'RightUpperArm',
			'LeftLowerArm',
			'RightLowerArm',
			'LeftHand',
			'RightHand',
			'Left Arm',
			'Right Arm',
		}
	local parts = {}
	local seen = {}
	local function addPart(part)
		if part and not seen[part] and partTakesProjectiles(part) then
			seen[part] = true
			table.insert(parts, part)
		end
	end
	if headOnly then
		addPart(body and body:FindFirstChild('Head'))
	else
		if preferred and table.find(names, preferred.Name) then
			addPart(preferred)
		end
		for _, name in names do
			addPart(body and body:FindFirstChild(name))
		end
	end
	local calc
	local flightTime
	local checks = 0
	local solves = 0
	local function tryPoint(point)
		if checks >= 220 or solves >= 48 then
			return false
		end
		checks += 1
		if workspace:Raycast(spawnPos, point - spawnPos, rayCheck) then
			return false
		end
		solves += 1
		local c, f, shotStart = aimAt(point)
		if not c or not f or f <= 0 then
			return false
		end
		if f > lifetime then
			return false
		end
		local delta = c - spawnPos
		if delta.Magnitude <= 0.01 then
			return false
		end
		if not prediction.IsTrajectoryClear(shotStart, delta.Unit * projSpeed, gravity, f, rayCheck) then
			return false
		end
		calc, flightTime = c, f
		return true
	end
	for _, part in parts do
		if tryPoint(part.Position) then
			break
		end
	end
	if not calc then
		local passes = {
			{ { 0, 0 }, { -0.46, 0 }, { 0.46, 0 }, { 0, -0.46 }, { 0, 0.46 } },
			{ { -0.46, -0.46 }, { -0.46, 0.46 }, { 0.46, -0.46 }, { 0.46, 0.46 } },
			{
				{ -0.23, 0 },
				{ 0.23, 0 },
				{ 0, -0.23 },
				{ 0, 0.23 },
				{ -0.23, -0.46 },
				{ 0.23, -0.46 },
				{ -0.23, 0.46 },
				{ 0.23, 0.46 },
				{ -0.46, -0.23 },
				{ -0.46, 0.23 },
				{ 0.46, -0.23 },
				{ 0.46, 0.23 },
			},
		}
		for _, offsets in passes do
			if calc or checks >= 220 or solves >= 48 then
				break
			end
			for _, part in parts do
				if calc or checks >= 220 or solves >= 48 then
					break
				end
				local direction = part.CFrame:PointToObjectSpace(spawnPos)
				local faceX = math.abs(direction.X / math.max(part.Size.X, 0.01)) > math.abs(direction.Z / math.max(part.Size.Z, 0.01))
				local face = (faceX and direction.X or direction.Z) >= 0 and 0.48 or -0.48
				for _, offset in offsets do
					local localPoint = faceX and Vector3.new(part.Size.X * face, part.Size.Y * offset[2], part.Size.Z * offset[1])
						or Vector3.new(part.Size.X * offset[1], part.Size.Y * offset[2], part.Size.Z * face)
					if tryPoint(part.CFrame:PointToWorldSpace(localPoint)) then
						break
					end
					if checks >= 220 or solves >= 48 then
						break
					end
				end
			end
		end
	end
	if not calc or not flightTime then
		return
	end

	if targetinfo and targetinfo.Targets then
		targetinfo.Targets[plr] = tick() + 1
	end

	return (calc - spawnPos).Unit * projSpeed
end

SilentAim = vape.Categories.Blatant:CreateModule({
	Name = 'SilentAim',
	Function = function(callback)
		if callback then
			if SAFOVCircle and SAFOVCircle.Enabled then
				runFOVCircle(true)
			end
			SilentAim:Clean(watchTargets())
			if not namecallHooked and not (hookmetamethod and newcclosure and checkcaller and getnamecallmethod) then
				notif('SilentAim', 'ur executor cant hook namecall so this wont do anything rn', 6, 'alert')
			elseif not namecallHooked then
				local hookOk, hookResult = pcall(
					hookmetamethod,
					game,
					'__namecall',
					newcclosure(function(...)
						if not SilentAim.Enabled or checkcaller() or getnamecallmethod() ~= 'InvokeServer' then
							return namecall(...)
						end
						local remote = ...
						if typeof(remote) == 'Instance' and remote.Name == 'ProjectileFire' then
							local args = table.pack(select(2, ...))
							local ok, newVelocity = pcall(solveSilent, args)
							if not ok then
								ctx.core.diagnostics:report('module', 'SilentAim', tostring(newVelocity))
							end
							if ok and typeof(newVelocity) == 'Vector3' then
								args[6] = newVelocity
								if AutoCharge.Enabled and typeof(args[8]) == 'table' then
									local sourceTool = args[1]
									local itemMeta = sourceTool and ctx.bedwars.ItemMeta[sourceTool.Name]
									local sourceMeta = itemMeta and itemMeta.projectileSource
									local maxCharge = tonumber(sourceMeta and sourceMeta.maxStrengthChargeSec)
										or tonumber(sourceMeta and sourceMeta.maxDrawDurationSeconds)

									if maxCharge then
										args[8].drawDurationSec = maxCharge * math.clamp(skidChargePercent.Value / 100, 0, 1)
									end
								end
							end
							local self = ...
							return self.InvokeServer(self, table.unpack(args, 1, args.n))
						end
						return namecall(...)
					end)
				)
				if hookOk and hookResult then
					namecall = hookResult
					namecallHooked = true
				else
					notif('SilentAim', 'namecall hook failed, check the logs in settings', 6, 'alert')
					ctx.core.diagnostics:report('module', 'SilentAim', tostring(hookResult))
				end
			end
		else
			runFOVCircle(false)
		end
	end,
	Tooltip = 'hooks the projectile remote n sends diff args so it hits em where u aim on ur screen',
})

Targets = SilentAim:CreateTargets({
	Players = true,
	NPCs = true,
	Walls = true,
})

SortMethod = SilentAim:CreateDropdown({
	Name = 'Sort Method',
	List = getSortList({ 'Distance', 'Damage', 'Cursor' }),
	Default = 'Cursor',
})

Range = SilentAim:CreateSlider({
	Name = 'Range',
	Min = 10,
	Max = 500,
	Default = 100,
})

FOV = SilentAim:CreateSlider({
	Name = 'FOV',
	Min = 1,
	Max = 1000,
	Default = 300,
})

SAFOVCircle = SilentAim:CreateToggle({
	Name = 'FOV Circle',
	Function = function(call)
		if SilentAim.Enabled then
			runFOVCircle(call)
		end
	end,
})

OtherProjectiles = SilentAim:CreateToggle({
	Name = 'Other Projectiles',
	Default = true,
	Function = function(call)
		if Blacklist then
			Blacklist.Object.Visible = call
		end
	end,
})
Blacklist = SilentAim:CreateTextList({
	Name = 'Blacklist',
	Darker = true,
	Default = { 'telepearl', 'fireball' },
	Visible = OtherProjectiles.Enabled,
})
AutoCharge = SilentAim:CreateToggle({
	Name = 'AutoCharge',
	Default = true,
	Function = function(v)
		if skidChargePercent and skidChargePercent.Object then
			skidChargePercent.Object.Visible = v
		end
	end,
})
skidChargePercent = SilentAim:CreateSlider({
	Name = 'Charge Percent',
	Min = 1,
	Max = 100,
	Default = 100,
})
