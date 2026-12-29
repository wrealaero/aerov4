local ctx = ...
local collection = ctx.collection
local color = ctx.color
local entitylib = ctx.entitylib
local getPlacedBlock = ctx.getPlacedBlock
local getcustomasset = ctx.getcustomasset
local hotbarSwitch = ctx.hotbarSwitch
local inputService = ctx.inputService
local lplr = ctx.lplr
local newRun = ctx.newRun
local playersService = ctx.playersService
local scanDescendants = ctx.scanDescendants
local store = ctx.store
local tweenService = ctx.tweenService
local uipallet = ctx.uipallet
local vape = ctx.vape
local Nuker
local TargetMode
local BreakType
local Range
local BreakSpeed
local UpdateRate
local Bed
local BedCheck
local LuckyBlock
local IronOre
local Tesla
local Hive
local Pinata
local Crops
local Chimney
local Snow
local Effect
local CustomHealth = {}
local Animation
local SelfBreak
local LimitItem
local AutoTool
local MouseDown
local ShowPath
local BlockHighlight
local BreakerHighlightColor
local BreakerAngle
local FACES = {
	Vector3.new(3, 0, 0),
	Vector3.new(-3, 0, 0),
	Vector3.new(0, 3, 0),
	Vector3.new(0, -3, 0),
	Vector3.new(0, 0, 3),
	Vector3.new(0, 0, -3),
}
local parts = {}
local highlightBox
local plan
local lastHit = 0
local breakableCache = setmetatable({}, { __mode = 'k' })
local hbMounted = nil
local hbPart = nil
local hbRef = nil
local hbBlock = nil
local hbMax = 1
local hbLast = 0
local hbPercent = -1

local function cleanupHealthbar()
	if hbMounted then
		pcall(ctx.bedwars.Roact.unmount, hbMounted)
		hbMounted = nil
	end
	if hbPart then
		pcall(function()
			hbPart:Destroy()
		end)
		hbPart = nil
	end
	hbRef, hbBlock, hbPercent = nil, nil, -1
end

local function setHealthbarPercent(percent)
	percent = math.clamp(percent, 0, 1)
	if math.abs(percent - hbPercent) < 0.001 then
		return
	end
	hbPercent = percent
	local bar = hbRef and hbRef:getValue()
	if bar then
		tweenService
			:Create(bar, TweenInfo.new(0.15), {
				Size = UDim2.fromScale(percent, 1),
				BackgroundColor3 = Color3.fromHSV(math.clamp(percent / 2.5, 0, 1), 0.89, 0.75),
			})
			:Play()
	end
	if percent <= 0 then
		local mine = hbBlock
		task.delay(0.25, function()
			if hbBlock == mine then
				cleanupHealthbar()
			end
		end)
	end
end

