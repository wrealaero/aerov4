local ctx = ...
local collectionService = ctx.collectionService
local entitylib = ctx.entitylib
local getItem = ctx.getItem
local getNetManaged = ctx.getNetManaged
local lplr = ctx.lplr
local newRun = ctx.newRun
local vape = ctx.vape
local AutoSanta
local AutoClaim
local ClaimRange
local AutoUpgrade
local UpgradeRange
local InfiniteRange
local ChimneyESP
local TAG = 'SantaChimney'
local MAX_OWNED = 3
local DEFEND_GOAL = 7
local HAVE_COLOR = Color3.fromRGB(95, 255, 125)
local MISSING_COLOR = Color3.fromRGB(190, 190, 190)
local LEVEL_COLOR = Color3.fromRGB(255, 214, 10)
local backoff = {}
local guis = {}
local folder
local spent = {}

local function hasPresent(itemType)
	if itemType == nil or os.clock() < (spent[itemType] or 0) then
		return false
	end
	local item = getItem(itemType)
	return item ~= nil and (tonumber(item.amount) or 1) > 0
end

local function mine(chimney)
	return chimney:GetAttribute('IsClaimed') == true and chimney:GetAttribute('ClaimPlayerId') == lplr.UserId
end

local function updateSliders()
	if not (AutoClaim and AutoUpgrade and InfiniteRange) then
		return
	end
	local far = InfiniteRange.Enabled
	if ClaimRange and ClaimRange.Object then
		ClaimRange.Object.Visible = AutoClaim.Enabled and not far
	end
	if UpgradeRange and UpgradeRange.Object then
		UpgradeRange.Object.Visible = AutoUpgrade.Enabled and not far
	end
end

local function call(name, id)
	local ok, res = pcall(function()
		return ctx.bedwars.Client:Get(name):CallServer(id)
	end)
	if not ok then
		ok, res = pcall(function()
			return getNetManaged():FindFirstChild(name):InvokeServer(id)
		end)
	end
	return ok and type(res) == 'table' and res.isSuccess == true
end

local function inRange(chimney, here, range)
	return InfiniteRange.Enabled or (chimney.Position - here).Magnitude <= range
end

local function sweep()
	local here = entitylib.character.RootPart.Position
	local list = {}
	local owned = 0
	local defend = 0
	for _, chimney in collectionService:GetTagged(TAG) do
		if chimney.Parent and chimney:IsA('BasePart') then
			table.insert(list, chimney)
			if mine(chimney) then
				owned += 1
				if chimney:GetAttribute('Effect') == 'Defend' then
					defend += chimney:GetAttribute('EffectTier') or 1
				end
			end
		end
	end

	local function rank(chimney)
		if not chimney:GetAttribute('IsClaimed') then
			return 0
		end
		if chimney:GetAttribute('Effect') == 'Defend' and defend < DEFEND_GOAL then
			return 1
		end
		return 2
	end
	table.sort(list, function(a, b)
		local ra = rank(a)
		local rb = rank(b)
		if ra ~= rb then
			return ra < rb
		end
		return (a.Position - here).Magnitude < (b.Position - here).Magnitude
	end)

	for _, chimney in list do
		local id = chimney:GetAttribute('ChimneyID')
		local present = chimney:GetAttribute('ClaimPresent')
		local now = os.clock()
		if id and (backoff[id] or 0) <= now and hasPresent(present) then
			if not chimney:GetAttribute('IsClaimed') then
				if AutoClaim.Enabled and owned < MAX_OWNED and inRange(chimney, here, ClaimRange.Value) then
					local success = call('ClaimChimney', id)
					backoff[id] = os.clock() + (success and 0.4 or 3)
					if success then
						owned += 1
						spent[present] = os.clock() + 1.5
					end
				end
			elseif mine(chimney) and AutoUpgrade.Enabled and inRange(chimney, here, UpgradeRange.Value) then
				local success = call('UpgradeChimney', id)
				backoff[id] = os.clock() + (success and 0.4 or 5)
				if success then
					spent[present] = os.clock() + 1.5
				end
			end
		end
	end
end

