local RunLog = {}
RunLog.__index = RunLog

local DEFAULT_LINES = 1200
local MAX_LINE = 400

local function clip(text)
	text = tostring(text):gsub('[\r\n]+', ' | ')
	if #text > MAX_LINE then
		text = text:sub(1, MAX_LINE) .. '...'
	end
	return text
end

function RunLog.new(options)
	options = options or {}
	local self = setmetatable({}, RunLog)
	self.fs = options.fs
	self.clock = options.clock or os.clock
	self.wall = options.wall or os.time
	self.path = options.path or 'aerov4/reports/latest.log'
	self.previousPath = options.previousPath or 'aerov4/reports/previous.log'
	self.folder = options.folder or 'aerov4/reports'
	self.maxLines = options.maxLines or DEFAULT_LINES
	self.startedAt = self.clock()
	self.header = {}
	self.lines = {}
	self.dropped = 0
	self.dirty = false
	self.rotated = false
	self.writes = 0
	self.failures = 0
	self.lastError = nil
	return self
end

function RunLog:setHeader(lines)
	self.header = {}
	for _, line in lines do
		self.header[#self.header + 1] = clip(line)
	end
	self.dirty = true
end

function RunLog:note(section, text)
	local stamp = string.format('%7.2fs', self.clock() - self.startedAt)
	self.lines[#self.lines + 1] = stamp .. ' ' .. tostring(section) .. ': ' .. clip(text)
	if #self.lines > self.maxLines then
		table.remove(self.lines, 1)
		self.dropped += 1
	end
	self.dirty = true
end

function RunLog:error(entry)
	local suffix = entry.detail and (' | ' .. tostring(entry.detail):sub(1, 240)) or ''
	self:note('ERROR ' .. tostring(entry.phase), tostring(entry.module) .. ' ' .. tostring(entry.message) .. suffix)
end

function RunLog:text()
	local out = {}
	for _, line in self.header do
		out[#out + 1] = line
	end
	out[#out + 1] = string.rep('-', 40)
	if self.dropped > 0 then
		out[#out + 1] = tostring(self.dropped) .. ' earlier lines were dropped to keep this file small'
	end
	for _, line in self.lines do
		out[#out + 1] = line
	end
	return table.concat(out, '\n') .. '\n'
end

function RunLog:fail(err)
	self.failures += 1
	self.lastError = tostring(err)
	return false
end

function RunLog:ensureFolder()
	local fs = self.fs
	if not fs or not fs.makeFolder or not fs.isFolder then
		return true
	end
	local built
	for part in self.folder:gmatch('[^/]+') do
		built = built and (built .. '/' .. part) or part
		if not fs.isFolder(built) then
			fs.makeFolder(built)
		end
	end
	return true
end

function RunLog:rotate()
	if self.rotated then
		return
	end
	self.rotated = true
	local fs = self.fs
	if fs.exists(self.path) then
		local ok, previous = pcall(fs.read, self.path)
		if ok and type(previous) == 'string' and previous ~= '' then
			pcall(fs.write, self.previousPath, previous)
		end
	end
end

function RunLog:flush(force)
	if not self.fs or not self.fs.write then
		return false
	end
	if not self.dirty and not force then
		return true
	end
	local ok, err = pcall(function()
		self:ensureFolder()
		self:rotate()
		local text = self:text()
		self.fs.write(self.path, text)
		if self.fs.read then
			local readOk, back = pcall(self.fs.read, self.path)
			if not readOk or type(back) ~= 'string' or #back ~= #text then
				error('the file could not be read back after writing ' .. self.path)
			end
		end
	end)
	if not ok then
		return self:fail(err)
	end
	self.writes += 1
	self.dirty = false
	return true
end

return RunLog