local function customHealthbar(_, blockRef, health, maxHealth, changeHealth, block)
	if not Nuker or not Nuker.Enabled or not block then
		return
	end
	health = math.max((tonumber(health) or 0) - (tonumber(changeHealth) or 0), 0)
	maxHealth = math.max(tonumber(block:GetAttribute('MaxHealth') or maxHealth) or 1, 1)
	if hbBlock ~= block then
		cleanupHealthbar()
		hbBlock = block
		local create = ctx.bedwars.Roact.createElement
		local percent = math.clamp((health + (tonumber(changeHealth) or 0)) / maxHealth, 0, 1)
		local name = (ctx.bedwars.ItemMeta[block.Name] and ctx.bedwars.ItemMeta[block.Name].displayName) or block.Name
		hbRef = ctx.bedwars.Roact.createRef()
		local part = Instance.new('Part')
		part.Name = 'AeroNukerHB'
		part.Size = Vector3.one
		part.CFrame = CFrame.new(ctx.bedwars.BlockController:getWorldPosition(blockRef.blockPosition))
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.Parent = workspace
		hbPart = part
		pcall(function()
			ctx.bedwars.QueryUtil:setQueryIgnored(part, true)
		end)
		hbMounted = ctx.bedwars.Roact.mount(
			create('BillboardGui', {
				Size = UDim2.fromOffset(249, 102),
				StudsOffset = Vector3.new(0, 2.5, 0),
				Adornee = part,
				MaxDistance = 40,
				AlwaysOnTop = true,
			}, {
				create('Frame', {
					Size = UDim2.fromOffset(160, 50),
					Position = UDim2.fromOffset(44, 32),
					BackgroundColor3 = Color3.new(),
					BackgroundTransparency = 0.5,
				}, {
					create('UICorner', { CornerRadius = UDim.new(0, 5) }),
					create('ImageLabel', {
						Size = UDim2.new(1, 89, 1, 52),
						Position = UDim2.fromOffset(-48, -31),
						BackgroundTransparency = 1,
						Image = getcustomasset('aerov4/assets/new/blur.png'),
						ScaleType = Enum.ScaleType.Slice,
						SliceCenter = Rect.new(52, 31, 261, 502),
					}),
					create('TextLabel', {
						Size = UDim2.fromOffset(145, 14),
						Position = UDim2.fromOffset(13, 12),
						BackgroundTransparency = 1,
						Text = name,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextYAlignment = Enum.TextYAlignment.Top,
						TextColor3 = Color3.new(),
						TextScaled = true,
						Font = Enum.Font.Arial,
					}),
					create('TextLabel', {
						Size = UDim2.fromOffset(145, 14),
						Position = UDim2.fromOffset(12, 11),
						BackgroundTransparency = 1,
						Text = name,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextYAlignment = Enum.TextYAlignment.Top,
						TextColor3 = color.Dark(uipallet.Text, 0.16),
						TextScaled = true,
						Font = Enum.Font.Arial,
					}),
					create('Frame', {
						Size = UDim2.fromOffset(138, 4),
						Position = UDim2.fromOffset(12, 32),
						BackgroundColor3 = uipallet.Main,
					}, {
						create('UICorner', { CornerRadius = UDim.new(1, 0) }),
						create('Frame', {
							[ctx.bedwars.Roact.Ref] = hbRef,
							Size = UDim2.fromScale(percent, 1),
							BackgroundColor3 = Color3.fromHSV(math.clamp(percent / 2.5, 0, 1), 0.89, 0.75),
						}, { create('UICorner', { CornerRadius = UDim.new(1, 0) }) }),
					}),
				}),
			}),
			part
		)
		hbPercent = percent
	end
	hbMax = maxHealth
	hbLast = tick()
	setHealthbarPercent(health / hbMax)
end

local function refreshHealthbar()
	if not hbBlock then
		return
	end
	if not hbBlock.Parent or tick() - hbLast > 1.5 then
		cleanupHealthbar()
		return
	end
	local live = hbBlock:GetAttribute('Health')
	if live and live / hbMax < hbPercent then
		setHealthbarPercent(live / hbMax)
	end
end

local function teamKey(value)
	if value == nil then
		return nil
	end
	if typeof(value) == 'Instance' then
		return tostring(value.Name)
	end
	return tostring(value)
end

local function playerTeamKey(plr)
	if not plr then
		return nil
	end
	return teamKey(plr:GetAttribute('Team') or plr:GetAttribute('TeamId') or plr:GetAttribute('TeamID') or plr.Team)
end

local function isOwnTeamBlock(v)
	local mine = playerTeamKey(lplr)
	local blockTeam = teamKey(v:GetAttribute('Team') or v:GetAttribute('TeamId') or v:GetAttribute('TeamID'))
	if mine and blockTeam and mine == blockTeam then
		return true
	end
	local placedBy = tonumber(v:GetAttribute('PlacedByUserId'))
	if placedBy == lplr.UserId then
		return true
	end
	local placer = placedBy and playersService:GetPlayerByUserId(placedBy)
	local theirs = placer and playerTeamKey(placer)
	return mine ~= nil and theirs ~= nil and mine == theirs
end

local denied = setmetatable({}, { __mode = 'k' })
local failed = setmetatable({}, { __mode = 'k' })
local streak = 0
local flight = { busy = false, at = 0 }

local function blockAllowed(v)
	if not v or not v.Parent or v:GetAttribute('NoBreak') then
		return false
	end
	if denied[v] and tick() < denied[v] then
		return false
	end
	local mine = lplr:GetAttribute('Team')
	if mine and v:GetAttribute('Team' .. tostring(mine) .. 'NoBreak') then
		return false
	end
	if v:GetAttribute('ChimneyID') ~= nil and not SelfBreak.Enabled then
		local owner = v:GetAttribute('ClaimPlayerTeamId')
		if owner ~= nil and owner ~= '' and teamKey(owner) == playerTeamKey(lplr) then
			return false
		end
	end
	return SelfBreak.Enabled or not isOwnTeamBlock(v)
