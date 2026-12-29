local ctx = ...
local entitylib = ctx.entitylib
local getWorldFolder = ctx.getWorldFolder
local lplr = ctx.lplr
local vape = ctx.vape
local Velocity
local Vertical
local Horizontal
local Targetting
local Chance
local VoidKB
local VoidHorizontal
local VoidVertical
local old = nil
local installed
local rand = Random.new()
local lastVoidCheck = 0
local lastVoidPosition
local lastVoidResult = false

local function loneBlockUnderFeet(root)
	local controller = ctx.bedwars.BlockController
	local blocks = controller and controller:getStore()
	if not blocks then
		return false
	end
	local hip = entitylib.character and entitylib.character.HipHeight or 3
	local feet = root.Position - Vector3.new(0, hip, 0)
	local center = controller:getBlockPosition(feet - Vector3.new(0, 0.5, 0))
	local best
	local bestDist
	for dy = 1, -6, -1 do
		for dx = -1, 1 do
			for dz = -1, 1 do
				local cell = center + Vector3.new(dx, dy, dz)
				if blocks:getBlockAt(cell) then
					local dist = (cell * 3 - feet).Magnitude
					if not bestDist or dist < bestDist then
						best, bestDist = cell, dist
					end
				end
			end
		end
	end
	if not best then
		return true
	end
	for dx = -1, 1 do
		for dy = -1, 1 do
			for dz = -1, 1 do
				if (dx ~= 0 or dy ~= 0 or dz ~= 0) and blocks:getBlockAt(best + Vector3.new(dx, dy, dz)) then
					return false
				end
			end
		end
	end
	return true
end

local function nearVoid(root)
	if not VoidKB or not VoidKB.Enabled then
		return false
	end
	local character = lplr.Character
	if typeof(root) ~= 'Instance' or not root:IsA('BasePart') or not character or not root:IsDescendantOf(character) then
		return false
	end
	local now = os.clock()
	if lastVoidPosition and now - lastVoidCheck < 0.08 and (root.Position - lastVoidPosition).Magnitude < 1.5 then
		return lastVoidResult
	end
	lastVoidCheck = now
	lastVoidPosition = root.Position
	local world = getWorldFolder()
	local blocksFolder = world and world:FindFirstChild('Blocks')
	local overlap = OverlapParams.new()
	if blocksFolder then
		overlap.FilterType = Enum.RaycastFilterType.Include
		overlap.FilterDescendantsInstances = { blocksFolder }
	else
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances = { character, ctx.gameCamera }
	end
	local dangerous = true
	for _, part in workspace:GetPartBoundsInRadius(root.Position, 9, overlap) do
		if part.CanCollide then
			dangerous = false
			break
		end
	end
	if not dangerous then
		dangerous = loneBlockUnderFeet(root)
	end
	lastVoidResult = dangerous
	return dangerous
end

Velocity = vape.Categories.Combat:CreateModule({
	Name = 'Velocity',
	Tooltip = 'control you to edit ur knockback',
	Function = function(callback)
		if callback then
			if installed then
				return
			end
			old = ctx.bedwars.KnockbackUtil.applyKnockback
			local original = old

			installed = function(root, mass, dir, knockback, ...)
				if not Velocity.Enabled then
					return original(root, mass, dir, knockback, ...)
				end
				if nearVoid(root) then
					local modified = table.clone(knockback or {})
					modified.horizontal = (modified.horizontal or 1) * (VoidHorizontal.Value / 100)
					modified.vertical = (modified.vertical or 1) * (VoidVertical.Value / 100)
					if modified.horizontal == 0 and modified.vertical == 0 then
						return
					end
					return original(root, mass, dir, modified, ...)
				end
				local check = not Targetting.Enabled
					or entitylib.EntityPosition({
						Range = 50,
						Part = 'RootPart',
						Players = true,
					})

				local chance = rand:NextNumber(0, 100)
				chance = math.floor(chance)
				if chance >= Chance.Value then
					return original(root, mass, dir, knockback, ...)
				end

				if check then
					if Horizontal.Value == 0 and Vertical.Value == 0 then
						return
					end
					local modified = table.clone(knockback or {})
					modified.horizontal = (modified.horizontal or 1) * (Horizontal.Value / 100)
					modified.vertical = (modified.vertical or 1) * (Vertical.Value / 100)
					return original(root, mass, dir, modified, ...)
				end

				return original(root, mass, dir, knockback, ...)
			end
			ctx.bedwars.KnockbackUtil.applyKnockback = installed
		else
			if installed and ctx.bedwars.KnockbackUtil.applyKnockback == installed then
				ctx.bedwars.KnockbackUtil.applyKnockback = old
				installed = nil
				old = nil
			end
		end
	end,
})
Vertical = Velocity:CreateSlider({
	Name = 'Vertical',
	Min = 0,
	Max = 100,
	Default = 100,
	Decimal = 1,
})
Horizontal = Velocity:CreateSlider({
	Name = 'Horizontal',
	Min = 0,
	Max = 100,
	Default = 100,
	Decimal = 1,
})
Targetting = Velocity:CreateToggle({
	Name = 'Only when targetting',
	Default = false,
})
Chance = Velocity:CreateSlider({
	Name = 'Chance',
	Min = 0,
	Max = 100,
	Default = 100,
	Decimal = 1,
	Suffix = '%',
	Tooltip = 'how often it actually changes ur knockback, 100 means every hit',
})
VoidKB = Velocity:CreateToggle({
	Name = 'Void KB',
	Default = false,
	Function = function(enabled)
		if VoidHorizontal and VoidHorizontal.Object then
			VoidHorizontal.Object.Visible = enabled
		end
		if VoidVertical and VoidVertical.Object then
			VoidVertical.Object.Visible = enabled
		end
		lastVoidPosition = nil
	end,
})
VoidHorizontal = Velocity:CreateSlider({
	Name = 'Void Horizontal',
	Min = 0,
	Max = 100,
	Default = 0,
	Decimal = 1,
	Suffix = '%',
	Darker = true,
	Visible = false,
})
VoidVertical = Velocity:CreateSlider({
	Name = 'Void Vertical',
	Min = 0,
	Max = 100,
	Default = 100,
	Decimal = 1,
	Suffix = '%',
	Darker = true,
	Visible = false,
})
