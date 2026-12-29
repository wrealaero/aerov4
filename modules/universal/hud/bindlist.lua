local ctx = ...
local addBlur = ctx.addBlur
local getcustomasset = ctx.getcustomasset
local getfontsize = ctx.getfontsize
local removeTags = ctx.removeTags
local vape = ctx.vape
local BindList
local FontOption
local OnlyEnabled
local TextSize
local BorderColor
local Title
local TitleOffset = {}
local holder
local label
local stroke

local function buildText()
	local rows = {}
	for name, mod in vape.Modules do
		local bind = mod.Bind
		if type(bind) == 'table' and #bind > 0 and not bind.Mobile then
			if mod.Enabled or not OnlyEnabled.Enabled then
				table.insert(rows, {
					name = tostring(name),
					key = table.concat(bind, ' + '):upper(),
					on = mod.Enabled == true,
					hold = mod.KeybindMode == 'Hold',
				})
			end
		end
	end
	table.sort(rows, function(a, b)
		return a.name:lower() < b.name:lower()
	end)
	local lines = {}
	if Title.Enabled then
		lines[1] = TitleOffset.Enabled and '<b>Bind List</b>\n<font size="4"> </font>' or '<b>Bind List</b>'
	end
	for _, row in rows do
		local line = row.name .. '  [' .. row.key .. (row.hold and ' hold' or '') .. ']'
		if not row.on then
			line = '<font color="#9a9a9a">' .. line .. '</font>'
		end
		table.insert(lines, line)
	end
	if #rows == 0 then
		table.insert(lines, 'no binds set')
	end
	return table.concat(lines, '\n')
end

BindList = vape:CreateOverlay({
	Name = 'Bind List',
	Icon = getcustomasset('aerov4/assets/new/textguiicon.png'),
	Size = UDim2.fromOffset(16, 12),
	Position = UDim2.fromOffset(12, 14),
	Function = function(callback)
		if callback then
			local lastText
			local lastSize
			local lastFont
			ctx.core.modules.Loop.start({
				key = 'BindList.list',
				interval = 0.5,
				errorInterval = 5,
				spawn = task.spawn,
				wait = task.wait,
				isActive = function()
					return BindList.Button and BindList.Button.Enabled
				end,
				report = function(err)
					ctx.core.diagnostics:report('Loop', 'BindList', err, 'bind list')
				end,
				body = function()
					local text = buildText()
					local size = TextSize.Value
					local font = FontOption.Value
					if text ~= lastText or size ~= lastSize or font ~= lastFont then
						lastText, lastSize, lastFont = text, size, font
						label.Text = text
						label.FontFace = font
						label.TextSize = size
						local bounds = getfontsize(removeTags(text), size, font)
						holder.Size = UDim2.fromOffset(bounds.X + 16, bounds.Y + (Title.Enabled and TitleOffset.Enabled and 4 or 16))
					end
				end,
			})
		end
	end,
})
FontOption = BindList:CreateFont({
	Name = 'font',
	Blacklist = 'Arial',
})
OnlyEnabled = BindList:CreateToggle({
	Name = 'only enabled',
	Tooltip = 'only shows binds for modules that are on',
})
BindList:CreateColorSlider({
	Name = 'background color',
	DefaultValue = 0,
	DefaultOpacity = 0.5,
	Function = function(hue, sat, val, opacity)
		holder.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
		holder.BackgroundTransparency = 1 - opacity
	end,
})
BorderColor = BindList:CreateColorSlider({
	Name = 'border color',
	Function = function(hue, sat, val, opacity)
		stroke.Color = Color3.fromHSV(hue, sat, val)
		stroke.Transparency = 1 - opacity
	end,
	Darker = true,
	Visible = false,
})
TextSize = BindList:CreateSlider({
	Name = 'text size',
	Min = 1,
	Max = 30,
	Default = 16,
})
Title = BindList:CreateToggle({
	Name = 'title',
	Function = function(callback)
		if TitleOffset.Object then
			TitleOffset.Object.Visible = callback
		end
	end,
	Default = true,
})
TitleOffset = BindList:CreateToggle({
	Name = 'offset',
	Default = true,
	Darker = true,
})
BindList:CreateToggle({
	Name = 'border',
	Function = function(callback)
		stroke.Enabled = callback
		BorderColor.Object.Visible = callback
	end,
})
holder = Instance.new('Frame')
holder.BackgroundColor3 = Color3.new()
holder.BackgroundTransparency = 0.5
holder.Parent = BindList.Children
vape:Clean(BindList.Children:GetPropertyChangedSignal('AbsolutePosition'):Connect(function()
	if vape.ThreadFix then
		setthreadidentity(8)
	end
	local newside = BindList.Children.AbsolutePosition.X > (vape.gui.AbsoluteSize.X / 2)
	holder.Position = UDim2.fromScale(newside and 1 or 0, 0)
	holder.AnchorPoint = Vector2.new(newside and 1 or 0, 0)
end))
local corner = Instance.new('UICorner')
corner.CornerRadius = UDim.new(0, 5)
corner.Parent = holder
label = Instance.new('TextLabel')
label.Size = UDim2.new(1, -16, 1, -16)
label.Position = UDim2.fromOffset(8, 8)
label.BackgroundTransparency = 1
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextYAlignment = Enum.TextYAlignment.Top
label.TextSize = 16
label.TextColor3 = Color3.new(1, 1, 1)
label.TextStrokeColor3 = Color3.new()
label.TextStrokeTransparency = 0.8
label.Font = Enum.Font.Arial
label.RichText = true
label.Parent = holder
stroke = Instance.new('UIStroke')
stroke.Enabled = false
stroke.Color = Color3.fromHSV(0.44, 1, 1)
stroke.Parent = holder
addBlur(holder)
