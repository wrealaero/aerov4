local ctx = ...
local collectionService = ctx.collectionService
local entitylib = ctx.entitylib
local getLocalKits = ctx.getLocalKits
local kitPlots = ctx.kitPlots
local lplr = ctx.lplr
local playersService = ctx.playersService
local store = ctx.store
local vape = ctx.vape
local KitESP
local Notify
local Background
local BackgroundColor
local Sizeable
local SizeSlider
local Distance
local DistanceScale
local DistanceColor
local TextShadow
local Scale
local IconScale
local Boxes
local BoxStyle
local BoxColor
local BoxThickness
local GargoyleStatues
local TaliyahEggs
local GroveOrbs
local tracked = {}
local plotParts = {}
local farmerOn = false
local eggsOn = false
local subscriptions = {}
local folder = Instance.new('Folder')
folder.Name = 'Aerov4KitESP'
folder.Parent = vape.gui
local overlay
local generation = 0
local runId = 0
local sourceKey = ''

local kitTags = {
	alchemist = {
		{ 'alchemist_ingedients', 'wild_flower' },
	},
	beekeeper = {
		{ 'bee', 'bee' },
	},
	bigman = {
		{ 'treeOrb', 'natures_essence_1' },
	},
	black_market_trader = {
		{ 'shadow_coin', 'shadow_coin' },
	},
	gargoyle = {
		{ 'gargoyle_statue', 'gargoyle_statue', nil, 'GargoyleStatueFigure' },
	},
	ghost_catcher = {
		{ 'ghost', 'ghost_orb' },
	},
	metal_detector = {
		{ 'hidden-metal', 'iron' },
	},
	sheep_herder = {
		{ 'SheepModel', 'purple_hay_bale', 'folder' },
	},
	sorcerer = {
		{ 'alchemy_crystal', 'wild_flower' },
	},
	spirit_gardener = {
		{ 'spirit_gardener_energy', 'rbxassetid://77085257111781' },
	},
	star_collector = {
		{ 'stars', 'crit_star' },
	},
	miner = {
		{ 'petrified-player', 'large_rock' },
	},
	trapper = {
		{ 'snap_trap', 'snap_trap' },
	},
	mage = {
		{ 'ElementTome', 'mage_spellbook' },
	},
}

local workspaceModels = {
	necromancer = {
		{ 'Gravestone', 'rbxassetid://6307844310' },
	},
	battery = {
		{ 'Open', 'rbxassetid://10159166528' },
	},
}

local function partOf(obj)
	if not obj or not obj.Parent then
		return nil
	end

	if obj:IsA('BasePart') then
		return obj
	end

	if obj:IsA('Model') then
		return obj.PrimaryPart or obj:FindFirstChild('Root', true) or obj:FindFirstChildWhichIsA('BasePart', true)
	end

	return obj:FindFirstChildWhichIsA('BasePart', true)
end

local function ownedMiner(obj)
	local team = obj:GetAttribute('Team') or obj:GetAttribute('TeamId')

	local myTeam = lplr:GetAttribute('Team') or lplr:GetAttribute('TeamId')

	if team and myTeam and tostring(team) == tostring(myTeam) then
		return true
	end

	local owner = obj:GetAttribute('PlacedByUserId')

	if owner then
		local player = playersService:GetPlayerByUserId(tonumber(owner) or -1)

		if player then
			return player:GetAttribute('Team') == lplr:GetAttribute('Team')
		end
	end

	return false
end

local function validBee(obj)
	if not obj:IsA('Model') then
		return false
	end

	local id = obj:GetAttribute('BeeId')
	local part = partOf(obj)

	if id == nil and part then
		id = part:GetAttribute('BeeId')
	end

	return type(id) == 'number' and id >= 0
end

local function imageOf(obj, itemName)
	if itemName:sub(1, 13) == 'rbxassetid://' then
		return itemName
	end

	if itemName == 'wild_flower' then
		if obj.Name == 'Mushrooms' then
			itemName = 'mushrooms'
		elseif obj.Name == 'Thorns' then
			itemName = 'thorns'
		end
	elseif itemName == 'crit_star' then
		local name = (obj:IsA('Model') and obj.Name or (obj.Parent and obj.Parent.Name) or obj.Name):lower()

		if name:find('vitality', 1, true) then
			itemName = 'vitality_star'
		end
	end

	local ok, icon = pcall(ctx.bedwars.getIcon, { itemType = itemName }, true)

	return ok and type(icon) == 'string' and icon or ''
