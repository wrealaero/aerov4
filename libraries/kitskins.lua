local replicatedStorage = game:GetService('ReplicatedStorage')
local playersService = game:GetService('Players')
local httpService = game:GetService('HttpService')
local runService = game:GetService('RunService')
local assetService = game:GetService('AssetService')
local lplr = playersService.LocalPlayer
local pack = 'aerov4/libraries/kitskinsmesh.lua'
local extraPath = 'aerov4/kitskinsextra.json'
local watermark = '--This watermark is used to delete the file if its cached, remove it to make the file persist after vape updates.\n' -- genius move by me btw
local BODY = {
	'Head', 'UpperTorso', 'LowerTorso',
	'LeftUpperArm', 'LeftLowerArm', 'LeftHand',
	'RightUpperArm', 'RightLowerArm', 'RightHand',
	'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot',
	'RightUpperLeg', 'RightLowerLeg', 'RightFoot'
}
local lib = {}
local fresh = {
	bigman_spirit = true,
	chroma_gingerbreadman = true,
	queen_bee_frost_moth = true,
	santa_chroma = true,
	void_knight_ice = true,
	void_knight_pumpkin = true,
	chroma_yeti = true
}
local meshCache = {}
local decoded = {}
local packed
local extra
local applied = {token = 0, body = {}, hidden = {}, removed = {}, conns = {}}

local function skinMeta()
	return require(replicatedStorage.TS.games.bedwars['kit-skin']['bedwars-kit-skin-meta']).BedwarsKitSkinMeta
end

local function enumItem(enum, name, default)
	local ok, item = pcall(function()
		return enum[name]
	end)
	return ok and item or default
end

local function triple(c)
	return {c.R, c.G, c.B}
end

local function toColor(t)
	return Color3.new(t[1], t[2], t[3])
end

local function commitHash()
	local commit = 'main'
	pcall(function()
		local saved = readfile('aerov4/profiles/commit.txt')
		if #saved == 40 then commit = saved end
	end)
	return commit
end

local function loadpack()
	if packed then return packed end
	if not isfile(pack) then
		local ok, body = pcall(function()
			return game:HttpGet('https://raw.githubusercontent.com/wrealaero/aerov4/' .. commitHash() .. '/libraries/kitskinsmesh.lua', true)
		end)
		if ok and type(body) == 'string' and body:sub(1, 3) ~= '404' and #body > 1000 then
			pcall(writefile, pack, watermark .. body)
		end
	end
	if isfile(pack) then
		local ok, data = pcall(function()
			return loadstring(readfile(pack), 'kitskinsmesh')()
		end)
		if ok and type(data) == 'table' then
			packed = data
		end
	end
	packed = packed or {}
	return packed
end

local function loadextra()
	if extra then return extra end
	extra = {}
	if isfile(extraPath) then
		local ok, data = pcall(function()
			return httpService:JSONDecode(readfile(extraPath))
		end)
		if ok and type(data) == 'table' then
			extra = data
		end
	end
	return extra
end

function lib.currentKit(fallback)
	local raw = lplr:GetAttribute('PlayingAsKits')
	if type(raw) == 'string' and raw ~= '' and raw ~= 'none' then
		return raw:split(',')[1]
	end
	if type(fallback) == 'string' and fallback ~= '' then
		return fallback
	end
	return nil
end

function lib.list(kit)
	local meta = skinMeta()
	local have = loadpack()
	local more = loadextra()
	local filtered = next(have) ~= nil
	local out = {}
	local seen = {}
	for id, data in meta do
		if id ~= 'default' and data.kit == kit and (not filtered or have[id] or more[id] or fresh[id]) then
			local label = tostring(data.name or id):lower()
			local variant = data.variantOfSkin
			if variant and variant.variantName then
				label = label .. ' ' .. tostring(variant.variantName):lower()
			end
			local group = variant and variant.parentSkin or id
			local parent = meta[group]
			table.insert(out, {
				id = id,
				label = label,
				group = tostring(parent and parent.name or data.name or id):lower() .. group,
				order = variant and variant.variantValue or 0
			})
		end
	end
	table.sort(out, function(a, b)
		if a.group ~= b.group then return a.group < b.group end
		if a.order ~= b.order then return a.order < b.order end
		return a.id < b.id
	end)
	for _, entry in out do
		if seen[entry.label] then
			entry.label = entry.label .. ' ' .. entry.id
		end
		seen[entry.label] = true
	end
	return out
