local ctx = ...
local lplr = ctx.lplr
local newRun = ctx.newRun
local resolvePlayerKitImage = ctx.resolvePlayerKitImage
local vape = ctx.vape
local ContractKits
local icons = {}

local function clear()
	for label, icon in icons do
		icon:Destroy()
		icons[label] = nil
	end
end

local function getNameLabel(card)
	for _, section in card:GetChildren() do
		if section:IsA('GuiObject') and section.LayoutOrder == 1 then
			local nameLabel
			local teamLabel

			for _, child in section:GetChildren() do
				if child:IsA('TextLabel') then
					if child.LayoutOrder == 0 then
						nameLabel = child
					elseif child.LayoutOrder == 1 then
						teamLabel = child
					end
				end
			end

			if nameLabel then
				return section, nameLabel, teamLabel
			end
		end
	end
end

local function getSwordIcon(card, section)
	local best
	local bestDistance = math.huge

	for _, child in card:GetDescendants() do
		if child:IsA('ImageLabel') and child.Name ~= 'ContractKitIcon' and child.Visible then
			local size = child.AbsoluteSize
			if size.X >= 12 and size.X <= 40 and size.Y >= 12 and size.Y <= 40 then
				local dx = section.AbsolutePosition.X - child.AbsolutePosition.X
				if dx >= 0 and dx < bestDistance then
					bestDistance = dx
					best = child
				end
			end
		end
	end

	return best
end

local function update()
	local state = ctx.bedwars.Store and ctx.bedwars.Store:getState()
	local kitState = state and state.Kit
	if not kitState then
		return
	end

	local seen = {}
	local available = kitState.availableContracts or {}

	for _, header in lplr.PlayerGui:GetDescendants() do
		if not header:IsA('TextLabel') then
			continue
		end

		local active = header.Text == 'ACTIVE CONTRACT'
		local picking = header.Text:find('CONTRACTS <font', 1, true) == 1

		if not active and not picking then
			continue
		end

		local container = header.Parent
		if not container then
			continue
		end

		for _, card in container:GetChildren() do
			if not card:IsA('Frame') or card.LayoutOrder < 2 then
				continue
			end

			local contract = active and kitState.activeContract or available[card.LayoutOrder - 1]
			local target = contract and contract.target

			if typeof(target) ~= 'Instance' or not target:IsA('Player') then
				continue
			end

			local section, nameLabel, teamLabel = getNameLabel(card)
			if not nameLabel then
				continue
			end

			seen[nameLabel] = true

			local icon = icons[nameLabel]
			if not icon or not icon.Parent then
				icon = Instance.new('ImageLabel')
				icon.Name = 'ContractKitIcon'
				icon.Size = UDim2.fromOffset(24, 24)
				icon.AnchorPoint = Vector2.new(0.5, 0.5)
				icon.BackgroundTransparency = 1
				icon.BorderSizePixel = 0
				icon.ImageTransparency = 0.1
				icon.ScaleType = Enum.ScaleType.Fit
				icon.ZIndex = nameLabel.ZIndex + 3
				icon.Parent = card
				icons[nameLabel] = icon
			end

			local swordIcon = getSwordIcon(card, section)

			if swordIcon then
				local cardPos = card.AbsolutePosition
				local swordPos = swordIcon.AbsolutePosition
				local swordSize = swordIcon.AbsoluteSize
				local size = math.max(swordSize.X, swordSize.Y) + 4

				icon.Size = UDim2.fromOffset(size, size)
				icon.Position = UDim2.fromOffset(
					math.floor(swordPos.X - cardPos.X + swordSize.X / 2),
					math.floor(swordPos.Y - cardPos.Y + swordSize.Y / 2)
				)
			else
				local targetLabel = teamLabel or nameLabel
				local y = targetLabel.AbsolutePosition.Y - card.AbsolutePosition.Y
				y += targetLabel.AbsoluteSize.Y / 2

				icon.Size = UDim2.fromOffset(24, 24)
				icon.Position = UDim2.fromOffset(18, math.floor(y))
			end

			icon.Image = resolvePlayerKitImage(target)
			icon.Visible = true
		end
	end

	for label, icon in icons do
		if not seen[label] then
			icon:Destroy()
			icons[label] = nil
		end
	end
end

ContractKits = vape.Categories.Kits:CreateModule({
	Name = 'ContractKitRender',
	Function = function(enabled)
		local alive = newRun(ContractKits)

		if enabled then
			task.spawn(function()
				while alive() do
					local ok, err = pcall(update)
					if not ok then
						ctx.core.diagnostics:report('module', 'ContractKitRender', tostring(err))
						task.wait(1)
					end
					task.wait(0.25)
				end
			end)
		else
			clear()
		end
	end,
	Tooltip = 'shows player kits in caitlyn contracts',
})
