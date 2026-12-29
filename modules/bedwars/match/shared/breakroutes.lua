local ctx = ...
local entitylib = ctx.entitylib
local getPlacedBlock = ctx.getPlacedBlock
local lplr = ctx.lplr
local store = ctx.store

local blockhealthbar = { blockHealth = -1, breakingBlockPosition = Vector3.zero }

pcall(function()
	store.blockPlacer = ctx.bedwars.BlockPlacer.new(ctx.bedwars.BlockEngine, 'wool_white')
end)

local function getBlockHealth(block, blockpos)
	local blockdata = ctx.bedwars.BlockController:getStore():getBlockData(blockpos)
	local health = blockdata and (blockdata:GetAttribute('1') or blockdata:GetAttribute('Health'))

	if health == nil then
		health = block:GetAttribute('Health')
	end

	if health ~= nil then
		return health
	end

	local meta = ctx.bedwars.ItemMeta[block.Name]
	return (meta and meta.block and meta.block.health) or 10
end

local function getBreakType(block)
	if not block then
		return nil
	end
	if block.Name == 'gumdrop_bounce_pad' then
		return 'stone'
	end
	local meta = ctx.bedwars.ItemMeta[block.Name]
	return meta and meta.block and meta.block.breakType
end

local function getBlockHits(block, blockpos)
	if not block then
		return 0
	end
	local breaktype = getBreakType(block)
	local tool = breaktype and store.tools[breaktype]
	local toolMeta = tool and ctx.bedwars.ItemMeta[tool.itemType]
	local dmg = (toolMeta and toolMeta.breakBlock and toolMeta.breakBlock[breaktype]) or 2
	local health = getBlockHealth(block, ctx.bedwars.BlockController:getBlockPosition(blockpos)) or 10
	return health / dmg
end

local PLAN_FACES = {
	Vector3.new(3, 0, 0),
	Vector3.new(-3, 0, 0),
	Vector3.new(0, 3, 0),
	Vector3.new(0, -3, 0),
	Vector3.new(0, 0, 3),
	Vector3.new(0, 0, -3),
}

local function planHeapPush(heap, node)
	local i = #heap + 1
	heap[i] = node
	while i > 1 do
		local parent = i // 2
		if heap[parent][1] <= node[1] then
			break
		end
		heap[i], heap[parent] = heap[parent], node
		i = parent
	end
end

local function planHeapPop(heap)
	local top = heap[1]
	local last = table.remove(heap)
	if #heap > 0 then
		heap[1] = last
		local i = 1
		while true do
			local child = i * 2
			if child > #heap then
				break
			end
			if child < #heap and heap[child + 1][1] < heap[child][1] then
				child += 1
			end
			if heap[i][1] <= heap[child][1] then
				break
			end
			heap[i], heap[child] = heap[child], heap[i]
			i = child
		end
	end
	return top
end

local function planCells(target)
	local out = {}
	local ok, handler = pcall(function()
		return ctx.bedwars.BlockController:getHandlerRegistry():getHandler(target.Name)
	end)
	if ok and handler then
		local ok2, list = pcall(function()
			return handler:getContainedPositions(target)
		end)
		if ok2 and list then
			for _, v in list do
				table.insert(out, v * 3)
			end
		end
	end
	if #out == 0 then
		table.insert(out, ctx.bedwars.BlockController:getBlockPosition(target.Position) * 3)
	end
	return out
end

