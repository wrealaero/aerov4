local ctx = ...
local collection = ctx.collection
local entitylib = ctx.entitylib
local inputService = ctx.inputService
local lplr = ctx.lplr
local newRun = ctx.newRun
local runService = ctx.runService
local store = ctx.store
local vape = ctx.vape
local BedAssist
local Mode
local Range
local AutoMine
local MineBed
local LimitTools
local FACES = {
	{ 1, 0, 0 },
	{ -1, 0, 0 },
	{ 0, 1, 0 },
	{ 0, -1, 0 },
	{ 0, 0, 1 },
	{ 0, 0, -1 },
}
local AIM_OFFSETS = {
	{ 0, 0, 0 },
	{ 1.35, 0, 0 },
	{ -1.35, 0, 0 },
	{ 0, 1.35, 0 },
	{ 0, -1.35, 0 },
	{ 0, 0, 1.35 },
	{ 0, 0, -1.35 },
}
local SEARCH_LIMIT = 512
local SEARCH_RADIUS_SQUARED = 324
local RAYCAST_BUDGET = 600
local RETARGET_SECONDS = 0.15
local TURN_RATE = 7
local FACE_HOLD_SECONDS = 0.15
local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude
local ignoreList = {}
local target
local nextScan = 0
local lastHit = 0
local faceUntil = 0
local lockedHumanoid
local aimRay
local hooks
local cameraPoint
local BIND_NAME = 'AeroBedAssist'

local function packKey(x, y, z)
	return (x + 1024) * 4194304 + (y + 1024) * 2048 + (z + 1024)
end

local function heapLess(a, b)
	return a.cost < b.cost or (a.cost == b.cost and a.depth < b.depth)
end

local function heapPush(heap, node)
	local index = #heap + 1
	heap[index] = node
	while index > 1 do
		local parent = index // 2
		if not heapLess(node, heap[parent]) then
			break
		end
		heap[index] = heap[parent]
		index = parent
	end
	heap[index] = node
end

local function heapPop(heap)
	local size = #heap
	if size == 0 then
		return nil
	end
	local top = heap[1]
	local last = heap[size]
	heap[size] = nil
	size -= 1
	if size == 0 then
		return top
	end
	local index = 1
	while true do
		local child = index * 2
		if child > size then
			break
		end
		if child + 1 <= size and heapLess(heap[child + 1], heap[child]) then
			child += 1
		end
		if not heapLess(heap[child], last) then
			break
		end
		heap[index] = heap[child]
		index = child
	end
	heap[index] = last
	return top
end

local function teamAttribute()
	local team = lplr:GetAttribute('Team')
	return 'Team' .. tostring(team == nil and -1 or team) .. 'NoBreak'
end

local function breakerOf()
	local controller = ctx.bedwars.BlockBreakController
	return controller and controller.blockBreaker
end

local function selectorOf(breaker)
	local manager = breaker and breaker.clientManager
	return manager and manager:getBlockSelector()
end

local function heldBreakMeta()
	local tool = store.hand and store.hand.tool
	local meta = tool and ctx.bedwars.ItemMeta[tool.Name]
	return meta and meta.breakBlock or nil
end

local function holdingBreakTool()
	return heldBreakMeta() ~= nil
end

local function bedBlocked(bed, teamKey, now)
	if not bed.Parent then
		return true
	end
	if bed:GetAttribute(teamKey) then
		return true
	end
	return (bed:GetAttribute('BedShieldEndTime') or 0) > now
end

local function hitsToBreak(block, cell, breakMeta)
	local breakType = ctx.getBreakType(block)
	local damage = breakType and breakMeta and breakMeta[breakType] or 2
	if damage <= 0 then
		return nil
	end
	local health = ctx.getBlockHealth(block, cell) or 10
	return math.max(math.ceil(health / damage), 1)
end