local function buildGui(chimney)
	local billboard = Instance.new('BillboardGui')
	billboard.Name = 'SantaChimneyESP'
	billboard.Adornee = chimney
	billboard.AlwaysOnTop = true
	billboard.ClipsDescendants = false
	billboard.Size = UDim2.fromOffset(60, 52)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	billboard.Parent = folder

	local frame = Instance.new('Frame')
	frame.Name = 'Box'
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.fromScale(0.5, 0)
	frame.Size = UDim2.fromOffset(32, 32)
	frame.BackgroundColor3 = Color3.new(0, 0, 0)
	frame.BackgroundTransparency = 0.35
	frame.BorderSizePixel = 0
	frame.Parent = billboard
	local corner = Instance.new('UICorner')
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = frame
	local stroke = Instance.new('UIStroke')
	stroke.Name = 'Stroke'
	stroke.Thickness = 2
	stroke.Parent = frame

	local icon = Instance.new('ImageLabel')
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.82, 0.82)
	icon.BackgroundTransparency = 1
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Image = ctx.bedwars.getIcon({ itemType = chimney:GetAttribute('ClaimPresent') }, true)
	icon.Parent = frame

	local level = Instance.new('TextLabel')
	level.Name = 'Level'
	level.AnchorPoint = Vector2.new(0.5, 0)
	level.Position = UDim2.new(0.5, 0, 0, 34)
	level.Size = UDim2.new(1, 0, 0, 14)
	level.BackgroundTransparency = 1
	level.Font = Enum.Font.GothamBold
	level.TextSize = 12
	level.TextColor3 = LEVEL_COLOR
	level.TextStrokeTransparency = 0.4
	level.Text = ''
	level.Parent = billboard

	guis[chimney] = billboard
	return billboard
end

local function refreshGui(chimney)
	local billboard = guis[chimney] or buildGui(chimney)
	local color = hasPresent(chimney:GetAttribute('ClaimPresent')) and HAVE_COLOR or MISSING_COLOR
	billboard.Box.Stroke.Color = color
	if chimney:GetAttribute('IsClaimed') then
		billboard.Level.Text = 'lvl ' .. tostring(chimney:GetAttribute('EffectTier') or 1)
	else
		billboard.Level.Text = ''
	end
end

local function clearGuis()
	for chimney, billboard in guis do
		billboard:Destroy()
		guis[chimney] = nil
	end
end

local function updateESP()
	local seen = {}
	for _, chimney in collectionService:GetTagged(TAG) do
		if chimney.Parent and chimney:IsA('BasePart') and (not chimney:GetAttribute('IsClaimed') or mine(chimney)) then
			seen[chimney] = true
			refreshGui(chimney)
		end
	end
	for chimney, billboard in guis do
		if not seen[chimney] then
			billboard:Destroy()
			guis[chimney] = nil
		end
	end
end

AutoSanta = vape.Categories.Kits:CreateModule({
	Name = 'AutoSanta',
	Function = function(callback)
		local alive = newRun(AutoSanta)
		if callback then
			folder = Instance.new('Folder')
			folder.Name = 'AutoSantaESP'
			folder.Parent = vape.gui
			table.clear(backoff)
			table.clear(spent)
			AutoSanta:Clean(function()
				clearGuis()
				if folder then
					folder:Destroy()
					folder = nil
				end
			end)
			task.spawn(function()
				while alive() do
					local ok, err = pcall(function()
						if entitylib.isAlive and (AutoClaim.Enabled or AutoUpgrade.Enabled) then
							sweep()
						end
					end)
					if not ok then
						ctx.core.diagnostics:report('runtime', 'AutoSanta', err)
					end
					task.wait(0.15)
				end
			end)
			task.spawn(function()
				while alive() do
					if ChimneyESP.Enabled then
						local shown, shownErr = pcall(updateESP)
						if not shown then
							ctx.core.diagnostics:report('runtime', 'AutoSanta', shownErr, 'chimney esp')
						end
					elseif next(guis) then
						clearGuis()
					end
					task.wait(0.25)
				end
			end)
		end
	end,
	Tooltip = 'claims and upgrades santa chimneys for u and shows them',
})
AutoClaim = AutoSanta:CreateToggle({
	Name = 'Auto Claim',
	Default = true,
	Tooltip = 'claims chimneys when u got the right present',
	Function = updateSliders,
})
ClaimRange = AutoSanta:CreateSlider({
	Name = 'Claim Range',
	Min = 5,
	Max = 22,
	Default = 10,
	Darker = true,
	Suffix = 'studs',
})
AutoUpgrade = AutoSanta:CreateToggle({
	Name = 'Auto Upgrade',
	Default = true,
	Tooltip = 'upgrades ur chimneys when u got the right present, defend ones go first till u hit the explosive present tier',
	Function = updateSliders,
})
UpgradeRange = AutoSanta:CreateSlider({
	Name = 'Upgrade Range',
	Min = 5,
	Max = 22,
	Default = 10,
	Darker = true,
	Suffix = 'studs',
})
InfiniteRange = AutoSanta:CreateToggle({
	Name = 'Infinite Range',
	Tooltip = 'tries from anywhere on the map, the ranges go away',
	Function = updateSliders,
})
ChimneyESP = AutoSanta:CreateToggle({
	Name = 'Chimney ESP',
	Default = true,
	Tooltip = 'shows unclaimed chimneys and ur own, green when u got the present for it and gray when u dont',
})

task.defer(updateSliders)
