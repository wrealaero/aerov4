local Scope = {}
Scope.__index = Scope

local nextId = 0

local function tasks()
	return Scope.tasks or task
end

local function release(item)
	local kind = type(item)
	if kind == 'function' then
		item()
	elseif kind == 'thread' then
		if coroutine.status(item) ~= 'dead' and item ~= coroutine.running() then
			tasks().cancel(item)
		end
	elseif kind == 'table' then
		if type(item.Disconnect) == 'function' then
			item:Disconnect()
		elseif type(item.Destroy) == 'function' then
			item:Destroy()
		elseif type(item.destroy) == 'function' then
			item:destroy()
		end
	else
		local robloxType = typeof(item)
		if robloxType == 'RBXScriptConnection' then
			item:Disconnect()
		elseif robloxType == 'Instance' then
			item:Destroy()
		end
	end
end

function Scope.new(name, diagnostics, parent)
	nextId += 1
	local self = setmetatable({}, Scope)
	self.name = name
	self.id = nextId
	self.diagnostics = diagnostics
	self.parent = parent
	self.items = {}
	self.children = {}
	self.threads = {}
	self.threadCount = 0
	self.destroyed = false
	if parent then
		parent.children[self] = true
	end
	return self
end

function Scope:isAlive()
	return not self.destroyed
end

function Scope:report(phase, err)
	local diagnostics = self.diagnostics
	if diagnostics then
		diagnostics:report(phase, self.name, err)
	end
end

function Scope:add(item)
	if self.destroyed then
		local ok, err = pcall(release, item)
		if not ok then
			self:report('cleanup', err)
		end
		return item
	end
	self.items[#self.items + 1] = item
	return item
end

function Scope:guard(phase, callback)
	local diagnostics = self.diagnostics
	return function(...)
		if self.destroyed then
			return nil
		end
		if diagnostics then
			local ok, result = diagnostics:guard(phase, self.name, callback, ...)
			if ok then
				return result
			end
			return nil
		end
		return callback(...)
	end
end

function Scope:connect(signal, callback)
	local connection = signal:Connect(self:guard('callback', callback))
	return self:add(connection)
end

function Scope:spawn(callback, ...)
	if self.destroyed then
		return nil
	end
	local diagnostics = self.diagnostics
	local function body(...)
		local thread = coroutine.running()
		self.threads[thread] = true
		self.threadCount += 1
		if diagnostics then
			diagnostics:guard('task', self.name, callback, ...)
		else
			callback(...)
		end
		if self.threads[thread] then
			self.threads[thread] = nil
			self.threadCount -= 1
		end
	end
	return tasks().spawn(body, ...)
end

function Scope:delay(seconds, callback)
	if self.destroyed then
		return nil
	end
	local guarded = self:guard('task', callback)
	local thread
	thread = tasks().delay(seconds, function()
		self.threads[thread] = nil
		self.threadCount -= 1
		guarded()
	end)
	self.threads[thread] = true
	self.threadCount += 1
	return thread
end

function Scope:child(name)
	local child = Scope.new(self.name .. '.' .. name, self.diagnostics, self)
	if self.destroyed then
		child:destroy()
	end
	return child
end

function Scope:stats()
	local children = 0
	for _ in self.children do
		children += 1
	end
	return {
		items = #self.items,
		threads = self.threadCount,
		children = children,
		alive = not self.destroyed,
	}
end

function Scope:destroy()
	if self.destroyed then
		return 0
	end
	self.destroyed = true
	local failures = 0
	local children = {}
	for child in self.children do
		children[#children + 1] = child
	end
	for index = #children, 1, -1 do
		failures += children[index]:destroy()
	end
	for thread in self.threads do
		local ok, err = pcall(release, thread)
		if not ok then
			failures += 1
			self:report('cleanup', err)
		end
	end
	self.threads = {}
	self.threadCount = 0
	local items = self.items
	self.items = {}
	for index = #items, 1, -1 do
		local ok, err = pcall(release, items[index])
		if not ok then
			failures += 1
			self:report('cleanup', err)
		end
	end
	if self.parent then
		self.parent.children[self] = nil
	end
	return failures
end

return Scope
