local ctx = ...
local entitylib = ctx.entitylib
local inputService = ctx.inputService
local lplr = ctx.lplr
local vape = ctx.vape
local Sprint
local old

Sprint = vape.Categories.Combat:CreateModule({
	Name = 'Sprint',
	Function = function(callback)
		if callback then
			if inputService.TouchEnabled then
				pcall(function()
					lplr.PlayerGui.MobileUI['2'].Visible = false
				end)
			end
			old = ctx.bedwars.SprintController.stopSprinting
			ctx.bedwars.SprintController.stopSprinting = function(...)
				local call = old(...)
				ctx.bedwars.SprintController:startSprinting()
				return call
			end
			Sprint:Clean(entitylib.Events.LocalAdded:Connect(function()
				ctx.bedwars.SprintController:stopSprinting()
			end))
			ctx.bedwars.SprintController:stopSprinting()
		else
			if inputService.TouchEnabled then
				pcall(function()
					lplr.PlayerGui.MobileUI['2'].Visible = true
				end)
			end
			ctx.bedwars.SprintController.stopSprinting = old
			ctx.bedwars.SprintController:stopSprinting()
		end
	end,
	Tooltip = 'Sets your sprinting to true.',
})
