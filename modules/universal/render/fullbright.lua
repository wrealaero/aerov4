local ctx = ...
local cloneref = ctx.cloneref
local vape = ctx.vape
local BrightnessSlider
local lightingService = cloneref(game:GetService('Lighting'))
local lightingsettings = {}
local Fullbright = { Enabled = false }
local lastLightingChange = 0
local DEBOUNCE_TIME = 0.016

Fullbright = vape.Categories.World:CreateModule({
	Name = 'Fullbright',
	Function = function(callback)
		if callback then
			lightingsettings = {
				Brightness = lightingService.Brightness,
				ClockTime = lightingService.ClockTime,
				FogEnd = lightingService.FogEnd,
				GlobalShadows = lightingService.GlobalShadows,
				OutdoorAmbient = lightingService.OutdoorAmbient,
				Ambient = lightingService.Ambient,
				ExposureCompensation = lightingService.ExposureCompensation,
			}

			local brightnessValue = BrightnessSlider and BrightnessSlider.Value or 5

			lastLightingChange = tick()
			lightingService.Brightness = brightnessValue
			lightingService.ClockTime = 14
			lightingService.FogEnd = 100000
			lightingService.GlobalShadows = false
			lightingService.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
			lightingService.Ambient = Color3.fromRGB(255, 255, 255)
			lightingService.ExposureCompensation = 1

			local function protectProperty(propertyName, value)
				return lightingService:GetPropertyChangedSignal(propertyName):Connect(function()
					local now = tick()
					if now - lastLightingChange > DEBOUNCE_TIME then
						lastLightingChange = now
						lightingService[propertyName] = type(value) == 'function' and value() or value
					end
				end)
			end

			Fullbright:Clean(protectProperty('Brightness', function()
				return BrightnessSlider and BrightnessSlider.Value or 5
			end))
			Fullbright:Clean(protectProperty('Ambient', Color3.fromRGB(255, 255, 255)))
			Fullbright:Clean(protectProperty('ExposureCompensation', 1))
		else
			lastLightingChange = tick()

			for property, value in pairs(lightingsettings) do
				if value ~= nil then
					lightingService[property] = value
				end
			end

			table.clear(lightingsettings)
		end
	end,
	HoverText = 'Makes everything bright and removes shadows',
})

BrightnessSlider = Fullbright:CreateSlider({
	Name = 'Brightness',
	Min = 1,
	Max = 10,
	Default = 5,
	Function = function(value)
		if Fullbright.Enabled then
			lastLightingChange = tick()
			lightingService.Brightness = value
		end
	end,
})
