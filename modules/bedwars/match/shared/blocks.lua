local ctx = ...
local entitylib = ctx.entitylib
local vape = ctx.vape

local function getPlacedBlock(pos)
	if not pos then
		return
	end
	local roundedPosition = ctx.bedwars.BlockController:getBlockPosition(pos)
	return ctx.bedwars.BlockController:getStore():getBlockAt(roundedPosition), roundedPosition
end

local function getBlocksInPoints(s, e)
	local blocks = ctx.bedwars.BlockController:getStore()
	local list = {}
	for x = s.X, e.X do
		for y = s.Y, e.Y do
			for z = s.Z, e.Z do
				local vec = Vector3.new(x, y, z)
				if blocks:getBlockAt(vec) then
					table.insert(list, vec * 3)
				end
			end
		end
	end
	return list
end

local function roundPos(vec)
	return Vector3.new(math.round(vec.X / 3) * 3, math.round(vec.Y / 3) * 3, math.round(vec.Z / 3) * 3)
end

local sharedRaycast = RaycastParams.new()

sharedRaycast.FilterType = Enum.RaycastFilterType.Include

local function updateSharedRaycast()
	sharedRaycast.FilterDescendantsInstances = { workspace:FindFirstChild('Map') or workspace }
end

updateSharedRaycast()

vape:Clean(workspace.ChildAdded:Connect(function(child)
	if child.Name == 'Map' then
		updateSharedRaycast()
	end
end))

local function cloneRaycast()
	local r = RaycastParams.new()
	r.FilterType = sharedRaycast.FilterType
	r.FilterDescendantsInstances = sharedRaycast.FilterDescendantsInstances
	r.RespectCanCollide = sharedRaycast.RespectCanCollide
	return r
end

local blockFaces = {
	Vector3.new(3, 0, 0),
	Vector3.new(-3, 0, 0),
	Vector3.new(0, 3, 0),
	Vector3.new(0, -3, 0),
	Vector3.new(0, 0, 3),
	Vector3.new(0, 0, -3),
}

local sideFaces = { Vector3.new(3, 0, 0), Vector3.new(-3, 0, 0), Vector3.new(0, 0, 3), Vector3.new(0, 0, -3) }

local function checkFaceAdjacent(pos, faces)
	for _, v in (faces or blockFaces) do
		if getPlacedBlock(pos + v) then
			return true
		end
	end
	return false
end

local voidParams = RaycastParams.new()

voidParams.FilterType = Enum.RaycastFilterType.Exclude

local function isAboveVoid(position)
	if not entitylib.isAlive then
		return false
	end
	voidParams.FilterDescendantsInstances = { entitylib.character.Character }
	return workspace:Raycast(position, Vector3.new(0, -500, 0), voidParams) == nil
end

local function hasFaceBelowOrSide(pos)
	if getPlacedBlock(pos - Vector3.new(0, 3, 0)) then
		return true
	end
	return checkFaceAdjacent(pos, sideFaces)
end

local function nearCorner(poscheck, pos)
	local start = poscheck - Vector3.new(3, 3, 3)
	local fin = poscheck + Vector3.new(3, 3, 3)
	local diff = pos - poscheck
	if diff.Magnitude < 0.001 then
		return poscheck
	end
	local check = poscheck + diff.Unit * 100
	return Vector3.new(math.clamp(check.X, start.X, fin.X), math.clamp(check.Y, start.Y, fin.Y), math.clamp(check.Z, start.Z, fin.Z))
end

local function blockProximity(pos, rangeBlocks)
	rangeBlocks = rangeBlocks or 21
	local range = Vector3.new(rangeBlocks, rangeBlocks, rangeBlocks)
	local mag = 60
	local best = nil
	local blocks = getBlocksInPoints(
		ctx.bedwars.BlockController:getBlockPosition(pos - range),
		ctx.bedwars.BlockController:getBlockPosition(pos + range)
	)
	for _, v in blocks do
		local bp = nearCorner(v, pos)
		local d = (pos - bp).Magnitude
		if d < mag and hasFaceBelowOrSide(bp) then
			mag, best = d, bp
		end
	end
	return best
end

local function getWorldFolder()
	local map = workspace:FindFirstChild('Map')
	local worlds = map and map:FindFirstChild('Worlds')
	return worlds and worlds:GetChildren()[1] or nil
end

ctx.blockProximity = blockProximity
ctx.cloneRaycast = cloneRaycast
ctx.getPlacedBlock = getPlacedBlock
ctx.getWorldFolder = getWorldFolder
ctx.isAboveVoid = isAboveVoid
ctx.roundPos = roundPos
