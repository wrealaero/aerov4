local ctx = ...
local collectionService = ctx.collectionService
local entitylib = ctx.entitylib
local getPlacedBlock = ctx.getPlacedBlock
local hotbarSwitch = ctx.hotbarSwitch
local invItems = ctx.invItems
local lplr = ctx.lplr
local newRun = ctx.newRun
local playersService = ctx.playersService
local store = ctx.store
local vape = ctx.vape
local vapeEvents = ctx.vapeEvents
local AutoPatch
local LimitBlocks
local AutoSwitch
local TeamCheck
local previousSlot = nil
local heldType = nil
local lastActive = 0
local lastPlaceTime = 0
local lastSwing = 0
local hotUntil = 0
local nextScan = 0
local cellsBed = nil
local cellsGrid = nil
local cells = {}
local known = {}
local pending = {}
local friendly = {}
local firstMissing = {}
local attempts = {}
local RANGE = 15
local NEAR = 60
local OFFSETS = {}
for x = -4, 4 do
	for y = -1, 3 do
		for z = -4, 4 do
			table.insert(OFFSETS, Vector3.new(x, y, z))
		end
	end
end

local ALLOWED_BLOCKS = {
	obsidian = true,
	stone = true,
	stone_brick = true,
	ceramic = true,
	wood_plank_oak = true,
	wood_oak_plank = true,
	wood_plank_birch = true,
	wood_plank_spruce = true,
	wood_plank_hickory = true,
	wood_plank_maple = true,
	wood_plank_fir = true,
}

local function isAllowedBlock(itemType)
	if ALLOWED_BLOCKS[itemType] then
		return true
	end
	return itemType:find('wool') ~= nil or itemType:find('^clay') ~= nil
end

local function cellKey(v)
	return math.floor(v.X + 0.5) .. ',' .. math.floor(v.Y + 0.5) .. ',' .. math.floor(v.Z + 0.5)
end

local function sameTeam(plr)
	if not plr then
		return false
	end
	if plr == lplr then
		return true
	end
	local myTeam = lplr:GetAttribute('Team')
	return myTeam ~= nil and plr:GetAttribute('Team') == myTeam
end

local function getMyBed()
	local myTeam = lplr:GetAttribute('Team')
	if not myTeam then
		return nil
	end
	local root = entitylib.character and entitylib.character.RootPart
	local best
	local bestPos
	local bestDist
	for _, bed in collectionService:GetTagged('bed') do
		if bed and bed.Parent and bed:GetAttribute('Team' .. myTeam .. 'NoBreak') then
			local bedPos = bed:IsA('BasePart') and bed.Position or (bed.PrimaryPart and bed.PrimaryPart.Position or bed:GetPivot().Position)
			local dist = root and (root.Position - bedPos).Magnitude or 0
			if not bestDist or dist < bestDist then
				best, bestPos, bestDist = bed, bedPos, dist
			end
		end
	end
	return best, bestPos
end

local function getStacks(hotbarOnly)
	local list = {}
	local source = hotbarOnly and store.inventory.hotbar or invItems()
	for i, v in source do
		local item = hotbarOnly and v.item or v
		if item and (item.amount or 0) > 0 then
			local meta = ctx.bedwars.ItemMeta[item.itemType]
			if meta and meta.block and not meta.block.seeThrough and isAllowedBlock(item.itemType) then
				table.insert(list, {
					itemType = item.itemType,
					slot = i - 1,
					left = item.amount,
					health = meta.block.health or 0,
				})
			end
		end
	end
	table.sort(list, function(a, b)
		return a.health > b.health
	end)
	return list
end

local function pickStacks()
	if not LimitBlocks.Enabled then
		return getStacks(false), false
	end
	local list = getStacks(true)
	for _, stack in list do
		if stack.slot == store.inventory.hotbarSlot then
			return { stack }, false
		end
	end
	if AutoSwitch.Enabled then
		return list, true
	end
	return {}, false
