local ctx = ...
local entitylib = ctx.entitylib
local frictionTable = ctx.frictionTable
local getItem = ctx.getItem
local getSpeed = ctx.getSpeed
local inputService = ctx.inputService
local isnetworkowner = ctx.isnetworkowner
local lplr = ctx.lplr
local runService = ctx.runService
local store = ctx.store
local updateVelocity = ctx.updateVelocity
local vape = ctx.vape
local vapeEvents = ctx.vapeEvents
local Fly
local Value
local VerticalValue
local WallCheck
local PopBalloons
local TP
local MobileButtons
local ProgressBar
local BarColor
local rayCheck = RaycastParams.new()
rayCheck.RespectCanCollide = true
local MAX_FLY_TIME = 2.5
local TP_AFTER = 2
local up = 0
local down = 0
local oldDeflate
local mobileGui
local barFrame
local balloons = 0
local matchState = 0
local lastGroundAt = tick()
local barColor = Color3.fromHSV(vape.GUIColor.Hue, vape.GUIColor.Sat, vape.GUIColor.Value)

local function makeButton(name, position, icon)
	local button = Instance.new('TextButton')
	button.Name = name
	button.Size = UDim2.new(0, 60, 0, 60)
	button.Position = position
	button.BackgroundTransparency = 0.2
	button.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	button.BorderSizePixel = 0
	button.Text = icon
	button.TextScaled = true
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.SourceSansBold
	local corner = Instance.new('UICorner')
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button
	return button
end

local function clearMobile()
	if mobileGui then
		mobileGui:Destroy()
		mobileGui = nil
	end
end

local function buildBar()
	if barFrame then
		return
	end
	barFrame = Instance.new('Frame')
	barFrame.Name = 'FlyBar'
	barFrame.AnchorPoint = Vector2.new(0.5, 0)
	barFrame.Position = UDim2.new(0.5, 0, 1, -200)
	barFrame.Size = UDim2.new(0.2, 0, 0, 20)
	barFrame.BackgroundTransparency = 0.5
	barFrame.BorderSizePixel = 0
	barFrame.BackgroundColor3 = Color3.new(0, 0, 0)
	barFrame.Visible = false
	barFrame.Parent = vape.gui

	local fill = Instance.new('Frame')
	fill.Name = 'Fill'
	fill.Size = UDim2.new(1, 0, 1, 0)
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = barColor
	fill.Parent = barFrame

	local label = Instance.new('TextLabel')
	label.Name = 'Label'
	label.Text = string.format('%.1fs', MAX_FLY_TIME)
	label.Font = Enum.Font.Gotham
	label.TextStrokeTransparency = 0
	label.TextColor3 = Color3.new(0.9, 0.9, 0.9)
	label.TextSize = 20
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Parent = barFrame
end

local function clearBar()
	if barFrame then
		barFrame:Destroy()
		barFrame = nil
	end
end

local function updateBar()
	if not ProgressBar.Enabled or not Fly.Enabled or not entitylib.isAlive then
		if barFrame then
			barFrame.Visible = false
		end
		return
	end
	if not barFrame then
		buildBar()
	end
	local fill = barFrame.Fill
	local label = barFrame.Label
	if balloons > 0 or matchState == 2 then
		fill.Size = UDim2.new(1, 0, 1, 0)
		label.Text = 'inf'
	else
		local limit = TP.Enabled and TP_AFTER or MAX_FLY_TIME
		local left = math.clamp(limit - (tick() - lastGroundAt), 0, limit)
		fill.Size = UDim2.new(left / limit, 0, 1, 0)
		label.Text = string.format('%.1fs', left)
	end
	barFrame.Visible = true
end

