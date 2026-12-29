local ctx = ...
local addBlur = ctx.addBlur
local collectionService = ctx.collectionService
local entitylib = ctx.entitylib
local isSword = ctx.isSword
local lplr = ctx.lplr
local notif = ctx.notif
local playersService = ctx.playersService
local runService = ctx.runService
local vape = ctx.vape
local StarCollector
local CollectionToggle
local Animation
local RangeSlider
local ESPToggle
local ESPNotify
local ESPBackground
local ESPColor
local SwordCheck
local Folder = Instance.new('Folder')
Folder.Parent = vape.gui
local Reference = {}
local starCooldowns = {}
local COOLDOWN_TIME = 0.5
local lastNotification = 0
local spawnQueue = {}
local notificationCooldown = 1
local collectionRunning = false

local function sendNotification(count)
	notif('Star ESP', string.format('%d stars spawned', count), 3)
end

local function processSpawnQueue()
	if #spawnQueue > 0 then
		local currentTime = tick()
		if currentTime - lastNotification >= notificationCooldown then
			sendNotification(#spawnQueue)
			lastNotification = currentTime
			spawnQueue = {}
		else
			task.delay(notificationCooldown - (currentTime - lastNotification), function()
				if #spawnQueue > 0 then
					sendNotification(#spawnQueue)
					spawnQueue = {}
				end
			end)
		end
	end
end

local function getProperImage(v)
	local parent = v.Parent
	if parent and parent:IsA('Model') then
		local modelName = parent.Name
		if modelName == 'CritStar' then
			return ctx.bedwars.getIcon({ itemType = 'crit_star' }, true)
		elseif modelName == 'VitalityStar' then
			return ctx.bedwars.getIcon({ itemType = 'vitality_star' }, true)
		elseif modelName:find('vitality') or modelName:lower():find('vitality') then
			return ctx.bedwars.getIcon({ itemType = 'vitality_star' }, true)
		elseif modelName:find('crit') or modelName:lower():find('crit') then
			return ctx.bedwars.getIcon({ itemType = 'crit_star' }, true)
		end
	end
	return ctx.bedwars.getIcon({ itemType = 'crit_star' }, true)
end

local function Added(v)
	if Reference[v] then
		return
	end
	local _bpUserId = v:GetAttribute('PlacedByUserId')
	if _bpUserId then
		local _bpOk, _bpOwner = pcall(function()
			return playersService:GetPlayerByUserId(_bpUserId)
		end)
	end

	local billboard = Instance.new('BillboardGui')
	billboard.Parent = Folder
	billboard.Name = 'stars'
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	billboard.Size = UDim2.fromOffset(36, 36)
	billboard.AlwaysOnTop = true
	billboard.ClipsDescendants = false
	billboard.Adornee = v

	local blur = addBlur(billboard)
	blur.Visible = ESPBackground.Enabled

	local image = Instance.new('ImageLabel')
	image.Size = UDim2.fromOffset(36, 36)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.BackgroundColor3 = Color3.fromHSV(ESPColor.Hue, ESPColor.Sat, ESPColor.Value)
	image.BackgroundTransparency = 1 - (ESPBackground.Enabled and ESPColor.Opacity or 0)
	image.BorderSizePixel = 0
	image.Image = getProperImage(v)
	image.Parent = billboard

	local uicorner = Instance.new('UICorner')
	uicorner.CornerRadius = UDim.new(0, 4)
	uicorner.Parent = image

	Reference[v] = billboard

	if ESPNotify.Enabled then
		table.insert(spawnQueue, { item = 'star', time = tick() })
		processSpawnQueue()
	end
end

local function Removed(v)
	if Reference[v] then
		Reference[v]:Destroy()
		Reference[v] = nil
	end
	starCooldowns[v] = nil
end

local function setupESP()
	for _, v in collectionService:GetTagged('stars') do
		if v:IsA('Model') and v.PrimaryPart then
			Added(v.PrimaryPart)
		end
	end

	StarCollector:Clean(collectionService:GetInstanceAddedSignal('stars'):Connect(function(v)
		if v:IsA('Model') and v.PrimaryPart then
			task.wait(0.1)
			Added(v.PrimaryPart)
		end
	end))

	StarCollector:Clean(collectionService:GetInstanceRemovedSignal('stars'):Connect(function(v)
		if v.PrimaryPart then
			Removed(v.PrimaryPart)
		end
	end))

	local _scLastUpdate = 0
	StarCollector:Clean(runService.RenderStepped:Connect(function()
		if not ESPToggle.Enabled then
			return
		end
		local _now = tick()
		if _now - _scLastUpdate < 0.1 then
			return
		end
		_scLastUpdate = _now

		for v, billboard in pairs(Reference) do
			if not v or not v.Parent then
				Removed(v)
				continue
			end

			local shouldShow = true

			if SwordCheck.Enabled and isSword() then
				shouldShow = false
			end

			billboard.Enabled = shouldShow
		end
	end))
end

local function collectStar(star)
	if not star or not star.Parent then
		return
	end

	if Animation.Enabled and entitylib.isAlive then
		ctx.bedwars.GameAnimationUtil:playAnimation(lplr, ctx.bedwars.AnimationType.PUNCH)
		ctx.bedwars.ViewmodelController:playAnimation(ctx.bedwars.AnimationType.FP_USE_ITEM)
	end

	ctx.bedwars.StarCollectorController:collectEntity(lplr, star, star.Name)
end

local function startCollection()
	collectionRunning = true
	task.spawn(function()
		local function step()
			if not entitylib.isAlive then
				task.wait(0.1)
				return
			end

			local localPosition = entitylib.character.RootPart.Position
			local range = RangeSlider.Value
			local collected = false

			for _, v in collectionService:GetTagged('stars') do
				if not collectionRunning or not StarCollector.Enabled or not CollectionToggle.Enabled then
					break
				end

				if v:IsA('Model') and v.PrimaryPart then
					local starPos = v.PrimaryPart.Position
					local distance = (localPosition - starPos).Magnitude

					if distance <= range then
						local lastAttempt = starCooldowns[v]
						if lastAttempt and tick() - lastAttempt < COOLDOWN_TIME then
							continue
						end
						starCooldowns[v] = tick()
						collectStar(v)
						collected = true
						break
					end
				end
			end

			task.wait(collected and 0.1 or 0.2)
		end
		while collectionRunning and StarCollector.Enabled and CollectionToggle.Enabled do
			local ok, err = pcall(step)
			if not ok then
				ctx.core.diagnostics:report('module', 'AutoStar', tostring(err))
				task.wait(1)
			end
		end
		collectionRunning = false
	end)
end

StarCollector = vape.Categories.Kits:CreateModule({
	Name = 'AutoStar',
	Function = function(callback)
		if callback then
			if ESPToggle.Enabled then
				setupESP()
			end

			if CollectionToggle.Enabled then
				startCollection()
			end
		else
			collectionRunning = false
			Folder:ClearAllChildren()
			table.clear(Reference)
			table.clear(spawnQueue)
			table.clear(starCooldowns)
			lastNotification = 0
		end
	end,
})

CollectionToggle = StarCollector:CreateToggle({
	Name = 'Auto Collect',
	Default = true,
	Function = function(callback)
		if Animation and Animation.Object then
			Animation.Object.Visible = callback
		end
		if RangeSlider and RangeSlider.Object then
			RangeSlider.Object.Visible = callback
		end

		if callback and StarCollector.Enabled then
			startCollection()
		else
			collectionRunning = false
		end
	end,
})

Animation = StarCollector:CreateToggle({
	Name = 'Animation',
	Default = true,
})

RangeSlider = StarCollector:CreateSlider({
	Name = 'Range',
	Min = 1,
	Max = 18,
	Default = 10,
	Decimal = 1,
	Suffix = ' studs',
})

ESPToggle = StarCollector:CreateToggle({
	Name = 'Star ESP',
	Default = false,
	Function = function(callback)
		if ESPNotify and ESPNotify.Object then
			ESPNotify.Object.Visible = callback
		end
		if ESPBackground and ESPBackground.Object then
			ESPBackground.Object.Visible = callback
		end
		if ESPColor and ESPColor.Object then
			ESPColor.Object.Visible = callback
		end
		if SwordCheck and SwordCheck.Object then
			SwordCheck.Object.Visible = callback
		end

		if StarCollector.Enabled then
			if callback then
				setupESP()
			else
				Folder:ClearAllChildren()
				table.clear(Reference)
			end
		end
	end,
})

ESPNotify = StarCollector:CreateToggle({
	Name = 'Notify',
	Default = false,
})

ESPBackground = StarCollector:CreateToggle({
	Name = 'Background',
	Default = true,
	Function = function(callback)
		if ESPColor and ESPColor.Object then
			ESPColor.Object.Visible = callback
		end
		for _, v in Reference do
			if v and v:FindFirstChild('ImageLabel') then
				v.ImageLabel.BackgroundTransparency = 1 - (callback and ESPColor.Opacity or 0)
				if v:FindFirstChild('Blur') then
					v.Blur.Visible = callback
				end
			end
		end
	end,
})

ESPColor = StarCollector:CreateColorSlider({
	Name = 'Background Color',
	DefaultValue = 0,
	DefaultOpacity = 0.5,
	Function = function(hue, sat, val, opacity)
		for _, v in Reference do
			if v and v:FindFirstChild('ImageLabel') then
				v.ImageLabel.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
				v.ImageLabel.BackgroundTransparency = 1 - opacity
			end
		end
	end,
	Darker = true,
})
SwordCheck = StarCollector:CreateToggle({
	Name = 'Sword Check',
	Default = false,
})

task.defer(function()
	local espOn = ESPToggle and ESPToggle.Enabled
	if ESPNotify and ESPNotify.Object then
		ESPNotify.Object.Visible = espOn
	end
	if ESPBackground and ESPBackground.Object then
		ESPBackground.Object.Visible = espOn
	end
	if ESPColor and ESPColor.Object then
		ESPColor.Object.Visible = espOn
	end
	if SwordCheck and SwordCheck.Object then
		SwordCheck.Object.Visible = espOn
	end
end)
