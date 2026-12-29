local Registry = {}
Registry.__index = Registry

function Registry.new(options)
	local self = setmetatable({}, Registry)
	self.diagnostics = options.diagnostics
	self.scope = options.scope
	self.modules = {}
	self.order = {}
	return self
end

function Registry:define(definition)
	local id = definition.id
	if type(id) ~= 'string' or id == '' then
		error('module needs an id')
	end
	if self.modules[id] then
		error('duplicate module id ' .. id)
	end
	if type(definition.init) ~= 'function' then
		error('module ' .. id .. ' needs an init function')
	end
	self.modules[id] = {
		id = id,
		category = definition.category,
		deps = definition.deps or {},
		lazy = definition.lazy == true,
		init = definition.init,
		status = 'defined',
		reason = nil,
		scope = nil,
		handle = nil,
	}
	self.order[#self.order + 1] = id
end

function Registry:resolve()
	local sorted = {}
	local state = {}
	local cyclic = {}
	local function visit(id, path)
		local mark = state[id]
		if mark == 'done' then
			return true
		end
		if mark == 'visiting' then
			for _, member in path do
				cyclic[member] = true
			end
			cyclic[id] = true
			return false
		end
		local module = self.modules[id]
		if not module then
			return true
		end
		state[id] = 'visiting'
		path[#path + 1] = id
		local clean = true
		for _, dep in module.deps do
			if not visit(dep, path) then
				clean = false
			end
		end
		path[#path] = nil
		state[id] = 'done'
		sorted[#sorted + 1] = id
		return clean
	end
	for _, id in self.order do
		visit(id, {})
	end
	return sorted, cyclic
end

function Registry:block(module, reason)
	module.status = 'blocked'
	module.reason = reason
	if self.diagnostics then
		self.diagnostics:report('registry', module.id, reason)
	end
end

function Registry:startOne(module, context)
	if module.status == 'running' then
		return true
	end
	for _, dep in module.deps do
		local target = self.modules[dep]
		if not target then
			self:block(module, 'missing dependency ' .. dep)
			return false
		end
		if target.status ~= 'running' then
			if target.status == 'defined' and target.lazy then
				if not self:startOne(target, context) then
					self:block(module, 'dependency ' .. dep .. ' did not start')
					return false
				end
			else
				self:block(module, 'dependency ' .. dep .. ' is ' .. target.status)
				return false
			end
		end
	end
	local scope = self.scope:child(module.id)
	module.scope = scope
	local ok, result
	if self.diagnostics then
		ok, result = self.diagnostics:guard('init', module.id, module.init, context, scope)
	else
		ok, result = pcall(module.init, context, scope)
	end
	if not ok then
		scope:destroy()
		module.scope = nil
		module.status = 'failed'
		module.reason = tostring(result)
		return false
	end
	module.handle = result
	module.status = 'running'
	return true
end

function Registry:startAll(context, pacer)
	local sorted, cyclic = self:resolve()
	for _, id in sorted do
		local module = self.modules[id]
		if cyclic[id] then
			self:block(module, 'dependency cycle')
		elseif not module.lazy and module.status == 'defined' then
			self:startOne(module, context)
			if pacer then
				pacer(module)
			end
		end
	end
end

function Registry:ensure(id, context)
	local module = self.modules[id]
	if not module then
		return false
	end
	return self:startOne(module, context)
end

function Registry:stop(id)
	local module = self.modules[id]
	if not module or module.status ~= 'running' then
		return false
	end
	for other in self.modules do
		local dependent = self.modules[other]
		if dependent.status == 'running' and table.find(dependent.deps, id) then
			self:stop(other)
		end
	end
	if module.scope then
		module.scope:destroy()
		module.scope = nil
	end
	module.handle = nil
	module.status = 'stopped'
	return true
end

function Registry:stopAll()
	for index = #self.order, 1, -1 do
		self:stop(self.order[index])
	end
end

function Registry:report()
	local counts = {}
	local rows = {}
	for _, id in self.order do
		local module = self.modules[id]
		counts[module.status] = (counts[module.status] or 0) + 1
		rows[#rows + 1] = { id = id, status = module.status, reason = module.reason }
	end
	return { counts = counts, rows = rows }
end

return Registry
