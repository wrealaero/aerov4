local handoff = ...

if type(handoff) ~= 'table' or handoff.loader == nil then
	local text = isfile and isfile('aerov4/downloader.lua') and readfile('aerov4/downloader.lua')
	if not (text and text:find('BOOT_FILES', 1, true)) then
		local ok, body = pcall(game.HttpGet, game, 'https://raw.githubusercontent.com/wrealaero/aerov4/main/downloader.lua', true)
		text = ok and body ~= '404: Not Found' and body or nil
	end
	local start = text and loadstring(text, 'loader')
	if not start then
		warn(
			'[aerov4] could not get downloader.lua, check your internet and try again'
		)
		return nil
	end
	local forwarded = {}
	if type(handoff) == 'table' then
		for key, value in handoff do
			forwarded[key] = value
		end
	end
	return start(forwarded)
end

shared.aerov4User = shared.aerov4User or 'player'

local loader = handoff.loader
local boot = handoff.boot

local function load(path)
	return loader:require(path, path)
end

local modules = {
	Compat = boot.Compat,
	Diagnostics = boot.Diagnostics,
	Loader = boot.Loader,
	Scope = load('core/lifecycle.lua'),
	Scheduler = load('core/scheduler.lua'),
	Scan = load('core/scan.lua'),
	Loop = load('core/loop.lua'),
	Telemetry = load('core/telemetry.lua'),
	RunLog = load('core/runlog.lua'),
	Perf = load('core/perf.lua'),
	Settings = load('core/settings.lua'),
	Registry = load('core/registry.lua'),
	Sequence = load('core/sequence.lua'),
	Teleport = load('core/teleport.lua'),
	Profiles = load('core/profiles.lua'),
}
local Bootstrap = load('core/bootstrap.lua')

local function cloneService(name)
	return handoff.compat.cloneref(game:GetService(name))
end

local host = {
	modules = modules,
	compat = handoff.compat,
	loader = loader,
	env = getgenv(),
	genv = getgenv(),
	shared = shared,
	game = game,
	task = task,
	json = handoff.json,
	args = handoff.args,
	players = cloneService('Players'),
	runService = cloneService('RunService'),
	loaderUrl = handoff.loaderUrl,
	clock = os.clock,
	warn = warn,
	wall = os.time,
	waitForGame = function()
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
	end,
	reload = function()
		task.spawn(function()
			loader:run('main.lua', 'main', handoff)
		end)
	end,
	sink = function(entry)
		warn('[aerov4] ' .. entry.phase .. ' ' .. entry.module .. ': ' .. entry.message)
	end,
}

if handoff.args and handoff.args.Closet then
	getgenv().Closet = true
elseif getgenv().Closet == nil then
	getgenv().Closet = false
end

local core = Bootstrap.run(host)
if shared.VapeIndependent then
	return shared.vape
end
return core
