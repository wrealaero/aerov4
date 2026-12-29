local Loader = {}
Loader.__index = Loader

Loader.PROTOCOL = 1

local HTTP_TIMEOUT = 20
local HTTP_ATTEMPTS = 3
local DOWNLOAD_WORKERS = 4
local TWO_POW_32 = 4294967296

local function checksum(text)
	local fnv = 2166136261
	local djb = 5381
	local length = #text
	for start = 1, length, 4096 do
		local bytes = { string.byte(text, start, math.min(start + 4095, length)) }
		for index = 1, #bytes do
			local byte = bytes[index]
			fnv = bit32.bxor(fnv, byte)
			local low = fnv % 65536
			local high = (fnv - low) / 65536
			fnv = (low * 16777619 + ((high * 16777619) % 65536) * 65536) % TWO_POW_32
			djb = (djb * 33 + byte) % TWO_POW_32
		end
	end
	return string.format('%08x%08x', fnv, djb)
end

Loader.checksum = checksum

local function compareVersions(left, right)
	local function parts(version)
		local text = tostring(version)
		local main, suffix = text:match('^([^%-]*)%-?(.*)$')
		local list = {}
		for number in main:gmatch('%d+') do
			list[#list + 1] = tonumber(number)
		end
		local rank = 1000000
		local candidate = suffix:match('^rc(%d+)')
		if candidate then
			rank = tonumber(candidate)
		elseif suffix ~= '' then
			rank = -1
		end
		return list, rank
	end
	local a, rankA = parts(left)
	local b, rankB = parts(right)
	for index = 1, math.max(#a, #b) do
		local x = a[index] or 0
		local y = b[index] or 0
		if x ~= y then
			return x < y and -1 or 1
		end
	end
	if rankA ~= rankB then
		return rankA < rankB and -1 or 1
	end
	return 0
end

Loader.compareVersions = compareVersions

local function safeName(version)
	return (tostring(version):gsub('[^%w%.%-]', '_'))
end

function Loader.validateManifest(manifest, protocol)
	local errors = {}
	if type(manifest) ~= 'table' then
		return false, { 'manifest is not a table' }
	end
	if manifest.schema ~= 1 then
		errors[#errors + 1] = 'unsupported schema ' .. tostring(manifest.schema)
	end
	if type(manifest.version) ~= 'string' or manifest.version == '' then
		errors[#errors + 1] = 'missing version'
	end
	if type(manifest.minLoader) == 'number' and manifest.minLoader > protocol then
		errors[#errors + 1] = 'needs loader protocol ' .. manifest.minLoader
	end
	if type(manifest.files) ~= 'table' or next(manifest.files) == nil then
		errors[#errors + 1] = 'no files listed'
		return false, errors
	end
	local groups = {}
	for _, group in manifest.groups or {} do
		groups[group] = true
	end
	for path, entry in manifest.files do
		if type(entry) ~= 'table' then
			errors[#errors + 1] = path .. ' has no entry'
		else
			if type(entry.size) ~= 'number' or entry.size < 0 then
				errors[#errors + 1] = path .. ' has a bad size'
			end
			if type(entry.sum) ~= 'string' or #entry.sum ~= 16 then
				errors[#errors + 1] = path .. ' has a bad checksum'
			end
			if type(entry.group) ~= 'string' or not groups[entry.group] then
				errors[#errors + 1] = path .. ' has an unknown group'
			end
			for _, required in entry.requires or {} do
				if not manifest.files[required] then
					errors[#errors + 1] = path .. ' requires ' .. required .. ' which is not listed'
				end
			end
		end
	end
	local state = {}
	local function visit(path, trail)
		if state[path] == 'done' then
			return
		end
		if state[path] == 'visiting' then
			errors[#errors + 1] = 'dependency cycle through ' .. path
			return
		end
		state[path] = 'visiting'
		local entry = manifest.files[path]
		if type(entry) == 'table' then
			for _, required in entry.requires or {} do
				if manifest.files[required] then
					visit(required, trail)
				end
			end
		end
		state[path] = 'done'
	end
	for path in manifest.files do
		visit(path, {})
	end
	return #errors == 0, errors
end

function Loader.new(options)
	local self = setmetatable({}, Loader)
	self.compat = options.compat
	self.fs = options.compat.fs
	self.http = options.compat.http
	self.loadSource = options.compat.functions.loadstring
	self.json = options.json
	self.diagnostics = options.diagnostics
	self.clock = options.clock or os.clock
	self.wall = options.wall or os.time
	self.taskApi = options.task or task
	local config = options.config or {}
	if type(config.channels) == 'table' then
		self.channels = {}
		for _, name in config.channels do
			self.channels[name] = true
		end
	end
	self.major = config.major
	self.source = config.source or 'auto'
	self.repo = config.repo or 'wrealaero/aerov4'
	self.ref = config.ref or 'main'
	self.root = config.root or 'aerov4'
	self.cacheDir = self.root .. '/cache'
	self.statePath = self.cacheDir .. '/state.json'
	self.switchPath = self.cacheDir .. '/switch.json'
	self.recoveryDir = self.root .. '/recovery'
	self.timeout = config.timeout or HTTP_TIMEOUT
	self.attempts = config.attempts or HTTP_ATTEMPTS
	self.workers = config.workers or DOWNLOAD_WORKERS
	self.notices = {}
	self.active = nil
	self.fallback = nil
	self.moduleCache = {}
	self.stats = { downloads = 0, cacheHits = 0, copied = 0, failures = 0, bytes = 0 }
	return self
end

function Loader:acceptable(manifest)
	if self.channels and not self.channels[tostring(manifest.channel)] then
		return false, 'that is not a V5 release (channel ' .. tostring(manifest.channel) .. ')'
	end
	if self.major then
		local major = tonumber(tostring(manifest.version):match('^(%d+)'))
		if major ~= self.major then
			return false, 'version ' .. tostring(manifest.version) .. ' is not a V' .. tostring(self.major) .. ' release'
		end
	end
	return true
end

function Loader:report(phase, err)
	if self.diagnostics then
		self.diagnostics:report(phase, 'loader', err)
	end
end

function Loader:notice(text)
	self.notices[#self.notices + 1] = text
end

function Loader:ensureFolder(path)
	local fs = self.fs
	local built
	for part in path:gmatch('[^/]+') do
		built = built and (built .. '/' .. part) or part
		if not fs.isFolder(built) then
			fs.makeFolder(built)
		end
	end
end

function Loader:ensureParent(path)
	local parent = path:match('^(.*)/[^/]+$')
	if parent then
		self:ensureFolder(parent)
	end
end

function Loader:rawUrl(path)
	local encoded = path:gsub('[^%w%-%._~/]', function(char)
		return string.format('%%%02X', char:byte())
	end)
	return 'https://raw.githubusercontent.com/' .. self.repo .. '/' .. self.ref .. '/' .. encoded
end

function Loader:httpGet(url)
	if not self.http then
		return nil, 'no http function in this executor'
	end
	local result = { done = false }
	self.taskApi.spawn(function()
		local ok, body = pcall(self.http, url)
		result.ok = ok
		result.body = body
		result.done = true
	end)
	local deadline = self.clock() + self.timeout
	while not result.done and self.clock() < deadline do
		self.taskApi.wait(0.03)
	end
	if not result.done then
		return nil, 'timed out'
	end
	if not result.ok then
		return nil, tostring(result.body)
	end
	if type(result.body) ~= 'string' or result.body == '' then
		return nil, 'empty response'
	end
	if result.body == '404: Not Found' then
		return nil, 'not found'
	end
	return result.body
end

function Loader:verify(text, entry)
	if type(text) ~= 'string' then
		return false, 'no data'
	end
	if not entry then
		return true
	end
	if #text ~= entry.size then
		return false, string.format('size %d, expected %d', #text, entry.size)
	end
	if checksum(text) ~= entry.sum then
		return false, 'checksum mismatch'
	end
	return true
end

function Loader:fetch(path, entry)
	local lastError = 'unknown'
	for attempt = 1, self.attempts do
		local body, err = self:httpGet(self:rawUrl(path))
		if body then
			local ok, why = self:verify(body, entry)
			if ok then
				return body
			end
			lastError = why
		else
			lastError = err
		end
		if attempt < self.attempts then
			self.taskApi.wait(0.4 * attempt)
		end
	end
	self.stats.failures += 1
	return nil, lastError
end

function Loader:readRaw(path)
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

function Loader:writeVerified(path, text)
	self:ensureParent(path)
	local ok, err = pcall(self.fs.write, path, text)
	if not ok then
		return false, tostring(err)
	end
	if self:readRaw(path) ~= text then
		return false, 'read back did not match'
	end
	return true
end

function Loader:writeJson(path, value)
	local text = self.json.encode(value)
	local tempPath = path .. '.tmp'
	local ok = self:writeVerified(tempPath, text)
	if not ok then
		return false, 'temporary write failed'
	end
	local previous = self:readRaw(path)
	if previous and previous ~= text then
		pcall(self.fs.write, path .. '.bak', previous)
	end
	local okMain = self:writeVerified(path, text)
	if not okMain then
		okMain = self:writeVerified(path, text)
	end
	if self.fs.delete then
		pcall(self.fs.delete, tempPath)
	end
	if okMain then
		return true
	end
	return false, 'write failed'
end

function Loader:readJson(path)
	for _, candidate in { path, path .. '.tmp', path .. '.bak' } do
		local text = self:readRaw(candidate)
		if text then
			local ok, decoded = pcall(self.json.decode, text)
			if ok and type(decoded) == 'table' then
				return decoded
			end
		end
	end
	return nil
end

function Loader:readState()
	local state = self:readJson(self.statePath)
	if type(state) ~= 'table' or state.schema ~= 1 then
		state = { schema = 1, verified = {} }
	end
	state.verified = type(state.verified) == 'table' and state.verified or {}
	return state
end

function Loader:versionDir(version)
	return self.cacheDir .. '/' .. safeName(version)
end

function Loader:fetchManifest()
	local body, err = self:httpGet(self:rawUrl('manifest.json'))
	if not body then
		return nil, 'manifest download failed: ' .. tostring(err)
	end
	local ok, decoded = pcall(self.json.decode, body)
	if not ok then
		return nil, 'manifest is not valid json'
	end
	local valid, errors = Loader.validateManifest(decoded, Loader.PROTOCOL)
	if not valid then
		return nil, 'manifest rejected: ' .. table.concat(errors, '; ', 1, math.min(#errors, 3))
	end
	local accepted, why = self:acceptable(decoded)
	if not accepted then
		return nil, 'manifest rejected: ' .. why
	end
	return decoded
end

function Loader:loadCachedManifest(version)
	local text = self:readRaw(self:versionDir(version) .. '/manifest.json')
	if not text then
		return nil
	end
	local ok, decoded = pcall(self.json.decode, text)
	if not ok then
		return nil
	end
	if not Loader.validateManifest(decoded, Loader.PROTOCOL) or not self:acceptable(decoded) then
		return nil
	end
	return decoded
end

function Loader:filesInGroups(manifest, groups, includeAssets)
	local wanted = {}
	for _, group in groups do
		wanted[group] = true
	end
	local list = {}
	for path, entry in manifest.files do
		if wanted[entry.group] and (includeAssets or entry.kind ~= 'asset') then
			list[#list + 1] = path
		end
	end
	table.sort(list)
	return list
end

function Loader:compiles(path, text)
	if not path:match('%.lua$') then
		return true
	end
	local fn, err = self.loadSource(text, path)
	if not fn then
		return false, tostring(err)
	end
	return true
end

function Loader:stageFile(manifest, path, dir, previousDir)
	local entry = manifest.files[path]
	local target = dir .. '/' .. path
	local existing = self:readRaw(target)
	if existing and self:verify(existing, entry) then
		self.stats.cacheHits += 1
		return true
	end
	if previousDir then
		local old = self:readRaw(previousDir .. '/' .. path)
		if old and self:verify(old, entry) then
			local ok = self:writeVerified(target, old)
			if ok then
				self.stats.copied += 1
				return true
			end
		end
	end
	local body, err = self:fetch(path, entry)
	if not body then
		return false, path .. ': ' .. tostring(err)
	end
	local compiled, compileError = self:compiles(path, body)
	if not compiled then
		return false, path .. ': does not compile: ' .. compileError
	end
	local written, writeError = self:writeVerified(target, body)
	if not written then
		return false, path .. ': ' .. tostring(writeError)
	end
	self.stats.downloads += 1
	self.stats.bytes += #body
	return true
end

function Loader:stageGroups(manifest, groups, previousDir, includeAssets)
	local dir = self:versionDir(manifest.version)
	local paths = self:filesInGroups(manifest, groups, includeAssets)
	local nextIndex = 1
	local active = 0
	local failures = {}
	local function worker()
		active += 1
		while nextIndex <= #paths and #failures == 0 do
			local path = paths[nextIndex]
			nextIndex += 1
			local ok, success, reason = pcall(self.stageFile, self, manifest, path, dir, previousDir)
			if not ok then
				failures[#failures + 1] = path .. ': ' .. tostring(success)
			elseif not success then
				failures[#failures + 1] = reason or path .. ': failed'
			end
		end
		active -= 1
	end
	for _ = 1, math.min(self.workers, math.max(#paths, 1)) do
		self.taskApi.spawn(worker)
	end
	while active > 0 or nextIndex <= #paths and #failures == 0 do
		self.taskApi.wait(0.03)
	end
	if #failures > 0 then
		return false, failures[1]
	end
	return true
end

function Loader:update(manifest, groups, state, includeAssets)
	local previousDir
	if state.current and state.current ~= manifest.version then
		previousDir = self:versionDir(state.current)
	end
	self:ensureFolder(self:versionDir(manifest.version))
	local ok, err = self:stageGroups(manifest, groups, previousDir, includeAssets)
	if not ok then
		return false, err
	end
	local manifestText = self.json.encode(manifest)
	local written, writeError = self:writeVerified(self:versionDir(manifest.version) .. '/manifest.json', manifestText)
	if not written then
		return false, 'manifest copy failed: ' .. tostring(writeError)
	end
	local verified = state.verified[manifest.version] or {}
	for _, group in groups do
		verified[group] = true
	end
	state.verified[manifest.version] = verified
	if state.current ~= manifest.version then
		state.previous = state.current
		state.current = manifest.version
	end
	local saved, saveError = self:writeJson(self.statePath, state)
	if not saved then
		return false, 'could not save cache state: ' .. tostring(saveError)
	end
	self:prune(state)
	return true
end

function Loader:prune(state)
	if not self.fs.delete then
		return
	end
	local keep = {}
	keep[safeName(state.current or '')] = true
	keep[safeName(state.previous or '')] = true
	if not self.fs.list then
		return
	end
	local ok, entries = pcall(self.fs.list, self.cacheDir)
	if not ok then
		return
	end
	for _, entry in entries do
		local name = entry:gsub('\\', '/'):match('([^/]+)$')
		if name and not keep[name] and name ~= 'state.json' and name ~= 'state.json.bak' and name ~= 'state.json.tmp' then
			local manifest = self:loadCachedManifest(name)
			if manifest then
				for path in manifest.files do
					local full = self:versionDir(name) .. '/' .. path
					if self.fs.exists(full) then
						pcall(self.fs.delete, full)
					end
				end
				pcall(self.fs.delete, self:versionDir(name) .. '/manifest.json')
			end
		end
	end
end

function Loader:cacheCovers(state, version, groups)
	local verified = state.verified[version]
	if not verified then
		return false
	end
	for _, group in groups do
		if not verified[group] then
			return false
		end
	end
	return true
end

function Loader:findCache(groups)
	local state = self:readState()
	for _, version in { state.current, state.previous } do
		if version and self:cacheCovers(state, version, groups) then
			local manifest = self:loadCachedManifest(version)
			if manifest then
				return { mode = 'cache', manifest = manifest, version = version, dir = self:versionDir(version) }
			end
		end
	end
	return nil
end

function Loader:useCache(groups, reason)
	local found = self:findCache(groups)
	if not found then
		return false, 'no saved copy covers ' .. table.concat(groups, ', ')
	end
	self.active = found
	if reason then
		self:notice(reason .. ', using the saved copy of version ' .. found.version)
	end
	return true
end

function Loader:useRemote(groups)
	local manifest, manifestError = self:fetchManifest()
	if not manifest then
		self:report('loader', manifestError)
		local ok, err = self:useCache(groups, 'github is not reachable')
		if ok then
			return true
		end
		return false, manifestError .. ' and ' .. err
	end
	local state = self:readState()
	if
		state.current == manifest.version
		and self:cacheCovers(state, manifest.version, groups)
		and self:verifyCachedFiles(manifest, groups)
	then
		self.active =
			{ mode = 'github', manifest = manifest, version = manifest.version, dir = self:versionDir(manifest.version), upToDate = true }
		return true
	end
	local ok, err = self:update(manifest, groups, state)
	if ok then
		self.active = { mode = 'github', manifest = manifest, version = manifest.version, dir = self:versionDir(manifest.version) }
		return true
	end
	self:report('loader', err)
	local fallbackOk, fallbackError = self:useCache(groups, 'the update failed (' .. tostring(err) .. ')')
	if fallbackOk then
		return true
	end
	return false, tostring(err) .. ' and ' .. fallbackError
end

function Loader:verifyCachedFiles(manifest, groups)
	local dir = self:versionDir(manifest.version)
	for _, path in self:filesInGroups(manifest, groups) do
		local text = self:readRaw(dir .. '/' .. path)
		if not text or not self:verify(text, manifest.files[path]) then
			return false
		end
	end
	return true
end

function Loader:useLocal(groups)
	local manifest
	local text = self:readRaw(self.root .. '/manifest.json')
	if text then
		local ok, decoded = pcall(self.json.decode, text)
		if ok and Loader.validateManifest(decoded, Loader.PROTOCOL) then
			manifest = decoded
		end
	end
	manifest = manifest or { schema = 1, version = 'local', files = {}, groups = {} }
	self.fallback = self:findCache(groups)
	self.active = { mode = 'local', manifest = manifest, version = manifest.version, dir = self.root, unverified = true }
	return true
end

function Loader:readInstalledManifest()
	local text = self:readRaw(self.root .. '/manifest.json')
	if not text then
		return nil, 'there is no manifest.json in your aerov4 folder', 'none'
	end
	local ok, decoded = pcall(self.json.decode, text)
	if not ok then
		return nil, 'manifest.json in your aerov4 folder is damaged', 'damaged'
	end
	local valid, errors = Loader.validateManifest(decoded, Loader.PROTOCOL)
	if not valid then
		return nil, 'manifest.json in your aerov4 folder is rejected: ' .. table.concat(errors, '; ', 1, math.min(#errors, 2)), 'damaged'
	end
	local accepted, why = self:acceptable(decoded)
	if not accepted then
		return nil, 'the files in your aerov4 folder are not usable, ' .. why, 'foreign'
	end
	return decoded
end

function Loader:cachedCopy(manifest, path)
	local entry = manifest.files[path]
	if not entry then
		return nil
	end
	local text = self:readRaw(self:versionDir(manifest.version) .. '/' .. path)
	if text and self:verify(text, entry) then
		return text
	end
	return nil
end

function Loader:interruptedUpdate()
	local marker = self:readJson(self.switchPath)
	if type(marker) == 'table' and marker.done ~= true then
		return marker
	end
	return nil
end

function Loader:useInstalled(groups)
	local interrupted = self:interruptedUpdate()
	if interrupted then
		return false, 'an update to ' .. tostring(interrupted.target) .. ' was interrupted, run the update again', 'interrupted'
	end
	local manifest, why, kind = self:readInstalledManifest()
	if not manifest then
		return false, why, kind
	end
	local held = {}
	local edited = {}
	local repaired = {}
	local missing = {}
	local damaged = {}
	for _, path in self:filesInGroups(manifest, groups) do
		local entry = manifest.files[path]
		local text = self:readRaw(self.root .. '/' .. path)
		local problem
		if not text then
			problem = missing
		elseif self:verify(text, entry) then
			held[path] = text
		elseif path:match('%.lua$') and self:compiles(path, text) then
			held[path] = text
			edited[#edited + 1] = path
		else
			problem = damaged
		end
		if problem then
			local cached = self:cachedCopy(manifest, path)
			if cached then
				held[path] = cached
				repaired[#repaired + 1] = path
			else
				problem[#problem + 1] = path
			end
		end
	end
	if #missing > 0 or #damaged > 0 then
		local first = missing[1] or damaged[1]
		return false,
			string.format('your aerov4 folder is incomplete or damaged (%d missing, %d damaged, first is %s)', #missing, #damaged, first),
			'damaged'
	end
	self.active = {
		mode = 'installed',
		manifest = manifest,
		version = manifest.version,
		dir = self.root,
		held = held,
		edited = edited,
		repaired = repaired,
	}
	if #edited > 0 then
		table.sort(edited)
		self:notice(
			string.format('%d file(s) in your aerov4 folder were changed by you and are used as they are, first is %s', #edited, edited[1])
		)
	end
	if #repaired > 0 then
		self:notice(string.format('%d file(s) in your aerov4 folder were damaged and were read from the saved copy instead', #repaired))
	end
	return true
end

function Loader:installMatches(manifest)
	for path, entry in manifest.files do
		local text = self:readRaw(self.root .. '/' .. path)
		if not text or not self:verify(text, entry) then
			return false
		end
	end
	return true
end

function Loader:restoreFrom(backupDir, written)
	local failed = 0
	for _, path in written do
		local old = self:readRaw(backupDir .. '/' .. path)
		local current = self:readRaw(self.root .. '/' .. path)
		if not old then
			failed += 1
		elseif current ~= old and not self:writeVerified(self.root .. '/' .. path, old) then
			failed += 1
		end
	end
	return failed == 0
end

function Loader:installFromCache(manifest, previous)
	local dir = self:versionDir(manifest.version)
	local changes = {}
	for path, entry in manifest.files do
		local current = self:readRaw(self.root .. '/' .. path)
		if not current or not self:verify(current, entry) then
			local fresh = self:readRaw(dir .. '/' .. path)
			if not fresh or not self:verify(fresh, entry) then
				return false, path .. ' is not in the verified download'
			end
			changes[#changes + 1] = { path = path, text = fresh, old = current }
		end
	end
	table.sort(changes, function(left, right)
		return left.path < right.path
	end)
	local backupDir = self.recoveryDir .. '/' .. safeName(previous and previous.version or 'none') .. '-' .. tostring(self.wall())
	for _, change in changes do
		if change.old then
			local ok, err = self:writeVerified(backupDir .. '/' .. change.path, change.old)
			if not ok then
				return false, 'could not save a recovery copy of ' .. change.path .. ': ' .. tostring(err)
			end
		end
	end
	local oldManifestText = self:readRaw(self.root .. '/manifest.json')
	if oldManifestText then
		local ok, err = self:writeVerified(backupDir .. '/manifest.json', oldManifestText)
		if not ok then
			return false, 'could not save a recovery copy of manifest.json: ' .. tostring(err)
		end
	end
	local marked, markError = self:writeJson(self.switchPath, { target = manifest.version, from = previous and previous.version or false })
	if not marked then
		return false, 'could not write the update marker: ' .. tostring(markError)
	end
	local written = {}
	for _, change in changes do
		local ok, err = self:writeVerified(self.root .. '/' .. change.path, change.text)
		if change.old then
			written[#written + 1] = change.path
		end
		if not ok then
			if self:restoreFrom(backupDir, written) then
				self:writeJson(self.switchPath, { done = true, target = manifest.version, rolledBack = true })
				return false, change.path .. ' could not be written (' .. tostring(err) .. '), your previous files were put back'
			end
			return false,
				change.path
					.. ' could not be written ('
					.. tostring(err)
					.. ') and the previous files could not all be put back, run the update again'
		end
	end
	local manifestWritten, manifestError = self:writeVerified(self.root .. '/manifest.json', self.json.encode(manifest))
	if not manifestWritten then
		local restored = self:restoreFrom(backupDir, written)
		if restored and oldManifestText then
			restored = self:writeVerified(self.root .. '/manifest.json', oldManifestText)
		end
		if restored then
			self:writeJson(self.switchPath, { done = true, target = manifest.version, rolledBack = true })
			return false, 'manifest.json could not be written (' .. tostring(manifestError) .. '), your previous files were put back'
		end
		return false, 'manifest.json could not be written and the previous files could not all be put back, run the update again'
	end
	self:writeJson(self.switchPath, { done = true, target = manifest.version })
	return true, #changes, backupDir
end

function Loader:updateInstall()
	local manifest, fetchError = self:fetchManifest()
	if not manifest then
		return false,
			'update skipped, GitHub has no usable release (' .. tostring(fetchError) .. '), your files were not changed',
			'unavailable'
	end
	local installed = self:readInstalledManifest()
	if installed then
		local order = compareVersions(manifest.version, installed.version)
		if order < 0 then
			return false,
				'update skipped, GitHub has '
					.. manifest.version
					.. ' which is older than your '
					.. installed.version
					.. ', your files were not changed',
				'older'
		end
		if order == 0 and not self:interruptedUpdate() and self:installMatches(manifest) then
			return true, 'you already have the latest version ' .. manifest.version, 'current'
		end
	end
	local state = self:readState()
	local staged, stageError = self:update(manifest, manifest.groups, state, true)
	if not staged then
		return false, 'update failed while downloading (' .. tostring(stageError) .. '), your files were not changed', 'failed'
	end
	local installedOk, changed, backupDir = self:installFromCache(manifest, installed)
	if not installedOk then
		return false, 'update failed (' .. tostring(changed) .. ')', 'failed'
	end
	local text = string.format('updated to %s, %d file(s) replaced', manifest.version, changed)
	if installed then
		text = text .. ', your old files are in ' .. backupDir
	end
	return true, text, 'updated'
end

function Loader:obtain(path, entry)
	local active = self.active
	if active and active.mode == 'installed' then
		local text = self:readRaw(self.root .. '/' .. path)
		if text and self:verify(text, entry) then
			return text
		end
		local cached = self:cachedCopy(active.manifest, path)
		if cached then
			return cached
		end
		return nil, path .. ' is missing or damaged in your aerov4 folder'
	end
	return self:fetch(path, entry)
end

local function sameFiles(left, right)
	for path, entry in left.files do
		local other = right.files[path]
		if not other or other.sum ~= entry.sum then
			return false
		end
	end
	for path in right.files do
		if not left.files[path] then
			return false
		end
	end
	return true
end

function Loader:prepare(groups, options)
	options = options or {}
	if self.source == 'local' then
		return self:useLocal(groups)
	end
	if self.source == 'cache' then
		return self:useCache(groups, 'cache only mode')
	end
	if self.source == 'github' then
		return self:useRemote(groups)
	end
	if options.update then
		local ok, message, status = self:updateInstall()
		self.updateResult = { ok = ok, message = message, status = status }
		self:notice(message)
		if not ok then
			self:report('loader', message)
		end
	end
	local installed = not options.update and self:readInstalledManifest()
	if installed then
		local latest = self:fetchManifest()
		if latest and not sameFiles(latest, installed) then
			local ok, message, status = self:updateInstall()
			self.updateResult = { ok = ok, message = message, status = status }
			self:notice(message)
			if not ok then
				self:report('loader', message)
			end
		end
	end
	local installedOk, installedError, kind = self:useInstalled(groups)
	if installedOk then
		return true
	end
	if kind ~= 'none' then
		self:report('loader', installedError)
	end
	local remoteOk, remoteError = self:useRemote(groups)
	if remoteOk then
		if kind ~= 'none' then
			self:notice('no usable aerov4 folder (' .. installedError .. '), the files came from GitHub')
		end
		return true
	end
	return false, installedError .. '; ' .. tostring(remoteError)
end

function Loader:describeSyntaxError(text, err)
	local message = tostring(err)
	local line = tonumber(message:match(':(%d+):'))
	if not line then
		return message
	end
	local lines = {}
	for row in (text .. '\n'):gmatch('([^\n]*)\n') do
		lines[#lines + 1] = (row:gsub('\r', ''))
	end
	local parts = {}
	for index = math.max(1, line - 2), math.min(#lines, line + 2) do
		parts[#parts + 1] = (index == line and '>>> ' or '    ') .. index .. ': ' .. lines[index]
	end
	return message .. '\n' .. table.concat(parts, '\n')
end

function Loader:read(path)
	local active = self.active
	if not active then
		return nil, 'loader is not prepared'
	end
	if active.mode == 'installed' then
		local held = active.held[path]
		if held then
			return held, 'installed'
		end
		local entry = active.manifest.files[path]
		if not entry then
			return nil, path .. ' is not listed in manifest ' .. active.version
		end
		local text = self:readRaw(self.root .. '/' .. path)
		if text and (self:verify(text, entry) or (path:match('%.lua$') and self:compiles(path, text))) then
			return text, 'installed'
		end
		local cached = self:cachedCopy(active.manifest, path)
		if cached then
			return cached, 'cache'
		end
		return nil, path .. ' is missing or damaged in your aerov4 folder'
	end
	if active.mode == 'local' then
		local text = self:readRaw(self.root .. '/' .. path)
		if text then
			return text, 'local'
		end
		local fallback = self.fallback
		if fallback then
			local cached = self:readRaw(fallback.dir .. '/' .. path)
			if cached and self:verify(cached, fallback.manifest.files[path]) then
				return cached, 'cache'
			end
		end
		return nil, path .. ' is not in your local folder'
	end
	local entry = active.manifest.files[path]
	if not entry then
		return nil, path .. ' is not listed in manifest ' .. active.version
	end
	local text = self:readRaw(active.dir .. '/' .. path)
	if text and self:verify(text, entry) then
		return text, active.mode
	end
	if active.mode == 'github' then
		local body = self:fetch(path, entry)
		if body and self:writeVerified(active.dir .. '/' .. path, body) then
			return body, 'github'
		end
	end
	return nil, path .. ' is missing or damaged in the saved copy'
end

function Loader:compile(path, chunk)
	local text, source = self:read(path)
	if not text then
		return nil, source
	end
	local fn, err = self.loadSource(text, chunk or path)
	if not fn then
		return nil, 'syntax error in ' .. path .. '\n' .. self:describeSyntaxError(text, err)
	end
	return fn, source
end

function Loader:run(path, chunk, ...)
	local fn, err = self:compile(path, chunk)
	if not fn then
		error(err, 0)
	end
	return fn(...)
end

local NIL = {}

function Loader:require(path, chunk)
	local cached = self.moduleCache[path]
	if cached ~= nil then
		if cached == NIL then
			return nil
		end
		return cached
	end
	local value = self:run(path, chunk)
	self.moduleCache[path] = value == nil and NIL or value
	return value
end

function Loader:asset(relative)
	local active = self.active
	local target = self.root .. '/' .. relative
	local entry = active and active.manifest.files[relative]
	local existing = self:readRaw(target)
	if existing and (not entry or self:verify(existing, entry)) then
		return target
	end
	if
		not entry
		or not self.http
		or ((active.mode == 'installed' or (active.mode == 'local' and self.source == 'local')) and not self.remoteAssets)
	then
		return nil, relative .. ' is not available'
	end
	local body, err = self:fetch(relative, entry)
	if not body then
		return nil, err
	end
	local ok, writeError = self:writeVerified(target, body)
	if not ok then
		return nil, writeError
	end
	return target
end

function Loader:describe()
	local active = self.active
	if not active then
		return 'not prepared'
	end
	return string.format('%s %s', active.mode, active.version)
end

return Loader
