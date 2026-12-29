local ctx = ...
local notif = ctx.notif
local vape = ctx.vape
local DeviceSpoofer
local Device
local inputController
local originalGetter
local wrappedGetter
local previousType
local generation = 0

local function controller()
	if ctx.bedwars.UserInputController then
		return ctx.bedwars.UserInputController
	end
	local knit = ctx.bedwars.Knit
	return knit and knit.Controllers and knit.Controllers.UserInputController
end

local function reportDevice(deviceType)
	if not deviceType or not ctx.bedwars.Client then
		return
	end
	local ok, remote = pcall(function()
		return ctx.bedwars.Client:Get('SendUserInputType')
	end)
	if ok and remote then
		pcall(function()
			remote:SendToServer({ userInputType = deviceType })
		end)
	end
end

local function restore()
	generation += 1
	if inputController and wrappedGetter and inputController.getUserInputType == wrappedGetter then
		inputController.getUserInputType = originalGetter
	end
	if previousType then
		reportDevice(previousType)
	end
	inputController, originalGetter, wrappedGetter, previousType = nil, nil, nil, nil
end

DeviceSpoofer = vape.Categories.Utility:CreateModule({
	Name = 'DeviceSpoofer',
	Function = function(enabled)
		if not enabled then
			restore()
			return
		end

		restore()
		local current = controller()
		if not current or type(current.getUserInputType) ~= 'function' then
			notif('DeviceSpoofer', 'couldnt find the input controller so this cant run rn gng', 6, 'alert')
			task.defer(function()
				if DeviceSpoofer.Enabled then
					DeviceSpoofer:Toggle()
				end
			end)
			return
		end

		inputController = current
		originalGetter = current.getUserInputType
		local ok, deviceType = pcall(originalGetter, current)
		previousType = ok and type(deviceType) == 'string' and deviceType or nil

		local token = generation
		wrappedGetter = function(self, ...)
			if generation ~= token or not DeviceSpoofer.Enabled then
				return originalGetter(self, ...)
			end
			return string.upper(Device.Value)
		end

		current.getUserInputType = wrappedGetter
		reportDevice(string.upper(Device.Value))
	end,
	ExtraText = function()
		return Device and Device.Value or ''
	end,
	Tooltip = 'changes what device the game thinks ur on, mobile pc or gamepad',
})

Device = DeviceSpoofer:CreateDropdown({
	Name = 'Device',
	List = { 'Mobile', 'PC', 'Gamepad' },
	Default = 'PC',
	Function = function(value)
		if DeviceSpoofer.Enabled then
			reportDevice(string.upper(value))
		end
	end,
})

vape:Clean(restore)
