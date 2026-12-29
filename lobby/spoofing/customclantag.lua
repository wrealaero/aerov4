local ctx = ...
local lplr = ctx.lplr
local vape = ctx.vape
local ClanModule
local ClanColor = Color3.new(1, 1, 1)
local enabled = false
local equipped
local savedTags = {}
local tagToggles = {}

local function buildTag()
	if not equipped then
		return ''
	end
	local hex = string.format(
		'#%02X%02X%02X',
		math.floor(ClanColor.R * 255 + 0.5),
		math.floor(ClanColor.G * 255 + 0.5),
		math.floor(ClanColor.B * 255 + 0.5)
	)
	return "<font color='" .. hex .. "'>" .. equipped .. '</font>'
end

local function updateClanTag()
	pcall(function()
		lplr:SetAttribute('ClanTag', enabled and buildTag() or '')
	end)
end

local function createTagToggles()
	for _, toggle in tagToggles do
		if toggle.Object then
			toggle.Object:Remove()
		end
	end
	table.clear(tagToggles)

	for i, tag in savedTags do
		tagToggles[i] = ClanModule:CreateToggle({
			Name = tag,
			Function = function(callback)
				if callback then
					equipped = tag
					for j, other in tagToggles do
						if j ~= i and other.Enabled then
							other:Toggle()
						end
					end
				elseif equipped == tag then
					equipped = nil
				end
				updateClanTag()
			end,
		})
	end
end

ClanModule = vape.Categories.Minigames:CreateModule({
	Name = 'CustomClanTag',
	Function = function(callback)
		enabled = callback
		if callback then
			createTagToggles()
		end
		updateClanTag()
	end,
	Tooltip = 'click tags to equip or unequip them',
})

ClanModule:CreateColorSlider({
	Name = 'Tag Color',
	Function = function(hue, sat, val)
		ClanColor = Color3.fromHSV(hue, sat, val)
		updateClanTag()
	end,
})

ClanModule:CreateTextList({
	Name = 'Clan Tags',
	Placeholder = 'Add tags here',
	Function = function(list)
		table.clear(savedTags)
		for _, tag in list do
			if tag and tag ~= '' then
				table.insert(savedTags, tag)
			end
		end
		createTagToggles()
	end,
})
