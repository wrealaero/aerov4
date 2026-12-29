local Settings = {}
Settings.__index = Settings

local function deepCopy(value)
	if type(value) ~= 'table' then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

local function mergeDefaults(target, defaults)
	for key, value in defaults do
		if target[key] == nil then
			target[key] = deepCopy(value)
		elseif type(value) == 'table' and type(target[key]) == 'table' then
			mergeDefaults(target[key], value)
		end
	end
	return target
end

function Settings.new(options)
	local self = setmetatable({}, Settings)
	self.fs = options.fs
	self.json = options.json
	self.diagnostics = options.diagnostics
	self.path = options.path
	self.version = options.version
	self.defaults = options.defaults or {}
	self.migrations = options.migrations or {}
	self.clock = options.clock or os.clock
	self.minInterval = options.minInterval or 5
	self.data = deepCopy(self.defaults)
	self.dirty = false
	self.locked = false
	self.lastWrite = -math.huge
	self.writes = 0
	return self
end

function Settings:report(phase, err)
	if self.diagnostics then
		self.diagnostics:report(phase, 'settings', err)
	end
end

function Settings:readText(path)
	local fs = self.fs
	if not fs.exists(path) then
		return nil
	end
	local ok, text = pcall(fs.read, path)
	if ok and type(text) == 'string' and text ~= '' then
		return text
	end
	return nil
end

function Settings:decodeText(text)
	local ok, decoded = pcall(self.json.decode, text)
	if ok and type(decoded) == 'table' and type(decoded.version) == 'number' and type(decoded.data) == 'table' then
		return decoded
	end
	return nil
end

function Settings:load(legacy)
	local info = { source = 'default', migratedFrom = nil, backupPath = nil, locked = false }
	local candidates = {
		{ 'main', self.path },
		{ 'temp', self.path .. '.tmp' },
		{ 'backup', self.path .. '.bak' },
	}
	local chosen
	local rawText
	for _, candidate in candidates do
		local text = self:readText(candidate[2])
		if text then
			local decoded = self:decodeText(text)
			if decoded then
				chosen = decoded
				rawText = text
				info.source = candidate[1]
				break
			end
			self:report('persistence', candidate[2] .. ' is not valid, trying the next copy')
		end
	end
	if not chosen then
		if legacy then
			self.data = mergeDefaults(deepCopy(legacy), self.defaults)
			info.source = 'legacy'
			self.dirty = true
		else
			self.data = deepCopy(self.defaults)
		end
		return self.data, info
	end
	if chosen.version > self.version then
		self.locked = true
		info.locked = true
		self.data = mergeDefaults(deepCopy(chosen.data), self.defaults)
		return self.data, info
	end
	local data = chosen.data
	local version = chosen.version
	if version < self.version then
		info.migratedFrom = version
		local backupPath = string.format('%s.v%d.bak', self.path, version)
		if not self.fs.exists(backupPath) then
			local ok, err = pcall(self.fs.write, backupPath, rawText)
			if ok then
				info.backupPath = backupPath
			else
				self:report('persistence', err)
			end
		end
		while version < self.version do
			local migrate = self.migrations[version]
			if migrate then
				local ok, result = pcall(migrate, data)
				if ok and type(result) == 'table' then
					data = result
				else
					self:report('persistence', 'migration from version ' .. version .. ' failed: ' .. tostring(result))
				end
			end
			version += 1
		end
		self.dirty = true
	end
	self.data = mergeDefaults(data, self.defaults)
	if info.source ~= 'main' then
		self.dirty = true
	end
	return self.data, info
end

function Settings:get(key)
	return self.data[key]
end

function Settings:set(key, value)
	if self.data[key] ~= value then
		self.data[key] = value
		self.dirty = true
	end
end

function Settings:encode()
	return self.json.encode({ version = self.version, data = self.data })
end

function Settings:saveNow()
	if self.locked then
		return false, 'settings file was written by a newer version, not overwriting it'
	end
	local fs = self.fs
	local text = self:encode()
	if not self:decodeText(text) then
		self:report('persistence', 'encoded settings did not decode')
		return false, 'encode check failed'
	end
	local tempPath = self.path .. '.tmp'
	local okTemp, errTemp = pcall(fs.write, tempPath, text)
	if not okTemp or fs.read(tempPath) ~= text then
		self:report('persistence', 'temporary write failed: ' .. tostring(errTemp))
		return false, 'temporary write failed'
	end
	local previous = self:readText(self.path)
	if previous and previous ~= text and self:decodeText(previous) then
		pcall(fs.write, self.path .. '.bak', previous)
	end
	local okMain, errMain = pcall(fs.write, self.path, text)
	local verified = okMain and fs.read(self.path) == text
	if not verified then
		self:report('persistence', 'main write failed, restoring from the temporary copy: ' .. tostring(errMain))
		local okRestore = pcall(fs.write, self.path, text)
		if not okRestore or fs.read(self.path) ~= text then
			return false, 'main write failed'
		end
	end
	if fs.delete then
		pcall(fs.delete, tempPath)
	end
	self.dirty = false
	self.lastWrite = self.clock()
	self.writes += 1
	return true
end

function Settings:flush(force)
	if not self.dirty or self.locked then
		return false
	end
	if not force and self.clock() - self.lastWrite < self.minInterval then
		return false
	end
	return self:saveNow()
end

return Settings