end

local function isBreakable(v)
	local cached = breakableCache[v]
	if cached and tick() - cached.t < 0.5 then
		return cached.v
	end
	local ok, result = pcall(function()
		return ctx.bedwars.BlockController:isBlockBreakable(
			{ blockPosition = ctx.bedwars.BlockController:getBlockPosition(v.Position) },
			lplr
		)
	end)
	breakableCache[v] = { v = ok and result or false, t = tick() }
	return ok and result or false
end

local function holdingBreakTool()
	local hand = store.hand and store.hand.tool
	local meta = hand and ctx.bedwars.ItemMeta[hand.Name]
	return meta ~= nil and meta.breakBlock ~= nil
end

local function getBreakType(block)
	if block.Name == 'gumdrop_bounce_pad' then
		return 'stone'
	end
	local meta = ctx.bedwars.ItemMeta[block.Name]
	return meta and meta.block and meta.block.breakType
end

local function blockHealth(block, blockPos)
	local data = ctx.bedwars.BlockController:getStore():getBlockData(blockPos)
	local health = data and (data:GetAttribute('1') or data:GetAttribute('Health'))
	if health == nil then
		health = block:GetAttribute('Health')
	end
	if health ~= nil then
		return health
	end
	local meta = ctx.bedwars.ItemMeta[block.Name]
	return meta and meta.block and meta.block.health or 10
end

local function toolDamage(itemType, breakType)
	local meta = itemType and ctx.bedwars.ItemMeta[itemType]
	return meta and meta.breakBlock and breakType and meta.breakBlock[breakType] or 2
end

local function containedCells(block)
	local out = {}
	local ok, handler = pcall(function()
		return ctx.bedwars.BlockController:getHandlerRegistry():getHandler(block.Name)
	end)
	if ok and handler then
		local ok2, cells = pcall(function()
			return handler:getContainedPositions(block)
		end)
		if ok2 and cells then
			for _, v in cells do
				table.insert(out, v * 3)
			end
		end
	end
	if #out == 0 then
		table.insert(out, ctx.bedwars.BlockController:getBlockPosition(block.Position) * 3)
	end
	return out
end

local function nearestCellDistance(block, origin)
	local best = math.huge
	for _, cell in containedCells(block) do
		best = math.min(best, (cell - origin).Magnitude)
	end
	return best
end

local function planRoute(target, origin, nearFirst)
	return ctx.bedwars.planBreakRoute(target, {
		origin = origin,
		anchor = origin,
		nearFirst = nearFirst,
		angle = BreakerAngle.Value,
		filter = blockAllowed,
	})
end

local function frontOf(current)
	for _, cell in current.route do
		local blk = getPlacedBlock(cell)
		if blk then
			if blk == current.target then
				return cell, blk
			end
			if not blockAllowed(blk) then
				return nil
			end
			return cell, blk
		end
	end
	return nil
end

local function ensureParts(count)
	while #parts < count do
		local part = Instance.new('Part')
		part.Anchored = true
		part.CanQuery = false
		part.CanCollide = false
		part.Transparency = 1
		part.Position = Vector3.zero
		part.Parent = ctx.gameCamera
		local adorn = Instance.new('BoxHandleAdornment')
		adorn.Size = Vector3.one
		adorn.AlwaysOnTop = true
		adorn.ZIndex = 1
		adorn.Transparency = 0.5
		adorn.Adornee = part
		adorn.Parent = part
		table.insert(parts, part)
	end
end

local function hideParts()
	for _, p in parts do
		p.Position = Vector3.zero
	end
end

local function destroyParts()
	for _, p in parts do
		pcall(function()
			p:Destroy()
		end)
	end
	table.clear(parts)
end

local function drawRoute(route, active)
	if not ShowPath.Enabled or not route then
		hideParts()
		return
	end
	local index = 1
	for _, cell in route do
		if index > #parts then
			break
		end
		if getPlacedBlock(cell) then
			local part = parts[index]
			part.Position = cell
			part.BoxHandleAdornment.Color3 = cell == active and Color3.new(1, 0.2, 0.2) or Color3.new(0.2, 1, 0.2)
			index += 1
		end
	end
	for i = index, #parts do
		parts[i].Position = Vector3.zero
	end