end

local function bind(signal, fn)
	local conn = signal:Connect(fn)
	table.insert(subscriptions, conn)
	return conn
end

local function remove(obj)
	local record = tracked[obj]
	if not record then
		return
	end

	tracked[obj] = nil

	if record.ancestry then
		record.ancestry:Disconnect()
	end

	if record.billboard then
		record.billboard:Destroy()
	end

	if record.box then
		record.box:Destroy()
	end
end

local function clear()
	table.clear(plotParts)

	for _, conn in subscriptions do
		conn:Disconnect()
	end

	table.clear(subscriptions)

	for obj in tracked do
		remove(obj)
	end
end

local function getIconSize()
	local base = Sizeable.Enabled and SizeSlider.Value or 36

	return math.max(8, base * Scale.Value * IconScale.Value)
end

local function style(record)
	if not record.billboard or not record.billboard.Parent then
		return
	end

	local size = getIconSize()

	record.billboard.Size = UDim2.fromOffset(size, size)

	record.background.BackgroundColor3 = Color3.fromHSV(BackgroundColor.Hue, BackgroundColor.Sat, BackgroundColor.Value)

	record.background.BackgroundTransparency = Background.Enabled and (1 - BackgroundColor.Opacity) or 1

	record.image.Size = UDim2.fromScale(0.9, 0.9)

	record.distance.Visible = Distance.Enabled or record.plot ~= nil

	record.distance.TextColor3 = Color3.fromHSV(DistanceColor.Hue, DistanceColor.Sat, DistanceColor.Value)

	record.distance.TextStrokeTransparency = TextShadow.Enabled and 0.4 or 1

	record.distance.TextSize = math.max(10, 12 * DistanceScale.Value * Scale.Value)
end

local function add(obj, itemName, plot)
	if tracked[obj] or not obj or not obj.Parent then
		return
	end

	local part = partOf(obj)
	if not part then
		return
	end

	if itemName == 'bee' and not validBee(obj) then
		return
	end

	if itemName == 'large_rock' and ownedMiner(obj) then
		return
	end

	local gui = Instance.new('BillboardGui')
	gui.Name = 'KitESP_' .. itemName
	gui.Adornee = part
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	gui.Size = UDim2.fromOffset(36, 36)
	gui.Parent = folder
	local bg = Instance.new('Frame')
	bg.Size = UDim2.fromScale(1, 1)
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local corner = Instance.new('UICorner')
	corner.CornerRadius = UDim.new(0, 5)
	corner.Parent = bg
	local icon = Instance.new('ImageLabel')
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Image = plot and kitPlots.iconOf(plot.type) or imageOf(obj, itemName)
	icon.Parent = bg
	local text = Instance.new('TextLabel')
	text.BackgroundTransparency = 1
	text.AnchorPoint = Vector2.new(0.5, 0)
	text.Position = UDim2.new(0.5, 0, 1, 2)
	text.Size = UDim2.fromOffset(120, 22)
	text.Font = Enum.Font.GothamBold
	text.Text = ''
	text.Parent = bg

	local record = {
		billboard = gui,
		background = bg,
		image = icon,
		distance = text,
		part = part,
		plot = plot,
	}

	tracked[obj] = record

	record.ancestry = obj.AncestryChanged:Connect(function()
		if not obj:IsDescendantOf(workspace) then
			remove(obj)
		end
	end)

	style(record)

	if Notify.Enabled then
		vape:CreateNotification('KitESP', 'New object: ' .. obj.Name, 2)
	end
end

local function watchTag(tag, icon, filterName)
	local function added(obj)
		if not filterName or obj.Name == filterName then
			add(obj, icon)
		end
	end

	bind(collectionService:GetInstanceAddedSignal(tag), added)
	bind(collectionService:GetInstanceRemovedSignal(tag), remove)

	for _, obj in collectionService:GetTagged(tag) do
		added(obj)
	end
end

local function watchFolder(name, icon)
	local watchedFolders = {}

	local function added(folder)
		if watchedFolders[folder] then
			return
		end
		watchedFolders[folder] = true

		bind(folder.ChildAdded, function(child)
			add(child, icon)
		end)

		bind(folder.ChildRemoved, remove)

		for _, child in folder:GetChildren() do
			add(child, icon)
		end
	end

	local existing = workspace:FindFirstChild(name)

	if existing then
		added(existing)
	end

	bind(workspace.ChildAdded, function(obj)
		if obj.Name == name then
			added(obj)
		end
	end)
