local Scheduler = {}
Scheduler.__index = Scheduler

local DISABLE_AFTER_ERRORS = 5

function Scheduler.new(options)
	local self = setmetatable({}, Scheduler)
	self.signal = options.signal
	self.diagnostics = options.diagnostics
	self.clock = options.clock or os.clock
	self.frameBudget = options.frameBudget or 0.004
	self.jobs = {}
	self.sorted = {}
	self.dirty = false
	self.connection = nil
	self.frames = 0
	self.skipped = 0
	self.worstFrame = 0
	self.lastStep = nil
	return self
end

function Scheduler:every(name, interval, callback, scope, priority)
	local job = {
		name = name,
		interval = interval,
		callback = callback,
		priority = priority or 2,
		nextAt = 0,
		lastRun = nil,
		calls = 0,
		total = 0,
		max = 0,
		errors = 0,
		streak = 0,
		disabled = false,
	}
	self.jobs[job] = true
	self.dirty = true
	local handle = {
		job = job,
		cancel = function()
			self.jobs[job] = nil
			self.dirty = true
		end,
	}
	if scope then
		scope:add(handle.cancel)
	end
	return handle
end

function Scheduler:rebuild()
	local list = {}
	for job in self.jobs do
		list[#list + 1] = job
	end
	table.sort(list, function(a, b)
		if a.priority ~= b.priority then
			return a.priority < b.priority
		end
		return a.name < b.name
	end)
	self.sorted = list
	self.dirty = false
end

function Scheduler:step(dt)
	if self.dirty then
		self:rebuild()
	end
	local clock = self.clock
	local frameStart = clock()
	self.frames += 1
	local skippedThisFrame = false
	for _, job in self.sorted do
		if self.jobs[job] and not job.disabled and frameStart + 0.0005 >= job.nextAt then
			if job.priority >= 3 and clock() - frameStart > self.frameBudget then
				skippedThisFrame = true
			else
				local since = job.lastRun and (frameStart - job.lastRun) or dt
				job.lastRun = frameStart
				job.nextAt = frameStart + job.interval
				local began = clock()
				local ok, err = pcall(job.callback, since)
				local took = clock() - began
				job.calls += 1
				job.total += took
				if took > job.max then
					job.max = took
				end
				if ok then
					job.streak = 0
				else
					job.errors += 1
					job.streak += 1
					if self.diagnostics then
						self.diagnostics:report('scheduler', job.name, err)
					end
					if job.streak >= DISABLE_AFTER_ERRORS then
						job.disabled = true
						if self.diagnostics then
							self.diagnostics:report('scheduler', job.name, 'disabled after repeated errors')
						end
					end
				end
			end
		end
	end
	if skippedThisFrame then
		self.skipped += 1
	end
	local spent = clock() - frameStart
	if spent > self.worstFrame then
		self.worstFrame = spent
	end
end

function Scheduler:start(scope)
	if self.connection then
		return
	end
	self.connection = self.signal:Connect(function(dt)
		self:step(dt)
	end)
	if scope then
		scope:add(function()
			self:stop()
		end)
	end
end

function Scheduler:stop()
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
end

function Scheduler:stats()
	local list = {}
	for job in self.jobs do
		list[#list + 1] = {
			name = job.name,
			calls = job.calls,
			total = job.total,
			max = job.max,
			errors = job.errors,
			disabled = job.disabled,
		}
	end
	table.sort(list, function(a, b)
		return a.total > b.total
	end)
	return {
		jobs = list,
		frames = self.frames,
		framesWithSkippedJobs = self.skipped,
		worstStep = self.worstFrame,
	}
end

return Scheduler