local function planBreakRoute(target, opts)
	opts = opts or {}
	local root = entitylib.character and entitylib.character.RootPart
	if not root or not target then
		return nil
	end
	local origin = opts.origin or root.Position
	local anchor = opts.anchor or origin
	local nearFirst = opts.nearFirst
	local filter = opts.filter
	local angle = opts.angle or 360
	local cells = opts.cells or planCells(target)
	local targetCells = {}
	for _, cell in cells do
		targetCells[cell] = true
	end

	local airMemo = {}
	local function openAir(cell)
		local known = airMemo[cell]
		if known ~= nil then
			return known
		end
		local seen = { [cell] = true }
		local queue = { cell }
		local head = 1
		local open = false
		while queue[head] do
			local cur = queue[head]
			head += 1
			if airMemo[cur] ~= nil then
				open = airMemo[cur]
				break
			end
			if (cur - cell).Magnitude > 15 or head > 250 then
				open = true
				break
			end
			for _, f in PLAN_FACES do
				local nxt = cur + f
				if not seen[nxt] and not getPlacedBlock(nxt) then
					seen[nxt] = true
					table.insert(queue, nxt)
				end
			end
		end
		for c in seen do
			airMemo[c] = open
		end
		return open
	end
	local function exposed(cell)
		for _, f in PLAN_FACES do
			local nxt = cell + f
			if not targetCells[nxt] and not getPlacedBlock(nxt) and openAir(nxt) then
				return true
			end
		end
		return false
	end
	local hitMemo = {}
	local function hits(blk, cell)
		local known = hitMemo[cell]
		if known then
			return known
		end
		known = math.max(math.ceil(getBlockHits(blk, cell)), 1)
		hitMemo[cell] = known
		return known
	end

	local direct
	local directDist
	for _, cell in cells do
		local d = (cell - anchor).Magnitude
		if (cell - origin).Magnitude <= 30 and exposed(cell) and (not direct or d < directDist) then
			direct, directDist = cell, d
		end
	end
	if direct then
		return { direct }, 0
	end

	local camFlat = ctx.gameCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	local useAngle = angle < 360 and camFlat.Magnitude > 0.01
	local halfAngle = math.rad(angle) / 2
	local function passable(blk, cell)
		if (cell - origin).Magnitude > 30 or blk:GetAttribute('NoBreak') then
			return false
		end
		if filter then
			local ok, allowed = pcall(filter, blk)
			if not ok or not allowed then
				return false
			end
		end
		if useAngle then
			local flat = (cell - origin) * Vector3.new(1, 0, 1)
			if flat.Magnitude > 0.01 and math.acos(math.clamp(camFlat.Unit:Dot(flat.Unit), -1, 1)) > halfAngle then
				return false
			end
		end
		return true
	end

	if nearFirst then
		local function bound(index, component, delta)
			if delta == 0 then
				return 0, math.huge, math.huge
			end
			local step = delta > 0 and 1 or -1
			return step, (((index + step * 0.5) * 3) - component) / delta, 3 / math.abs(delta)
		end
		local function traceLine(from, aim)
			local start = ctx.bedwars.BlockController:getBlockPosition(from)
			local dir = aim - from
			local x = start.X
			local y = start.Y
			local z = start.Z
			local sx, nx, dx = bound(x, from.X, dir.X)
			local sy, ny, dy = bound(y, from.Y, dir.Y)
			local sz, nz, dz = bound(z, from.Z, dir.Z)
			local route = {}
			local cost = 0
			for _ = 1, 120 do
				local cell = Vector3.new(x, y, z) * 3
				if targetCells[cell] then
					table.insert(route, cell)
					return route, cost
				end
				local blk = getPlacedBlock(cell)
				if blk then
					if blk == target then
						table.insert(route, cell)
						return route, cost
					end
					if not passable(blk, cell) then
						return nil
					end
					cost += hits(blk, cell)
					table.insert(route, cell)
				end
				if nx > 1 and ny > 1 and nz > 1 then
					return nil
				end
				if nx <= ny and nx <= nz then
					x, nx = x + sx, nx + dx
				elseif ny <= nz then
					y, ny = y + sy, ny + dy
				else
					z, nz = z + sz, nz + dz
				end
			end
			return nil
		end
		local eyes = { origin }
		local head = lplr.Character and lplr.Character:FindFirstChild('Head')
		if head then
			table.insert(eyes, head.Position)
		end
		table.insert(eyes, ctx.gameCamera.CFrame.Position)
		local bestRoute
		local bestCost
		local bestDist
		for _, eye in eyes do
			for _, cell in cells do
				for ox = -1, 1 do
					for oy = -1, 1 do
						for oz = -1, 1 do
							local route, cost = traceLine(eye, cell + Vector3.new(ox, oy, oz) * 1.35)
							if route and route[1] then
								local d = (route[1] - anchor).Magnitude
								if
									(route[1] - origin).Magnitude <= 30
									and (not bestCost or cost < bestCost or (cost == bestCost and d < bestDist))
								then
									bestRoute, bestCost, bestDist = route, cost, d
								end
							end
						end
					end
				end
			end
		end
		if bestRoute then
			return bestRoute, bestCost
		end
	end

	local dist = {}
	local prev = {}
	local visited = {}
	local heap = {}
	for _, cell in cells do
		dist[cell] = 0
		planHeapPush(heap, { 0, cell })
	end
	local bestEntry
	local bestScore
	local bestCost
	local steps = 0
	while #heap > 0 and steps < 6000 do
		steps += 1
		local node = planHeapPop(heap)
		local d = node[1]
		local cell = node[2]
		if visited[cell] then
			continue
		end
		visited[cell] = true
		if not nearFirst and bestScore and d >= bestScore then
			break
		end
		if not targetCells[cell] and getPlacedBlock(cell) and exposed(cell) then
			local near = (cell - anchor).Magnitude
			local score = nearFirst and (near + d * 0.25) or (d + near * 0.01)
			if not bestScore or score < bestScore then
				bestEntry, bestScore, bestCost = cell, score, d
			end
		end
		for _, f in PLAN_FACES do
			local nxt = cell + f
			if visited[nxt] or targetCells[nxt] then
				continue
			end
			local blk = getPlacedBlock(nxt)
			local step
			if blk then
				if blk == target or not passable(blk, nxt) then
					continue
				end
				step = hits(blk, nxt)
			else
				if openAir(nxt) then
					continue
				end
				step = 0
			end
			local nd = d + step
			if nd < (dist[nxt] or math.huge) then
				dist[nxt], prev[nxt] = nd, cell
				planHeapPush(heap, { nd, nxt })
			end
		end
	end
	if not bestEntry then
		return nil
	end
	local route = {}
	local cur = bestEntry
	local guard = 0
	while cur and guard < 128 do
		table.insert(route, cur)
		if targetCells[cur] then
			break
		end
		cur = prev[cur]
		guard += 1
	end
	return route, bestCost
end

ctx.bedwars.planBreakRoute = planBreakRoute

local function calculatePath(target, blockpos, angle, anchor, weight, blockFilter)
	local route, cost = planBreakRoute(target, {
		cells = { blockpos },
		angle = angle,
		anchor = anchor,
		nearFirst = anchor ~= nil and (not weight or weight >= 1),
		filter = blockFilter,
	})
	if not route then
		return
	end
	local path = {}
	for i = 1, #route - 1 do
		path[route[i]] = route[i + 1]
	end
	return route[1], cost, path
end

ctx.bedwars.calculatePath = calculatePath

ctx.blockhealthbar = blockhealthbar
ctx.calculatePath = calculatePath
ctx.getBlockHealth = getBlockHealth
ctx.getBreakType = getBreakType