Fly = vape.Categories.Blatant:CreateModule({
	Name = 'Fly',
	Function = function(callback)
		frictionTable.Fly = callback or nil
		updateVelocity()
		if callback then
			up, down = 0, 0
			oldDeflate = ctx.bedwars.BalloonController.deflateBalloon
			ctx.bedwars.BalloonController.deflateBalloon = function() end

			local char = lplr.Character
			balloons = char and char:GetAttribute('InflatedBalloons') or 0
			matchState = store.matchState
			if balloons == 0 and getItem('balloon') then
				ctx.bedwars.BalloonController:inflateBalloon()
			end

			Fly:Clean(vapeEvents.AttributeChanged.Event:Connect(function(changed)
				if changed ~= 'InflatedBalloons' then
					return
				end
				local current = lplr.Character
				if not current then
					return
				end
				balloons = current:GetAttribute('InflatedBalloons') or 0
				if balloons == 0 and getItem('balloon') then
					ctx.bedwars.BalloonController:inflateBalloon()
				end
			end))

			Fly:Clean(runService.RenderStepped:Connect(updateBar))

			local tpTick = tick()
			local tpReady = true
			local tpHeight = nil
			lastGroundAt = tick()
			local lastWall = 0
			local frame = 0
			Fly:Clean(runService.PreSimulation:Connect(function(dt)
				if not (entitylib.isAlive and isnetworkowner(entitylib.character.RootPart)) then
					return
				end
				frame += 1
				local now = tick()
				if frame % 12 == 0 then
					local current = lplr.Character
					balloons = current and current:GetAttribute('InflatedBalloons') or 0
					matchState = store.matchState
				end

				local humanoid = entitylib.character.Humanoid
				if humanoid.FloorMaterial ~= Enum.Material.Air then
					lastGroundAt = now
				end
				local airTime = now - lastGroundAt
				local allowed = balloons > 0 or matchState == 2
				local wave = (now % 0.4 < 0.2) and -1 or 1
				local mass = (1.95 + (allowed and 6 or 0) * wave) + ((up + down) * VerticalValue.Value)

				local root = entitylib.character.RootPart
				local moveDirection = humanoid.MoveDirection
				local velo = getSpeed()
				local destination = moveDirection * math.max(Value.Value - velo, 0) * dt

				if WallCheck.Enabled and now - lastWall > 0.05 then
					lastWall = now
					rayCheck.FilterDescendantsInstances = { lplr.Character, ctx.gameCamera }
					rayCheck.CollisionGroup = root.CollisionGroup
					if destination.Magnitude > 0.001 then
						local ray = workspace:Raycast(root.Position, destination, rayCheck)
						if ray then
							destination = (ray.Position + ray.Normal) - root.Position
						end
					end
				end

				if not allowed then
					if tpReady then
						if airTime > TP_AFTER and not tpHeight and TP.Enabled then
							rayCheck.FilterDescendantsInstances = { lplr.Character, ctx.gameCamera }
							rayCheck.CollisionGroup = root.CollisionGroup
							local ray = workspace:Raycast(root.Position, Vector3.new(0, -1000, 0), rayCheck)
							if ray then
								tpReady = false
								tpHeight = root.Position.Y
								tpTick = now + 0.11
								root.CFrame = CFrame.lookAlong(
									Vector3.new(root.Position.X, ray.Position.Y + humanoid.HipHeight, root.Position.Z),
									root.CFrame.LookVector
								)
							end
						end
					elseif tpHeight then
						if tpTick < now then
							root.CFrame = CFrame.lookAlong(Vector3.new(root.Position.X, tpHeight, root.Position.Z), root.CFrame.LookVector)
							tpReady = true
							tpHeight = nil
						else
							mass = 0
						end
					end
				end

				root.CFrame += destination
				root.AssemblyLinearVelocity = (moveDirection * velo) + Vector3.new(0, mass, 0)
			end))

			if
				MobileButtons.Enabled or (inputService.TouchEnabled and not inputService.KeyboardEnabled and not inputService.MouseEnabled)
			then
				mobileGui = Instance.new('ScreenGui')
				mobileGui.Name = 'FlyControls'
				mobileGui.ResetOnSpawn = false
				mobileGui.Parent = lplr.PlayerGui

				local upButton = makeButton('UpButton', UDim2.new(0.9, -70, 0.7, -140), '↑')
				local downButton = makeButton('DownButton', UDim2.new(0.9, -70, 0.7, -70), '↓')
				upButton.Parent = mobileGui
				downButton.Parent = mobileGui

				Fly:Clean(upButton.MouseButton1Down:Connect(function()
					up = 1
				end))
				Fly:Clean(upButton.MouseButton1Up:Connect(function()
					up = 0
				end))
				Fly:Clean(downButton.MouseButton1Down:Connect(function()
					down = -1
				end))
				Fly:Clean(downButton.MouseButton1Up:Connect(function()
					down = 0
				end))
			end

			Fly:Clean(inputService.InputBegan:Connect(function(input)
				if inputService:GetFocusedTextBox() then
					return
				end
				if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
					up = 1
				elseif input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.ButtonL2 then
					down = -1
				end
			end))
			Fly:Clean(inputService.InputEnded:Connect(function(input)
				if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
					up = 0
				elseif input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.ButtonL2 then
					down = 0
				end
			end))

			if inputService.TouchEnabled and not mobileGui then
				pcall(function()
					local jump = lplr.PlayerGui.TouchGui.TouchControlFrame.JumpButton
					Fly:Clean(jump:GetPropertyChangedSignal('ImageRectOffset'):Connect(function()
						up = jump.ImageRectOffset.X == 146 and 1 or 0
					end))
				end)
			end
		else
			if barFrame then
				barFrame.Visible = false
			end
			ctx.bedwars.BalloonController.deflateBalloon = oldDeflate
			if PopBalloons.Enabled and entitylib.isAlive and (lplr.Character:GetAttribute('InflatedBalloons') or 0) > 0 then
				for _ = 1, 3 do
					ctx.bedwars.BalloonController:deflateBalloon()
				end
			end
			clearMobile()
			balloons, matchState = 0, 0
		end
	end,
	ExtraText = function()
		return 'Heatseeker'
	end,
	Tooltip = 'makes u zoom gng',
})
Value = Fly:CreateSlider({
	Name = 'Speed',
	Min = 1,
	Max = 23,
	Default = 23,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
})
VerticalValue = Fly:CreateSlider({
	Name = 'Vertical Speed',
	Min = 1,
	Max = 150,
	Default = 50,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
})
WallCheck = Fly:CreateToggle({
	Name = 'Wall Check',
	Default = true,
	Tooltip = 'stops u from flyin thru walls',
})
PopBalloons = Fly:CreateToggle({
	Name = 'Pop Balloons',
	Default = true,
	Tooltip = 'pops ur balloons when u turn fly off',
})
TP = Fly:CreateToggle({
	Name = 'TP Down',
	Default = true,
	Tooltip = 'drops u back to the ground when ur out of fly time',
})
ProgressBar = Fly:CreateToggle({
	Name = 'Progress Bar',
	Default = true,
	Tooltip = 'shows how much fly time u got left before it tps u down or runs out',
	Function = function(callback)
		if BarColor and BarColor.Object then
			BarColor.Object.Visible = callback
		end
		if callback then
			buildBar()
		else
			clearBar()
		end
	end,
})
BarColor = Fly:CreateColorSlider({
	Name = 'Bar Color',
	Darker = true,
	Visible = false,
	Function = function(hue, sat, val, opacity)
		barColor = Color3.fromHSV(hue, sat, val)
		if barFrame then
			barFrame.Fill.BackgroundColor3 = barColor
			barFrame.Fill.BackgroundTransparency = 1 - opacity
		end
	end,
})
MobileButtons = Fly:CreateToggle({
	Name = 'Mobile Buttons',
	Visible = false,
	Tooltip = 'puts up n down buttons on ur screen gng',
	Function = function()
		if Fly.Enabled then
			Fly:Toggle()
			Fly:Toggle()
		end
	end,
})

task.defer(function()
	if BarColor and BarColor.Object then
		BarColor.Object.Visible = ProgressBar.Enabled
	end
	if MobileButtons and MobileButtons.Object then
		MobileButtons.Object.Visible = inputService.TouchEnabled
	end
end)
