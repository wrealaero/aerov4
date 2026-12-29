local Profiles = {}

local PROFILE_FOLDER = 'aerov4/profiles'

local function normalize(path)
	return (path:gsub('\\', '/'))
end

function Profiles.migratePlaceProfiles(loader, oldId, newId)
	if oldId == newId then
		return 0
	end
	local fs = loader.fs
	if not fs.list then
		return 0
	end
	local copied = 0
	local suffix = oldId .. '.txt'
	for _, folder in { PROFILE_FOLDER } do
		if fs.isFolder(folder) then
			local ok, entries = pcall(fs.list, folder)
			if ok then
				for _, entry in entries do
					local name = normalize(entry)
					if name:sub(-#suffix) == suffix then
						local target = name:sub(1, -#suffix - 1) .. newId .. '.txt'
						if not fs.exists(target) then
							local text = loader:readRaw(name)
							if text and loader:writeVerified(target, text) then
								copied += 1
							end
						end
					end
				end
			end
		end
	end
	return copied
end

local OLD_SKIP = {
	['commit.txt'] = true,
	['latest.txt'] = true,
	['v5config.json'] = true,
}

function Profiles.importOld(loader, oldRoot)
	local fs = loader.fs
	local result = { found = false, copied = 0, existing = 0, failed = 0 }
	local folder = oldRoot .. '/profiles'
	if not fs.list or not fs.isFolder(folder) then
		return result
	end
	result.found = true
	local ok, entries = pcall(fs.list, folder)
	if not ok then
		result.failed += 1
		return result
	end
	local function copy(source, target)
		if fs.exists(target) then
			result.existing += 1
			return
		end
		local text = loader:readRaw(source)
		if text and loader:writeVerified(target, text) then
			result.copied += 1
		else
			result.failed += 1
		end
	end
	loader:ensureFolder(PROFILE_FOLDER)
	for _, entry in entries do
		local path = normalize(entry)
		local name = path:match('([^/]+)$')
		if name and not OLD_SKIP[name] and not name:match('%.tmp$') and not fs.isFolder(path) then
			copy(path, PROFILE_FOLDER .. '/' .. name)
		end
	end
	if fs.exists(oldRoot .. '/kitskinchoice.json') then
		copy(oldRoot .. '/kitskinchoice.json', 'aerov4/kitskinchoice.json')
	end
	return result
end

return Profiles
