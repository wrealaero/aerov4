local ctx = ...
local entitylib = ctx.entitylib
local lplr = ctx.lplr
local prediction = ctx.prediction
local vape = ctx.vape
local vapeEvents = ctx.vapeEvents

local function combatActive()
	local modules = vape.Modules
	if not modules then
		return false
	end
	for _, name in { 'Killaura', 'SilentAim', 'ProjectileAimbot', 'AimAssist' } do
		local mod = modules[name]
		if mod and mod.Enabled then
			return true
		end
	end
	return false
end

local function observeEntities()
	if not entitylib.isAlive then
		return
	end
	local here = entitylib.character.RootPart.Position
	for _, v in entitylib.List do
		local root = v.RootPart
		if root and root.Parent and v.Targetable then
			local vel = root.AssemblyLinearVelocity
			local air = (v.Humanoid and v.Humanoid.FloorMaterial == Enum.Material.Air) or math.abs(vel.Y) > 2
			pcall(prediction.Observe, root, root.Position, vel, air, workspace.Gravity, here, v.HipHeight, v.Jumping and 42.6 or nil)
		end
	end
end

task.spawn(function()
	repeat
		pcall(observeEntities)
		task.wait(combatActive() and 0.025 or 0.15)
	until vape.Loaded == nil
end)

vape:Clean(vapeEvents.EntityDamageEvent.Event:Connect(function(damageTable)
	local character = damageTable.entityInstance
	if typeof(character) ~= 'Instance' then
		return
	end
	local root = character:IsA('Model') and character.PrimaryPart or character:IsA('BasePart') and character or nil
	local multiplier = damageTable.knockbackMultiplier
	if not (multiplier and multiplier.disabled) then
		local impulse
		local from = damageTable.fromPosition
		if root and typeof(from) == 'Vector3' then
			pcall(function()
				local direction = ctx.bedwars.KnockbackUtil.getDirection(root.Position, from)
				if direction.Magnitude > 0 then
					impulse = ctx.bedwars.KnockbackUtil.calculateKnockbackVelocity(direction, 1, multiplier)
				end
			end)
		end
		pcall(prediction.markKnockback, character, multiplier, impulse)
	end
	local attacker = damageTable.fromEntity
	if root and damageTable.damageType ~= 0 and (attacker == lplr.Character or attacker == lplr) then
		pcall(prediction.reportHit, root)
	end
end))
