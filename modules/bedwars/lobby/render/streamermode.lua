local ctx = ...
local cloneref = ctx.cloneref or function(service)
	return service
end
local lplr = ctx.lplr
local playersService = ctx.playersService
local replicatedStorage = ctx.replicatedStorage
local vape = ctx.vape
local StreamerMode
local NameBox
local HideMine
local CustomName
local Reveal
local old = {}
local oldUsernames = {}
local levelMap = {}
local updaterThread
local revealed = false
local restored = setmetatable({}, { __mode = 'k' })
local hooked = setmetatable({}, { __mode = 'k' })
local textClasses = { TextLabel = true, TextButton = true, TextBox = true }
local needles = {}
local minLength = math.huge
local alias = 'hidden'
local writing
local playerClass
local savedUsername
local savedDisplay
local savedTag
local savedLevel
local queued = false
local runId = 0
local hookActive = false

local function getCoreGui()
	local ok, service = pcall(function()
		return cloneref(game:GetService('CoreGui'))
	end)
	return ok and service or nil
end

local function isOwnInterface(object)
	local gui = vape.gui
	return gui ~= nil and (object == gui or object:IsDescendantOf(gui))
end

local function readAlias()
	local value = CustomName and CustomName.Enabled and NameBox and NameBox.Value
	if type(value) == 'string' and value ~= '' then
		return value
	end
	return 'hidden'
end

