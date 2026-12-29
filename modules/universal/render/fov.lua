local ctx = ...
local loopId = 0
local vape = ctx.vape
local FOV
local Value
local oldfov

FOV = vape.Categories.Legit:CreateModule({
	Name = 'FOV',
	Function = function(callback)
		loopId += 1
		local myLoop = loopId
		if callback then
			oldfov = ctx.gameCamera.FieldOfView
			repeat
				ctx.gameCamera.FieldOfView = Value.Value
				task.wait()
			until not FOV.Enabled or myLoop ~= loopId
		else
			ctx.gameCamera.FieldOfView = oldfov
		end
	end,
	Tooltip = 'Adjusts camera vision',
})
Value = FOV:CreateSlider({
	Name = 'FOV',
	Min = 30,
	Max = 120,
})