end

local function setHighlight(block)
	if not BlockHighlight.Enabled or not block or not block.Parent then
		if highlightBox then
			highlightBox.Adornee = nil
		end
		return
	end
	if not highlightBox then
		highlightBox = Instance.new('BoxHandleAdornment')
		highlightBox.AlwaysOnTop = true
		highlightBox.ZIndex = 10
		highlightBox.Transparency = 0.3
		highlightBox.Parent = ctx.gameCamera
	end
	highlightBox.Color3 = Color3.fromHSV(BreakerHighlightColor.Hue, BreakerHighlightColor.Sat, BreakerHighlightColor.Value)
	highlightBox.Size = block.Size + Vector3.new(0.05, 0.05, 0.05)
	highlightBox.Adornee = block
end

local function clearVisuals()
	hideParts()
	setHighlight(nil)
end

local function cleanupAll()
	plan = nil
	table.clear(breakableCache)
	if highlightBox then
		pcall(function()
			highlightBox:Destroy()
		end)
		highlightBox = nil
	end
	destroyParts()
	cleanupHealthbar()
end

local function holdingCorrectTool(block)
	if AutoTool.Enabled then
		return true
	end
	local breakType = getBreakType(block)
	local correct = breakType and store.tools[breakType]
	if not correct then
		return true
	end
	local hand = store.hand and store.hand.tool
	return hand ~= nil and hand.Name == correct.tool.Name
end

local function faceNormal(cell, origin)
	local d = origin - cell
	local options = {
		{ math.abs(d.Y), Vector3.new(0, d.Y >= 0 and 1 or -1, 0) },
		{ math.abs(d.X), Vector3.new(d.X >= 0 and 1 or -1, 0, 0) },
		{ math.abs(d.Z), Vector3.new(0, 0, d.Z >= 0 and 1 or -1) },
	}
	table.sort(options, function(a, b)
		return a[1] > b[1]
	end)
	for _, option in options do
		if not getPlacedBlock(cell + option[2] * 3) then
			return option[2]
		end
	end
	return options[1][2]
end

local function hitCell(cell, block, origin)
	local blockPos = ctx.bedwars.BlockController:getBlockPosition(cell)
	local breakType = getBreakType(block)
	local hand = store.hand and store.hand.tool
	local hitType = hand and hand.Name
	if AutoTool.Enabled and holdingBreakTool() and (workspace:GetServerTimeNow() - (ctx.bedwars.SwordController.lastAttack or 0)) > 0.4 then
		local tool = breakType and store.tools[breakType]
		if tool and tool.itemType ~= hitType then
			for i, v in store.inventory.hotbar or {} do
				if v.item and v.item.itemType == tool.itemType then
					hotbarSwitch(i - 1)
					hitType = tool.itemType
					break
				end
			end
		end
	end
	if Animation.Enabled and tick() - (store.lastBreakerAnimation or 0) >= 0.18 then
		store.lastBreakerAnimation = tick()
		task.spawn(function()
			local animation
			pcall(function()
				animation =
					ctx.bedwars.AnimationUtil:playAnimation(lplr, ctx.bedwars.BlockController:getAnimationController():getAssetId(1))
			end)
			pcall(function()
				ctx.bedwars.ViewmodelController:playAnimation(15)
			end)
			task.wait(0.3)
			if animation then
				pcall(function()
					animation:Stop()
					animation:Destroy()
				end)
			end
		end)
	end
	flight.busy = true
	flight.at = tick()
	local normal = faceNormal(cell, origin)
	local before = blockHealth(block, blockPos)
	local dmg = toolDamage(hitType, breakType)
	ctx.bedwars.ClientDamageBlock
		:Get('DamageBlock')
		:CallServerAsync({
			blockRef = { blockPosition = blockPos },
			hitPosition = cell,
			hitNormal = normal,
		})
		:andThen(function(result)
			flight.busy = false
			if result == 'cancelled' then
				streak = streak + 1
				if streak >= 12 then
					streak = 0
					denied[block] = tick() + 15
					plan = nil
				end
				return
			end
			streak = 0
			if result == 'failed' then
				failed[block] = (failed[block] or 0) + 1
				if failed[block] >= 3 then
					failed[block] = nil
					denied[block] = tick() + 3
				end
				plan = nil
				return
			end
			failed[block] = nil
			if not Effect.Enabled then
				return
			end
			local predicted = math.max(before - dmg, 0)
			local after = result == 'destroyed' and 0 or math.min(blockHealth(block, blockPos) or predicted, predicted)
			local meta = ctx.bedwars.ItemMeta[block.Name]
			local maxHealth = block:GetAttribute('MaxHealth') or (meta and meta.block and meta.block.health) or math.max(before, 1)
			local show = CustomHealth.Enabled and customHealthbar or ctx.bedwars.BlockBreaker.updateHealthbar
			pcall(show, ctx.bedwars.BlockBreaker, { blockPosition = blockPos }, before, maxHealth, math.max(before - after, 0), block)
			pcall(function()
				if after <= 0 then
					ctx.bedwars.BlockBreaker.breakEffect:playBreak(block.Name, blockPos, lplr)
				else
					ctx.bedwars.BlockBreaker.breakEffect:playHit(block.Name, blockPos, lplr)
				end
			end)
		end)
		:catch(function()
			flight.busy = false
		end)