local function buildNeedles()
	table.clear(needles)
	minLength = math.huge
	local seen = {}
	for _, name in { lplr.Name, lplr.DisplayName } do
		if type(name) == 'string' and name ~= '' and not seen[name] then
			seen[name] = true
			minLength = math.min(minLength, #name)
			table.insert(needles, {
				plain = name:lower(),
				forms = { name, name:lower(), name:upper() },
			})
		end
	end
end

local function maskText(text)
	local out = text
	for _, needle in needles do
		for _, form in needle.forms do
			if form ~= '' and out:find(form, 1, true) then
				out = out:gsub((form:gsub('%W', '%%%0')), function()
					return alias
				end)
			end
		end
	end
	return out
end

local function keepText(object, value)
	writing = object
	object.Text = value
	writing = nil
end

local function watchText(object, apply)
	if hooked[object] then
		return
	end
	hooked[object] = object:GetPropertyChangedSignal('Text'):Connect(apply)
end

local function nearbyName(object)
	local parent = object.Parent
	for _ = 1, 3 do
		if not parent then
			return nil
		end
		local label = parent:FindFirstChild('PlayerName', true)
		if label then
			return label
		end
		parent = parent.Parent
	end
	return nil
end

local function blankLevel(object)
	if writing == object or not textClasses[object.ClassName] then
		return
	end
	if not object.Name:lower():find('level', 1, true) then
		return
	end
	local owner = nearbyName(object)
	if not owner or not owner.Text:find(alias, 1, true) or isOwnInterface(object) then
		return
	end

	local function apply()
		if writing == object or not object.Parent then
			return
		end
		local text = object.Text
		if type(text) ~= 'string' or text == '' then
			return
		end
		restored[object] = text
		keepText(object, '')
	end

	apply()
	watchText(object, apply)
end

local function sweepLevels(object)
	if not object then
		return
	end
	for _, child in object:GetDescendants() do
		blankLevel(child)
	end
end

local function maskObject(object)
	if not textClasses[object.ClassName] then
		return
	end

	local function apply()
		if writing == object or not object.Parent then
			return
		end
		local text = object.Text
		if type(text) ~= 'string' or #text < minLength then
			return
		end

		local lower = text:lower()
		local found = false
		for _, needle in needles do
			if lower:find(needle.plain, 1, true) then
				found = true
				break
			end
		end
		if not found or isOwnInterface(object) then
			return
		end

		local masked = maskText(text)
		if masked == text then
			return
		end

		restored[object] = text
		keepText(object, masked)
		watchText(object, apply)
		sweepLevels(object.Parent)
	end

	apply()
end

local function sweep(root, run)
	if not root or root == vape.gui then
		return
	end
	if vape.ThreadFix and setthreadidentity then
		pcall(setthreadidentity, 8)
	end

	if run ~= runId or not StreamerMode.Enabled then
		return
	end
	StreamerMode:Clean(root.DescendantAdded:Connect(function(object)
		if not StreamerMode.Enabled then
			return
		end
		maskObject(object)
		blankLevel(object)
	end))

	local clock = os.clock()
	for _, object in root:GetDescendants() do
		maskObject(object)
		blankLevel(object)
		if os.clock() - clock > 0.002 then
			task.wait()
			if run ~= runId or not StreamerMode.Enabled then
				return
			end
			clock = os.clock()
			if vape.ThreadFix and setthreadidentity then
				pcall(setthreadidentity, 8)
			end
		end
	end
end

local function findPlayerClass()
	if playerClass then
		return playerClass
	end
	pcall(function()
		local util = ctx.bedwars.GamePlayerUtil
		if not util then
			for _, module in replicatedStorage.TS:GetDescendants() do
				if module:IsA('ModuleScript') and module.Name:lower():find('game%-player%-util') then
					local ok, res = pcall(require, module)
					if ok and type(res) == 'table' and type(res.GamePlayerUtil) == 'table' then
						util = res.GamePlayerUtil
						break
					end
				end
			end
		end
		local holder = util and util.getGamePlayer and util.getGamePlayer(lplr)
		local meta = holder and getmetatable(holder)
		playerClass = meta and meta.__index or nil
	end)
	return playerClass
end

local function isMe(holder)
	local ok, player = pcall(function()
		return holder:getPlayer()
	end)
	return ok and player ~= nil and player.UserId == lplr.UserId
end

local function hookClass()
	local class = findPlayerClass()
	if not class or savedUsername then
		return
	end

	local originalUsername = class.getUsername
	local originalDisplay = class.getDisplayName
	local originalTag = class.getClanTag
	local originalLevel = class.getLevel
	savedUsername, savedDisplay = originalUsername, originalDisplay
	savedTag, savedLevel = originalTag, originalLevel
	hookActive = true

	class.getUsername = function(self, ...)
		return hookActive and isMe(self) and alias or originalUsername(self, ...)
	end
	class.getDisplayName = function(self, ...)
		return hookActive and isMe(self) and alias or originalDisplay(self, ...)
	end
	class.getClanTag = function(self, ...)
		if hookActive and isMe(self) then
			return ''
		end
		return originalTag(self, ...)
	end
	class.getLevel = function(self, ...)
		if hookActive and isMe(self) then
			return -1
		end
		return originalLevel(self, ...)
	end
end

local function unhookClass()
	hookActive = false
	local class = playerClass
	if not class or not savedUsername then
		return
	end
	class.getUsername, class.getDisplayName = savedUsername, savedDisplay
	class.getClanTag, class.getLevel = savedTag, savedLevel
	savedUsername, savedDisplay, savedTag, savedLevel = nil, nil, nil, nil
end

local function reload()
	if queued or not StreamerMode or not StreamerMode.Enabled then
		return
	end
	queued = true
	task.delay(0.3, function()
		queued = false
		if StreamerMode.Enabled then
			StreamerMode:Toggle()
			StreamerMode:Toggle()
		end
	end)
end

local function startReveal()
	revealed = true
	for _, plr in playersService:GetPlayers() do
		if plr == lplr then
			continue
		end
		local disguiseName = plr:GetAttribute('DisguiseDisplayName')
		if disguiseName and disguiseName ~= '' then
			old[plr] = disguiseName
			plr:SetAttribute('DisguiseDisplayName', '')
		end
		local disguiseUsername = plr:GetAttribute('DisguiseUsername')
		if disguiseUsername and disguiseUsername ~= '' then
			oldUsernames[plr] = disguiseUsername
			plr:SetAttribute('DisguiseUsername', '')
		end
		local playerLevel = plr:GetAttribute('PlayerLevel')
		if playerLevel then
			levelMap[plr.Name] = playerLevel
		end
	end

	pcall(function()
		ctx.bedwars.StreamerModeController:updateNametags(true)
	end)

	updaterThread = task.spawn(function()
		local function step()
			local tabList = lplr.PlayerGui:FindFirstChild('TabListScreenGui')
			if tabList then
				for _, desc in tabList:GetDescendants() do
					if desc:IsA('TextLabel') and desc.Name == 'PlayerLevel' and desc.Text:find('%[%?%]') then
						local nameLabel = desc.Parent:FindFirstChild('PlayerName')
						if nameLabel then
							local cleanName = nameLabel.Text:gsub('^@', ''):match('^%s*(.-)%s*$')
							for _, plr in playersService:GetPlayers() do
								if plr ~= lplr and (cleanName == plr.Name or cleanName == plr.DisplayName) then
									local realLevel = levelMap[plr.Name]
									if realLevel then
										desc.Text = '<font color="rgb(255,255,255)">[' .. tostring(realLevel) .. ']</font>'
									end
									break
								end
							end
						end
					end
				end
			end
			task.wait(0.3)
		end
		while true do
			local ok, err = pcall(step)
			if not ok then
				ctx.core.diagnostics:report('module', 'StreamerMode', tostring(err))
				task.wait(1)
			end
		end
	end)
end

local function stopReveal()
	if updaterThread then
		task.cancel(updaterThread)
		updaterThread = nil
	end
	if not revealed then
		return
	end
	revealed = false

	for plr, name in old do
		plr:SetAttribute('DisguiseDisplayName', name)
	end
	for plr, name in oldUsernames do
		plr:SetAttribute('DisguiseUsername', name)
	end
	table.clear(old)
	table.clear(oldUsernames)
	table.clear(levelMap)

	pcall(function()
		ctx.bedwars.StreamerModeController:updateNametags(true)
	end)

	task.spawn(function()
		local tabList = lplr.PlayerGui:FindFirstChild('TabListScreenGui')
		if tabList and tabList.Enabled then
			tabList.Enabled = false
			task.wait()
			tabList.Enabled = true
		end
	end)
end

StreamerMode = vape.Categories.Render:CreateModule({
	Name = 'StreamerMode',
	Function = function(callback)
		if callback then
			runId += 1
		end
		local run = runId
		if callback and Reveal.Enabled then
			startReveal()
		end
		if callback and not HideMine.Enabled then
			return
		end
		if callback then
			buildNeedles()
			alias = readAlias()
			for _, needle in needles do
				for _, form in needle.forms do
					if form ~= '' and alias:find(form, 1, true) then
						alias = 'hidden'
					end
				end
			end

			hookClass()

			local roots = { lplr:FindFirstChildOfClass('PlayerGui'), getCoreGui() }
			if gethui then
				local hiddenOk, hidden = pcall(gethui)
				if hiddenOk then
					table.insert(roots, hidden)
				end
			end
			table.insert(roots, lplr.Character)
			local swept = {}
			for index = 1, 4 do
				local root = roots[index]
				if run ~= runId or not StreamerMode.Enabled then
					break
				end
				if root and swept[root] then
					continue
				end
				swept[root or false] = true
				local sweepOk, sweepErr = pcall(sweep, root, run)
				if not sweepOk then
					ctx.core.diagnostics:report('Startup', 'StreamerMode', tostring(sweepErr), 'sweep')
				end
			end

			StreamerMode:Clean(lplr.CharacterAdded:Connect(function(char)
				if StreamerMode.Enabled then
					local charOk, charErr = pcall(sweep, char, runId)
					if not charOk then
						ctx.core.diagnostics:report('Startup', 'StreamerMode', tostring(charErr), 'character')
					end
				end
			end))
		else
			stopReveal()
			unhookClass()

			if vape.ThreadFix and setthreadidentity then
				pcall(setthreadidentity, 8)
			end

			for object, conn in hooked do
				pcall(function()
					conn:Disconnect()
				end)
			end
			table.clear(hooked)

			for object, text in restored do
				if object.Parent then
					keepText(object, text)
				end
			end
			writing = nil
			table.clear(restored)
		end
	end,
	Tooltip = 'hides ur name on ur screen so u can screenshare without leaking it, and can show who is hiding behind streamer mode',
	ExtraText = function()
		if HideMine and HideMine.Enabled then
			return readAlias()
		end
		return Reveal and Reveal.Enabled and 'reveal' or ''
	end,
})

HideMine = StreamerMode:CreateToggle({
	Name = 'hide my name',
	Default = true,
	Function = function(callback)
		if CustomName then
			CustomName.Object.Visible = callback
		end
		if NameBox and CustomName then
			NameBox.Object.Visible = callback and CustomName.Enabled
		end
		reload()
	end,
})
CustomName = StreamerMode:CreateToggle({
	Name = 'custom name',
	Darker = true,
	Function = function(callback)
		if NameBox then
			NameBox.Object.Visible = callback and HideMine.Enabled
		end
		reload()
	end,
})
NameBox = StreamerMode:CreateTextBox({
	Name = 'name',
	Default = 'aerov4 is so tuff',
	Placeholder = 'type a name...',
	Darker = true,
	Visible = false,
	Function = reload,
})
Reveal = StreamerMode:CreateToggle({
	Name = 'show hidden players',
	Tooltip = 'shows the real name and level of people using streamer mode',
	Function = reload,
})
