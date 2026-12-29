local ctx = ...
local vape = ctx.vape
local FastPlace
local CPS
local constants = ctx.bedwars.SharedConstants
local defaultCPS = tonumber(constants and constants.BLOCK_PLACE_CPS) or 12
ctx.bedwars.DefaultPlaceCPS = defaultCPS

FastPlace = vape.Categories.Blatant:CreateModule({
	Name = 'FastPlace',
	Function = function(enabled)
		if constants then
			constants.BLOCK_PLACE_CPS = enabled and CPS.Value or defaultCPS
		end
	end,
	Tooltip = 'changes block placement speed',
})

CPS = FastPlace:CreateSlider({
	Name = 'Cps',
	Min = 1,
	Max = 25,
	Default = 13,
	Function = function(value)
		if FastPlace.Enabled and constants then
			constants.BLOCK_PLACE_CPS = value
		end
	end,
})

FastPlace:CreateButton({
	Name = 'Reset to bedwars cps',
	Function = function()
		CPS:SetValue(math.clamp(defaultCPS, 1, 100))
	end,
})

vape:Clean(function()
	if constants then
		constants.BLOCK_PLACE_CPS = defaultCPS
	end
end)
