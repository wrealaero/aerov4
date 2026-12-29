local ctx = ...
local inputService = ctx.inputService
local runService = ctx.runService
local vape = ctx.vape
local HighJump
local Mode
local Value
local AutoDisable

local function jump()
	local state = ctx.entitylib.isAlive and ctx.entitylib.character.Humanoid:GetState() or nil

	if state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.Landed then
		local root = ctx.entitylib.character.RootPart

		if Mode.Value == 'Velocity' then
			ctx.entitylib.character.Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
			root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, Value.Value, root.AssemblyLinearVelocity.Z)
		elseif Mode.Value == 'Impulse' then
			ctx.entitylib.character.Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
			task.delay(0, function()
				root:ApplyImpulse(Vector3.new(0, Value.Value - root.AssemblyLinearVelocity.Y, 0) * root.AssemblyMass)
			end)
		else
			local start = math.max(Value.Value - ctx.entitylib.character.Humanoid.JumpHeight, 0)
			repeat
				root.CFrame += Vector3.new(0, start * 0.016, 0)
				start = start - (workspace.Gravity * 0.016)
				if Mode.Value == 'CFrame' then
					task.wait()
				end
			until start <= 0
		end
	end
end

HighJump = vape.Categories.Blatant:CreateModule({
	Name = 'HighJump',
	Function = function(callback)
		if callback then
			if AutoDisable.Enabled then
				jump()
				HighJump:Toggle()
			else
				HighJump:Clean(runService.RenderStepped:Connect(function()
					if not inputService:GetFocusedTextBox() and inputService:IsKeyDown(Enum.KeyCode.Space) then
						jump()
					end
				end))
			end
		end
	end,
	ExtraText = function()
		return Mode.Value
	end,
	Tooltip = 'Lets you jump higher',
})
Mode = HighJump:CreateDropdown({
	Name = 'Mode',
	List = { 'Impulse', 'Velocity', 'CFrame', 'Instant' },
	Tooltip = 'Velocity - Uses smooth movement to boost you upward\nImpulse - Same as velocity while using forces instead\nCFrame - Directly adjusts the position upward\nInstant - Teleports you to the peak of the jump',
})
Value = HighJump:CreateSlider({
	Name = 'Velocity',
	Min = 1,
	Max = 150,
	Default = 50,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
})
AutoDisable = HighJump:CreateToggle({
	Name = 'Auto Disable',
	Default = true,
})
