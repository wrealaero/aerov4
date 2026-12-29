local ctx = ...
local lplr = ctx.lplr
local vape = ctx.vape
local TitleChanger
local TitleList
local original
local titles = {}

for _, title in pairs(ctx.bedwars.TitleTypes or {}) do
	if type(title) == 'string' then
		table.insert(titles, title)
	end
end
table.sort(titles)

local function setTitle(title)
	if original == nil then
		original = lplr:GetAttribute('TitleType') or false
	end
	lplr:SetAttribute('TitleType', title)
end

TitleChanger = vape.Categories.Minigames:CreateModule({
	Name = 'TitleChanger',
	Function = function(callback)
		if callback then
			setTitle(TitleList.Value or '')
			task.spawn(function()
				task.wait(0.85)
				if TitleChanger.Enabled and lplr:GetAttribute('TitleType') ~= TitleList.Value then
					lplr:SetAttribute('TitleType', TitleList.Value or '')
				end
			end)
		elseif original ~= nil then
			lplr:SetAttribute('TitleType', original or nil)
			original = nil
		end
	end,
	Tooltip = 'client sided titles',
})

TitleList = TitleChanger:CreateDropdown({
	Name = 'Titles',
	List = titles,
	Function = function()
		if TitleChanger.Enabled then
			setTitle(TitleList.Value)
		end
	end,
})