end

Nuker = vape.Categories.Minigames:CreateModule({
	Name = 'Nuker',
	Function = function(callback)
		local aeroAlive = newRun(Nuker)
		if callback then
			local beds = {}
			local function bedAdd(obj)
				if obj.Name == 'bed' and obj:IsA('BasePart') and not table.find(beds, obj) then
					table.insert(beds, obj)
				end
			end
			local function bedRemove(obj)
				local i = table.find(beds, obj)
				if i then
					table.remove(beds, i)
				end
			end
			for _, obj in workspace:GetChildren() do
				bedAdd(obj)
			end
			Nuker:Clean(workspace.ChildAdded:Connect(bedAdd))
			Nuker:Clean(workspace.ChildRemoved:Connect(bedRemove))
			local luckyblock = collection('LuckyBlock', Nuker)
			local ironores = collection('iron_ore_mesh_block', Nuker)
			local chimneys = collection('SantaChimney', Nuker)
			local tracked = {
				tesla_trap = {},
				beehive = {},
				pinata = {},
				carrot = {},
				melon = {},
				pumpkin = {},
				chicken_egg_block = {},
				snow_pile = {},
			}
			local function trackAdd(obj)
				local t = tracked[obj.Name]
				if not t then
					return
				end
				local part = obj:IsA('BasePart') and obj or obj:IsA('Model') and (obj.PrimaryPart or obj:FindFirstChildWhichIsA('BasePart'))
				if part and not table.find(t, part) then
					table.insert(t, part)
				end
			end
			local function trackRemove(obj)
				local t = tracked[obj.Name]
				if not t then
					return
				end
				local part = obj:IsA('Model') and (obj.PrimaryPart or obj:FindFirstChildWhichIsA('BasePart')) or obj
				local i = part and table.find(t, part)
				if i then
					table.remove(t, i)
				end
				breakableCache[obj] = nil
			end
			ensureParts(24)
			scanDescendants(workspace, trackAdd, Nuker)
			Nuker:Clean(workspace.DescendantAdded:Connect(trackAdd))
			Nuker:Clean(workspace.DescendantRemoving:Connect(trackRemove))

			local function candidateLists()
				local lists = {}
				if Bed.Enabled then
					table.insert(lists, beds)
				end
				if Tesla.Enabled then
					table.insert(lists, tracked.tesla_trap)
				end
				if Hive.Enabled then
					table.insert(lists, tracked.beehive)
				end
				if LuckyBlock.Enabled then
					table.insert(lists, luckyblock)
				end
				if IronOre.Enabled then
					table.insert(lists, ironores)
				end
				if Snow.Enabled then
					table.insert(lists, tracked.snow_pile)
				end
				if Pinata.Enabled then
					table.insert(lists, tracked.pinata)
				end
				if Crops.Enabled then
					table.insert(lists, tracked.carrot)
					table.insert(lists, tracked.melon)
					table.insert(lists, tracked.pumpkin)
					table.insert(lists, tracked.chicken_egg_block)
				end
				if Chimney.Enabled then
					table.insert(lists, chimneys)
				end
				return lists
			end

			local function valid(v, origin)
				if not v or not v.Parent then
					return false
				end
				if (v:GetAttribute('BedShieldEndTime') or 0) > workspace:GetServerTimeNow() then
					return false
				end
				if nearestCellDistance(v, origin) >= Range.Value then
					return false
				end
				return blockAllowed(v) and isBreakable(v)
			end

			local function pickTarget(origin)
				if plan and plan.blatant and valid(plan.target, origin) then
					return plan.target
				end
				if Bed.Enabled then
					local bestBed
					local bestBedDist
					for _, v in beds do
						if valid(v, origin) then
							local d = nearestCellDistance(v, origin)
							if not bestBedDist or d < bestBedDist then
								bestBed, bestBedDist = v, d
							end
						end
					end
					if bestBed then
						return bestBed
					end
				end
				local best
				local bestValue
				local byHealth = TargetMode.Value == 'Health'
				for _, list in candidateLists() do
					for _, v in list do
						if valid(v, origin) then
							local value = byHealth and (v:GetAttribute('Health') or 0) or nearestCellDistance(v, origin)
							if not bestValue or value < bestValue then
								best, bestValue = v, value
							end
						end
					end
				end
				return best
			end

			repeat
				task.wait(1 / UpdateRate.Value)
				if not Nuker.Enabled then
					break
				end
				refreshHealthbar()
				local root = entitylib.isAlive and entitylib.character.RootPart
				local blocked = not root
					or (MouseDown.Enabled and not inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1))
					or (LimitItem.Enabled and not holdingBreakTool())
					or lplr:GetAttribute('DenyBlockBreak')
				if blocked then
					clearVisuals()
					continue
				end
				local ok = pcall(function()
					local origin = root.Position
					local target = pickTarget(origin)
					if not target then
						plan = nil
						clearVisuals()
						return
					end
					local nearFirst = TargetMode.Value == 'Distance'
					local blatant = nearFirst and BreakType.Value == 'Blatant'
					local stale = not plan or plan.target ~= target or plan.blatant ~= blatant
					if not stale and not blatant and ((plan.anchor - origin).Magnitude > 3 or tick() - plan.time > 1) then
						stale = true
					end
					local front
					local frontBlock
					if not stale then
						front, frontBlock = frontOf(plan)
						stale = front == nil
					end
					if stale then
						local route = planRoute(target, origin, nearFirst)
						if not route then
							plan = nil
							clearVisuals()
							return
						end
						plan = { target = target, route = route, anchor = origin, time = tick(), blatant = blatant }
						front, frontBlock = frontOf(plan)
						if not front then
							plan = nil
							clearVisuals()
							return
						end
					end
					if (front - origin).Magnitude > 30 then
						plan = nil
						clearVisuals()
						return
					end
					drawRoute(plan.route, front)
					setHighlight(frontBlock)
					local gap = BreakSpeed.Value
					if BedCheck.Enabled and frontBlock == target and target.Name == 'bed' then
						gap = math.max(gap, 0.3)
					end
					if tick() - lastHit >= gap and (not flight.busy or tick() - flight.at > 1) and holdingCorrectTool(frontBlock) then
						lastHit = tick()
						hitCell(front, frontBlock, origin)
					end
				end)
				if not ok then
					plan = nil
					table.clear(breakableCache)
				end
			until not aeroAlive()
		else
			cleanupAll()
		end
	end,
	Tooltip = 'breaks beds and other stuff around u for u',
})
vape:Clean(cleanupAll)
TargetMode = Nuker:CreateDropdown({
	Name = 'Target Mode',
	List = { 'Distance', 'Health' },
	Default = 'Distance',
	Tooltip = 'distance digs in from the side closest to u, health digs thru the weakest blocks',
	Function = function(val)
		if BreakType and BreakType.Object then
			BreakType.Object.Visible = val == 'Distance'
		end
		plan = nil
	end,
})
BreakType = Nuker:CreateDropdown({
	Name = 'Break Type',
	List = { 'Legit', 'Blatant' },
	Default = 'Legit',
	Darker = true,
	Tooltip = 'legit picks the best path near u and changes it as u move, blatant picks it once and sticks to it',
	Function = function()
		plan = nil
	end,
})
Range = Nuker:CreateSlider({
	Name = 'Break range',
	Min = 1,
	Max = 30,
	Default = 30,
	Tooltip = 'how far away a block can be for u to hit it',
})
BreakerAngle = Nuker:CreateSlider({
	Name = 'Break Angle',
	Min = 0,
	Max = 360,
	Default = 360,
	Tooltip = 'only digs thru blocks inside this cone in front of ur cam',
})
BreakSpeed = Nuker:CreateSlider({
	Name = 'Break speed',
	Min = 0,
	Max = 0.3,
	Default = 0.25,
	Decimal = 100,
	Tooltip = 'wait between each hit, lower is faster',
})
UpdateRate = Nuker:CreateSlider({
	Name = 'Update rate',
	Min = 1,
	Max = 120,
	Default = 60,
	Tooltip = 'how often it checks for blocks',
})
Bed = Nuker:CreateToggle({
	Name = 'Break Bed',
	Default = true,
	Function = function(callback)
		if BedCheck and BedCheck.Object then
			BedCheck.Object.Visible = callback
		end
	end,
})
BedCheck = Nuker:CreateToggle({
	Name = 'Bed Check',
	Darker = true,
	Tooltip = 'slows down to normal speed once ur actually hittin the bed',
})
LuckyBlock = Nuker:CreateToggle({
	Name = 'Break Lucky Block',
	Default = true,
})
IronOre = Nuker:CreateToggle({
	Name = 'Break Iron Ore',
	Default = true,
})
Snow = Nuker:CreateToggle({
	Name = 'Break Snow',
})
Tesla = Nuker:CreateToggle({
	Name = 'Break Tesla',
	Default = true,
})
Hive = Nuker:CreateToggle({
	Name = 'Break Hive',
	Default = true,
})
Pinata = Nuker:CreateToggle({
	Name = 'Break Pinata',
})
Crops = Nuker:CreateToggle({
	Name = 'Break Crops',
})
Chimney = Nuker:CreateToggle({
	Name = 'Break Chimney',
})
Effect = Nuker:CreateToggle({
	Name = 'Show Healthbar & Effects',
	Default = true,
	Function = function(callback)
		if CustomHealth and CustomHealth.Object then
			CustomHealth.Object.Visible = callback
		end
	end,
})
CustomHealth = Nuker:CreateToggle({
	Name = 'Custom Healthbar',
	Default = true,
	Darker = true,
})
Animation = Nuker:CreateToggle({
	Name = 'Animation',
	Tooltip = 'plays the swing animation while u dig',
})
SelfBreak = Nuker:CreateToggle({
	Name = 'Self Break',
	Tooltip = 'lets it break ur own bed and blocks u or ur team placed',
	Function = function()
		table.clear(breakableCache)
		plan = nil
	end,
})
AutoTool = Nuker:CreateToggle({
	Name = 'Auto Tool',
	Default = true,
	Tooltip = 'swaps to the right tool while ur holdin a tool, off means it waits till ur holdin the right one',
})
LimitItem = Nuker:CreateToggle({
	Name = 'Limit to items',
	Tooltip = 'only works while ur holdin sum that can break blocks',
})
MouseDown = Nuker:CreateToggle({
	Name = 'Require Mouse Down',
	Tooltip = 'only digs while u hold left click',
})
ShowPath = Nuker:CreateToggle({
	Name = 'Show Path',
	Default = true,
	Tooltip = 'shows u the blocks its diggin thru',
})
BlockHighlight = Nuker:CreateToggle({
	Name = 'Block Highlight',
	Function = function(callback)
		if BreakerHighlightColor and BreakerHighlightColor.Object then
			BreakerHighlightColor.Object.Visible = callback
		end
		if not callback and highlightBox then
			highlightBox.Adornee = nil
		end
	end,
	Tooltip = 'boxes the block its hittin rn',
})
BreakerHighlightColor = Nuker:CreateColorSlider({
	Name = 'Highlight Color',
	DefaultHue = 0.16,
	Darker = true,
	Visible = false,
})
task.defer(function()
	CustomHealth.Object.Visible = Effect.Enabled
	BedCheck.Object.Visible = Bed.Enabled
	BreakerHighlightColor.Object.Visible = BlockHighlight.Enabled
	BreakType.Object.Visible = TargetMode.Value == 'Distance'
end)
