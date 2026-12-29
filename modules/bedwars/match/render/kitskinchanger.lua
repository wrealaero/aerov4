local ctx = ...
local httpService = ctx.httpService
local lplr = ctx.lplr
local notif = ctx.notif
local store = ctx.store
local vape = ctx.vape
local KitSkinChanger
local Skin
local skins
local ids = {}
local labelOf = {}
local kitNow
local oldAttr
local token = 0
local loading = false
local loopId = 0
local choices = {}
local choice_file = 'aerov4/kitskinchoice.json'

pcall(function()
	if isfile(choice_file) then
		choices = httpService:JSONDecode(readfile(choice_file))
	end
end)
if type(choices) ~= 'table' then
	choices = {}
end

local function saveChoices()
	local ok, err = pcall(function()
		writefile(choice_file, httpService:JSONEncode(choices))
	end)
	if not ok then
		ctx.core.diagnostics:report('KitSkinChanger', 'choices', err, 'write')
	end
	return ok
end

local function loadLibrary()
	local ok, lib = pcall(function()
		return ctx.core.loader:run('libraries/kitskins.lua', 'kitskins', ctx.core)
	end)
	if ok and type(lib) == 'table' then
		return lib
	end
	if not ok then
		ctx.core.diagnostics:report('kitskins', 'library', tostring(lib))
	end
	return nil
end

local function whatKit()
	return skins.currentKit(store.equippedKit)
end

local function setAttribute(char, id)
	if not oldAttr then
		oldAttr = { char = char, value = char:GetAttribute('KitSkin') }
	end
	char:SetAttribute('KitSkin', id)
end

local function clearAttribute()
	if oldAttr then
		if oldAttr.char and oldAttr.char.Parent then
			oldAttr.char:SetAttribute('KitSkin', oldAttr.value)
		end
		oldAttr = nil
	end
end

local function refresh()
	token += 1
	local mine = token
	skins.restore()
	clearAttribute()
	local id = ids[Skin.Value]
	if not id or not KitSkinChanger.Enabled then
		return
	end
	task.spawn(function()
		local spec, err = skins.fetch(kitNow, id)
		if mine ~= token or not KitSkinChanger.Enabled then
			return
		end
		if not spec then
			notif('KitSkinChanger', 'couldnt load that skin, ' .. tostring(err), 6, 'alert')
			return
		end
		local char = lplr.Character
		if char and char.Parent then
			skins.apply(char, spec, function(msg)
				notif('KitSkinChanger', msg, 6, 'alert')
			end)
			setAttribute(char, id)
		end
	end)
end

local function whileLoading(fn)
	loading = true
	local ok, err = pcall(fn)
	loading = false
	if not ok then
		error(err, 0)
	end
end

local function rebuild()
	kitNow = whatKit()
	table.clear(ids)
	table.clear(labelOf)
	local labels = { 'none' }
	if kitNow then
		for _, entry in skins.list(kitNow) do
			ids[entry.label] = entry.id
			labelOf[entry.id] = entry.label
			table.insert(labels, entry.label)
		end
	end
	whileLoading(function()
		Skin:Change(labels)
		Skin:SetValue(kitNow and labelOf[choices[kitNow]] or 'none')
	end)
	refresh()
end

local function onChange(_, byUser)
	if loading or not byUser or not Skin then
		return
	end
	if kitNow and KitSkinChanger and KitSkinChanger.Enabled then
		choices[kitNow] = ids[Skin.Value] or 'none'
		saveChoices()
		refresh()
	end
end

KitSkinChanger = vape.Categories.Render:CreateModule({
	Name = 'KitSkinChanger',
	Function = function(callback)
		if callback then
			if not skins then
				skins = loadLibrary()
			end
			if not skins then
				notif('KitSkinChanger', 'couldnt load kitskins.lua', 6, 'alert')
				task.defer(function()
					if KitSkinChanger.Enabled then
						KitSkinChanger:Toggle()
					end
				end)
				return
			end
			loopId += 1
			local myLoop = loopId
			rebuild()
			KitSkinChanger:Clean(lplr.CharacterAdded:Connect(function(char)
				char:WaitForChild('HumanoidRootPart', 10)
				task.wait(0.6)
				if KitSkinChanger.Enabled and lplr.Character == char then
					refresh()
				end
			end))
			ctx.core.modules.Loop.start({
				key = 'KitSkinChanger.watch',
				interval = 1,
				errorInterval = 5,
				spawn = task.spawn,
				wait = task.wait,
				isActive = function()
					return KitSkinChanger.Enabled and loopId == myLoop
				end,
				report = function(err)
					ctx.core.diagnostics:report('Loop', 'KitSkinChanger', err, 'watch')
				end,
				body = function()
					if whatKit() ~= kitNow then
						rebuild()
					elseif kitNow then
						local want = labelOf[choices[kitNow]] or 'none'
						if Skin.Value ~= want then
							whileLoading(function()
								Skin:SetValue(want)
							end)
						end
					end
				end,
			})
		else
			token += 1
			if skins then
				skins.restore()
			end
			clearAttribute()
		end
	end,
	Tooltip = 'wears the skins of the kit ur playing, only u can see it, remembers ur pick for each kit',
})
Skin = KitSkinChanger:CreateDropdown({
	Name = 'Skin',
	List = { 'none' },
	Function = onChange,
	Tooltip = 'only shows skins for ur current kit, variants included',
})
