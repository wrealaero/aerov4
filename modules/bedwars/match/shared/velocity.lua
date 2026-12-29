local ctx = ...
local entitylib = ctx.entitylib
local getTableSize = ctx.getTableSize

local function getSpeed()
	local multi = 0
	local increase = true
	local modifiers = ctx.bedwars.SprintController:getMovementStatusModifier():getModifiers()
	for _, v in modifiers do
		if type(v) == 'table' then
			local val = v.constantSpeedMultiplier or 0
			if val > math.max(multi, 1) then
				increase = false
				multi = val - (0.06 * math.round(val))
			end
		end
	end
	for _, v in modifiers do
		if type(v) == 'table' then
			multi += math.max((v.moveSpeedMultiplier or 0) - 1, 0)
		end
	end
	if multi > 0 and increase then
		multi += 0.16 + (0.02 * math.round(multi))
	end
	return 20 * (multi + 1)
end

local frictionTable = {}

local oldfrict = setmetatable({}, { __mode = 'k' })

local function modifyVelocity(v)
	if v:IsA('BasePart') and v.Name ~= 'HumanoidRootPart' and not oldfrict[v] then
		oldfrict[v] = v.CustomPhysicalProperties or 'none'
		v.CustomPhysicalProperties = PhysicalProperties.new(0.0001, 0.2, 0.5, 1, 1)
	end
end

local function updateVelocity(force)
	local newState = getTableSize(frictionTable) > 0
	if ctx.frictionState ~= newState or force then
		if ctx.frictionConnection then
			ctx.frictionConnection:Disconnect()
			ctx.frictionConnection = nil
		end
		if newState then
			if entitylib.isAlive then
				for _, v in entitylib.character.Character:GetDescendants() do
					modifyVelocity(v)
				end
				ctx.frictionConnection = entitylib.character.Character.DescendantAdded:Connect(modifyVelocity)
			end
		else
			for i, v in oldfrict do
				i.CustomPhysicalProperties = v ~= 'none' and v or nil
			end
			table.clear(oldfrict)
		end
	end
	ctx.frictionState = newState
end

ctx.frictionTable = frictionTable
ctx.getSpeed = getSpeed
ctx.updateVelocity = updateVelocity
