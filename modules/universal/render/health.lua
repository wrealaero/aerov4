local ctx = ...
local loopId = 0
local vape = ctx.vape
local Health
local Size

Health = vape.Categories.Render:CreateModule({
	Name = 'Health',
	Function = function(callback)
		loopId += 1
		local myLoop = loopId
		if callback then
			local label = Instance.new('TextLabel')
			label.Size = UDim2.fromOffset(math.max(100, Size.Value * 6), Size.Value + 6)
			label.Position = UDim2.new(0.5, 6, 0.5, 30)
			label.AnchorPoint = Vector2.new(0.5, 0)
			label.BackgroundTransparency = 1
			label.Text = '100 ❤️'
			label.TextSize = Size.Value
			label.Font = Enum.Font.Arial
			label.Parent = vape.gui
			Health:Clean(label)

			repeat
				if label.TextSize ~= Size.Value then
					label.TextSize = Size.Value
					label.Size = UDim2.fromOffset(math.max(100, Size.Value * 6), Size.Value + 6)
				end
				label.Text = ctx.entitylib.isAlive and math.round(ctx.entitylib.character.Humanoid.Health) .. ' ❤️' or ''
				label.TextColor3 = ctx.entitylib.isAlive
						and Color3.fromHSV(
							(ctx.entitylib.character.Humanoid.Health / ctx.entitylib.character.Humanoid.MaxHealth) / 2.8,
							0.86,
							1
						)
					or Color3.new()
				task.wait()
			until not Health.Enabled or myLoop ~= loopId
		end
	end,
	Tooltip = 'Displays your health in the center of your screen.',
})

Size = Health:CreateSlider({
	Name = 'Size',
	Min = 10,
	Max = 60,
	Default = 18,
})
