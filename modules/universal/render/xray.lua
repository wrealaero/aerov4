local ctx = ...
local vape = ctx.vape
local Xray
local List
local modified = setmetatable({}, { __mode = 'k' })

local function modifyPart(v)
	if v:IsA('BasePart') and not table.find(List.ListEnabled, v.Name) then
		modified[v] = true
		v.LocalTransparencyModifier = 0.5
	end
end

Xray = vape.Categories.World:CreateModule({
	Name = 'Xray',
	Function = function(callback)
		if callback then
			Xray:Clean(workspace.DescendantAdded:Connect(modifyPart))
			ctx.scanDescendants(workspace, modifyPart, Xray)
		else
			for i in modified do
				i.LocalTransparencyModifier = 0
			end
			table.clear(modified)
		end
	end,
	Tooltip = 'Renders whitelisted parts through walls.',
})
List = Xray:CreateTextList({
	Name = 'Part',
	Function = function()
		if Xray.Enabled then
			Xray:Toggle()
			Xray:Toggle()
		end
	end,
})
