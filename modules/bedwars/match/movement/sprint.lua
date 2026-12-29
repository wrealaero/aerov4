local ctx = ...
local entitylib = ctx.entitylib
local inputService = ctx.inputService
local lplr = ctx.lplr
local vape = ctx.vape
local Sprint
local old
local sprintSession = 0

Sprint = vape.Categories.Combat:CreateModule({
	Name = 'Sprint',
	Function = function(callback)
		if callback ~= Sprint.Enabled then
			return
		end
		sprintSession = sprintSession + 1
		local session = sprintSession
		local controller = ctx.bedwars.SprintController
		if callback then
			if inputService.TouchEnabled then
				pcall(function()
					lplr.PlayerGui.MobileUI['4'].Visible = false
				end)
			end
			old = nil
			task.spawn(function()
				while Sprint.Enabled and sprintSession == session do
					local ok, err = pcall(function()
						if entitylib.isAlive and not controller:isSprinting() then
							controller:startSprinting()
						end
					end)
					if not ok then
						ctx.core.diagnostics:report('module', 'Sprint', tostring(err))
					end
					task.wait(0.12)
				end
			end)
		else
			if inputService.TouchEnabled then
				pcall(function()
					lplr.PlayerGui.MobileUI['4'].Visible = true
				end)
			end
			pcall(function()
				controller:stopSprinting()
			end)
		end
	end,
})