end

local function watchModel(name, icon)
	local function added(obj)
		if obj:IsA('Model') and obj.Name == name then
			add(obj, icon)
		end
	end

	bind(workspace.ChildAdded, added)
	bind(workspace.ChildRemoved, remove)

	for _, obj in workspace:GetChildren() do
		added(obj)
	end
end

local function releasePlot(plot)
	local part = plotParts[plot]

	if part then
		plotParts[plot] = nil
		remove(part)
	end
end

local function attachPlot(plot)
	local part = plot.part

	if not part or not KitESP.Enabled then
		return
	end

	local known = plotParts[plot]

	if known and known ~= part then
		releasePlot(plot)
	end

	if plotParts[plot] == part and tracked[part] then
		return
	end

	local wanted = if plot.type == 'chicken_egg_block' then eggsOn else farmerOn

	if not wanted then
		return
	end

	plotParts[plot] = part
	add(part, plot.type, plot)
end

local function watchPlots()
	kitPlots.listen('KitESP', { onAttach = attachPlot, onRelease = releasePlot })
	kitPlots.acquire('KitESP')
end

local function unwatchPlots()
	kitPlots.release('KitESP')
	kitPlots.unlisten('KitESP')
	table.clear(plotParts)
end

local function refreshSources()
	local kits = getLocalKits()
	local kitSeen = {}

	for _, kit in kits do
		kitSeen[kit] = true
	end

	if store.equippedKit and store.equippedKit ~= '' and store.equippedKit ~= 'none' then
		kitSeen[store.equippedKit] = true
	end

	local ordered = {}

	for name in kitSeen do
		table.insert(ordered, name)
	end

	table.sort(ordered)

	local key = table.concat(ordered, ',')
		.. ':'
		.. tostring(GargoyleStatues.Enabled)
		.. ':'
		.. tostring(TaliyahEggs.Enabled)
		.. ':'
		.. tostring(GroveOrbs.Enabled)

	if key == sourceKey then
		return
	end

	sourceKey = key
	generation += 1

	clear()

	if GargoyleStatues.Enabled then
		kitSeen.gargoyle = true
	end

	if TaliyahEggs.Enabled then
		kitSeen.taliyah = true
	end

	if GroveOrbs.Enabled then
		kitSeen.spirit_gardener = true
	end

	eggsOn = kitSeen.taliyah == true
	farmerOn = kitSeen.farmer_cletus == true

	if eggsOn or farmerOn then
		watchPlots()
	else
		unwatchPlots()
	end

	local activeTags = {}

	for kit in kitSeen do
		for _, def in (kitTags[kit] or {}) do
			local tag = def[1]
			local icon = def[2]
			local mode = def[3]
			local altTag = def[4]
			local filter = def[5]

			local keyName = tag .. ':' .. tostring(filter)

			if mode == 'folder' then
				watchFolder(tag, icon)
			elseif not activeTags[keyName] then
				activeTags[keyName] = true

				watchTag(tag, icon, filter)

				if altTag then
					watchTag(altTag, icon)
				end

				if tag == 'bee' then
					watchTag('MeadowBee', icon)
					watchTag('ChromaBee', icon)
				end
			end
		end

		for _, def in (workspaceModels[kit] or {}) do
			watchModel(def[1], def[2])
		end
	end
end

local function makeBox(record)
	if not overlay or record.box then
		return
	end
	local box = Instance.new('Frame')
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.Visible = false
	box.Parent = overlay
	local stroke = Instance.new('UIStroke')
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = box
	local round = Instance.new('UICorner')
	round.CornerRadius = UDim.new(0, 7)
	round.Parent = box

	local corners = {}

	for i = 1, 8 do
		local line = Instance.new('Frame')
		line.BorderSizePixel = 0
		line.Visible = false
		line.Parent = box
		corners[i] = line
	end

	record.box = box
	record.stroke = stroke
	record.round = round
	record.corners = corners
end

