local ctx = ...
local vape = ctx.vape
local DamageIndicator
local FontOption
local Color
local Size
local Anchor
local Stroke

local fn = ctx.bedwars.DamageIndicator

local suc, tab = pcall(function()
	return debug.getupvalue(fn, 2)
end)
tab = suc and tab or {}

local function readConstant(index)
	local ok, value = pcall(debug.getconstant, fn, index)
	if ok then
		return value
	end
	return nil
end

local function isFont(value)
	return typeof(value) == 'EnumItem' and value.EnumType == Enum.Font
end

local function isStroke(value)
	return value == 'Thickness' or value == 'Enabled'
end

local fontIndices = {}
local strokeIndex
do
	local ok, consts = pcall(debug.getconstants, fn)
	if ok and consts then
		for i, v in consts do
			if isFont(v) then
				table.insert(fontIndices, i)
			elseif isStroke(v) then
				strokeIndex = i
			end
		end
	end
end
if #fontIndices == 0 and isFont(readConstant(86)) then
	fontIndices = { 86 }
end
if not strokeIndex and isStroke(readConstant(119)) then
	strokeIndex = 119
end

local oldvalues = {}
local oldfonts = {}
local oldStroke

local function applyFont(fontName)
	local font = Enum.Font[fontName]
	if not font then
		return
	end
	for _, i in fontIndices do
		pcall(debug.setconstant, fn, i, font)
	end
end

local function applyStroke(on)
	if strokeIndex then
		pcall(debug.setconstant, fn, strokeIndex, on and 'Thickness' or 'Enabled')
	end
	tab.strokeThickness = on and 1 or false
end

DamageIndicator = vape.Categories.Legit:CreateModule({
	Name = 'DamageIndicator',
	Function = function(callback)
		if callback then
			oldvalues = table.clone(tab)
			oldfonts = {}
			for _, i in fontIndices do
				oldfonts[i] = readConstant(i)
			end
			oldStroke = strokeIndex and readConstant(strokeIndex) or nil
			applyFont(FontOption.Value)
			applyStroke(Stroke.Enabled)
			tab.textSize = Size.Value
			tab.blowUpSize = Size.Value
			tab.blowUpDuration = 0
			tab.baseColor = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
			tab.blowUpCompleteDuration = 0
			tab.anchoredDuration = Anchor.Value
		else
			for i, v in oldvalues do
				tab[i] = v
			end
			for i, v in oldfonts do
				pcall(debug.setconstant, fn, i, v)
			end
			if strokeIndex then
				pcall(debug.setconstant, fn, strokeIndex, oldStroke or 'Thickness')
			end
		end
	end,
	Tooltip = 'customize the damage indicator',
})
local fontitems = { 'GothamBlack' }
for _, v in Enum.Font:GetEnumItems() do
	if v.Name ~= 'GothamBlack' then
		table.insert(fontitems, v.Name)
	end
end
FontOption = DamageIndicator:CreateDropdown({
	Name = 'Font',
	List = fontitems,
	Function = function(val)
		if DamageIndicator.Enabled then
			applyFont(val)
		end
	end,
})
Color = DamageIndicator:CreateColorSlider({
	Name = 'Color',
	DefaultHue = 0,
	Function = function(hue, sat, val)
		if DamageIndicator.Enabled then
			tab.baseColor = Color3.fromHSV(hue, sat, val)
		end
	end,
})
Size = DamageIndicator:CreateSlider({
	Name = 'Size',
	Min = 1,
	Max = 32,
	Default = 32,
	Function = function(val)
		if DamageIndicator.Enabled then
			tab.textSize = val
			tab.blowUpSize = val
		end
	end,
})
Anchor = DamageIndicator:CreateSlider({
	Name = 'Anchor',
	Min = 0,
	Max = 1,
	Decimal = 10,
	Function = function(val)
		if DamageIndicator.Enabled then
			tab.anchoredDuration = val
		end
	end,
})
Stroke = DamageIndicator:CreateToggle({
	Name = 'Stroke',
	Function = function(callback)
		if DamageIndicator.Enabled then
			applyStroke(callback)
		end
	end,
})
