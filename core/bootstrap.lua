local Bootstrap = {}

Bootstrap.VERSION = '5.0.0-rc5'

local CONFIG_PATH = 'aerov4/profiles/v5config.json'
local CONFIG_VERSION = 1
local DEFAULT_CONFIG = {
	source = 'auto',
	repo = 'wrealaero/aerov4',
	ref = 'main',
	placeProfilesMigrated = false,
	oldProfilesImported = false,
}

local OLD_FOLDER = 'aerov4_old'

local ALWAYS_GROUPS = { 'core', 'gui', 'universal' }

local STAGE_RANK = { gui = 1, universal = 2, full = 3 }

function Bootstrap.stageOf(args)
	local stage = args and args.Stage
	if type(stage) == 'string' and STAGE_RANK[stage:lower()] then
		return stage:lower()
	end
	return 'full'
end

function Bootstrap.stageAllows(args, wanted)
	return STAGE_RANK[Bootstrap.stageOf(args)] >= STAGE_RANK[wanted]
end

function Bootstrap.teleportArguments(args, closet)
	local parts = {}
	if closet then
		parts[#parts + 1] = 'Closet=true'
	end
	if args and type(args.Stage) == 'string' and STAGE_RANK[args.Stage:lower()] then
		parts[#parts + 1] = string.format('Stage=%q', args.Stage:lower())
	end
	if args and type(args.SafeMode) == 'boolean' then
		parts[#parts + 1] = 'SafeMode=' .. tostring(args.SafeMode)
	end
	if #parts == 0 then
		return '()'
	end
	return '({' .. table.concat(parts, ',') .. '})'
end

function Bootstrap.resolveGameKey(gameId, placeId)
	if gameId == 2619619496 then
		if placeId == 6872265039 then
			return 6872265039
		end
		return 6872274481
	end
	if gameId == 10516888336 then
		return 10516888336
	end
	return placeId
end

function Bootstrap.groupsFor(gameKey)
	local groups = {}
	for _, group in ALWAYS_GROUPS do
		groups[#groups + 1] = group
	end
	groups[#groups + 1] = 'game.' .. tostring(gameKey)
	return groups
end

local function newRecord()
	return { steps = {}, failures = {} }
end

local function runStep(record, core, name, essential, callback)
	local began = core.clock()
	local ok, result = core.diagnostics:guard('startup', name, callback)
	local took = core.clock() - began
	record.steps[#record.steps + 1] = { name = name, ok = ok, seconds = took }
	if core.runlog then
		core.runlog:note('step', string.format('%s %s in %.1f ms', name, ok and 'ok' or 'FAILED', took * 1000))
	end
	if core.perf then
		core.perf:step(name, took, ok)
	end
	if not ok then
		record.failures[#record.failures + 1] = { name = name, error = tostring(result), essential = essential }
		return false, result
	end
	return true, result
end

local function unloadPrevious(host)
	local previous = host.genv.AeroV5
	if previous and type(previous.unload) == 'function' then
		pcall(previous.unload)
	end
	host.genv.AeroV5 = nil
	local legacy = host.shared.vape
	if legacy then
		if type(legacy.Uninject) == 'function' then
			pcall(function()
				legacy:Uninject()
			end)
		end
		host.shared.vape = nil
	end
end

local function loadSettings(core, host)
	local Settings = core.modules.Settings
	local settings = Settings.new({
		fs = core.compat.fs,
		json = host.json,
		diagnostics = core.diagnostics,
		path = CONFIG_PATH,
		version = CONFIG_VERSION,
		defaults = DEFAULT_CONFIG,
		migrations = {},
		clock = core.clock,
	})
	local legacy
	if not core.compat.fs.exists(CONFIG_PATH) then
		legacy = {}
	end
	local _, info = settings:load(legacy)
	if info.locked then
		core.loader:notice('your saved settings were made by a newer version and will not be changed')
	end
	return settings
end

local function buildTeleportScript(core, host)
	if host.shared.VapeIndependent then
		return nil
	end
	local args = Bootstrap.teleportArguments(host.args, host.genv.Closet)
	local parts = {
		"if isfile and isfile('aerov4/profiles/autoreinject.txt') and readfile('aerov4/profiles/autoreinject.txt') == 'off' then return end",
	}
	if host.shared.VapeCustomProfile then
		parts[#parts + 1] = 'shared.VapeCustomProfile = ' .. string.format('%q', host.shared.VapeCustomProfile)
	end
	if host.shared.VapeDeveloper then
		parts[#parts + 1] = 'shared.VapeDeveloper = true'
	end
	if type(host.genv.AeroRef) == 'string' and host.genv.AeroRef ~= '' then
		parts[#parts + 1] = 'getgenv().AeroRef = ' .. string.format('%q', host.genv.AeroRef)
	end
	if host.genv.AeroDevLocal then
		parts[#parts + 1] = 'getgenv().AeroDevLocal = true'
	end
	if core.compat.executor == 'Potassium' then
		parts[#parts + 1] = 'task.wait(12)'
	end
	parts[#parts + 1] = 'shared.vapereload = true'
	parts[#parts + 1] = 'local aeroArgs = ' .. (args == '()' and 'nil' or args:sub(2, -2))
	parts[#parts + 1] = "local aeroLocal = isfile and isfile('aerov4/downloader.lua') and readfile('aerov4/downloader.lua')"
	parts[#parts + 1] = "if aeroLocal then loadstring(aeroLocal, 'loader')(aeroArgs) else loadstring(game:HttpGet("
		.. string.format('%q', host.loaderUrl)
		.. ', true), "loader")(aeroArgs) end'
	return table.concat(parts, '\n')
end

local TELEPORT_PATH = 'aerov4/reports/teleport.txt'

local function teleportRecorder(core, host)
	local fs = core.compat.fs
	local lines = {}
	local previous
	if fs and fs.exists and fs.read then
		local okRead, text = pcall(function()
			return fs.exists(TELEPORT_PATH) and fs.read(TELEPORT_PATH) or nil
		end)
		if okRead and type(text) == 'string' then
			previous = text
		end
	end
	if previous and core.runlog then
		local queuedAt = previous:match('queued at ([^\n]+)')
		if queuedAt then
			if host.shared.vapereload then
				core.runlog:note('teleport', 'this start came from a queued script, the last queue was ' .. queuedAt)
			else
				core.runlog:note(
					'teleport',
					'this was a normal injection, the last queue (' .. queuedAt .. ') did not start anything or was dropped by the executor'
				)
			end
		end
	end
	return function(text)
		local stamp = string.format(
			'%s place %s job %s',
			os.date('!%H:%M:%S', (host.wall or os.time)()),
			tostring(host.game.PlaceId),
			tostring(host.game.JobId)
		)
		if core.runlog then
			core.runlog:note('teleport', text)
		end
		lines[#lines + 1] = text
		if #lines > 12 then
			table.remove(lines, 1)
		end
		local body = {
			'aerov4 teleport record',
			'executor ' .. tostring(core.compat.executor),
			'queue function ' .. tostring(core.compat.names and core.compat.names.queue_on_teleport),
		}
		if text:find('queued the start script', 1, true) then
			body[#body + 1] = 'queued at ' .. stamp
		end
		for _, line in lines do
			body[#body + 1] = line
		end
		if fs and fs.write then
			pcall(function()
				if fs.exists and previous and not text:find('queued the start script', 1, true) then
					local keep = previous:match('queued at ([^\n]+)')
					if keep then
						table.insert(body, 4, 'queued at ' .. keep)
					end
				end
				fs.write(TELEPORT_PATH, table.concat(body, '\n'))
			end)
		end
	end
end

local function makeTeleport(core, host)
	return core.modules.Teleport.new({
		compat = core.compat,
		diagnostics = core.diagnostics,
		buildScript = function()
			return buildTeleportScript(core, host)
		end,
		save = function()
			local vape = host.shared.vape
			if vape and type(vape.Save) == 'function' and vape.Loaded ~= nil then
				vape:Save()
			end
			core.settings:flush(true)
		end,
		notify = function(message)
			local vape = host.shared.vape
			if vape and type(vape.CreateNotification) == 'function' then
				pcall(function()
					vape:CreateNotification('aerov4', message, 8, 'alert')
				end)
				return true
			end
			return false
		end,
		onEvent = teleportRecorder(core, host),
	})
end

local function armTeleport(core, host)
	if core.teleport then
		core.teleport:announce()
		return
	end
	core.teleport = makeTeleport(core, host)
	core.teleport:arm(host.players.LocalPlayer, core.scope)
end

local function applyCloset(core, host)
	local hook = core.compat.functions.hookfunction
	if not host.genv.Closet or not hook then
		return
	end
	local logService = core.compat.cloneref(host.game:GetService('LogService'))
	local originals = {}
	for _, name in { 'print', 'warn', 'error', 'info' } do
		if typeof(host.genv[name]) == 'function' then
			originals[name] = hook(host.genv[name], function() end)
		end
	end
	pcall(function()
		logService:ClearOutput()
	end)
	local connection = logService.MessageOut:Connect(function()
		logService:ClearOutput()
	end)
	core.scope:add(connection)
	core.scope:add(function()
		for name, original in originals do
			pcall(hook, host.genv[name], original)
		end
	end)
end

local function finishLoading(core, host, vape)
	vape.Init = nil
	if not vape.Load then
		return
	end
	vape:Load()
	core.scheduler:every('autosave', 10, function()
		if vape.Loaded == nil then
			return
		end
		pcall(vape.Save, vape)
		core.settings:flush()
	end, core.scope, 3)
	armTeleport(core, host)
end

local function applyCloset(core, host)
	local hook = core.compat.functions.hookfunction
	if not host.genv.Closet or not hook then
		return
	end
	local logService = core.compat.cloneref(host.game:GetService('LogService'))
	local originals = {}
	for _, name in { 'print', 'warn', 'error', 'info' } do
		if typeof(host.genv[name]) == 'function' then
			originals[name] = hook(host.genv[name], function() end)
		end
	end
	pcall(function()
		logService:ClearOutput()
	end)
	local connection = logService.MessageOut:Connect(function()
		logService:ClearOutput()
	end)
	core.scope:add(connection)
	core.scope:add(function()
		for name, original in originals do
			pcall(hook, host.genv[name], original)
		end
	end)
end

local function finishLoading(core, host, vape)
	vape.Init = nil
	if not vape.Load then
		return
	end
	vape:Load()
	core.scheduler:every('autosave', 10, function()
		if vape.Loaded == nil then
			return
		end
		pcall(vape.Save, vape)
		core.settings:flush()
	end, core.scope, 3)
	armTeleport(core, host)
	for _, text in core.loader.notices do
		pcall(function()
			vape:CreateNotification('aerov4', text, 8, 'alert')
		end)
	end
	if not host.shared.vapereload and vape.Categories then
		local ok, enabled = pcall(function()
			return vape.Categories.Main.Options['GUI bind indicator'].Enabled
		end)
		if ok and enabled then
			local hint = vape.VapeButton and 'Press the button in the top right to open GUI'
				or 'Press ' .. table.concat(vape.Keybind, ' + '):upper() .. ' to open GUI'
			vape:CreateNotification('[aerov4] Finished Loading', 'wsg ' .. tostring(host.shared.aerov4User) .. ' ' .. hint, 5)
		end
	end
end

function Bootstrap.headerLines(core, host)
	local compat = core.compat
	local active = core.loader and core.loader.active
	local lines = {
		'aerov4 session log',
		'version ' .. core.version,
		'started ' .. os.date('!%Y-%m-%d %H:%M:%S', (host.wall or os.time)()) .. ' UTC',
		'executor ' .. tostring(compat.executor) .. ', capability tier ' .. tostring(compat.tier),
		'missing functions: ' .. (#compat.missing > 0 and table.concat(compat.missing, ', ') or 'none'),
		'degraded functions: ' .. (#compat.degraded > 0 and table.concat(compat.degraded, ', ') or 'none'),
		'files from ' .. tostring(active and active.mode or 'unknown') .. ' version ' .. tostring(active and active.version or 'unknown'),
		string.format('file check took %.2f s', core.loader and core.loader.prepareSeconds or 0),
		'local changes: ' .. tostring(active and active.edited and #active.edited or 0) .. ' edited, ' .. tostring(
			active and active.repaired and #active.repaired or 0
		) .. ' repaired from the saved copy',
		'game id ' .. tostring(host.game.GameId) .. ', place id ' .. tostring(host.game.PlaceId) .. ', profile key ' .. tostring(
			core.gameKey
		),
		'stage ' .. Bootstrap.stageOf(core.args) .. ', safe mode ' .. tostring(core.args.SafeMode == true),
		'started by ' .. (host.shared.vapereload and 'the teleport queue or a reload' or 'a normal injection'),
	}
	return lines
end

function Bootstrap.summarize(core, host)
	local log = core.runlog
	if not log then
		return
	end
	local report = core.registry:report()
	local order = {}
	for status in report.counts do
		order[#order + 1] = status
	end
	table.sort(order)
	local parts = {}
	for _, status in order do
		parts[#parts + 1] = status .. ' ' .. tostring(report.counts[status])
	end
	log:note('modules', #report.rows == 0 and 'none registered' or table.concat(parts, ', '))
	local listed = 0
	for _, row in report.rows do
		if row.status ~= 'running' and listed < 80 then
			listed += 1
			log:note('module', row.id .. ' ' .. tostring(row.status) .. (row.reason and (' (' .. tostring(row.reason) .. ')') or ''))
		end
	end
	for _, entry in core.perf:slowestModules(8) do
		log:note('slow init', string.format('%s %.1f ms%s', entry.id, entry.seconds * 1000, entry.ok and '' or ' FAILED'))
	end
	local startup = core.perf:snapshot()
	log:note('startup', string.format('%.3f s total, lua memory samples %d', startup.startupSeconds, #startup.memory))
	log:note('session', host.shared.vape and 'interface ready' or 'interface missing')
	log:flush(true)
end

local PERF_PATH = 'aerov4/reports/perf.txt'

local function writePerfReport(core)
	local fs = core.compat.fs
	if not fs or not fs.write then
		return
	end
	local ok, err = pcall(function()
		core.runlog:ensureFolder()
		local text = core.perf:report()
		fs.write(PERF_PATH, text)
		if fs.read then
			local readOk, back = pcall(fs.read, PERF_PATH)
			if not readOk or type(back) ~= 'string' or #back ~= #text then
				error('the file could not be read back after writing ' .. PERF_PATH)
			end
		end
	end)
	if not ok then
		core.diagnostics:report('perf', 'report', tostring(err))
	end
end

function Bootstrap.run(host)
	local record = newRecord()
	local modules = host.modules
	local Compat = modules.Compat
	local Diagnostics = modules.Diagnostics
	local Scope = modules.Scope
	local Scheduler = modules.Scheduler
	local Registry = modules.Registry

	local core
	local diagnostics = Diagnostics.new({
		clock = host.clock,
		sink = function(entry)
			if host.sink then
				host.sink(entry)
			end
			if core and core.runlog then
				core.runlog:error(entry)
			end
		end,
	})
	core = {
		version = Bootstrap.VERSION,
		clock = host.clock,
		diagnostics = diagnostics,
		modules = modules,
		record = record,
		args = host.args or {},
		ready = false,
	}

	local ok = runStep(record, core, 'environment', true, function()
		host.waitForGame()
		if not host.players.LocalPlayer then
			error('local player is not available')
		end
	end)
	if not ok then
		return nil, record
	end

	ok = runStep(record, core, 'capabilities', true, function()
		core.compat = host.compat
		Compat.applyQuirks(core.compat, host.genv)
		if core.compat.tier == 'partial' then
			host.warn('[aerov4] ' .. Compat.describe(core.compat))
		end
	end)
	if not ok then
		return nil, record
	end

	runStep(record, core, 'lifecycle', true, function()
		unloadPrevious(host)
		core.scope = Scope.new('aerov4', diagnostics)
		Scope.tasks = host.task
		core.unload = function()
			if core.unloaded then
				return
			end
			core.unloaded = true
			if core.registry then
				core.registry:stopAll()
			end
			local vape = host.shared.vape
			if vape and type(vape.Uninject) == 'function' then
				pcall(function()
					vape:Uninject()
				end)
			end
			if core.telemetry then
				core.telemetry:flush(true)
			end
			if core.runlog then
				core.runlog:note('session', 'unloaded')
				core.runlog:flush(true)
			end
			if core.settings then
				core.settings:flush(true)
			end
			core.scope:destroy()
			if host.genv.AeroV5 == core.handle then
				host.genv.AeroV5 = nil
			end
			if host.shared.AeroCore == core then
				host.shared.AeroCore = nil
			end
		end
		core.handle = { version = core.version, unload = core.unload, core = core }
		host.genv.AeroV5 = core.handle
		host.shared.AeroCore = core
	end)
	if not core.scope then
		return nil, record
	end

	ok = runStep(record, core, 'infrastructure', true, function()
		core.loader = host.loader
		core.settings = loadSettings(core, host)
		core.scheduler = Scheduler.new({ signal = host.runService.Heartbeat, diagnostics = diagnostics, clock = host.clock })
		core.scheduler:start(core.scope)
		core.perf = modules.Perf.new({
			clock = host.clock,
			scheduler = core.scheduler,
			memory = function()
				return collectgarbage('count')
			end,
		})
		for _, earlier in record.steps do
			core.perf:step(earlier.name, earlier.seconds, earlier.ok)
		end
		core.perf:sample('infrastructure')
		core.gameKey = Bootstrap.resolveGameKey(host.game.GameId, host.game.PlaceId)
		core.runlog = modules.RunLog.new({
			fs = core.compat.fs,
			clock = host.clock,
			wall = host.wall,
		})
		core.runlog:setHeader(Bootstrap.headerLines(core, host))
		for _, earlier in record.steps do
			core.runlog:note(
				'step',
				string.format('%s %s in %.1f ms', earlier.name, earlier.ok and 'ok' or 'FAILED', earlier.seconds * 1000)
			)
		end
		for _, entry in diagnostics:entries() do
			core.runlog:error(entry)
		end
		core.runlog:flush(true)
		core.scheduler:every('runlog', 5, function()
			core.runlog:flush()
			if core.runlog.lastError then
				diagnostics:report('runlog', 'write', core.runlog.lastError)
			end
		end, core.scope, 3)
		core.registry = Registry.new({ diagnostics = diagnostics, scope = core.scope })
		core.telemetry = modules.Telemetry.new({
			clock = host.clock,
			diagnostics = diagnostics,
			encode = host.json.encode,
			append = function(path, text)
				local fs = core.compat.fs
				if not fs.append then
					return false
				end
				if not fs.exists(path) then
					fs.write(path, '')
				end
				fs.append(path, text)
				return fs.exists(path)
			end,
		})
		core.scheduler:every('telemetry', 10, function()
			core.telemetry:flush()
		end, core.scope, 3)
	end)

	runStep(record, core, 'teleport', false, function()
		armTeleport(core, host)
	end)
	if not ok then
		host.warn('[aerov4] ' .. record.failures[#record.failures].error)
		core.unload()
		return nil, record
	end

	core.reload = host.reload

	core.sequence = function(indexPath, context)
		return modules.Sequence.run(core, host, indexPath, context)
	end

	runStep(record, core, 'profiles', false, function()
		if core.settings:get('oldProfilesImported') then
			return
		end
		local result = modules.Profiles.importOld(core.loader, OLD_FOLDER)
		if not result.found then
			return
		end
		core.profilesImported = result
		core.runlog:note(
			'profiles',
			string.format(
				'copied from %s: %d copied, %d already there, %d failed',
				OLD_FOLDER,
				result.copied,
				result.existing,
				result.failed
			)
		)
		if result.failed == 0 then
			core.settings:set('oldProfilesImported', true)
		end
	end)

	local vape
	ok = runStep(record, core, 'interface', true, function()
		vape = core.loader:run('guis/gui.lua', 'gui', core)
		if not vape or not vape.Load then
			error('the interface file did not return a usable object')
		end
		host.shared.vape = vape
		host.task.wait(0.1)
	end)
	if not ok then
		host.warn('[aerov4] ' .. record.failures[#record.failures].error)
		core.unload()
		return nil, record
	end

	runStep(record, core, 'closet', false, function()
		applyCloset(core, host)
	end)

	if host.shared.VapeIndependent then
		vape.Init = function()
			finishLoading(core, host, vape)
		end
		core.ready = true
		return core, record
	end

	runStep(record, core, 'universal', false, function()
		if not Bootstrap.stageAllows(core.args, 'universal') then
			core.runlog:note('stage', 'universal modules skipped by Stage=' .. Bootstrap.stageOf(core.args))
			return
		end
		core.loader:run('games/universal.lua', 'universal', core)
	end)

	runStep(record, core, 'game', false, function()
		if not Bootstrap.stageAllows(core.args, 'full') then
			core.runlog:note('stage', 'game modules skipped by Stage=' .. Bootstrap.stageOf(core.args))
			return
		end
		local path = 'games/' .. tostring(core.gameKey) .. '.lua'
		if core.loader.active.manifest.files[path] or core.loader.active.mode == 'local' then
			local source = core.loader:read(path)
			if source then
				core.loader:run(path, tostring(core.gameKey), core)
			end
		end
	end)

	runStep(record, core, 'optional', false, function()
		if not core.settings:get('placeProfilesMigrated') then
			local migrated = modules.Profiles.migratePlaceProfiles(core.loader, tostring(host.game.GameId), tostring(host.game.PlaceId))
			core.settings:set('placeProfilesMigrated', true)
			core.profilesMigrated = migrated
		end
	end)

	runStep(record, core, 'ready', true, function()
		finishLoading(core, host, vape)
		core.settings:flush(true)
		core.ready = true
	end)
	core.perf:sample('ready')
	Bootstrap.summarize(core, host)
	writePerfReport(core)
	core.scheduler:every('perf', 60, function()
		core.perf:sample('minute ' .. tostring(math.floor((core.clock() - core.perf.startedAt) / 60)))
		writePerfReport(core)
	end, core.scope, 3)
	return core, record
end

return Bootstrap
