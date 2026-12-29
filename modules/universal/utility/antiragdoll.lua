local ctx = ...
local vape = ctx.vape
local AntiRagdoll

AntiRagdoll = vape.Categories.Utility:CreateModule({
	Name = 'AntiRagdoll',
	Function = function(callback)
		if ctx.entitylib.isAlive then
			ctx.entitylib.character.Humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, not callback)
		end

		if callback then
			AntiRagdoll:Clean(ctx.entitylib.Events.LocalAdded:Connect(function(char)
				char.Humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
			end))
		end
	end,
	Tooltip = 'Prevents you from getting knocked down in a ragdoll state',
})
