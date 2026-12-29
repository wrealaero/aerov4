local Diagnostics = {}
Diagnostics.__index = Diagnostics

local function firstLine(text)
	local line = tostring(text):match('^[^\n]*')
	return line:sub(1, 200)
end

function Diagnostics.new(options)
	options = options or {}
	local self = setmetatable({}, Diagnostics)
	self.capacity = options.capacity or 100
	self.printLimit = options.printLimit or 3
	self.clock = options.clock or os.clock
	self.sink = options.sink
	self.entriesByKey = {}
	self.order = {}
	self.total = 0
	return self
end

function Diagnostics:report(phase, moduleId, err, detail)
	self.total += 1
	local message = firstLine(err)
	local key = phase .. '|' .. tostring(moduleId) .. '|' .. message
	local now = self.clock()
	local entry = self.entriesByKey[key]
	if entry then
		entry.count += 1
		entry.last = now
		return entry
	end
	entry = {
		key = key,
		phase = phase,
		module = tostring(moduleId),
		message = message,
		detail = detail or (type(err) == 'string' and #err > #message and err or nil),
		count = 1,
		first = now,
		last = now,
	}
	self.entriesByKey[key] = entry
	self.order[#self.order + 1] = key
	if #self.order > self.capacity then
		local oldest = table.remove(self.order, 1)
		self.entriesByKey[oldest] = nil
	end
	if self.sink then
		pcall(self.sink, entry)
	end
	return entry
end

function Diagnostics:guard(phase, moduleId, callback, ...)
	local results = table.pack(xpcall(callback, function(err)
		return tostring(err) .. '\n' .. debug.traceback()
	end, ...))
	if results[1] then
		return true, table.unpack(results, 2, results.n)
	end
	self:report(phase, moduleId, results[2])
	return false, results[2]
end

function Diagnostics:entries()
	local list = {}
	for _, key in self.order do
		list[#list + 1] = self.entriesByKey[key]
	end
	return list
end

function Diagnostics:count()
	return #self.order, self.total
end

function Diagnostics:format(limit)
	local lines = {}
	local list = self:entries()
	for index = 1, math.min(#list, limit or #list) do
		local entry = list[index]
		lines[#lines + 1] = string.format('[%s] %s: %s (x%d)', entry.phase, entry.module, entry.message, entry.count)
	end
	return table.concat(lines, '\n')
end

return Diagnostics
