local ctx = ...
local entitylib = ctx.entitylib
local prediction = ctx.prediction
local runService = ctx.runService

local function watchTargets()
	return runService.Heartbeat:Connect(function()
		if not entitylib.isAlive or not prediction.Observe then
			return
		end
		local here = entitylib.character.RootPart.Position
		for _, ent in entitylib.List do
			local root = ent.RootPart
			if root and root.Parent and ent.Targetable and (root.Position - here).Magnitude < 250 then
				local vel = root.AssemblyLinearVelocity
				local air = (ent.Humanoid and ent.Humanoid.FloorMaterial == Enum.Material.Air) or math.abs(vel.Y) > 2
				pcall(
					prediction.Observe,
					root,
					root.Position,
					vel,
					air,
					workspace.Gravity,
					here,
					ent.HipHeight,
					ent.Jumping and 42.6 or nil
				)
			end
		end
	end)
end

ctx.watchTargets = watchTargets
