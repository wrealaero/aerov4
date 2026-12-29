local ctx = ...
local contextService = ctx.contextService
local httpService = ctx.httpService
local inputService = ctx.inputService
local runService = ctx.runService
local vape = ctx.vape
local notif = ctx.notif
local SEARCH_SECONDS = 15
local Freecam
local Value
local randomkey, module, old = httpService:GenerateGUID(false)
local occluder

local function findCameraModule()
	local okList, list = pcall(getconnections, ctx.gameCamera:GetPropertyChangedSignal('CameraType'))
	if not okList or type(list) ~= 'table' then
		return nil
	end
	for _, v in list do
		if v.Function then
			local okUpvalue, upvalue = pcall(debug.getupvalue, v.Function, 1)
			if okUpvalue and type(upvalue) == 'table' and upvalue.activeCameraController ~= nil then
				return upvalue
			end
		end
	end
	return nil
end

Freecam = vape.Categories.World:CreateModule({
	Name = 'Freecam',
	Function = function(callback)
		if callback then
			if type(getconnections) ~= 'function' or not debug or type(debug.getupvalue) ~= 'function' then
				notif('Freecam', 'your executor does not support getconnections', 6, 'alert')
				task.defer(function()
					if Freecam.Enabled then
						Freecam:Toggle()
					end
				end)
				return
			end
			local deadline = os.clock() + SEARCH_SECONDS
			repeat
				task.wait(0.1)
				module = findCameraModule()
			until module or not Freecam.Enabled or os.clock() > deadline
			if not module then
				if Freecam.Enabled then
					notif('Freecam', 'could not find the camera controller, try again after the camera loads', 6, 'alert')
					task.defer(function()
						if Freecam.Enabled then
							Freecam:Toggle()
						end
					end)
				end
				return
			end

			if module and module.activeCameraController and Freecam.Enabled then
				old = module.activeCameraController.GetSubjectPosition
				local camPos = old(module.activeCameraController) or Vector3.zero
				module.activeCameraController.GetSubjectPosition = function()
					return camPos
				end
				if module.activeOcclusionModule ~= nil then
					occluder = module.activeOcclusionModule
					module.activeOcclusionModule = nil
				end

				Freecam:Clean(runService.PreSimulation:Connect(function(dt)
					if not inputService:GetFocusedTextBox() then
						local forward = (inputService:IsKeyDown(Enum.KeyCode.W) and -1 or 0)
							+ (inputService:IsKeyDown(Enum.KeyCode.S) and 1 or 0)
						local side = (inputService:IsKeyDown(Enum.KeyCode.A) and -1 or 0)
							+ (inputService:IsKeyDown(Enum.KeyCode.D) and 1 or 0)
						local up = (inputService:IsKeyDown(Enum.KeyCode.Q) and -1 or 0)
							+ (inputService:IsKeyDown(Enum.KeyCode.E) and 1 or 0)
						dt = dt * (inputService:IsKeyDown(Enum.KeyCode.LeftShift) and 0.25 or 1)
						camPos = (CFrame.lookAlong(camPos, ctx.gameCamera.CFrame.LookVector) * CFrame.new(
							Vector3.new(side, up, forward) * (Value.Value * dt)
						)).Position
					end
				end))

				contextService:BindActionAtPriority(
					'FreecamKeyboard' .. randomkey,
					function()
						return Enum.ContextActionResult.Sink
					end,
					false,
					Enum.ContextActionPriority.High.Value,
					Enum.KeyCode.W,
					Enum.KeyCode.A,
					Enum.KeyCode.S,
					Enum.KeyCode.D,
					Enum.KeyCode.E,
					Enum.KeyCode.Q,
					Enum.KeyCode.Up,
					Enum.KeyCode.Down
				)
			end
		else
			pcall(function()
				contextService:UnbindAction('FreecamKeyboard' .. randomkey)
			end)
			if module and occluder then
				if module.activeOcclusionModule == nil then
					module.activeOcclusionModule = occluder
				end
				occluder = nil
			end
			if module and old then
				local controller = module.activeCameraController
				if controller then
					controller.GetSubjectPosition = old
				end
				module = nil
				old = nil
			end
		end
	end,
	Tooltip = 'Lets you fly and clip through walls freely\nwithout moving your player server-sided.',
})
Value = Freecam:CreateSlider({
	Name = 'Speed',
	Min = 1,
	Max = 150,
	Default = 50,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
})
