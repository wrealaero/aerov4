local ctx = ...
local collectionService = ctx.collectionService
local getLocalKits = ctx.getLocalKits
local lplr = ctx.lplr
local prediction = ctx.prediction

local splashParams = RaycastParams.new()

splashParams.FilterType = Enum.RaycastFilterType.Include

local function splashAimPoint(root, hip)
	local map = workspace:FindFirstChild('Map')
	if not map or not root then
		return nil
	end
	if math.abs(root.AssemblyLinearVelocity.Y) > 2 then
		return nil
	end
	splashParams.FilterDescendantsInstances = { map }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -((hip or 2) + root.Size.Y / 2 + 0.6), 0), splashParams)
	if hit then
		return Vector3.new(root.Position.X, hit.Position.Y + 0.5, root.Position.Z)
	end
	return nil
end

local function balloonGravity(balloons, char)
	local lift = balloons >= 4 and 1.2 or balloons >= 3 and 1.1 or balloons >= 2 and 0.975 or 0.85
	local root = char and char.PrimaryPart
	local vy = root and root.AssemblyLinearVelocity.Y or 0
	return workspace.Gravity * (1 - lift) + 0.1731 * vy * math.abs(vy)
end

local shotTagService = game:GetService('CollectionService')

local shotBodyParts = {
	Head = true,
	UpperTorso = true,
	LowerTorso = true,
	Torso = true,
	LeftUpperArm = true,
	RightUpperArm = true,
	LeftLowerArm = true,
	RightLowerArm = true,
	LeftHand = true,
	RightHand = true,
	LeftUpperLeg = true,
	RightUpperLeg = true,
	LeftLowerLeg = true,
	RightLowerLeg = true,
	LeftFoot = true,
	RightFoot = true,
	['Left Arm'] = true,
	['Right Arm'] = true,
	['Left Leg'] = true,
	['Right Leg'] = true,
}

local function headshotWord(val)
	if type(val) ~= 'string' then
		return false
	end
	val = val:lower()
	return val:find('headhunter', 1, true) ~= nil or val:find('headshot', 1, true) ~= nil
end

local function metaHasHeadshot(tbl, depth, seen)
	if type(tbl) ~= 'table' or depth > 3 or seen[tbl] then
		return false
	end
	seen[tbl] = true
	for key, val in tbl do
		if headshotWord(tostring(key)) and val and val ~= 0 then
			return true
		end
		if headshotWord(val) then
			return true
		end
		if type(val) == 'table' and metaHasHeadshot(val, depth + 1, seen) then
			return true
		end
	end
	return false
end

local headshotMetaCache = {}

local function isHeadshotShot(tool, projType, extraMeta)
	local toolName = typeof(tool) == 'Instance' and tool.Name or tostring(tool or '')
	projType = tostring(projType or '')
	if headshotWord(toolName) or headshotWord(projType) then
		return true
	end

	if typeof(tool) == 'Instance' then
		for key, val in tool:GetAttributes() do
			if (headshotWord(key) and val and val ~= 0) or headshotWord(val) then
				return true
			end
		end
	end

	local me = lplr or game:GetService('Players').LocalPlayer
	local kit = tostring(me and me:GetAttribute('PlayingAsKit') or ''):lower()
	if kit:find('archer', 1, true) then
		return true
	end
	if type(getLocalKits) == 'function' then
		local ok, kits = pcall(getLocalKits)
		if ok and type(kits) == 'table' then
			for _, equipped in kits do
				if tostring(equipped):lower():find('archer', 1, true) then
					return true
				end
			end
		end
	end

	local key = toolName .. '|' .. projType
	local cached = headshotMetaCache[key]
	if cached == nil then
		cached = false
		pcall(function()
			local seen = {}
			local itemMeta = ctx.bedwars.ItemMeta and ctx.bedwars.ItemMeta[toolName]
			local projMeta = ctx.bedwars.ProjectileMeta and ctx.bedwars.ProjectileMeta[projType]
			cached = metaHasHeadshot(itemMeta, 0, seen) or metaHasHeadshot(projMeta, 0, seen)
		end)
		headshotMetaCache[key] = cached
	end
	if cached then
		return true
	end

	if extraMeta ~= nil then
		local ok, found = pcall(metaHasHeadshot, extraMeta, 0, {})
		if ok and found then
			return true
		end
	end
	return false
end

local function partTakesProjectiles(part)
	return part:IsA('BasePart')
		and part:GetAttribute('IgnoreProjectileCollision') ~= true
		and not shotTagService:HasTag(part, 'ProjectilesIgnore')
		and not shotTagService:HasTag(part, 'ProjectilesIgnored')
end

local function getTargetGravity(ent)
	local char = ent.Character
	local gravity = workspace.Gravity
	local balloons = char and char:GetAttribute('InflatedBalloons')
	if balloons and balloons > 0 then
		gravity = balloonGravity(balloons, char)
	end
	if char and char.PrimaryPart and char.PrimaryPart:FindFirstChild('rbxassetid://8200754399') then
		gravity = 6
	end
	if ent.Player and ent.Player:GetAttribute('IsOwlTarget') then
		for _, owl in collectionService:GetTagged('Owl') do
			if owl:GetAttribute('Target') == ent.Player.UserId and owl:GetAttribute('Status') == 2 then
				gravity = 0
				break
			end
		end
	end
	return gravity
end

local function getTargetVelocity(ent, projType)
	if projType == 'telepearl' then
		return Vector3.zero
	end
	return ent.RootPart.AssemblyLinearVelocity or ent.RootPart.Velocity or Vector3.zero
end

local function solveShot(shot, point)
	local plr = shot.plr
	local root = plr.RootPart
	local airborne = shot.airborne
	if airborne == nil then
		airborne = (plr.Humanoid and plr.Humanoid.FloorMaterial == Enum.Material.Air) or math.abs(shot.velocity.Y) > 0.01
	end
	local jump = shot.jump
	if jump == nil then
		jump = plr.Jumping and 42.6 or nil
	end
	local c1, i1, f1 = prediction.SolveTrajectory(
		shot.origin,
		shot.speed,
		shot.gravity,
		point,
		shot.velocity,
		shot.playerGravity,
		plr.HipHeight,
		jump,
		shot.rayCheck,
		airborne,
		root.Position,
		root,
		nil,
		true,
		shot.leadAlpha
	)
	if not c1 then
		return nil
	end
	local s1 = prediction.GetSpawnPosition(shot.origin, c1, shot.rx, shot.ry, shot.rz)
	local c2, i2, f2 = prediction.SolveTrajectory(
		s1,
		shot.speed,
		shot.gravity,
		point,
		shot.velocity,
		shot.playerGravity,
		plr.HipHeight,
		jump,
		shot.rayCheck,
		airborne,
		root.Position,
		root,
		nil,
		true,
		shot.leadAlpha
	)
	if c2 and f2 then
		c1, i1, f1 = shot.origin + (c2 - s1), i2, f2
		s1 = prediction.GetSpawnPosition(shot.origin, c1, shot.rx, shot.ry, shot.rz)
	end
	return c1, f1, s1, i1
end

ctx.balloonGravity = balloonGravity
ctx.getTargetGravity = getTargetGravity
ctx.getTargetVelocity = getTargetVelocity
ctx.isHeadshotShot = isHeadshotShot
ctx.partTakesProjectiles = partTakesProjectiles
ctx.shotBodyParts = shotBodyParts
ctx.solveShot = solveShot
ctx.splashAimPoint = splashAimPoint
