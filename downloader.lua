local arguments = ...
if type(arguments) ~= 'table' then
	arguments = {}
end

local REPO = 'wrealaero/aerov4'
local DEFAULT_REF = 'main'
local DEFAULT_SAFE_MODE = true
local ACCEPTED_CHANNELS = { 'v5', 'release-candidate' }
local ACCEPTED_MAJOR = 5
local ROOT = 'aerov4'
local CONFIG_PATH = ROOT .. '/profiles/v5config.json'
local BOOT_DIR = ROOT .. '/cache/boot'
local BOOT_FILES = { 'core/compat.lua', 'core/diagnostics.lua', 'core/loader.lua' }

arguments = table.clone(arguments)
local updateRequested = arguments.Update == true
arguments.Update = nil
if arguments.SafeMode == nil then
	arguments.SafeMode = DEFAULT_SAFE_MODE
end

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local environment = getgenv()
local httpService = game:GetService('HttpService')

for _, name in { 'readfile', 'writefile', 'isfile', 'isfolder', 'makefolder', 'loadstring' } do
	if type(environment[name]) ~= 'function' then
		warn('[aerov4] this executor cannot run aerov4, missing ' .. name)
		return nil
	end
end

local function ensureFolder(path)
	local built
	for part in path:gmatch('[^/]+') do
		built = built and (built .. '/' .. part) or part
		if not isfolder(built) then
			makefolder(built)
		end
	end
end

local function readText(path)
	if not isfile(path) then
		return nil
	end
	local ok, text = pcall(readfile, path)
	if ok and type(text) == 'string' and text ~= '' then
		return text
	end
	return nil
end

local function encodeJson(value)
	return httpService:JSONEncode(value)
end

local function decodeJson(text)
	return httpService:JSONDecode(text)
end

local function readConfig()
	local config = { source = 'auto', repo = REPO, ref = DEFAULT_REF }
	local text = readText(CONFIG_PATH)
	if text then
		local ok, decoded = pcall(decodeJson, text)
		if ok and type(decoded) == 'table' and type(decoded.data) == 'table' then
			for _, key in { 'source', 'repo', 'ref' } do
				if type(decoded.data[key]) == 'string' then
					config[key] = decoded.data[key]
				end
			end
		end
	end
	if type(environment.AeroRef) == 'string' and environment.AeroRef ~= '' then
		config.ref = environment.AeroRef
	end
	if shared.VapeDeveloper or environment.AeroDevLocal then
		config.source = 'local'
	end
	return config
end

local function resolveGameKey(gameId, placeId)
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

ensureFolder(ROOT .. '/profiles')
ensureFolder(BOOT_DIR .. '/core')

local config = readConfig()

local function rawUrl(path)
	local encoded = path:gsub('[^%w%-%._~/]', function(char)
		return string.format('%%%02X', char:byte())
	end)
	return 'https://raw.githubusercontent.com/' .. config.repo .. '/' .. config.ref .. '/' .. encoded
end

local function download(path)
	for attempt = 1, 2 do
		local ok, body = pcall(game.HttpGet, game, rawUrl(path), true)
		if ok and type(body) == 'string' and body ~= '' and body ~= '404: Not Found' then
			return body
		end
		if attempt == 1 then
			task.wait(0.5)
		end
	end
	return nil
end

local function compiles(text, path)
	return loadstring(text, path) ~= nil
end

local function fetchBoot(path, cachePath)
	local body = download(path)
	if body and compiles(body, path) then
		pcall(writefile, cachePath, body)
		if readText(cachePath) == body then
			return body
		end
	end
	return nil
end

local function bootSource(path)
	local cachePath = BOOT_DIR .. '/' .. path
	local source = config.source
	if source == 'local' then
		return readText(ROOT .. '/' .. path) or readText(cachePath)
	end
	if source == 'cache' then
		return readText(cachePath)
	end
	if source == 'github' then
		return fetchBoot(path, cachePath) or readText(cachePath)
	end
	local installed = readText(ROOT .. '/' .. path)
	if installed and compiles(installed, path) then
		return installed
	end
	local saved = readText(cachePath)
	if saved and compiles(saved, path) then
		return saved
	end
	return fetchBoot(path, cachePath)
end

local function loadBoot()
	local loaded = {}
	for _, path in BOOT_FILES do
		local text = bootSource(path)
		if not text then
			return nil, 'could not get ' .. path
		end
		local fn, err = loadstring(text, path)
		if not fn then
			return nil, 'syntax error in ' .. path .. ': ' .. tostring(err)
		end
		loaded[path] = { fn = fn, text = text }
	end
	return {
		Compat = loaded['core/compat.lua'].fn(),
		Diagnostics = loaded['core/diagnostics.lua'].fn(),
		Loader = loaded['core/loader.lua'].fn(),
		texts = loaded,
	}
end

local boot, bootError = loadBoot()
if not boot then
	warn('[aerov4] ' .. bootError .. ', check your internet and try again')
	return nil
end

local compat = boot.Compat.detect(environment, game)
if compat.tier == 'unsupported' then
	warn('[aerov4] ' .. boot.Compat.describe(compat))
	return nil
end

local diagnostics = boot.Diagnostics.new({
	sink = function(entry)
		warn('[aerov4] ' .. entry.phase .. ' ' .. entry.module .. ': ' .. entry.message)
	end,
})

local loader = boot.Loader.new({
	compat = compat,
	json = { encode = encodeJson, decode = decodeJson },
	diagnostics = diagnostics,
	config = {
		source = config.source,
		repo = config.repo,
		ref = config.ref,
		root = ROOT,
		channels = ACCEPTED_CHANNELS,
		major = ACCEPTED_MAJOR,
	},
	wall = os.time,
})

local gameKey = resolveGameKey(game.GameId, game.PlaceId)
local groups = { 'core', 'gui', 'universal', 'game.' .. tostring(gameKey) }
local prepareStarted = os.clock()
local prepared, prepareError = loader:prepare(groups, { update = updateRequested })
loader.prepareSeconds = os.clock() - prepareStarted
if updateRequested and loader.updateResult then
	warn('[aerov4] ' .. loader.updateResult.message)
end
if not prepared then
	warn('[aerov4] ' .. tostring(prepareError))
	return nil
end

if loader.updateResult and loader.updateResult.status == 'updated' then
	local fresh = readText(ROOT .. '/downloader.lua')
	local restart = fresh and loadstring(fresh, 'loader')
	if restart then
		return restart(arguments)
	end
	warn('[aerov4] updated, run the script again to start the new version')
	return nil
end

local manifest = loader.active.manifest
if loader.active.mode == 'installed' then
	for path, held in boot.texts do
		local entry = manifest.files[path]
		if entry and loader:verify(held.text, entry) then
			local cachePath = BOOT_DIR .. '/' .. path
			if readText(cachePath) ~= held.text then
				pcall(writefile, cachePath, held.text)
			end
		end
	end
elseif loader.active.mode ~= 'local' then
	for path, held in boot.texts do
		local entry = manifest.files[path]
		if entry and not loader:verify(held.text, entry) then
			warn('[aerov4] ' .. path .. ' does not match version ' .. loader.active.version .. ', run the script again')
			pcall(delfile, BOOT_DIR .. '/' .. path)
			return nil
		end
	end
end

return loader:run('main.lua', 'main', {
	args = arguments,
	loader = loader,
	compat = compat,
	boot = boot,
	config = config,
	loaderUrl = rawUrl('downloader.lua'),
	json = { encode = encodeJson, decode = decodeJson },
})
