local Telemetry = {}
Telemetry.__index = Telemetry

local DEFAULT_CAPACITY = 512
local DEFAULT_MAX_BYTES = 4000000
local MAX_QUEUED_LINES = 2000
local DISABLE_AFTER_FAILURES = 3

function Telemetry.new(options)
	local self = setmetatable({}, Telemetry)
	self.clock = options.clock or os.clock
	self.wall = options.wall or os.time
	self.append = options.append
	self.encode = options.encode
	self.diagnostics = options.diagnostics
	self.path = options.path or 'aerov4/telemetry.jsonl'
	self.capacity = options.capacity or DEFAULT_CAPACITY
	self.maxBytes = options.maxBytes or DEFAULT_MAX_BYTES
	local random = options.random or math.random
	self.session = tostring(self.wall()) .. '-' .. tostring(random(1000, 9999))
	self.seq = 0
	self.ring = table.create and table.create(self.capacity) or {}
	self.head = 0
	self.count = 0
	self.persistent = {}
	self.queue = {}
	self.queued = 0
	self.dropped = 0
	self.bytes = 0
	self.writes = 0
	self.failures = 0
	self.persistDisabled = false
	self.capped = false
	return self
end

function Telemetry:mark(channel, kind, fields)
	self.seq += 1
	local event = {
		seq = self.seq,
		t = self.clock(),
		channel = channel,
		kind = kind,
		fields = fields,
	}
	self.head = self.head % self.capacity + 1
	self.ring[self.head] = event
	if self.count < self.capacity then
		self.count += 1
	end
	if self.persistent[channel] and not self.persistDisabled and not self.capped then
		self:enqueue(event)
	end
	return event.seq
end

function Telemetry:enqueue(event)
	if not self.encode then
		return
	end
	local ok, text = pcall(self.encode, {
		k = 'ev',
		sid = self.session,
		seq = event.seq,
		t = event.t,
		ch = event.channel,
		kind = event.kind,
		f = event.fields,
	})
	if not ok then
		self.dropped += 1
		return
	end
	if self.queued >= MAX_QUEUED_LINES then
		table.remove(self.queue, 1)
		self.queued -= 1
		self.dropped += 1
	end
	self.queue[#self.queue + 1] = text
	self.queued += 1
end

function Telemetry:persist(channel, on)
	self.persistent[channel] = on and true or nil
	if not on then
		self:flush(true)
	end
end

function Telemetry:isPersisting(channel)
	return self.persistent[channel] == true and not self.persistDisabled and not self.capped
end

function Telemetry:events()
	local list = {}
	local start = self.count < self.capacity and 1 or self.head % self.capacity + 1
	for offset = 0, self.count - 1 do
		local index = (start + offset - 1) % self.capacity + 1
		list[#list + 1] = self.ring[index]
	end
	return list
end

function Telemetry:recent(channel, limit)
	local list = self:events()
	local found = {}
	for index = #list, 1, -1 do
		local event = list[index]
		if not channel or event.channel == channel then
			found[#found + 1] = event
			if limit and #found >= limit then
				break
			end
		end
	end
	local ordered = {}
	for index = #found, 1, -1 do
		ordered[#ordered + 1] = found[index]
	end
	return ordered
end

function Telemetry:find(seq)
	for _, event in self:events() do
		if event.seq == seq then
			return event
		end
	end
	return nil
end

function Telemetry:around(seq, span, channels)
	local anchor = self:find(seq)
	if not anchor then
		return {}
	end
	local wanted
	if channels then
		wanted = {}
		for _, name in channels do
			wanted[name] = true
		end
	end
	local found = {}
	for _, event in self:events() do
		if event.seq ~= seq and math.abs(event.t - anchor.t) <= span and (not wanted or wanted[event.channel]) then
			found[#found + 1] = event
		end
	end
	return found
end

function Telemetry:report(message)
	if self.diagnostics then
		self.diagnostics:report('telemetry', 'persist', message)
	end
end

function Telemetry:flush(force)
	if self.queued == 0 then
		return 0
	end
	if self.persistDisabled or self.capped or not self.append then
		self.queue = {}
		self.queued = 0
		return 0
	end
	local text = table.concat(self.queue, '\n') .. '\n'
	local lines = self.queued
	local ok, result = pcall(self.append, self.path, text)
	if ok and result ~= false then
		self.queue = {}
		self.queued = 0
		self.failures = 0
		self.writes += 1
		self.bytes += #text
		if self.bytes >= self.maxBytes then
			self.capped = true
			self:report('telemetry file reached its size limit, persistence stopped for this session')
		end
		return lines
	end
	self.failures += 1
	if self.failures >= DISABLE_AFTER_FAILURES or force then
		self.persistDisabled = true
		self.queue = {}
		self.queued = 0
		self:report('could not write ' .. self.path .. ': ' .. tostring(ok and 'write refused' or result))
	end
	return 0
end

function Telemetry:stats()
	return {
		session = self.session,
		events = self.seq,
		buffered = self.count,
		queued = self.queued,
		dropped = self.dropped,
		writes = self.writes,
		bytes = self.bytes,
		failures = self.failures,
		persistDisabled = self.persistDisabled,
		capped = self.capped,
	}
end

return Telemetry
