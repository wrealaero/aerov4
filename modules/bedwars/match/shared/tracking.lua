local ctx = ...
local collectionService = ctx.collectionService

local function collection(tags, module, customadd, customremove)
	tags = typeof(tags) ~= 'table' and { tags } or tags
	local objs = {}
	local connections = {}
	local fastIndex = #tags == 1 and tags[1] == 'block' and not customadd and not customremove and {} or nil

	for _, tag in tags do
		table.insert(
			connections,
			collectionService:GetInstanceAddedSignal(tag):Connect(function(v)
				if customadd then
					customadd(objs, v, tag)
					return
				end
				if fastIndex and fastIndex[v] then
					return
				end
				table.insert(objs, v)
				if fastIndex then
					fastIndex[v] = #objs
				end
			end)
		)
		table.insert(
			connections,
			collectionService:GetInstanceRemovedSignal(tag):Connect(function(v)
				if customremove then
					customremove(objs, v, tag)
					return
				end
				local idx = fastIndex and fastIndex[v] or (not fastIndex and table.find(objs, v))
				if idx then
					local last = #objs
					local moved = objs[last]
					objs[idx] = moved
					objs[last] = nil
					if fastIndex then
						fastIndex[v] = nil
						if idx ~= last then
							fastIndex[moved] = idx
						end
					end
				end
			end)
		)

		for _, v in collectionService:GetTagged(tag) do
			if customadd then
				customadd(objs, v, tag)
				continue
			end
			if not fastIndex or not fastIndex[v] then
				table.insert(objs, v)
				if fastIndex then
					fastIndex[v] = #objs
				end
			end
		end
	end

	local cleanFunc = function(self)
		for _, v in connections do
			v:Disconnect()
		end
		table.clear(connections)
		table.clear(objs)
		if fastIndex then
			table.clear(fastIndex)
		end
		table.clear(self)
	end
	if module then
		module:Clean(cleanFunc)
	end
	return objs, cleanFunc
end

local function scanDescendants(root, fn, module)
	local diagnostics = ctx.core.diagnostics
	local label = module and module.Name or 'scan'
	return ctx.core.modules.Scan.run({
		root = root or workspace,
		visit = fn,
		module = module,
		spawn = task.spawn,
		wait = task.wait,
		report = function(err)
			diagnostics:report('scan', label, err)
		end,
	})
end

local function cleanThread(module, thread)
	module:Clean(function()
		if thread then
			pcall(task.cancel, thread)
			thread = nil
		end
	end)
	return thread
end

local function waitForChildOfType(obj, name, timeout, prop)
	local check, returned = tick() + timeout
	repeat
		returned = prop and obj[name] or obj:FindFirstChildOfClass(name)
		if (returned and returned.Name ~= 'UpperTorso') or check < tick() then
			break
		end
		task.wait()
	until false
	return returned
end

local moduleRuns = setmetatable({}, { __mode = 'k' })

local function newRun(module)
	local id = (moduleRuns[module] or 0) + 1
	moduleRuns[module] = id
	return function()
		return module.Enabled and moduleRuns[module] == id
	end
end

ctx.cleanThread = cleanThread
ctx.collection = collection
ctx.newRun = newRun
ctx.scanDescendants = scanDescendants
ctx.waitForChildOfType = waitForChildOfType