end

local function chooseStack(stacks, key)
	local count = #stacks
	if count == 0 then
		return nil
	end
	local start = math.max((attempts[key] or 0) - 1, 0)
	for i = 0, count - 1 do
		local stack = stacks[(start + i) % count + 1]
		if stack.left > 0 then
			return stack
		end
	end
	return nil
end

local function restoreSlot()
	if previousSlot then
		hotbarSwitch(previousSlot)
	end
	previousSlot = nil
	heldType = nil
end

local function switchTo(itemType, slot)
	if heldType == itemType then
		return
	end
	previousSlot = previousSlot or store.inventory.hotbarSlot
	hotbarSwitch(slot)
	heldType = itemType
	local deadline = os.clock() + 0.3
	repeat
		local tool = store.hand and store.hand.tool
		if tool and tool.Name == itemType then
			break
		end
		task.wait()
	until os.clock() > deadline
end

local function placeOne(worldPos, itemType)
	local currentCPS = tonumber(ctx.bedwars.SharedConstants and ctx.bedwars.SharedConstants.BLOCK_PLACE_CPS) or 12
	local defaultCPS = tonumber(ctx.bedwars.DefaultPlaceCPS) or currentCPS
	local delayTime = 1 / math.max(math.min(currentCPS, defaultCPS), 1)
	local elapsed = tick() - lastPlaceTime
	if elapsed < delayTime then
		task.wait(delayTime - elapsed)
	end
	if not AutoPatch.Enabled then
		return
	end
	lastPlaceTime = tick()
	task.spawn(function()
		ctx.bedwars.placeBlock(worldPos, itemType, false)
		if store.hand and store.hand.toolType == 'block' and os.clock() - lastSwing > 0.12 then
			lastSwing = os.clock()
			pcall(function()
				ctx.bedwars.ViewmodelController:playAnimation(ctx.bedwars.AnimationType.FP_USE_ITEM)
			end)
		end
	end)
end

local function insideBed(cf, size, pos)
	local rel = cf:PointToObjectSpace(pos)
	return math.abs(rel.X) < size.X / 2 + 0.5 and math.abs(rel.Y) < size.Y / 2 + 0.5 and math.abs(rel.Z) < size.Z / 2 + 0.5
end

local function isEnemyBlock(block)
	local owner = block:GetAttribute('PlacedByUserId')
	if not owner or owner == 0 then
		return false
	end
	local plr = playersService:GetPlayerByUserId(owner)
	if not plr then
		return false
	end
	return plr:GetAttribute('Team') ~= lplr:GetAttribute('Team')
end

local function resetState()
	table.clear(known)
	table.clear(pending)
	table.clear(friendly)
	table.clear(firstMissing)
	table.clear(attempts)
	table.clear(cells)
	cellsBed = nil
	cellsGrid = nil
	nextScan = 0
end

local function buildCells(bed, bedGrid)
	table.clear(cells)
	local cf
	local size
	if bed:IsA('Model') then
		cf, size = bed:GetBoundingBox()
	else
		cf, size = bed.CFrame, bed.Size
	end
	for _, off in OFFSETS do
		local cell = bedGrid + off
		local worldPos = cell * 3
		if not insideBed(cf, size, worldPos) then
			table.insert(cells, { cell = cell, pos = worldPos, key = cellKey(cell) })
		end
	end
	cellsBed = bed
	cellsGrid = bedGrid
end

local function scan()
	local blockStore = ctx.bedwars.BlockController:getStore()
	local now = tick()
	local missing = {}
	for _, c in cells do
		local key = c.key
		local block = blockStore:getBlockAt(c.cell)
		if block then
			firstMissing[key] = nil
			attempts[key] = nil
			if not known[key] and block.Name ~= 'bed' and not isEnemyBlock(block) then
				known[key] = true
			end
		elseif known[key] then
			local spared = friendly[key]
			if spared and now < spared then
				known[key] = nil
				firstMissing[key] = nil
			else
				firstMissing[key] = firstMissing[key] or now
				if now - firstMissing[key] >= 0.06 and now >= (pending[key] or 0) then
					table.insert(missing, c)
				end
			end
		end
	end
	return missing
