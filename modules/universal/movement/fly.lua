local ctx = ...
local SpeedMethodList = ctx.SpeedMethodList
local calculateMoveVector = ctx.calculateMoveVector
local inputService = ctx.inputService
local lplr = ctx.lplr
local runService = ctx.runService
local updateVelocity = ctx.updateVelocity
local vape = ctx.vape
local Options = { TPTiming = tick() }
local Mode
local FloatMode
local State
local MoveMethod
local Keys
local VerticalValue
local BounceLength
local BounceDelay
local FloatTPGround
local FloatTPAir
local CustomProperties
local WallCheck
local PlatformStanding
local Platform
local YLevel
local OldYLevel
local w = 0
local s = 0
local a = 0
local d = 0
local up = 0
local down = 0
local rayCheck = RaycastParams.new()
rayCheck.RespectCanCollide = true
Options.rayCheck = rayCheck

local Functions
Functions = {
	Velocity = function()
		ctx.entitylib.character.RootPart.Velocity = (ctx.entitylib.character.RootPart.Velocity * Vector3.new(1, 0, 1))
			+ Vector3.new(0, 2.25 + ((up + down) * VerticalValue.Value), 0)
	end,
	Impulse = function(options, moveDirection)
		local root = ctx.entitylib.character.RootPart
		local diff = (Vector3.new(0, 2.25 + ((up + down) * VerticalValue.Value), 0) - root.AssemblyLinearVelocity) * Vector3.new(0, 1, 0)
		if diff.Magnitude > 2 then
			root:ApplyImpulse(diff * root.AssemblyMass)
		end
	end,
	CFrame = function(dt)
		local root = ctx.entitylib.character.RootPart
		if not YLevel then
			YLevel = root.Position.Y
		end
		YLevel = YLevel + ((up + down) * VerticalValue.Value * dt)
		if WallCheck.Enabled then
			rayCheck.FilterDescendantsInstances = { lplr.Character, ctx.gameCamera }
			rayCheck.CollisionGroup = root.CollisionGroup
			local ray = workspace:Raycast(root.Position, Vector3.new(0, YLevel - root.Position.Y, 0), rayCheck)
			if ray then
				YLevel = ray.Position.Y + ctx.entitylib.character.HipHeight
			end
		end
		root.Velocity *= Vector3.new(1, 0, 1)
		root.CFrame += Vector3.new(0, YLevel - root.Position.Y, 0)
	end,
	Bounce = function()
		Functions.Velocity()
		ctx.entitylib.character.RootPart.Velocity += Vector3.new(
			0,
			((tick() % BounceDelay.Value) / BounceDelay.Value > 0.5 and 1 or -1) * BounceLength.Value,
			0
		)
	end,
	Floor = function()
		Platform.CFrame = down ~= 0 and CFrame.identity
			or ctx.entitylib.character.RootPart.CFrame + Vector3.new(0, -(ctx.entitylib.character.HipHeight + 0.5), 0)
	end,
	TP = function(dt)
		Functions.CFrame(dt)
		if tick() % (FloatTPAir.Value + FloatTPGround.Value) > FloatTPAir.Value then
			OldYLevel = OldYLevel or YLevel
			rayCheck.FilterDescendantsInstances = { lplr.Character, ctx.gameCamera }
			rayCheck.CollisionGroup = ctx.entitylib.character.RootPart.CollisionGroup
			local ray = workspace:Raycast(ctx.entitylib.character.RootPart.Position, Vector3.new(0, -1000, 0), rayCheck)
			if ray then
				YLevel = ray.Position.Y + ctx.entitylib.character.HipHeight
			end
		else
			if OldYLevel then
				YLevel = OldYLevel
				OldYLevel = nil
			end
		end
	end,
	Jump = function(dt)
		local root = ctx.entitylib.character.RootPart
		if not YLevel then
			YLevel = root.Position.Y
		end
		YLevel = YLevel + ((up + down) * VerticalValue.Value * dt)
		if root.Position.Y < YLevel then
			ctx.entitylib.character.Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end,
}