local function containedCells(bed, blockController)
	local cells = {}
	local ok, handler = pcall(function()
		return blockController:getHandlerRegistry():getHandler(bed.Name)
	end)
	if ok and handler then
		local found, list = pcall(function()
			return handler:getContainedPositions(bed)
		end)
		if found and type(list) == 'table' then
			for _, cell in list do
				cells[#cells + 1] = cell
			end
		end
	end
	if #cells == 0 then
		cells[1] = blockController:getBlockPosition(bed.Position)
	end
	return cells
end

local function fillOrigins(list, rootPosition, reachSquared, camera)
	local count = 0
	local character = lplr.Character
	local head = character and character:FindFirstChild('Head')
	count += 1
	list[count] = rootPosition
	if head then
		count += 1
		list[count] = head.Position
	end
	count += 1
	list[count] = rootPosition - Vector3.new(0, 1.5, 0)
	if camera then
		local cameraPosition = camera.CFrame.Position
		local offset = cameraPosition - rootPosition
		if offset:Dot(offset) <= reachSquared then
			count += 1
			list[count] = cameraPosition
		end
	end
	for index = #list, count + 1, -1 do
		list[index] = nil
	end
	return count
end

local function findAim(block, center, context)
	local origins = context.origins
	local reach = context.reach
	for index = 1, context.originCount do
		local origin = origins[index]
		for _, offset in AIM_OFFSETS do
			local point = center + Vector3.new(offset[1], offset[2], offset[3])
			local line = point - origin
			local distanceSquared = line:Dot(line)
			if distanceSquared < 1e-6 or distanceSquared > reach * reach then
				continue
			end
			local distance = math.sqrt(distanceSquared)
			if context.viewDirection and line:Dot(context.viewDirection) < context.viewCosine * distance then
				continue
			end
			if context.budget <= 0 then
				return nil, nil
			end
			context.budget -= 1
			local hit = ctx.bedwars.QueryUtil:raycast(origin, line * ((distance + 3) / distance), raycastParams)
			if hit and hit.Instance and (hit.Instance == block or hit.Instance:IsDescendantOf(block)) then
				return hit.Position, origin
			end
		end
	end
	return nil, nil
end

local function exposed(blocks, cell)
	for _, face in FACES do
		local neighbor = blocks:getBlockAt(Vector3.new(cell.X + face[1], cell.Y + face[2], cell.Z + face[3]))
		if not neighbor then
			return true
		end
	end
	return false
end

local function searchBed(bed, context)
	local blockController = ctx.bedwars.BlockController
	local blocks = blockController:getStore()
	local bedCells = containedCells(bed, blockController)
	local bedCenter = bed.Position
	local heap = {}
	local costs = {}
	local depths = {}
	local parents = {}
	local closed = {}
	local positions = {}
	for _, cell in bedCells do
		if blocks:getBlockAt(cell) == bed then
			local key = packKey(cell.X, cell.Y, cell.Z)
			costs[key] = 0
			depths[key] = 0
			positions[key] = cell
			heapPush(heap, { cost = 0, depth = 0, key = key })
		end
	end
	for _ = 1, SEARCH_LIMIT do
		local node = heapPop(heap)
		if not node then
			break
		end
		if closed[node.key] then
			continue
		end
		closed[node.key] = true
		local cell = positions[node.key]
		local block = blocks:getBlockAt(cell)
		local center = cell * 3
		local offset = center - context.rootPosition
		local isBed = block == bed
		if block and offset:Dot(offset) <= context.reachSquared and exposed(blocks, cell) then
			local point, origin = findAim(block, center, context)
			if point and isBed and not MineBed.Enabled then
				return nil
			end
			if point then
				local chain = {}
				local walk = node.key
				while walk do
					chain[#chain + 1] = positions[walk] * 3
					walk = parents[walk]
				end
				return {
					block = block,
					bed = bed,
					point = point,
					origin = origin,
					chain = chain,
					cost = node.cost,
					depth = node.depth,
				}
			end
		end
		for _, face in FACES do
			local next = Vector3.new(cell.X + face[1], cell.Y + face[2], cell.Z + face[3])
			local nextKey = packKey(next.X, next.Y, next.Z)
			if closed[nextKey] then
				continue
			end
			local away = next * 3 - bedCenter
			if away:Dot(away) > SEARCH_RADIUS_SQUARED then
				continue
			end
			local neighbor = blocks:getBlockAt(next)
			if not neighbor or neighbor == bed or neighbor.Name == 'bed' then
				continue
			end
			if neighbor:GetAttribute('NoBreak') or neighbor:GetAttribute(context.teamKey) then
				continue
			end
			local meta = ctx.bedwars.ItemMeta[neighbor.Name]
			if not meta or not meta.block then
				continue
			end
			local okBreakable, breakable = pcall(function()
				return blockController:isBlockBreakable({ blockPosition = next }, lplr)
			end)
			if not okBreakable or not breakable then
				continue
			end
			local hits = hitsToBreak(neighbor, next, context.breakMeta)
			if not hits then
				continue
			end
			local cost = node.cost + hits
			local known = costs[nextKey]
			local depth = node.depth + 1
			if not known or cost < known or (cost == known and depth < depths[nextKey]) then
				costs[nextKey] = cost
				depths[nextKey] = depth
				parents[nextKey] = node.key
				positions[nextKey] = next
				heapPush(heap, { cost = cost, depth = depth, key = nextKey })
			end
		end
	end
	return nil
end

local function better(candidate, current)
	if not current then
		return true
	end
	if candidate.cost ~= current.cost then
		return candidate.cost < current.cost
	end
	return candidate.depth < current.depth
end

local function clearAim()
	target = nil
	aimRay = nil
	cameraPoint = nil
end

local function restoreRotation()
	faceUntil = 0
	local locked = lockedHumanoid
	lockedHumanoid = nil
	if locked then
		pcall(function()
			locked.AutoRotate = true
		end)
	end
end

local function gameAllows(now)
	if not entitylib.isAlive or store.matchState ~= 1 then
		return false
	end
	if lplr:GetAttribute('Spectator') or lplr:GetAttribute('DenyBlockBreak') then
		return false
	end
	if inputService:GetFocusedTextBox() then
		return false
	end
	if ctx.guiService.MenuIsOpen then
		return false
	end
	local controller = ctx.bedwars.AppController
	if controller and controller.isLayerOpen and ctx.bedwars.Instances then
		local ok, open = pcall(function()
			return controller:isLayerOpen(ctx.bedwars.Instances.Layers.MAIN)
		end)
		if ok and open then
			return false
		end
	end
	if LimitTools.Enabled and not holdingBreakTool() then
		return false
	end
	return true
end

local function viewRay(camera)
	if inputService.MouseEnabled then
		local mouse = inputService:GetMouseLocation()
		return camera:ViewportPointToRay(mouse.X, mouse.Y)
	end
	local size = camera.ViewportSize
	return camera:ViewportPointToRay(size.X * 0.5, size.Y * 0.5)
end

local function scan(beds, camera, ray, reach)
	local root = entitylib.character.RootPart
	ignoreList[1] = entitylib.character.Character
	ignoreList[2] = camera
	raycastParams.FilterDescendantsInstances = ignoreList
	local context = {
		rootPosition = root.Position,
		reach = reach,
		reachSquared = reach * reach,
		teamKey = teamAttribute(),
		breakMeta = heldBreakMeta(),
		origins = {},
		viewDirection = nil,
		viewCosine = -2,
		budget = RAYCAST_BUDGET,
	}
	context.originCount = fillOrigins(context.origins, context.rootPosition, context.reachSquared, camera)
	if Mode.Value == 'Camera' then
		context.viewDirection = ray.Direction
		context.viewCosine = math.cos(math.rad(60))
	end
	local blockController = ctx.bedwars.BlockController
	local serverNow = workspace:GetServerTimeNow()
	local reachCheck = (reach + 3) * (reach + 3)
	local best
	for _, bed in beds do
		if bedBlocked(bed, context.teamKey, serverNow) then
			continue
		end
		local away = bed.Position - context.rootPosition
		if away:Dot(away) > reachCheck then
			continue
		end
		local okBreakable, breakable = pcall(function()
			return blockController:isBlockBreakable({ blockPosition = blockController:getBlockPosition(bed.Position) }, lplr)
		end)
		if not okBreakable or not breakable then
			continue
		end
		local found = searchBed(bed, context)
		if found and better(found, best) then
			best = found
		end
	end
	return best
end

local function aimCamera(camera, point, dt)
	local character = lplr.Character
	local head = character and character:FindFirstChild('Head')
	if not head or head.LocalTransparencyModifier ~= 1 then
		return
	end
	local current = camera.CFrame
	local wanted = (point - current.Position).Unit
	local look = current.LookVector
	local axis = look:Cross(wanted)
	if axis:Dot(axis) < 1e-8 then
		return
	end
	local angle = math.acos(math.clamp(look:Dot(wanted), -1, 1)) * (1 - math.exp(-TURN_RATE * dt))
	camera.CFrame = CFrame.new(current.Position) * CFrame.fromAxisAngle(axis.Unit, angle) * current.Rotation
end

local function aimSilent(point, now)
	local root = entitylib.character.RootPart
	local flat = (point - root.Position) * Vector3.new(1, 0, 1)
	if flat:Dot(flat) > 1e-4 then
		lockedHumanoid = entitylib.character.Humanoid
		lockedHumanoid.AutoRotate = false
		root.CFrame = CFrame.lookAlong(root.Position, flat.Unit)
		faceUntil = now + FACE_HOLD_SECONDS
	end
end

local function aimRayFor(ray)
	if Mode.Value ~= 'Silent' or not aimRay then
		return ray
	end
	return aimRay
end

local function installHooks()
	local breaker = breakerOf()
	if not breaker then
		return nil
	end
	local installed = {
		breaker = breaker,
		hadHit = rawget(breaker, 'hitBlock') ~= nil,
		hit = breaker.hitBlock,
	}
	local originalHit = installed.hit
	installed.hitWrapper = function(self, maid, ray, ...)
		if BedAssist.Enabled and Mode.Value == 'Silent' and aimRay then
			ray = aimRay
		end
		return originalHit(self, maid, ray, ...)
	end
	breaker.hitBlock = installed.hitWrapper
	local selector = selectorOf(breaker)
	if selector and type(selector.getMouseInfo) == 'function' then
		local originalInfo = selector.getMouseInfo
		installed.selector = selector
		installed.hadInfo = rawget(selector, 'getMouseInfo') ~= nil
		installed.info = originalInfo
		installed.infoWrapper = function(self, kind, options, ...)
			if BedAssist.Enabled and Mode.Value == 'Silent' and aimRay and kind == 1 then
				local copy = type(options) == 'table' and table.clone(options) or {}
				copy.ray = aimRay
				options = copy
			end
			return originalInfo(self, kind, options, ...)
		end
		selector.getMouseInfo = installed.infoWrapper
	end
	return installed
end

local function removeHooks(installed)
	if not installed then
		return
	end
	local breaker = installed.breaker
	if breaker and breaker.hitBlock == installed.hitWrapper then
		breaker.hitBlock = installed.hadHit and installed.hit or nil
	end
	local selector = installed.selector
	if selector and selector.getMouseInfo == installed.infoWrapper then
		selector.getMouseInfo = installed.hadInfo and installed.info or nil
	end
end

local function tryMine(now, ray, reach, maid, breaker)
	if not AutoMine.Enabled or not target then
		return
	end
	local cooldown = tonumber(breaker:getCooldown()) or 0.25
	local pressed = inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	if now - lastHit < (pressed and cooldown + 0.08 or cooldown) then
		return
	end
	local useRay = aimRayFor(ray)
	local selector = selectorOf(breaker)
	local info = selector and selector:getMouseInfo(1, { ray = useRay, range = reach })
	if info and info.target and info.target.blockInstance == target.block then
		lastHit = now
		maid:DoCleaning()
		breaker:hitBlock(maid, useRay)
	end
end

BedAssist = vape.Categories.World:CreateModule({
	Name = 'BedAssist',
	Function = function(callback)
		local alive = newRun(BedAssist)
		if not callback then
			removeHooks(hooks)
			hooks = nil
			restoreRotation()
			clearAim()
			nextScan = 0
			lastHit = 0
			return
		end
		local breaker = breakerOf()
		local maidClass = breaker and type(breaker.maid) == 'table' and getmetatable(breaker.maid)
		local newMaid = type(maidClass) == 'table' and maidClass.new
		if type(newMaid) ~= 'function' then
			vape:CreateNotification('BedAssist', 'cant find the block breaker here', 8, 'warning')
			task.defer(function()
				if BedAssist.Enabled then
					BedAssist:Toggle()
				end
			end)
			return
		end
		local beds = collection('bed', BedAssist)
		local maid = newMaid()
		hooks = installHooks()
		BedAssist:Clean(function()
			maid:DoCleaning()
		end)
		runService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 1, function(dt)
			local camera = workspace.CurrentCamera
			if alive() and cameraPoint and camera and Mode.Value == 'Camera' then
				aimCamera(camera, cameraPoint, dt)
			end
		end)
		BedAssist:Clean(function()
			pcall(function()
				runService:UnbindFromRenderStep(BIND_NAME)
			end)
		end)
		BedAssist:Clean(runService.Heartbeat:Connect(function()
			if not alive() then
				return
			end
			local now = os.clock()
			if lockedHumanoid and now > faceUntil then
				restoreRotation()
			end
			local current = breakerOf()
			local camera = workspace.CurrentCamera
			if not gameAllows(now) or not camera or not current then
				clearAim()
				restoreRotation()
				return
			end
			local ray = viewRay(camera)
			local reach = math.min(Range.Value, current:getRange())
			if now >= nextScan or (target and not target.block.Parent) then
				target = scan(beds, camera, ray, reach)
				nextScan = now + RETARGET_SECONDS
			end
			aimRay = nil
			if not target or not target.block.Parent or not target.bed.Parent then
				target = nil
				return
			end
			if target.block == target.bed and not MineBed.Enabled then
				target = nil
				return
			end
			local root = entitylib.character.RootPart
			local offset = root.Position - target.point
			if offset:Dot(offset) > reach * reach then
				target = nil
				return
			end
			local direction = target.point - target.origin
			aimRay = Ray.new(target.origin, direction.Unit)
			if Mode.Value == 'Camera' then
				cameraPoint = target.point
			else
				cameraPoint = nil
				aimSilent(target.point, now)
			end
			tryMine(now, Mode.Value == 'Silent' and aimRay or ray, reach, maid, current)
		end))
	end,
	Tooltip = 'aims at the weakest block on the way into an enemy bed using normal reach and mining speed',
})
Mode = BedAssist:CreateDropdown({
	Name = 'Mode',
	List = { 'Camera', 'Silent' },
	Default = 'Camera',
	Tooltip = 'camera turns ur view in first person, silent keeps ur camera and turns ur character instead',
	Function = function()
		clearAim()
		restoreRotation()
	end,
})
Range = BedAssist:CreateSlider({
	Name = 'Range',
	Min = 1,
	Max = 30,
	Default = 18,
	Tooltip = 'never goes past the normal mining reach of the game',
})
AutoMine = BedAssist:CreateToggle({
	Name = 'Auto Mine',
	Default = true,
	Tooltip = 'mines once the aim is on the block, off means it only aims',
})
MineBed = BedAssist:CreateToggle({
	Name = 'Mine Bed',
	Default = true,
	Tooltip = 'mines the bed once its open, off stops when the defense is open',
})
LimitTools = BedAssist:CreateToggle({
	Name = 'Limit To Tools',
	Default = true,
	Tooltip = 'only works while ur holding sum that breaks blocks',
})