end

function lib.cached(id)
	if decoded[id] then return decoded[id] end
	local text = loadpack()[id]
	if text then
		local ok, data = pcall(function()
			return httpService:JSONDecode(text)
		end)
		if ok and type(data) == 'table' and type(data.parts) == 'table' then
			decoded[id] = data
			return data
		end
	end
	local more = loadextra()[id]
	if type(more) == 'table' and type(more.parts) == 'table' then
		decoded[id] = more
		return more
	end
	return nil
end

function lib.capture(model, id)
	local spec = {id = id, body = {}, parts = {}, decals = {}}
	for _, name in BODY do
		local part = model:FindFirstChild(name)
		if part and part:IsA('BasePart') then
			spec.body[name] = {triple(part.Color), part.Transparency}
		end
	end
	local cloth = model:FindFirstChild('3DClothing')
	if not cloth then return spec end
	local bodyOf = {}
	local welding = cloth:FindFirstChild('Welding')
	if welding then
		for _, weld in welding:GetChildren() do
			if weld:IsA('WeldConstraint') and weld.Part0 and weld.Part1 then
				local a, b = weld.Part0, weld.Part1
				if a.Parent == cloth and b.Parent == model then
					bodyOf[a] = b
				elseif b.Parent == cloth and a.Parent == model then
					bodyOf[b] = a
				end
			end
		end
	end
	local index = {}
	for _, inst in cloth:GetDescendants() do
		if inst:IsA('MeshPart') then
			local top = inst
			while top.Parent and top.Parent ~= cloth do
				top = top.Parent
			end
			local body = bodyOf[top]
			if body then
				table.insert(spec.parts, {
					mesh = inst.MeshId,
					tex = inst.TextureID,
					size = {inst.Size.X, inst.Size.Y, inst.Size.Z},
					color = triple(inst.Color),
					mat = inst.Material.Name,
					tr = inst.Transparency,
					refl = inst.Reflectance,
					to = body.Name,
					cf = {body.CFrame:ToObjectSpace(inst.CFrame):GetComponents()}
				})
				index[inst] = #spec.parts
			end
		end
	end
	for _, inst in cloth:GetDescendants() do
		if inst:IsA('Decal') and index[inst.Parent] then
			table.insert(spec.decals, {part = index[inst.Parent], tex = inst.Texture, face = inst.Face.Name, tr = inst.Transparency})
		end
	end
	return spec
end

function lib.fetch(kit, id)
	local spec = lib.cached(id)
	if spec then return spec end
	if not kit then return nil, 'no kit' end
	local client = require(replicatedStorage.TS.remotes).default.Client
	local ok, result = pcall(function()
		return client:Get('LockerKitSkinPreviewRequest'):CallServer({kit = kit, kitSkin = id})
	end)
	if not ok then
		return nil, 'request error ' .. tostring(result)
	end
	if not result then
		return nil, 'server said ' .. tostring(result) .. ' in place ' .. tostring(game.PlaceId)
	end
	local model
	local limit = os.clock() + 10
	repeat
		local gui = lplr:FindFirstChild('PlayerGui') and lplr.PlayerGui:FindFirstChild('LockerKitSkinPreview')
		local found = gui and gui:FindFirstChild('ReplicatedKitSkinPreview')
		if found and found:GetAttribute('KitSkin') == id then
			model = found
		else
			task.wait(0.1)
		end
	until model or os.clock() > limit
	if not model then
		pcall(function()
			client:Get('LockerKitSkinPreviewClear'):SendToServer()
		end)
		return nil, 'the preview never showed up'
	end
	local last = -1
	for _ = 1, 10 do
		local count = #model:GetDescendants()
		if count == last then break end
		last = count
		task.wait(0.3)
	end
	local captured = lib.capture(model, id)
	pcall(function()
		client:Get('LockerKitSkinPreviewClear'):SendToServer()
	end)
	if #captured.parts == 0 then
		local cloth = model:FindFirstChild('3DClothing')
		local welds = cloth and cloth:FindFirstChild('Welding')
		return nil, 'no clothing parts, descendants ' .. #model:GetDescendants() .. ' cloth ' .. tostring(cloth ~= nil) .. ' welds ' .. tostring(welds and #welds:GetChildren() or 0)
	end
	loadextra()[id] = captured
	decoded[id] = captured
	pcall(function()
		writefile(extraPath, httpService:JSONEncode(extra))
	end)
	return captured
