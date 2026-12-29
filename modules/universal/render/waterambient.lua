local ctx = ...
local collectionService = ctx.collectionService
local vape = ctx.vape
local WaterAmbient
local WaterColor
local waterY = 0
local waterPlaced = false

local function findLowestBlock()
	local lowest = nil
	for _, v in collectionService:GetTagged('block') do
		if v and v:IsA('BasePart') then
			local y = v.Position.Y
			if not lowest or y < lowest then
				lowest = y
			end
		end
	end
	if not lowest then
		return nil
	end
	return lowest - 7
end

WaterAmbient = vape.Categories.World:CreateModule({
	Name = 'WaterAmbient',
	Tooltip = 'Fills the map with a decorative water layer.',
	Function = function(callback)
		local terrain = workspace:FindFirstChildOfClass('Terrain')
		if callback then
			local y
			for _ = 1, 40 do
				if not WaterAmbient.Enabled then
					return
				end
				y = findLowestBlock()
				if y then
					break
				end
				task.wait(0.25)
			end
			if not WaterAmbient.Enabled then
				return
			end
			waterY = y or -20
			waterPlaced = true

			terrain:FillBlock(CFrame.new(0, waterY, 0), Vector3.new(5000, 0.01, 5000), Enum.Material.Water)
			terrain.WaterColor = Color3.fromHSV(WaterColor.Hue, WaterColor.Sat, WaterColor.Value)
			terrain.WaterTransparency = 0.25
			terrain.WaterReflectance = 0.7
			terrain.WaterWaveSize = 0.13
			terrain.WaterWaveSpeed = 8

			if ctx.entitylib.isAlive then
				ctx.entitylib.character.Humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
			end

			WaterAmbient:Clean(ctx.entitylib.Events.LocalAdded:Connect(function(char)
				char.Humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
			end))
		else
			if waterPlaced then
				terrain:FillBlock(CFrame.new(0, waterY, 0), Vector3.new(5000, 0.01, 5000), Enum.Material.Air)
				waterPlaced = false
			end
			waterY = 0
			if ctx.entitylib.isAlive then
				ctx.entitylib.character.Humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, true)
			end
		end
	end,
})

WaterColor = WaterAmbient:CreateColorSlider({
	Name = 'Water Color',
	Tooltip = 'Color of the water.',
	Function = function(h, s, v)
		if WaterAmbient.Enabled then
			workspace:FindFirstChildOfClass('Terrain').WaterColor = Color3.fromHSV(h, s, v)
		end
	end,
})
