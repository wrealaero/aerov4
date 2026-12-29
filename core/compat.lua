local Compat = {}

local ESSENTIAL = {
	'loadstring',
	'readfile',
	'writefile',
	'isfile',
	'isfolder',
	'makefolder',
}

local OPTIONAL = {
	'listfiles',
	'delfile',
	'appendfile',
	'getcustomasset',
	'cloneref',
	'queue_on_teleport',
	'clear_teleport_queue',
	'hookfunction',
	'identifyexecutor',
	'setthreadidentity',
}

local ALIASES = {
	getcustomasset = { 'getcustomasset', 'getsynasset' },
	clear_teleport_queue = { 'clear_teleport_queue', 'clearteleportqueue' },
	queue_on_teleport = {
		'queue_on_teleport',
		'queueonteleport',
		'syn_queue_on_teleport',
		'syn.queue_on_teleport',
		'fluxus.queue_on_teleport',
	},
}

local PROBE_FOLDER = 'aerov4'
local PROBE_FILE = 'aerov4/.probe'

local function lookup(env, name)
	local names = ALIASES[name] or { name }
	for _, candidate in names do
		local value = env[candidate]
		if value == nil and candidate:find('.', 1, true) then
			local owner, field = candidate:match('^(.-)%.(.+)$')
			local container = env[owner]
			value = type(container) == 'table' and container[field] or nil
		end
		if type(value) == 'function' then
			return value, candidate
		end
	end
	return nil, nil
end

local function findHttp(env, gameObject)
	if gameObject then
		local ok, method = pcall(function()
			return gameObject.HttpGet
		end)
		if ok and type(method) == 'function' then
			return function(url)
				return gameObject:HttpGet(url, true)
			end, 'HttpGet'
		end
	end
	local requestFunction = env.request or env.http_request
	if not requestFunction and type(env.syn) == 'table' then
		requestFunction = env.syn.request
	end
	if type(requestFunction) == 'function' then
		return function(url)
			local response = requestFunction({ Url = url, Method = 'GET' })
			if type(response) ~= 'table' then
				error('no response table')
			end
			if response.StatusCode ~= 200 then
				error('http ' .. tostring(response.StatusCode))
			end
			return response.Body
		end,
			'request'
	end
	return nil, nil
end

local function probeFileSystem(adapter)
	local ok, err = pcall(function()
		if not adapter.isFolder(PROBE_FOLDER) then
			adapter.makeFolder(PROBE_FOLDER)
		end
		adapter.write(PROBE_FILE, 'probe')
		if adapter.read(PROBE_FILE) ~= 'probe' then
			error('read back mismatch')
		end
	end)
	return ok, err
end

function Compat.detect(env, gameObject)
	env = env or getfenv(0)
	local functions = {}
	local missing = {}
	local degraded = {}
	local names = {}
	for _, name in ESSENTIAL do
		local fn, used = lookup(env, name)
		functions[name] = fn
		names[name] = used
		if not fn then
			missing[#missing + 1] = name
		end
	end
	for _, name in OPTIONAL do
		local fn, used = lookup(env, name)
		functions[name] = fn
		names[name] = used
		if not fn then
			degraded[#degraded + 1] = name
		end
	end
	local http, httpName = findHttp(env, gameObject)
	functions.http = http
	names.http = httpName

	local identity = 'unknown'
	if functions.identifyexecutor then
		local ok, value = pcall(functions.identifyexecutor)
		if ok and value then
			identity = tostring(value)
		end
	end

	local adapter = {}
	adapter.read = functions.readfile
	adapter.write = functions.writefile
	adapter.exists = functions.isfile
	adapter.isFolder = functions.isfolder
	adapter.makeFolder = functions.makefolder
	adapter.list = functions.listfiles
	adapter.delete = functions.delfile
	adapter.append = functions.appendfile

	local fsUsable = #missing == 0
	local fsError
	if fsUsable then
		fsUsable, fsError = probeFileSystem(adapter)
		if not fsUsable then
			missing[#missing + 1] = 'filesystem (' .. tostring(fsError) .. ')'
		end
	end

	if not http then
		degraded[#degraded + 1] = 'http'
	end

	local tier
	if #missing > 0 then
		tier = 'unsupported'
	elseif #degraded > 0 then
		tier = 'partial'
	else
		tier = 'full'
	end

	return {
		tier = tier,
		executor = identity,
		missing = missing,
		degraded = degraded,
		names = names,
		functions = functions,
		fs = adapter,
		http = http,
		canPersistTeleport = functions.queue_on_teleport ~= nil,
		canClearTeleportQueue = functions.clear_teleport_queue ~= nil,
		canDeleteFiles = functions.delfile ~= nil,
		canListFiles = functions.listfiles ~= nil,
		cloneref = functions.cloneref or function(object)
			return object
		end,
	}
end

function Compat.applyQuirks(report, environment)
	local executor = report.executor
	if executor == 'Wave' or executor == 'Seliware' or executor == 'Volt' then
		environment.setthreadidentity = nil
	end
	if executor == 'Madium' or executor == 'Medium' then
		local realGetCustomAsset = report.functions.getcustomasset
		if realGetCustomAsset then
			environment.getcustomasset = function(path, ...)
				local extra = { ... }
				local function attempt()
					if not report.fs.exists(path) then
						return nil
					end
					local ok, result = pcall(function()
						return realGetCustomAsset(path, table.unpack(extra))
					end)
					if ok and result and result ~= '' then
						return result
					end
					return nil
				end
				local result = attempt()
				if result then
					return result
				end
				for _ = 1, 60 do
					task.wait(0.05)
					result = attempt()
					if result then
						return result
					end
				end
				return 'rbxassetid://0'
			end
		end
	end
end

function Compat.describe(report)
	local lines = {}
	lines[#lines + 1] = 'executor: ' .. report.executor .. ', support: ' .. report.tier
	if #report.missing > 0 then
		lines[#lines + 1] = 'cannot run, missing: ' .. table.concat(report.missing, ', ')
	end
	if #report.degraded > 0 then
		lines[#lines + 1] = 'some features are off, missing: ' .. table.concat(report.degraded, ', ')
	end
	return table.concat(lines, '\n')
end

function Compat.featureNote(report, feature)
	local notes = {
		teleportPersist = {
			available = report.canPersistTeleport,
			message = 'your executor cannot queue scripts for teleports, inject again after joining another server',
		},
		fileDelete = {
			available = report.canDeleteFiles,
			message = 'your executor cannot delete files, old cache files stay on disk',
		},
		cache = {
			available = report.canListFiles,
			message = 'your executor cannot list files, cache cleanup is limited',
		},
	}
	local note = notes[feature]
	if note and not note.available then
		return note.message
	end
	return nil
end

return Compat
