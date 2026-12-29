local ctx = ...
local notif = ctx.notif
local vape = ctx.vape
local Disabler

local function characterAdded(char)
	for _, v in getconnections(char.RootPart:GetPropertyChangedSignal('CFrame')) do
		hookfunction(v.Function, function() end)
	end
	for _, v in getconnections(char.RootPart:GetPropertyChangedSignal('Velocity')) do
		hookfunction(v.Function, function() end)
	end
end

Disabler = vape.Categories.Utility:CreateModule({
	Name = 'Disabler',
	Function = function(callback)
		if callback then
			if not (getconnections and hookfunction) then
				notif('Disabler', 'your executor does not support getconnections and hookfunction', 6, 'alert')
				task.defer(function()
					if Disabler.Enabled then
						Disabler:Toggle()
					end
				end)
				return
			end
			Disabler:Clean(ctx.entitylib.Events.LocalAdded:Connect(characterAdded))
			if ctx.entitylib.isAlive then
				characterAdded(ctx.entitylib.character)
			end
		end
	end,
	Tooltip = 'Disables GetPropertyChangedSignal detections for movement',
})