local function drawBox(obj, record, camera)
	local part = partOf(obj)
	if not part then
		return
	end

	local cf
	local size

	if obj:IsA('Model') then
		local ok, a, b = pcall(obj.GetBoundingBox, obj)

		if ok then
			cf, size = a, b
		end
	end

	cf = cf or part.CFrame
	size = size or part.Size
	local half = size * 0.5
	local minX = math.huge
	local minY = math.huge
	local maxX = -math.huge
	local maxY = -math.huge

	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				local point = cf:PointToWorldSpace(Vector3.new(half.X * x, half.Y * y, half.Z * z))

				local screen = camera:WorldToViewportPoint(point)

				if screen.Z <= 0 then
					record.box.Visible = false
					return
				end

				minX = math.min(minX, screen.X)
				minY = math.min(minY, screen.Y)
				maxX = math.max(maxX, screen.X)
				maxY = math.max(maxY, screen.Y)
			end
		end
	end

	if maxX < 0 or maxY < 0 or minX > camera.ViewportSize.X or minY > camera.ViewportSize.Y then
		record.box.Visible = false
		return
	end

	record.box.Visible = true
	record.box.Position = UDim2.fromOffset(minX, minY)
	record.box.Size = UDim2.fromOffset(maxX - minX, maxY - minY)

	record.stroke.Color = Color3.fromHSV(BoxColor.Hue, BoxColor.Sat, BoxColor.Value)

	local cornersMode = BoxStyle.Value == 'Corners'
	record.stroke.Enabled = not cornersMode
	record.stroke.Thickness = BoxThickness.Value

	record.round.CornerRadius = UDim.new(0, BoxStyle.Value == 'Rounded' and 7 or 0)

	local cornerLength = math.max(3, math.min((maxX - minX) * 0.25, (maxY - minY) * 0.25, 14))

	local thickness = BoxThickness.Value

	local positions = {
		{ 0, 0, cornerLength, thickness },
		{ 0, 0, thickness, cornerLength },
		{ 1, 0, cornerLength, thickness, true },
		{ 1, 0, thickness, cornerLength, true },
		{ 0, 1, cornerLength, thickness, false, true },
		{ 0, 1, thickness, cornerLength, false, true },
		{ 1, 1, cornerLength, thickness, true, true },
		{ 1, 1, thickness, cornerLength, true, true },
	}

	local tint = record.stroke.Color

	for i, line in record.corners do
		line.Visible = cornersMode
		line.BackgroundColor3 = tint

		local pos = positions[i]

		line.AnchorPoint = Vector2.new(pos[5] and 1 or 0, pos[6] and 1 or 0)

		line.Position = UDim2.fromScale(pos[1], pos[2])
		line.Size = UDim2.fromOffset(pos[3], pos[4])
	end
end

KitESP = vape.Categories.Kits:CreateModule({
	Name = 'KitESP',

	Tooltip = 'ESP for kit objects, Gargoyle statues, Taliyah eggs, and Grove orbs',

	Function = function(enabled)
		generation += 1

		if not enabled then
			clear()
			unwatchPlots()

			if overlay then
				overlay:Destroy()
				overlay = nil
			end

			sourceKey = ''
			return
		end

		overlay = Instance.new('Frame')
		overlay.Name = 'Aerov4KitESPBoxes'
		overlay.BackgroundTransparency = 1
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.Parent = vape.gui

		KitESP:Clean(overlay)

		runId += 1
		local myRun = runId
		task.spawn(function()
			local lastBox = 0

			local function step()
				local ok, err = pcall(refreshSources)

				if not ok then
					ctx.core.diagnostics:report('runtime', 'KitESP', err, 'source refresh')
				end

				for obj, record in tracked do
					if not obj.Parent then
						remove(obj)
					else
						local base = partOf(obj)

						if base then
							record.part = base
							record.billboard.Adornee = base

							local distanceText = ''

							if Distance.Enabled and entitylib.isAlive and entitylib.character.RootPart then
								distanceText =
									string.format('%.0f studs', (base.Position - entitylib.character.RootPart.Position).Magnitude)
							end

							if record.plot then
								local timer = kitPlots.label(record.plot, os.clock())

								distanceText = distanceText == '' and timer or timer .. ' | ' .. distanceText
							end

							record.distance.Text = distanceText
						end
					end
				end

				if Boxes.Enabled and os.clock() - lastBox >= 1 / 30 then
					local camera = workspace.CurrentCamera

					if camera then
						for obj, record in tracked do
							makeBox(record)

							if record.box then
								drawBox(obj, record, camera)
							end
						end
					end

					lastBox = os.clock()
				elseif not Boxes.Enabled then
					for _, record in tracked do
						if record.box then
							record.box.Visible = false
						end
					end
				end

				task.wait(Boxes.Enabled and 1 / 30 or 0.1)
			end
			while KitESP.Enabled and runId == myRun do
				local ok, err = pcall(step)
				if not ok then
					ctx.core.diagnostics:report('module', 'KitESP', tostring(err))
					task.wait(1)
				end
			end
		end)
	end,
})