ctx.Fly = vape.Categories.Blatant:CreateModule({
	Name = 'Fly',
	Function = function(callback)
		if Platform then
			Platform.Parent = callback and ctx.gameCamera or nil
		end
		ctx.frictionTable.Fly = callback and CustomProperties.Enabled or nil
		updateVelocity()
		if callback then
			ctx.Fly:Clean(runService.PreSimulation:Connect(function(dt)
				if ctx.entitylib.isAlive then
					if PlatformStanding.Enabled then
						ctx.entitylib.character.Humanoid.PlatformStand = true
						ctx.entitylib.character.RootPart.RotVelocity = Vector3.zero
						ctx.entitylib.character.RootPart.CFrame =
							CFrame.lookAlong(ctx.entitylib.character.RootPart.CFrame.Position, ctx.gameCamera.CFrame.LookVector)
					end
					if State.Value ~= 'None' then
						ctx.entitylib.character.Humanoid:ChangeState(Enum.HumanoidStateType[State.Value])
					end
					ctx.SpeedMethods[Mode.Value](
						Options,
						ctx.TargetStrafeVector
							or MoveMethod.Value == 'Direct' and calculateMoveVector(Vector3.new(a + d, 0, w + s))
							or ctx.entitylib.character.Humanoid.MoveDirection,
						dt
					)
					Functions[FloatMode.Value](dt)
				else
					YLevel = nil
					OldYLevel = nil
				end
			end))

			w, s, a, d =
				inputService:IsKeyDown(Enum.KeyCode.W) and -1 or 0,
				inputService:IsKeyDown(Enum.KeyCode.S) and 1 or 0,
				inputService:IsKeyDown(Enum.KeyCode.A) and -1 or 0,
				inputService:IsKeyDown(Enum.KeyCode.D) and 1 or 0
			up, down = 0, 0
			for _, v in { 'InputBegan', 'InputEnded' } do
				ctx.Fly:Clean(inputService[v]:Connect(function(input)
					if not inputService:GetFocusedTextBox() then
						local divided = Keys.Value:split('/')
						if input.KeyCode == Enum.KeyCode.W then
							w = v == 'InputBegan' and -1 or 0
						elseif input.KeyCode == Enum.KeyCode.S then
							s = v == 'InputBegan' and 1 or 0
						elseif input.KeyCode == Enum.KeyCode.A then
							a = v == 'InputBegan' and -1 or 0
						elseif input.KeyCode == Enum.KeyCode.D then
							d = v == 'InputBegan' and 1 or 0
						elseif input.KeyCode == Enum.KeyCode[divided[1]] then
							up = v == 'InputBegan' and 1 or 0
						elseif input.KeyCode == Enum.KeyCode[divided[2]] then
							down = v == 'InputBegan' and -1 or 0
						end
					end
				end))
			end
			if inputService.TouchEnabled then
				pcall(function()
					local jumpButton = lplr.PlayerGui.TouchGui.TouchControlFrame.JumpButton
					ctx.Fly:Clean(jumpButton:GetPropertyChangedSignal('ImageRectOffset'):Connect(function()
						up = jumpButton.ImageRectOffset.X == 146 and 1 or 0
					end))
				end)
			end
		else
			YLevel, OldYLevel = nil, nil
			if ctx.entitylib.isAlive and PlatformStanding.Enabled then
				ctx.entitylib.character.Humanoid.PlatformStand = false
			end
		end
	end,
	ExtraText = function()
		return Mode.Value
	end,
	Tooltip = 'Makes you go zoom.',
})
Mode = ctx.Fly:CreateDropdown({
	Name = 'Speed Mode',
	List = SpeedMethodList,
	Function = function(val)
		WallCheck.Object.Visible = FloatMode.Value == 'CFrame' or FloatMode.Value == 'TP' or val == 'CFrame' or val == 'TP'
		Options.TPFrequency.Object.Visible = val == 'TP'
		Options.PulseLength.Object.Visible = val == 'Pulse'
		Options.PulseDelay.Object.Visible = val == 'Pulse'
		if ctx.Fly.Enabled then
			ctx.Fly:Toggle()
			ctx.Fly:Toggle()
		end
	end,
	Tooltip = 'Velocity - Uses smooth physics based movement\nImpulse - Same as velocity while using forces instead\nCFrame - Directly adjusts the position of the root\nTP - Large teleports within intervals\nPulse - Controllable bursts of speed\nWalkSpeed - The classic mode of speed, usually detected on most games.',
})
FloatMode = ctx.Fly:CreateDropdown({
	Name = 'Float Mode',
	List = { 'Velocity', 'Impulse', 'CFrame', 'Bounce', 'Floor', 'Jump', 'TP' },
	Function = function(val)
		WallCheck.Object.Visible = Mode.Value == 'CFrame' or Mode.Value == 'TP' or val == 'CFrame' or val == 'TP'
		BounceLength.Object.Visible = val == 'Bounce'
		BounceDelay.Object.Visible = val == 'Bounce'
		VerticalValue.Object.Visible = val ~= 'Floor'
		FloatTPGround.Object.Visible = val == 'TP'
		FloatTPAir.Object.Visible = val == 'TP'
		if Platform then
			Platform:Destroy()
			Platform = nil
		end
		if val == 'Floor' then
			Platform = Instance.new('Part')
			Platform.CanQuery = false
			Platform.Anchored = true
			Platform.Size = Vector3.one
			Platform.Transparency = 1
			Platform.Parent = ctx.Fly.Enabled and ctx.gameCamera or nil
		end
	end,
	Tooltip = 'Velocity - Uses smooth physics based movement\nImpulse - Same as velocity while using forces instead\nCFrame - Directly adjusts the position of the root\nTP - Teleports you to the ground within intervals\nFloor - Spawns a part under you\nJump - Presses space after going below a certain Y Level\nBounce - Vertical bouncing motion',
})
local states = { 'None' }
for _, v in Enum.HumanoidStateType:GetEnumItems() do
	if v.Name ~= 'Dead' and v.Name ~= 'None' then
		table.insert(states, v.Name)
	end
