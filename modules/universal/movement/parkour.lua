local ctx = ...
local runService = ctx.runService
local vape = ctx.vape
local Parkour

Parkour = vape.Categories.World:CreateModule({
	Name = 'Parkour',
	Function = function(callback)
		if callback then
			local oldfloor
			Parkour:Clean(runService.RenderStepped:Connect(function()
				if ctx.entitylib.isAlive then
					local material = ctx.entitylib.character.Humanoid.FloorMaterial
					if material == Enum.Material.Air and oldfloor ~= Enum.Material.Air then
						ctx.entitylib.character.Humanoid.Jump = true
					end
					oldfloor = material
				end
			end))
		end
	end,
	Tooltip = 'Automatically jumps after reaching the edge',
})