local function restyle()
	for _, record in tracked do
		style(record)
	end
end

Notify = KitESP:CreateToggle({
	Name = 'Notify',
	Default = false,
})

Background = KitESP:CreateToggle({
	Name = 'Background',
	Default = true,
	Function = function(value)
		if BackgroundColor and BackgroundColor.Object then
			BackgroundColor.Object.Visible = value
		end

		restyle()
	end,
})

BackgroundColor = KitESP:CreateColorSlider({
	Name = 'Background Color',
	DefaultValue = 0,
	DefaultOpacity = 0.5,
	Darker = true,
	Function = restyle,
})

Sizeable = KitESP:CreateToggle({
	Name = 'Sizeable',
	Default = false,
	Function = function(value)
		if SizeSlider and SizeSlider.Object then
			SizeSlider.Object.Visible = value
		end

		restyle()
	end,
})

SizeSlider = KitESP:CreateSlider({
	Name = 'Size',
	Min = 10,
	Max = 80,
	Default = 36,
	Darker = true,
	Visible = false,
	Function = restyle,
})

Distance = KitESP:CreateToggle({
	Name = 'Distance',
	Function = function(value)
		for _, control in { DistanceScale, DistanceColor } do
			if control and control.Object then
				control.Object.Visible = value
			end
		end

		restyle()
	end,
})

DistanceScale = KitESP:CreateSlider({
	Name = 'Distance scale',
	Min = 0.1,
	Max = 2,
	Default = 1,
	Decimal = 10,
	Darker = true,
	Visible = false,
	Function = restyle,
})

DistanceColor = KitESP:CreateColorSlider({
	Name = 'Distance color',
	DefaultSat = 0,
	DefaultValue = 0.85,
	Darker = true,
	Visible = false,
	Function = restyle,
})

TextShadow = KitESP:CreateToggle({
	Name = 'Text shadow',
	Default = true,
	Function = restyle,
})

Scale = KitESP:CreateSlider({
	Name = 'Scale',
	Min = 0.1,
	Max = 1.5,
	Default = 1,
	Decimal = 10,
	Function = restyle,
})

IconScale = KitESP:CreateSlider({
	Name = 'Icon scale',
	Min = 0.2,
	Max = 2,
	Default = 1,
	Decimal = 10,
	Function = restyle,
})

Boxes = KitESP:CreateToggle({
	Name = 'Boxes',
	Function = function(value)
		for _, control in { BoxStyle, BoxColor, BoxThickness } do
			if control and control.Object then
				control.Object.Visible = value
			end
		end
	end,
})
BoxStyle = KitESP:CreateDropdown({
	Name = 'Box style',
	List = { 'Corners', 'Full', 'Rounded' },
	Default = 'Corners',
	Darker = true,
	Visible = false,
})
BoxColor = KitESP:CreateColorSlider({
	Name = 'Box color',
	DefaultSat = 0,
	Darker = true,
	Visible = false,
})
BoxThickness = KitESP:CreateSlider({
	Name = 'Box thickness',
	Min = 1,
	Max = 4,
	Default = 1,
	Darker = true,
	Visible = false,
	Suffix = 'px',
})
GargoyleStatues = KitESP:CreateToggle({
	Name = 'Gargoyle statues',
})
TaliyahEggs = KitESP:CreateToggle({
	Name = 'Taliyah eggs',
})
GroveOrbs = KitESP:CreateToggle({
	Name = 'Grove orbs',
})

vape:Clean(function()
	generation += 1
	clear()
	unwatchPlots()

	if overlay then
		overlay:Destroy()
		overlay = nil
	end

	folder:Destroy()
end)

task.defer(function()
	if BackgroundColor and BackgroundColor.Object then
		BackgroundColor.Object.Visible = Background.Enabled
	end
end)