end
State = ctx.Fly:CreateDropdown({
	Name = 'Humanoid State',
	List = states,
})
MoveMethod = ctx.Fly:CreateDropdown({
	Name = 'Move Mode',
	List = { 'MoveDirection', 'Direct' },
	Tooltip = 'MoveDirection - Uses the games input vector for movement\nDirect - Directly calculate our own input vector',
})
Keys = ctx.Fly:CreateDropdown({
	Name = 'Keys',
	List = { 'Space/LeftControl', 'Space/LeftShift', 'E/Q', 'Space/Q', 'ButtonA/ButtonL2' },
	Tooltip = 'The key combination for going up & down',
})
Options.Value = ctx.Fly:CreateSlider({
	Name = 'Speed',
	Min = 1,
	Max = 150,
	Default = 50,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
})
VerticalValue = ctx.Fly:CreateSlider({
	Name = 'Vertical Speed',
	Min = 1,
	Max = 150,
	Default = 50,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
})
Options.TPFrequency = ctx.Fly:CreateSlider({
	Name = 'TP Frequency',
	Min = 0,
	Max = 1,
	Decimal = 100,
	Darker = true,
	Visible = false,
	Suffix = function(val)
		return val == 1 and 'second' or 'seconds'
	end,
})
Options.PulseLength = ctx.Fly:CreateSlider({
	Name = 'Pulse Length',
	Min = 0,
	Max = 1,
	Decimal = 100,
	Darker = true,
	Visible = false,
	Suffix = function(val)
		return val == 1 and 'second' or 'seconds'
	end,
})
Options.PulseDelay = ctx.Fly:CreateSlider({
	Name = 'Pulse Delay',
	Min = 0,
	Max = 1,
	Decimal = 100,
	Darker = true,
	Visible = false,
	Suffix = function(val)
		return val == 1 and 'second' or 'seconds'
	end,
})
BounceLength = ctx.Fly:CreateSlider({
	Name = 'Bounce Length',
	Min = 0,
	Max = 30,
	Darker = true,
	Visible = false,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
})
BounceDelay = ctx.Fly:CreateSlider({
	Name = 'Bounce Delay',
	Min = 0,
	Max = 1,
	Decimal = 100,
	Darker = true,
	Visible = false,
	Suffix = function(val)
		return val == 1 and 'second' or 'seconds'
	end,
})
FloatTPGround = ctx.Fly:CreateSlider({
	Name = 'Ground',
	Min = 0,
	Max = 1,
	Decimal = 10,
	Default = 0.1,
	Darker = true,
	Visible = false,
	Suffix = function(val)
		return val == 1 and 'second' or 'seconds'
	end,
})
FloatTPAir = ctx.Fly:CreateSlider({
	Name = 'Air',
	Min = 0,
	Max = 5,
	Decimal = 10,
	Default = 2,
	Darker = true,
	Visible = false,
	Suffix = function(val)
		return val == 1 and 'second' or 'seconds'
	end,
})
WallCheck = ctx.Fly:CreateToggle({
	Name = 'Wall Check',
	Default = true,
	Darker = true,
	Visible = false,
})
Options.WallCheck = WallCheck
PlatformStanding = ctx.Fly:CreateToggle({
	Name = 'PlatformStand',
	Function = function(callback)
		if ctx.Fly.Enabled then
			ctx.entitylib.character.Humanoid.PlatformStand = callback
		end
	end,
	Tooltip = 'Forces the character to look infront of the camera',
})
CustomProperties = ctx.Fly:CreateToggle({
	Name = 'Custom Properties',
	Function = function()
		if ctx.Fly.Enabled then
			ctx.Fly:Toggle()
			ctx.Fly:Toggle()
		end
	end,
	Default = true,
})
