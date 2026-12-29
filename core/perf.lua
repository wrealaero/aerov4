local Perf = {}
Perf.__index = Perf

local MAX_MODULES = 400
local MAX_MEMORY_SAMPLES = 120
local MAX_COUNTERS = 200
local REPORT_MODULES = 12

function Perf.new(options)
	local self = setmetatable({}, Perf)
	self.clock = options.clock or os.clock
	self.memory = options.memory
	self.startedAt = self.clock()
	self.steps = {}
	self.modules = {}
	self.moduleCount = 0
	self.moduleTotal = 0
	self.samples = {}
	self.counters = {}
	self.counterCount = 0
	self.counterDropped = 0
	self.timers = {}
	self.timerCount = 0
	self.scheduler = options.scheduler
	return self
end

function Perf:readMemory()
	if not self.memory then
		return nil
	end
	local ok, value = pcall(self.memory)
	if ok and type(value) == 'number' then
		return value
	end
	return nil
end

function Perf:step(name, seconds, ok)
	self.steps[#self.steps + 1] = { name = name, seconds = seconds, ok = ok ~= false }
end

function Perf:module(id, seconds, ok)
	self.moduleCount += 1
	self.moduleTotal += seconds
	local list = self.modules
	local entry = { id = id, seconds = seconds, ok = ok ~= false }
	if #list < MAX_MODULES then
		list[#list + 1] = entry
		return
	end
	local smallest = 1
	for index = 2, #list do
		if list[index].seconds < list[smallest].seconds then
			smallest = index
		end
	end
	if seconds > list[smallest].seconds then
		list[smallest] = entry
	end
end

function Perf:count(name, amount)
	local current = self.counters[name]
	if current == nil then
		if self.counterCount >= MAX_COUNTERS then
			self.counterDropped += 1
			return
		end
		self.counterCount += 1
		current = 0
	end
	self.counters[name] = current + (amount or 1)
end

function Perf:time(name, callback, ...)
	local began = self.clock()
	local results = table.pack(pcall(callback, ...))
	local took = self.clock() - began
	local stat = self.timers[name]
	if not stat then
		if self.timerCount >= MAX_COUNTERS then
			self.counterDropped += 1
		else
			self.timerCount += 1
			stat = { calls = 0, total = 0, max = 0 }
			self.timers[name] = stat
		end
	end
	if stat then
		stat.calls += 1
		stat.total += took
		if took > stat.max then
			stat.max = took
		end
	end
	if not results[1] then
		error(results[2], 0)
	end
	return table.unpack(results, 2, results.n)
end

function Perf:sample(label)
	local kilobytes = self:readMemory()
	if kilobytes == nil then
		return nil
	end
	local list = self.samples
	if #list >= MAX_MEMORY_SAMPLES then
		table.remove(list, 2)
	end
	list[#list + 1] = { label = label, at = self.clock() - self.startedAt, kilobytes = kilobytes }
	return kilobytes
end

function Perf:slowestModules(limit)
	local copy = table.clone(self.modules)
	table.sort(copy, function(a, b)
		if a.seconds ~= b.seconds then
			return a.seconds > b.seconds
		end
		return a.id < b.id
	end)
	local out = {}
	for index = 1, math.min(limit or REPORT_MODULES, #copy) do
		out[index] = copy[index]
	end
	return out
end

function Perf:jobs()
	local out = {}
	local scheduler = self.scheduler
	if not scheduler then
		return out
	end
	for job in scheduler.jobs do
		if job.calls > 0 then
			out[#out + 1] = {
				name = job.name,
				calls = job.calls,
				averageMs = job.total / job.calls * 1000,
				maxMs = job.max * 1000,
				errors = job.errors,
				disabled = job.disabled,
			}
		end
	end
	table.sort(out, function(a, b)
		if a.averageMs * a.calls ~= b.averageMs * b.calls then
			return a.averageMs * a.calls > b.averageMs * b.calls
		end
		return a.name < b.name
	end)
	return out
end

function Perf:snapshot()
	local startup = 0
	for _, step in self.steps do
		startup += step.seconds
	end
	local scheduler = self.scheduler
	return {
		startupSeconds = startup,
		steps = self.steps,
		moduleCount = self.moduleCount,
		moduleSeconds = self.moduleTotal,
		slowest = self:slowestModules(),
		memory = self.samples,
		jobs = self:jobs(),
		counters = self.counters,
		timers = self.timers,
		counterDropped = self.counterDropped,
		frames = scheduler and scheduler.frames or 0,
		skippedFrames = scheduler and scheduler.skipped or 0,
		worstFrameMs = scheduler and scheduler.worstFrame * 1000 or 0,
	}
end

local function ms(value)
	return string.format('%.2f', value)
end

function Perf:report()
	local data = self:snapshot()
	local lines = {}
	lines[#lines + 1] = 'aerov4 performance report'
	lines[#lines + 1] = string.format('startup: %s s over %d steps', string.format('%.3f', data.startupSeconds), #data.steps)
	for _, step in data.steps do
		lines[#lines + 1] = string.format('  step %s: %s ms%s', step.name, ms(step.seconds * 1000), step.ok and '' or ' (failed)')
	end
	lines[#lines + 1] = string.format('modules started: %d, total init %s ms', data.moduleCount, ms(data.moduleSeconds * 1000))
	for _, entry in data.slowest do
		lines[#lines + 1] = string.format('  module %s: %s ms%s', entry.id, ms(entry.seconds * 1000), entry.ok and '' or ' (failed)')
	end
	if #data.memory > 0 then
		local first = data.memory[1]
		local last = data.memory[#data.memory]
		lines[#lines + 1] = string.format(
			'lua memory: %d KB at %s, %d KB at %s (%d samples)',
			first.kilobytes,
			first.label,
			last.kilobytes,
			last.label,
			#data.memory
		)
	else
		lines[#lines + 1] = 'lua memory: not readable on this executor'
	end
	lines[#lines + 1] = string.format(
		'frames: %d, frames with skipped jobs: %d, worst scheduler frame: %s ms',
		data.frames,
		data.skippedFrames,
		ms(data.worstFrameMs)
	)
	for _, job in data.jobs do
		lines[#lines + 1] = string.format(
			'  job %s: %d calls, avg %s ms, max %s ms%s',
			job.name,
			job.calls,
			ms(job.averageMs),
			ms(job.maxMs),
			job.disabled and ' (disabled)' or ''
		)
	end
	local timerNames = {}
	for name in data.timers do
		timerNames[#timerNames + 1] = name
	end
	table.sort(timerNames)
	for _, name in timerNames do
		local stat = data.timers[name]
		lines[#lines + 1] = string.format(
			'  timer %s: %d calls, avg %s ms, max %s ms',
			name,
			stat.calls,
			ms(stat.total / stat.calls * 1000),
			ms(stat.max * 1000)
		)
	end
	local names = {}
	for name in data.counters do
		names[#names + 1] = name
	end
	table.sort(names)
	for _, name in names do
		lines[#lines + 1] = string.format('  counter %s: %s', name, tostring(data.counters[name]))
	end
	return table.concat(lines, '\n')
end

return Perf