end

function lib.cacheAll(kits, status)
	local meta = skinMeta()
	local filter
	if kits then
		filter = {}
		for _, kit in kits do
			filter[kit] = true
		end
	end
	local done, failed = 0, 0
	for id, data in meta do
		if id ~= 'default' and data.kit and (not filter or filter[data.kit]) and not lib.cached(id) then
			local spec, why = lib.fetch(data.kit, id)
			if spec then
				done += 1
			else
				failed += 1
			end
			if status then status(id, spec ~= nil, why) end
			task.wait(1.5)
		end
	end
	return done, failed
end

function lib.exportpack()
	local lines = {'return {'}
	local seen = {}
	for id, text in loadpack() do
		seen[id] = true
		lines[#lines + 1] = '["' .. id .. '"]=[===[' .. text .. ']===],'
	end
	for id, spec in loadextra() do
		if not seen[id] then
			lines[#lines + 1] = '["' .. id .. '"]=[===[' .. httpService:JSONEncode(spec) .. ']===],'
		end
	end
	lines[#lines + 1] = '}'
	writefile('aerov4/kitskinsmesh_export.lua', table.concat(lines, '\n'))
	return #lines - 2
end

local loading = {}

local function loadMesh(id)
	if meshCache[id] then return meshCache[id] end
	local started = loading[id]
	if started and os.clock() - started < 10 then
		while loading[id] == started and not meshCache[id] and os.clock() - started < 10 do
			task.wait()
		end
		if meshCache[id] then return meshCache[id] end
	end
	local stamp = os.clock()
	loading[id] = stamp
	local done = false
	task.spawn(function()
		local ok, part = pcall(function()
			return assetService:CreateMeshPartAsync(id)
		end)
		if not ok or not part then
			ok, part = pcall(function()
				return assetService:CreateMeshPartAsync(Content.fromUri(id))
			end)
		end
		if ok and part then
			meshCache[id] = part
		end
		done = true
	end)
	while not done and os.clock() - stamp < 10 do
		task.wait()
	end
	if loading[id] == stamp then
		loading[id] = nil
	end
	return meshCache[id]
end

local function loadAll(spec, onlyIf)
	local queue, seen = {}, {}
	for _, info in spec.parts do
		if not seen[info.mesh] and not meshCache[info.mesh] then
			seen[info.mesh] = true
			table.insert(queue, info.mesh)
		end
	end
	local workers = math.min(#queue, 6)
	local alive = workers
	local nextIndex = 0
	for _ = 1, workers do
		task.spawn(function()
			while true do
				nextIndex += 1
				local id = queue[nextIndex]
				if not id or (onlyIf and not onlyIf()) then break end
				loadMesh(id)
			end
			alive -= 1
		end)
	end
	local limit = os.clock() + 25
	while alive > 0 and os.clock() < limit do
		task.wait()
	end
end

function lib.preload(spec)
	task.spawn(loadAll, spec)
end

function lib.restore()
	applied.token += 1
	for _, conn in applied.conns do
		conn:Disconnect()
	end
	applied.conns = {}
	if applied.folder then
		pcall(function()
			applied.folder:Destroy()
		end)
		applied.folder = nil
	end
	for part, old in applied.body do
		if part.Parent then
			part.Color = old[1]
			part.Transparency = old[2]
		end
	end
	for inst, old in applied.hidden do
		if inst.Parent then
			inst.Transparency = old
		end
	end
	applied.body = {}
	applied.hidden = {}
	for inst, parent in applied.removed do
		if parent and parent.Parent then
			inst.Parent = parent
		end
	end
	applied.removed = {}
end

local function hideOwnSkin(char)
	local own = char:FindFirstChild('3DClothing')
	if own then
		for _, inst in own:GetDescendants() do
			if inst:IsA('BasePart') and applied.hidden[inst] == nil then
				applied.hidden[inst] = inst.Transparency
				inst.Transparency = 1
			end
		end
	end
	for _, child in char:GetChildren() do
		if child:IsA('Accessory') and child:GetAttribute('InvItem') == true and child:GetAttribute('ArmorSlot') == nil and child:GetAttribute('IsBackpack') == nil then
			continue
		end
		if child:IsA('Accessory') then
			for _, inst in child:GetDescendants() do
				if inst:IsA('BasePart') and applied.hidden[inst] == nil then
					applied.hidden[inst] = inst.Transparency
					inst.Transparency = 1
				end
			end
		elseif child:IsA('Shirt') or child:IsA('Pants') or child:IsA('ShirtGraphic') or child:IsA('CharacterMesh') then
			applied.removed[child] = char
			child.Parent = nil
		end
	end
end

function lib.apply(char, spec, report)
	lib.restore()
	local token = applied.token
	local folder = Instance.new('Folder')
	folder.Name = 'aerov4KitSkin'
	folder.Parent = char
	applied.folder = folder
	task.spawn(function()
		loadAll(spec, function()
			return applied.token == token
		end)
		local function missing()
			local seen, count = {}, 0
			for _, info in spec.parts do
				if not meshCache[info.mesh] and not seen[info.mesh] then
					seen[info.mesh] = true
					count += 1
				end
			end
			return count
		end
		for _ = 1, 3 do
			if applied.token ~= token or missing() == 0 then break end
			task.wait(0.6)
			loadAll(spec, function()
				return applied.token == token
			end)
		end
		if applied.token ~= token or not folder.Parent then return end
		local left = missing()
		if left > 0 then
			folder:Destroy()
			if report then
				report('skin meshes didnt load (' .. left .. ' missing), kept ur normal look')
			end
			return
		end
		hideOwnSkin(char)
		for name, data in spec.body do
			local part = char:FindFirstChild(name)
			if part and part:IsA('BasePart') and name ~= 'Head' and not applied.body[part] then
				applied.body[part] = {part.Color, part.Transparency}
				part.Color = toColor(data[1])
				part.Transparency = data[2]
			end
		end
		local head = char:FindFirstChild('Head')
		if head and head:IsA('BasePart') and not applied.body[head] then
			applied.body[head] = {head.Color, head.Transparency}
			head.Transparency = 0
			local bindName = 'aerov4KitHead' .. token
			runService:BindToRenderStep(bindName, Enum.RenderPriority.Last.Value, function()
				if head.Transparency ~= 0 then
					head.Transparency = 0
				end
			end)
			table.insert(applied.conns, {Disconnect = function()
				pcall(function()
					runService:UnbindFromRenderStep(bindName)
				end)
			end})
		end
		table.insert(applied.conns, char.ChildAdded:Connect(function()
			task.defer(function()
				if applied.token == token then
					hideOwnSkin(char)
				end
			end)
		end))
		local built = {}
		local count = 0
		for i, info in spec.parts do
			local base = meshCache[info.mesh]
			local part = base and base:Clone()
			local body = char:FindFirstChild(info.to)
			if part and body then
				part.Name = 'cloth'
				part.Size = Vector3.new(info.size[1], info.size[2], info.size[3])
				pcall(function()
					part.TextureID = info.tex
				end)
				part.Color = toColor(info.color)
				part.Material = enumItem(Enum.Material, info.mat, Enum.Material.Plastic)
				part.Transparency = info.tr
				part.Reflectance = info.refl or 0
				part.Anchored = false
				part.CanCollide = false
				part.CanTouch = false
				part.CanQuery = false
				part.Massless = true
				part.CFrame = body.CFrame * CFrame.new(table.unpack(info.cf))
				part.Parent = folder
				local weld = Instance.new('WeldConstraint')
				weld.Part0 = body
				weld.Part1 = part
				weld.Parent = part
				built[i] = part
				count += 1
				if count % 4 == 0 then
					task.wait()
					if applied.token ~= token or not folder.Parent then return end
				end
			end
		end
		hideOwnSkin(char)
		for _, info in spec.decals do
			local target = built[info.part]
			if target then
				local decal = Instance.new('Decal')
				decal.Texture = info.tex
				decal.Face = enumItem(Enum.NormalId, info.face, Enum.NormalId.Front)
				decal.Transparency = info.tr or 0
				decal.Parent = target
			end
		end
	end)
end

return lib