end

AutoPatch = vape.Categories.World:CreateModule({
	Name = 'AutoPatch',
	Function = function(callback)
		local aeroAlive = newRun(AutoPatch)
		if callback then
			resetState()
			previousSlot = nil
			heldType = nil
			lastActive = 0
			AutoPatch:Clean(vapeEvents.BreakBlockEvent.Event:Connect(function(data)
				local pos = type(data) == 'table' and data.blockRef and data.blockRef.blockPosition
				if pos then
					nextScan = 0
					hotUntil = tick() + 0.6
				end
				if pos and TeamCheck.Enabled and sameTeam(data.player) then
					local key = cellKey(pos)
					friendly[key] = tick() + 2
					known[key] = nil
				end
			end))
			repeat
				pcall(function()
					local bed, bedPos = getMyBed()
					if not bed then
						resetState()
						restoreSlot()
						return
					end
					local root = entitylib.character and entitylib.character.RootPart
					if not entitylib.isAlive or not root then
						return
					end
					local now = tick()
					if now < nextScan then
						return
					end
					local gap = (root.Position - bedPos).Magnitude <= NEAR and 0.1 or 0.5
					if now < hotUntil then
						gap = 0.03
					end
					nextScan = now + gap
					local _, bedGrid = getPlacedBlock(bedPos)
					if not bedGrid then
						return
					end
					if bed ~= cellsBed or bedGrid ~= cellsGrid then
						table.clear(known)
						buildCells(bed, bedGrid)
					end
					local missing = scan()
					local todo = {}
					for _, spot in missing do
						if (root.Position - spot.pos).Magnitude <= RANGE then
							table.insert(todo, spot)
						end
					end
					local placedAny = false
					if #todo > 0 then
						local stacks, canSwitch = pickStacks()
						if #stacks > 0 then
							table.sort(todo, function(a, b)
								return (a.pos - bedPos).Magnitude < (b.pos - bedPos).Magnitude
							end)
							for _, spot in todo do
								if not AutoPatch.Enabled then
									break
								end
								local stack = chooseStack(stacks, spot.key)
								if not stack then
									break
								end
								if canSwitch and stack.slot ~= store.inventory.hotbarSlot then
									switchTo(stack.itemType, stack.slot)
								end
								stack.left -= 1
								attempts[spot.key] = (attempts[spot.key] or 0) + 1
								pending[spot.key] = tick() + 0.4
								placeOne(spot.pos, stack.itemType)
								placedAny = true
							end
						end
					end
					if placedAny then
						lastActive = tick()
					end
				end)
				if previousSlot and tick() - lastActive > 0.3 then
					pcall(restoreSlot)
				end
				task.wait()
			until not aeroAlive()
			restoreSlot()
			resetState()
		end
	end,
	Tooltip = 'puts blocks back around ur bed when they get broken gng',
})
LimitBlocks = AutoPatch:CreateToggle({
	Name = 'limit to blocks',
	Tooltip = 'only patches while ur holdin blocks, off = it grabs blocks from ur hotbar by itself',
	Function = function(callback)
		if AutoSwitch then
			AutoSwitch.Object.Visible = callback
		end
	end,
})
AutoSwitch = AutoPatch:CreateToggle({
	Name = 'auto switch',
	Darker = true,
	Visible = false,
	Tooltip = 'switches to ur blocks when it needs to patch. only works if the blocks are in ur hotbar',
})
TeamCheck = AutoPatch:CreateToggle({
	Name = 'team check',
	Default = true,
	Tooltip = 'wont replace blocks that u or ur teammates broke, off = replaces everything',
})
task.defer(function()
	AutoSwitch.Object.Visible = LimitBlocks.Enabled
end)
