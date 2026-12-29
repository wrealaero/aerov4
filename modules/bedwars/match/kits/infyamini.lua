local ctx = ...
local cleanThread = ctx.cleanThread
local entitylib = ctx.entitylib
local getLocalKits = ctx.getLocalKits
local getNetManaged = ctx.getNetManaged
local newRun = ctx.newRun
local vape = ctx.vape
local InfStamina
local dismountRemote
task.spawn(function()
	local net = getNetManaged(true)
	dismountRemote = net:WaitForChild('CatWallClimbDismount', 30)
end)

InfStamina = vape.Categories.Kits:CreateModule({
	Name = 'InfYamini',
	Function = function(callback)
		local aeroAlive = newRun(InfStamina)
		if callback then
			cleanThread(
				InfStamina,
				task.spawn(function()
					repeat
						local ok, err = pcall(function()
							if entitylib.isAlive and dismountRemote and table.find(getLocalKits(), 'cat') then
								dismountRemote:FireServer({ direction = vector.create(-0, -0, -1) })
							end
						end)
						if not ok then
							ctx.core.diagnostics:report('module', 'InfYamini', tostring(err))
						end
						task.wait(0.25)
					until not aeroAlive()
				end)
			)
		end
	end,
	Tooltip = 'infinite stamina with yamini kit',
})
