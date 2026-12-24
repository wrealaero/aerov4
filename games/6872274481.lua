local runDepth, runCount = 0, 0
local run = function(func)
	if runDepth == 0 then
		runCount += 1
		if runCount % 8 == 0 then
			task.wait()
		end
	end
	runDepth += 1
	local ok, err = pcall(func)
	runDepth -= 1
	if not ok then
		warn('module failed to load: ' .. tostring(err))
	end
end
task.wait()
local vapeEvents = setmetatable({}, {
	__index = function(self, index)
		self[index] = Instance.new('BindableEvent')
		return self[index]
	end
})
getgenv().vapeEvents = vapeEvents

local cloneref = cloneref or function(obj)
	return obj
end

local function safeGetProto(func, index)
	if type(func) ~= 'function' then return nil end
	if debug.getproto then
		local ok, proto = pcall(debug.getproto, func, index)
		if ok and type(proto) == 'function' then
			return proto
		end
	end
	return nil
end

local inventoryDebounce = false
local function fireInventoryChanged()
	if inventoryDebounce then return end
	inventoryDebounce = true
	task.spawn(function()
		task.wait()
		vapeEvents.InventoryChanged:Fire()
		inventoryDebounce = false
	end)
end

local playersService = cloneref(game:GetService('Players'))
local collectionService = cloneref(game:GetService('CollectionService'))
local function getLocalKits()
	local raw = playersService.LocalPlayer:GetAttribute('PlayingAsKits')
	local list = {}
	if type(raw) == 'string' then
		for kit in raw:gmatch('[%w_]+') do
			if kit ~= 'none' then
				table.insert(list, kit)
			end
		end
	end
	return list
end
getgenv().aeroTeamColors = {
	[1] = {name = 'blue', color = Color3.fromRGB(85, 150, 255)},
	[2] = {name = 'orange', color = Color3.fromRGB(255, 150, 50)},
	[3] = {name = 'pink', color = Color3.fromRGB(255, 100, 200)},
	[4] = {name = 'yellow', color = Color3.fromRGB(255, 255, 50)},
	[5] = {name = 'brown', color = Color3.fromRGB(139, 69, 19)},
	[6] = {name = 'white', color = Color3.fromRGB(255, 255, 255)},
	[7] = {name = 'cyan', color = Color3.fromRGB(120, 255, 255)},
	[8] = {name = 'purple', color = Color3.fromRGB(180, 90, 255)},
}
local replicatedStorage = cloneref(game:GetService('ReplicatedStorage'))
local runService = cloneref(game:GetService('RunService'))
local inputService = cloneref(game:GetService('UserInputService'))
local tweenService = cloneref(game:GetService('TweenService'))
local httpService = cloneref(game:GetService('HttpService'))
local contextActionService = cloneref(game:GetService('ContextActionService'))
local guiService = cloneref(game:GetService('GuiService'))
local coreGui = cloneref(game:GetService('CoreGui'))
local VirtualInputManager = cloneref(game:GetService('VirtualInputManager'))

local isnetworkowner = identifyexecutor and table.find({'Delta', 'Volt'}, ({identifyexecutor()})[1]) and isnetworkowner or function()
	return true
end
local gameCamera = workspace.CurrentCamera
local lplr = playersService.LocalPlayer

local vape = shared.vape
if not vape.Clean then
	vape.Connections = vape.Connections or {}
	function vape:Clean(obj)
		table.insert(self.Connections, type(obj) == 'function' and {Disconnect = obj} or obj)
	end
end
if not vape.Remove then
	function vape:Remove() end
end

local function wrapModuleFunction(settings)
	local fn = type(settings) == 'table' and settings.Function
	if type(fn) ~= 'function' then return end
	local enableThread
	settings.Function = function(state, ...)
		local current = coroutine.running()
		if state and enableThread and enableThread ~= current and coroutine.status(enableThread) == 'suspended' then
			pcall(task.cancel, enableThread)
		end
		if state then
			enableThread = current
		end
		return fn(state, ...)
	end
end

for _, holder in {vape.Categories or {}, {vape.Legit}} do
	for _, category in holder do
		if type(category) == 'table' and type(category.CreateModule) == 'function' and not category.AeroWrapped then
			local createModule = category.CreateModule
			category.AeroWrapped = true
			category.CreateModule = function(self, settings, ...)
				wrapModuleFunction(settings)
				return createModule(self, settings, ...)
			end
		end
	end
end
local entitylib = vape.Libraries.entity
local targetinfo = vape.Libraries.targetinfo
local sessioninfo = vape.Libraries.sessioninfo
local uipallet = vape.Libraries.uipallet
local tween = vape.Libraries.tween
local color = vape.Libraries.color
local whitelist = {get = function() return nil, true end, tag = function() return '' end, customtags = {}}
local prediction = vape.Libraries.prediction
local shotdump
local getfontsize = vape.Libraries.getfontsize
local getcustomasset = vape.Libraries.getcustomasset

local store = {
	attackReach = 0,
	attackReachUpdate = tick(),
	hand = {},
	inventory = {
		inventory = {
			items = {},
			armor = {}
		},
		hotbar = {}
	},
	inventories = setmetatable({}, {__mode = 'k'}),
	matchState = 0,
	queueType = 'bedwars_test',
	tools = {},
	lastToolUpdate = 0,
	lastKrystalUpdateCheck = 0,
	BedAlarmNotifyTick = 0,
	BedAlarmIsTrigged = false,
	BedAlarmHighlightedEnimes = {},
	BedAlarm = {},
	BedAlarmSoundTick = 0,
	silasAbilityTime = 0,
	terraStompTime = 0,
	terraKickTime = 0,
}
getgenv().store = store
local splashParams = RaycastParams.new()
splashParams.FilterType = Enum.RaycastFilterType.Include
local function splashAimPoint(root, hip)
	local map = workspace:FindFirstChild('Map')
	if not map or not root then return nil end
	if math.abs(root.AssemblyLinearVelocity.Y) > 2 then return nil end
	splashParams.FilterDescendantsInstances = {map}
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -((hip or 2) + root.Size.Y / 2 + 0.6), 0), splashParams)
	if hit then
		return Vector3.new(root.Position.X, hit.Position.Y + 0.5, root.Position.Z)
	end
	return nil
end
local function balloonGravity(balloons, char)
	local lift = balloons >= 4 and 1.2 or balloons >= 3 and 1.1 or balloons >= 2 and 0.975 or 0.85
	local root = char and char.PrimaryPart
	local vy = root and root.AssemblyLinearVelocity.Y or 0
	return workspace.Gravity * (1 - lift) + 0.1731 * vy * math.abs(vy)
end
local Reach = {}
local HitBoxes = {}
local TrapDisabler
local TrapSnap, TrapMine, TrapTeleport, TrapPortal = {}, {}, {}, {}
local bedwars, remotes, oldinvrender = {}, {}, nil

local function getReach(tool)
	local itemMeta = tool and bedwars.ItemMeta and bedwars.ItemMeta[tool.Name]
	return itemMeta and itemMeta.sword and itemMeta.sword.attackRange or 14.4
end
getgenv().getReach = getReach

local function addBlur(parent)
	local blur = Instance.new('ImageLabel')
	blur.Name = 'Blur'
	blur.Size = UDim2.new(1, 89, 1, 52)
	blur.Position = UDim2.fromOffset(-48, -31)
	blur.BackgroundTransparency = 1
	blur.Image = getcustomasset('aerov4/assets/new/blur.png')
	blur.ScaleType = Enum.ScaleType.Slice
	blur.SliceCenter = Rect.new(52, 31, 261, 502)
	blur.Parent = parent
	return blur
end

local readyGate = getgenv().aeroReadyGate or {}
getgenv().aeroReadyGate = readyGate

function readyGate.Release()
	if not readyGate.Held then
		return
	end
	readyGate.Held = false
	local heldRemote = readyGate.Remote
	readyGate.Remote = nil
	if heldRemote then
		heldRemote:FireServer()
	end
end

if not readyGate.Hooked and hookmetamethod and not lplr:GetAttribute('PlayerConnected') then
	readyGate.Hooked = true
	readyGate.Held = true
	readyGate.Started = os.clock()
	local wrap = newcclosure or function(f) return f end
	local oldNamecall
	oldNamecall = hookmetamethod(game, '__namecall', wrap(function(...)
		local self = ...
		if readyGate.Held and not checkcaller() and getnamecallmethod() == 'FireServer' and tostring(self) == 'PlayerReady' then
			readyGate.Remote = self
			return
		end
		return oldNamecall(...)
	end))
	task.delay(45, function()
		if not readyGate.Claimed then
			readyGate.Release()
		end
	end)
end
vape:Clean(function()
	readyGate.Release()
end)

local function notif(...)
	return vape:CreateNotification(...)
end

local netManaged
local netPath = {'rbxts_include', 'node_modules', '@rbxts', 'net', 'out', '_NetManaged'}
local function getNetManaged(yield)
	if netManaged and netManaged.Parent then
		return netManaged
	end
	local node = replicatedStorage
	for _, name in netPath do
		node = yield and node:WaitForChild(name, 30) or node:FindFirstChild(name)
		if not node then
			return nil
		end
	end
	netManaged = node
	return node
end

local function getNetRemote(name, yield)
	local net = getNetManaged(yield)
	if not net then
		return nil
	end
	return yield and net:WaitForChild(name, 30) or net:FindFirstChild(name)
end

local abilityRemote
local function getAbilityRemote()
	if not (abilityRemote and abilityRemote.Parent) then
		local events = replicatedStorage:FindFirstChild('events-@easy-games/game-core:shared/game-core-networking@getEvents.Events')
		abilityRemote = events and events:FindFirstChild('useAbility')
	end
	return abilityRemote
end

local function collection(tags, module, customadd, customremove)
	tags = typeof(tags) ~= 'table' and {tags} or tags
	local objs, connections = {}, {}
	local fastIndex = #tags == 1 and tags[1] == 'block' and not customadd and not customremove and {} or nil

	for _, tag in tags do
		table.insert(connections, collectionService:GetInstanceAddedSignal(tag):Connect(function(v)
			if customadd then
				customadd(objs, v, tag)
				return
			end
			if fastIndex and fastIndex[v] then return end
			table.insert(objs, v)
			if fastIndex then fastIndex[v] = #objs end
		end))
		table.insert(connections, collectionService:GetInstanceRemovedSignal(tag):Connect(function(v)
			if customremove then
				customremove(objs, v, tag)
				return
			end
			local idx = fastIndex and fastIndex[v] or (not fastIndex and table.find(objs, v))
			if idx then
				local last = #objs
				local moved = objs[last]
				objs[idx] = moved
				objs[last] = nil
				if fastIndex then
					fastIndex[v] = nil
					if idx ~= last then fastIndex[moved] = idx end
				end
			end
		end))

		for _, v in collectionService:GetTagged(tag) do
			if customadd then
				customadd(objs, v, tag)
				continue
			end
			if not fastIndex or not fastIndex[v] then
				table.insert(objs, v)
				if fastIndex then fastIndex[v] = #objs end
			end
		end
	end

	local cleanFunc = function(self)
		for _, v in connections do
			v:Disconnect()
		end
		table.clear(connections)
		table.clear(objs)
		if fastIndex then table.clear(fastIndex) end
		table.clear(self)
	end
	if module then
		module:Clean(cleanFunc)
	end
	return objs, cleanFunc
end

local function scanDescendants(root, fn, module)
	local state = {cancelled = false}
	if module then
		module:Clean(function() state.cancelled = true end)
	end
	task.spawn(function()
		local stack = {root or workspace}
		local budget = 0
		while #stack > 0 do
			if state.cancelled then return end
			local node = stack[#stack]
			stack[#stack] = nil
			local kids = node:GetChildren()
			for i = 1, #kids do
				local child = kids[i]
				stack[#stack + 1] = child
				fn(child)
			end
			budget += #kids
			if budget >= 700 then
				budget = 0
				task.wait()
				if state.cancelled then return end
			end
		end
	end)
	return state
end

local function cleanThread(module, thread)
	module:Clean(function()
		if thread then
			pcall(task.cancel, thread)
			thread = nil
		end
	end)
	return thread
end

local function invItems()
	local inv = store.inventory
	inv = inv and inv.inventory
	return (inv and inv.items) or {}
end

local function getBow()
	local bestBow, bestBowSlot, bestBowDamage = nil, nil, 0
	for slot, item in invItems() do
		local meta = bedwars.ItemMeta[item.itemType]
		local bowMeta = meta and meta.projectileSource
		if bowMeta and bowMeta.ammoItemTypes and table.find(bowMeta.ammoItemTypes, 'arrow') then
			local projMeta = bedwars.ProjectileMeta and bedwars.ProjectileMeta[bowMeta.projectileType('arrow')]
			local bowDamage = projMeta and projMeta.combat and projMeta.combat.damage or 0
			if bowDamage > bestBowDamage then
				bestBow, bestBowSlot, bestBowDamage = item, slot, bowDamage
			end
		end
	end
	return bestBow, bestBowSlot
end

local function getItem(itemName, inv)
	for slot, item in (inv or invItems()) do
		if item.itemType == itemName then
			return item, slot
		end
	end
	return nil
end

local function getRoactRender(func)
	return debug.getupvalue(debug.getupvalue(debug.getupvalue(func, 3).render, 2).render, 1)
end

local function getSword()
	local bestSword, bestSwordSlot, bestSwordDamage = nil, nil, 0
	for slot, item in invItems() do
		local meta = bedwars.ItemMeta[item.itemType]
		local swordMeta = meta and meta.sword
		if swordMeta then
			local swordDamage = swordMeta.damage or 0
			if swordDamage > bestSwordDamage then
				bestSword, bestSwordSlot, bestSwordDamage = item, slot, swordDamage
			end
		end
	end
	return bestSword, bestSwordSlot
end

local function getTool(breakType)
	local bestTool, bestToolSlot, bestToolDamage = nil, nil, 0
	for slot, item in invItems() do
		local meta = bedwars.ItemMeta[item.itemType]
		local toolMeta = meta and meta.breakBlock
		if toolMeta then
			local toolDamage = toolMeta[breakType] or 0
			if toolDamage > bestToolDamage then
				bestTool, bestToolSlot, bestToolDamage = item, slot, toolDamage
			end
		end
	end
	return bestTool, bestToolSlot
end

local function getWool()
	for _, item in invItems() do
		if item.itemType:find('wool') then
			return item.itemType, item.amount
		end
	end
end

local function getStrength(plr)
	if not plr or not plr.Player then
		return 0
	end
	local strength = 0
	local inv = store.inventories[plr.Player]
	for _, v in (inv and inv.items or {}) do
		local meta = bedwars.ItemMeta[v.itemType]
		if meta and meta.sword and (meta.sword.damage or 0) > strength then
			strength = meta.sword.damage
		end
	end
	return strength
end

local function getPlacedBlock(pos)
	if not pos then
		return
	end
	local roundedPosition = bedwars.BlockController:getBlockPosition(pos)
	return bedwars.BlockController:getStore():getBlockAt(roundedPosition), roundedPosition
end

local function getBlocksInPoints(s, e)
	local blocks, list = bedwars.BlockController:getStore(), {}
	for x = s.X, e.X do
		for y = s.Y, e.Y do
			for z = s.Z, e.Z do
				local vec = Vector3.new(x, y, z)
				if blocks:getBlockAt(vec) then
					table.insert(list, vec * 3)
				end
			end
		end
	end
	return list
end

local itemSkinMetaFn
local function getItemSkinMeta(skin)
	if itemSkinMetaFn == nil then
		itemSkinMetaFn = false
		pcall(function()
			for _, m in replicatedStorage.TS.games.bedwars['item-skin']:GetDescendants() do
				if m:IsA('ModuleScript') then
					local ok, res = pcall(require, m)
					if ok and type(res) == 'table' and type(res.getItemSkinMeta) == 'function' then
						itemSkinMetaFn = res.getItemSkinMeta
						break
					end
				end
			end
		end)
	end
	if not itemSkinMetaFn then return nil end
	local ok, res = pcall(itemSkinMetaFn, skin)
	return ok and res or nil
end

local skinSoundBackup = {}
local function applySkinSounds(itemType, skin)
	local meta = bedwars.ItemMeta and bedwars.ItemMeta[itemType]
	if not meta then return end
	local backup = skinSoundBackup[itemType]
	if backup then
		for _, v in backup do
			v[1][v[2]] = v[3]
		end
		skinSoundBackup[itemType] = nil
	end
	local skinmeta = skin and getItemSkinMeta(skin)
	if type(skinmeta) ~= 'table' then return end
	local saved = {}
	for section, data in skinmeta do
		local target = meta[section]
		if type(data) == 'table' and type(target) == 'table' then
			for key, val in data do
				if type(key) == 'string' and key:lower():find('sound') then
					table.insert(saved, {target, key, target[key]})
					target[key] = val
				end
			end
		end
	end
	if #saved > 0 then
		skinSoundBackup[itemType] = saved
	end
end

local function getShieldAttribute(char)
	local total = char:GetAttribute('TotalShield')
	if type(total) == 'number' then
		return math.max(total, 0)
	end
	local returned = 0
	for name, val in char:GetAttributes() do
		if name:find('Shield') and type(val) == 'number' and val > 0 then
			returned += val
		end
	end
	return returned
end

local function getSpeed()
	local multi, increase = 0, true
	local modifiers = bedwars.SprintController:getMovementStatusModifier():getModifiers()
	for _, v in modifiers do
		if type(v) == 'table' then
			local val = v.constantSpeedMultiplier or 0
			if val > math.max(multi, 1) then
				increase = false
				multi = val - (0.06 * math.round(val))
			end
		end
	end
	for _, v in modifiers do
		if type(v) == 'table' then
			multi += math.max((v.moveSpeedMultiplier or 0) - 1, 0)
		end
	end
	if multi > 0 and increase then
		multi += 0.16 + (0.02 * math.round(multi))
	end
	return 20 * (multi + 1)
end

local function getTableSize(tab)
	local ind = 0
	for _ in tab do
		ind += 1
	end
	return ind
end

local function hotbarSwitch(slot)
	if slot and store.inventory.hotbarSlot ~= slot then
		local changed = false
		local conn = vapeEvents.InventoryChanged.Event:Once(function()
			changed = true
		end)
		bedwars.Store:dispatch({
			type = 'InventorySelectHotbarSlot',
			slot = slot
		})
		local timeout = os.clock() + 0.5
		repeat
			task.wait()
		until changed or os.clock() > timeout
		conn:Disconnect()
		return true
	end
	return false
end

local function getHotbar(tool)
	for i, v in (store.inventory.hotbar or {}) do
		if v.item and v.item.tool == tool then
			return i - 1
		end
	end
	return nil
end
getgenv().getHotbar = getHotbar

local function isFriend(plr, recolor)
	if vape.Categories.Friends.Options['Use friends'].Enabled then
		local friend = table.find(vape.Categories.Friends.ListEnabled, plr.Name) and true
		if recolor then
			friend = friend and vape.Categories.Friends.Options['Recolor visuals'].Enabled
		end
		return friend
	end
	return nil
end

local function isTarget(plr)
	return table.find(vape.Categories.Targets.ListEnabled, plr.Name) and true
end

local function removeTags(str)
	str = str:gsub('<br%s*/>', '\n')
	return (str:gsub('<[^<>]->', ''))
end

local function roundPos(vec)
	return Vector3.new(
		math.round(vec.X / 3) * 3,
		math.round(vec.Y / 3) * 3,
		math.round(vec.Z / 3) * 3
	)
end

local function switchItem(tool, delayTime)
	if not tool or not tool.Parent then return end
	local hand = lplr.Character and lplr.Character:FindFirstChild('HandInvItem')
	if hand and hand.Value ~= tool then
		task.spawn(function()
			bedwars.Client:Get(remotes.EquipItem):CallServerAsync({hand = tool})
		end)
		hand.Value = tool
		delayTime = delayTime or 0.05
		if delayTime > 0 then
			task.wait(delayTime)
		end
		return true
	end
end

local function waitForChildOfType(obj, name, timeout, prop)
	local check, returned = tick() + timeout
	repeat
		returned = prop and obj[name] or obj:FindFirstChildOfClass(name)
		if (returned and returned.Name ~= 'UpperTorso') or check < tick() then
			break
		end
		task.wait()
	until false
	return returned
end

local frictionTable, oldfrict = {}, setmetatable({}, {__mode = 'k'})
local frictionConnection
local frictionState

local function modifyVelocity(v)
	if v:IsA('BasePart') and v.Name ~= 'HumanoidRootPart' and not oldfrict[v] then
		oldfrict[v] = v.CustomPhysicalProperties or 'none'
		v.CustomPhysicalProperties = PhysicalProperties.new(0.0001, 0.2, 0.5, 1, 1)
	end
end

local function updateVelocity(force)
	local newState = getTableSize(frictionTable) > 0
	if frictionState ~= newState or force then
		if frictionConnection then
			frictionConnection:Disconnect()
			frictionConnection = nil
		end
		if newState then
			if entitylib.isAlive then
				for _, v in entitylib.character.Character:GetDescendants() do
					modifyVelocity(v)
				end
				frictionConnection = entitylib.character.Character.DescendantAdded:Connect(modifyVelocity)
			end
		else
			for i, v in oldfrict do
				i.CustomPhysicalProperties = v ~= 'none' and v or nil
			end
			table.clear(oldfrict)
		end
	end
	frictionState = newState
end

local function HasSeed(character)
	if not character then return false end
	return character:FindFirstChild('Seed', true) ~= nil
end

local sortmethods = {
	Threat = function(a, b)
		if not a.Entity then return false end
		if not b.Entity then return true end
		return getStrength(a.Entity) > getStrength(b.Entity)
	end,
	Health = function(a, b)
		if not a.Entity then return false end
		if not b.Entity then return true end
		return a.Entity.Health < b.Entity.Health
	end,
	Angle = function(a, b)
		if not a.Entity or not a.Entity.RootPart then return false end
		if not b.Entity or not b.Entity.RootPart then return true end
		local selfrootpos = entitylib.character.RootPart.Position
		local rawFacing = gameCamera.CFrame.LookVector
		local flatFacing = Vector3.new(rawFacing.X, 0, rawFacing.Z)
		if flatFacing.Magnitude < 0.001 then return false end
		local localFacing = flatFacing.Unit
		local deltaA = Vector3.new(a.Entity.RootPart.Position.X - selfrootpos.X, 0, a.Entity.RootPart.Position.Z - selfrootpos.Z)
		local deltaB = Vector3.new(b.Entity.RootPart.Position.X - selfrootpos.X, 0, b.Entity.RootPart.Position.Z - selfrootpos.Z)
		if deltaA.Magnitude < 0.001 or deltaB.Magnitude < 0.001 then return deltaA.Magnitude < deltaB.Magnitude end
		local angle = math.acos(math.clamp(localFacing:Dot(deltaA.Unit), -1, 1))
		local angle2 = math.acos(math.clamp(localFacing:Dot(deltaB.Unit), -1, 1))
		return angle < angle2
	end,
	Distance = function(a, b)
		if not a.Entity or not a.Entity.RootPart then return false end
		if not b.Entity or not b.Entity.RootPart then return true end
		local selfpos = entitylib.character.RootPart.Position
		local distA = (a.Entity.RootPart.Position - selfpos).Magnitude
		local distB = (b.Entity.RootPart.Position - selfpos).Magnitude
		return distA < distB
	end,
	Cursor = function(a, b)
		if not a.Entity or not a.Entity.RootPart then return false end
		if not b.Entity or not b.Entity.RootPart then return true end
		local camera = gameCamera
		local mousePos = inputService:GetMouseLocation()
		local function screenDist(ent)
			local rootPart = ent.RootPart
			if not rootPart then return math.huge end
			local screenPos, onScreen = camera:WorldToScreenPoint(rootPart.Position)
			if not onScreen then return math.huge end
			return (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
		end
		local distA = screenDist(a.Entity)
		local distB = screenDist(b.Entity)
		if distA == math.huge and distB == math.huge then
			local selfpos = entitylib.character.RootPart.Position
			local worldA = (a.Entity.RootPart.Position - selfpos).Magnitude
			local worldB = (b.Entity.RootPart.Position - selfpos).Magnitude
			return worldA < worldB
		end
		return distA < distB
	end,
	Forest = function(a, b)
		if not a.Entity then return false end
		if not b.Entity then return true end
		local aHasSeed = HasSeed(a.Entity.Character)
		local bHasSeed = HasSeed(b.Entity.Character)
		if aHasSeed and not bHasSeed then return true end
		if not aHasSeed and bHasSeed then return false end
		if not a.Entity.RootPart then return false end
		if not b.Entity.RootPart then return true end
		local selfpos = entitylib.character.RootPart.Position
		local distA = (a.Entity.RootPart.Position - selfpos).Magnitude
		local distB = (b.Entity.RootPart.Position - selfpos).Magnitude
		return distA < distB
	end
}

local function getSortList(priority)
	local methods = {}
	for _, v in ipairs(priority or {}) do
		table.insert(methods, v)
	end
	for i in sortmethods do
		if not table.find(methods, i) then
			table.insert(methods, i)
		end
	end
	return methods
end

run(function()
	local inventorySlots = {'ArmorInvItem_0', 'ArmorInvItem_1', 'ArmorInvItem_2', 'HandInvItem'}

	local function readHealth(char)
		return (char:GetAttribute('Health') or 100) + getShieldAttribute(char)
	end

	local function inventoryKey(inv)
		local key = inv.hand and inv.hand.itemType or ''
		for i = 4, 6 do
			local piece = inv.armor and inv.armor[i]
			key ..= '|' .. tostring(type(piece) == 'table' and piece.itemType or '')
		end
		return key
	end

	local function recheckTargets()
		for _, ent in entitylib.List do
			ent.Targetable = entitylib.targetCheck(ent)
			entitylib.Events.EntityUpdated:Fire(ent)
		end
	end

	local function npcTeamCheck(self)
		local team = self.Character:GetAttribute('Team')
		return not team or lplr:GetAttribute('Team') ~= team
	end

	local function addTaggedEntity(ent)
		if playersService:GetPlayerFromCharacter(ent) then return end
		if ent.Parent and collectionService:HasTag(ent.Parent, 'entity') then return end
		if collectionService:HasTag(ent, 'Drone') then return end
		entitylib.addEntity(ent, nil, npcTeamCheck)
	end

	local function addDesertPot(pot)
		if pot:IsA('Model') then
			entitylib.addEntity(pot, nil, function() return true end)
		end
	end

	local function droneTeamCheck(self)
		local id = self.Character:GetAttribute('PlayerUserId')
		if id == lplr.UserId then return false end
		local owner = id and playersService:GetPlayerByUserId(id)
		local team = (owner and owner:GetAttribute('Team')) or self.Character:GetAttribute('Team')
		return not team or lplr:GetAttribute('Team') ~= team
	end

	local function addDrone(drone)
		if drone:IsA('Model') then
			entitylib.addEntity(drone, nil, droneTeamCheck)
		end
	end

	local function trackPlayer(entity, char, plr, hum, conns)
		local alive, pending, lastKey = true, false, nil

		local function syncInventory(force)
			if not alive or not bedwars.getInventory then return end
			local inv = bedwars.getInventory(plr)
			if not inv then return end
			store.inventories[plr] = inv
			local key = inventoryKey(inv)
			if force or key ~= lastKey then
				lastKey = key
				entitylib.Events.EntityUpdated:Fire(entity)
			end
		end

		for _, name in inventorySlots do
			local value = char:FindFirstChild(name)
			if value then
				table.insert(conns, value:GetPropertyChangedSignal('Value'):Connect(function()
					if pending then return end
					pending = true
					task.delay(0.1, function()
						pending = false
						syncInventory(true)
					end)
				end))
			end
		end

		table.insert(conns, hum.StateChanged:Connect(function(_, new)
			if new == Enum.HumanoidStateType.Jumping then
				entity.JumpTick = tick()
				entity.Jumps += 1
				entity.LandTick = tick() + 1
				entity.Jumping = entity.Jumps > 1
			elseif new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running or new == Enum.HumanoidStateType.Freefall then
				entity.Jumping = false
			end
		end))

		local poll = task.spawn(function()
			local waitTime = 0.3
			while alive and plr.Parent and char.Parent do
				syncInventory(false)
				task.wait(waitTime)
				waitTime = math.min(1.2, waitTime + 0.15)
			end
		end)

		table.insert(conns, {
			Disconnect = function()
				alive = false
				pcall(task.cancel, poll)
			end
		})
	end

	entitylib.start = function()
		if entitylib.Running then entitylib.stop() end
		local conns = entitylib.Connections

		table.insert(conns, playersService.PlayerAdded:Connect(function(plr)
			entitylib.addPlayer(plr)
		end))
		table.insert(conns, playersService.PlayerRemoving:Connect(function(plr)
			entitylib.removePlayer(plr)
		end))
		for _, plr in playersService:GetPlayers() do
			entitylib.addPlayer(plr)
		end

		for _, ent in collectionService:GetTagged('entity') do
			addTaggedEntity(ent)
		end
		table.insert(conns, collectionService:GetInstanceAddedSignal('entity'):Connect(addTaggedEntity))
		table.insert(conns, collectionService:GetInstanceRemovedSignal('entity'):Connect(function(ent)
			entitylib.removeEntity(ent)
		end))

		for _, pot in collectionService:GetTagged('desert_pot') do
			addDesertPot(pot)
		end
		table.insert(conns, collectionService:GetInstanceAddedSignal('desert_pot'):Connect(addDesertPot))
		table.insert(conns, collectionService:GetInstanceRemovedSignal('desert_pot'):Connect(function(pot)
			entitylib.removeEntity(pot)
		end))

		for _, drone in collectionService:GetTagged('Drone') do
			addDrone(drone)
		end
		table.insert(conns, collectionService:GetInstanceAddedSignal('Drone'):Connect(addDrone))
		table.insert(conns, collectionService:GetInstanceRemovedSignal('Drone'):Connect(function(drone)
			entitylib.removeEntity(drone)
		end))

		table.insert(conns, workspace:GetPropertyChangedSignal('CurrentCamera'):Connect(function()
			gameCamera = workspace.CurrentCamera or workspace:FindFirstChildWhichIsA('Camera')
		end))

		entitylib.Running = true
	end

	entitylib.addPlayer = function(plr)
		local old = entitylib.PlayerConnections[plr]
		if old then
			for _, conn in old do
				conn:Disconnect()
			end
		end

		local teamPending = false
		local function teamChanged()
			if teamPending then return end
			teamPending = true
			task.defer(function()
				teamPending = false
				if plr == lplr then
					recheckTargets()
				elseif plr.Parent then
					entitylib.refreshEntity(plr.Character, plr)
				end
			end)
		end

		if plr.Character then
			entitylib.refreshEntity(plr.Character, plr)
		end
		entitylib.PlayerConnections[plr] = {
			plr.CharacterAdded:Connect(function(char)
				entitylib.refreshEntity(char, plr)
			end),
			plr.CharacterRemoving:Connect(function(char)
				entitylib.removeEntity(char, plr == lplr)
			end),
			plr:GetAttributeChangedSignal('Team'):Connect(teamChanged),
			plr:GetPropertyChangedSignal('Team'):Connect(teamChanged)
		}
	end

	entitylib.removePlayer = function(plr)
		local conns = entitylib.PlayerConnections[plr]
		if conns then
			for _, conn in conns do
				conn:Disconnect()
			end
			entitylib.PlayerConnections[plr] = nil
		end
		if plr.Character then
			entitylib.removeEntity(plr.Character, plr == lplr)
		end
		entitylib.removeEntity(plr)
	end

	entitylib.addEntity = function(char, plr, teamfunc)
		if not char then return end
		entitylib.EntityThreads[char] = task.spawn(function()
			local hum, root, head
			if plr then
				hum = waitForChildOfType(char, 'Humanoid', 10)
				root = hum and waitForChildOfType(hum, 'RootPart', workspace.StreamingEnabled and 9e9 or 10, true)
				head = char:WaitForChild('Head', 10) or root
			else
				hum = {HipHeight = 0.5}
				root = waitForChildOfType(char, 'PrimaryPart', 10, true)
				head = root
			end
			entitylib.EntityThreads[char] = nil
			if not hum or not root then return end
			if plr and not plr.Parent then return end

			local entity = {
				Connections = {},
				Character = char,
				Health = readHealth(char),
				Head = head,
				Humanoid = hum,
				HumanoidRootPart = root,
				HipHeight = hum.HipHeight + (root.Size.Y / 2) + (hum.RigType == Enum.HumanoidRigType.R6 and 2 or 0),
				Jumps = 0,
				JumpTick = tick(),
				Jumping = false,
				LandTick = tick(),
				MaxHealth = char:GetAttribute('MaxHealth') or 100,
				NPC = plr == nil,
				Player = plr,
				RootPart = root,
				TeamCheck = teamfunc
			}
			local conns = entity.Connections

			if plr == lplr then
				entity.AirTime = tick()
				entitylib.character = entity
				entitylib.isAlive = true
				entitylib.Events.LocalAdded:Fire(entity)
				table.insert(conns, char.AttributeChanged:Connect(function(attr)
					vapeEvents.AttributeChanged:Fire(attr)
				end))
			else
				if entitylib.getEntity(char) then return end
				local stale = plr and entitylib.getEntity(plr)
				if stale then
					entitylib.removeEntity(stale.Character)
				end

				entity.Targetable = entitylib.targetCheck(entity)
				if not plr then
					table.insert(conns, char:GetAttributeChangedSignal('Team'):Connect(function()
						entity.Targetable = entitylib.targetCheck(entity)
						entitylib.Events.EntityUpdated:Fire(entity)
					end))
				end

				for _, signal in entitylib.getUpdateConnections(entity) do
					table.insert(conns, signal:Connect(function()
						entity.Health = readHealth(char)
						entity.MaxHealth = char:GetAttribute('MaxHealth') or 100
						entitylib.Events.EntityUpdated:Fire(entity)
					end))
				end

				if plr then
					trackPlayer(entity, char, plr, hum, conns)
				end
				table.insert(entitylib.List, entity)
				entitylib.Events.EntityAdded:Fire(entity)
			end

			table.insert(conns, char.ChildRemoved:Connect(function(part)
				if part == root or part == hum or part == head then
					if part == root and hum.RootPart then
						root = hum.RootPart
						entity.RootPart = root
						entity.HumanoidRootPart = root
						return
					end
					entitylib.removeEntity(char, plr == lplr)
				end
			end))
		end)
	end

	entitylib.getUpdateConnections = function(ent)
		local char = ent.Character
		ent.Friend = ent.Player and isFriend(ent.Player) or nil
		ent.Target = ent.Player and isTarget(ent.Player) or nil

		local list = {
			char:GetAttributeChangedSignal('Health'),
			char:GetAttributeChangedSignal('MaxHealth'),
			{
				Connect = function(_, func)
					return char.AttributeChanged:Connect(function(attr)
						if attr == 'BlockKickerKit_BlockCount' or attr:find('Shield') then
							func()
						end
					end)
				end
			}
		}
		if ent.Player then
			table.insert(list, ent.Player:GetAttributeChangedSignal('PlayingAsKit'))
			table.insert(list, ent.Player:GetAttributeChangedSignal('PlayingAsKits'))
			table.insert(list, ent.Player:GetAttributeChangedSignal('VoidKnightTier'))
		end
		return list
	end

	entitylib.targetCheck = function(ent)
		local char = ent.Character
		if char and char:HasTag('petrified-player') then return false end
		if ent.TeamCheck then
			return ent:TeamCheck()
		end
		if ent.NPC then
			local npcTeam = char and char:GetAttribute('Team')
			return not npcTeam or lplr:GetAttribute('Team') ~= npcTeam
		end
		if isFriend(ent.Player) then return false end
		return lplr:GetAttribute('Team') ~= ent.Player:GetAttribute('Team')
	end

	vape:Clean(entitylib.Events.LocalAdded:Connect(updateVelocity))
end)
entitylib.start()

run(function()
	local KnitInit, Knit
	repeat
		KnitInit, Knit = pcall(function()
			return debug.getupvalue(require(lplr.PlayerScripts.TS.knit).setup, 9)
		end)
		if not KnitInit then
			task.wait()
		end
	until KnitInit
	while not debug.getupvalue(Knit.Start, 1) do
		task.wait()
	end

	local Flamework = require(replicatedStorage['rbxts_include']['node_modules']['@flamework'].core.out).Flamework
	local InventoryUtil = require(replicatedStorage.TS.inventory['inventory-util']).InventoryUtil
	local Client = require(replicatedStorage.TS.remotes).default.Client
	local OldGet = Client.Get

	local loaders = {
		RankMeta = function() return require(replicatedStorage.TS.rank['rank-meta']).RankMeta end,
		BalanceFile = function() return require(replicatedStorage.TS.balance["balance-file"]).BalanceFile end,
		ClientSyncEvents = function() return require(lplr.PlayerScripts.TS['client-sync-events']).ClientSyncEvents end,
		SyncEventPriority = function() return require(replicatedStorage.rbxts_include.node_modules['@easy-games']['sync-event'].out) end,
		AbilityId = function() return require(replicatedStorage.TS.ability['ability-id']).AbilityId end,
		IdUtil = function() return require(replicatedStorage.TS.util['id-util']).IdUtil end,
		BlockSelector = function() return require(game:GetService("ReplicatedStorage").rbxts_include.node_modules["@easy-games"]["block-engine"].out.client.select["block-selector"]).BlockSelector end,
		KnockbackUtilInstance = function() return replicatedStorage.TS.damage['knockback-util'] end,
		BedwarsKitSkin = function() return require(replicatedStorage.TS.games.bedwars['kit-skin']['bedwars-kit-skin-meta']).BedwarsKitSkinMeta end,
		KitController = function() return Knit.Controllers.KitController end,
		FishermanUtil = function() return require(replicatedStorage.TS.games.bedwars.kit.kits.fisherman['fisherman-util']).FishermanUtil end,
		FishMeta = function() return require(replicatedStorage.TS.games.bedwars.kit.kits.fisherman['fish-meta']) end,
		MatchHistoryApp = function() return require(lplr.PlayerScripts.TS.controllers.global["match-history"].ui["match-history-moderation-app"]).MatchHistoryModerationApp end,
		BlockSelectorMode = function() return require(game:GetService("ReplicatedStorage").rbxts_include.node_modules["@easy-games"]["block-engine"].out.client.select["block-selector"]).BlockSelectorMode end,
		EntityUtil = function() return require(game:GetService("ReplicatedStorage").TS.entity["entity-util"]).EntityUtil end,
		GamePlayer = function() return require(replicatedStorage.TS.player['game-player']) end,
		OfflinePlayerUtil = function() return require(replicatedStorage.TS.player['offline-player-util']) end,
		PlayerUtil = function() return require(replicatedStorage.TS.player['player-util']) end,
		KKKnitController = function() return require(lplr.PlayerScripts.TS.lib.knit['knit-controller']) end,
		AbilityController = function() return Flamework.resolveDependency('@easy-games/game-core:client/controllers/ability/ability-controller@AbilityController') end,
		CooldownController = function() return Flamework.resolveDependency("@easy-games/game-core:client/controllers/cooldown/cooldown-controller@CooldownController") end,
		CooldownIDS = function() return require(replicatedStorage.TS.cooldown["cooldown-id"]).CooldownId end,
		AnimationType = function() return require(replicatedStorage.TS.animation['animation-type']).AnimationType end,
		AnimationUtil = function() return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out['shared'].util['animation-util']).AnimationUtil end,
		AppController = function() return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out.client.controllers['app-controller']).AppController end,
		BedBreakEffectMeta = function() return require(replicatedStorage.TS.locker['bed-break-effect']['bed-break-effect-meta']).BedBreakEffectMeta end,
		BedwarsKitMeta = function() return require(replicatedStorage.TS.games.bedwars.kit['bedwars-kit-meta']).BedwarsKitMeta end,
		BlockBreaker = function() return Knit.Controllers.BlockBreakController.blockBreaker end,
		BlockController = function() return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['block-engine'].out).BlockEngine end,
		BlockEngine = function() return require(lplr.PlayerScripts.TS.lib['block-engine']['client-block-engine']).ClientBlockEngine end,
		BlockPlacer = function() return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['block-engine'].out.client.placement['block-placer']).BlockPlacer end,
		BowConstantsTable = function() return (Knit.Controllers.ProjectileController and Knit.Controllers.ProjectileController.enableBeam) and debug.getupvalue(Knit.Controllers.ProjectileController.enableBeam, 5) or {} end,
		ClickHold = function() return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out.client.ui.lib.util['click-hold']).ClickHold end,
		ClientConstructor = function() return require(replicatedStorage['rbxts_include']['node_modules']['@rbxts'].net.out.client) end,
		ClientDamageBlock = function() return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['block-engine'].out.shared.remotes).BlockEngineRemotes.Client end,
		CombatConstant = function() return require(replicatedStorage.TS.combat['combat-constant']).CombatConstant end,
		SharedConstants = function() return require(replicatedStorage.TS['shared-constants']).CpsConstants end,
		DamageIndicator = function() return Knit.Controllers.DamageIndicatorController.spawnDamageIndicator end,
		DefaultKillEffect = function() return require(lplr.PlayerScripts.TS.controllers.global.locker['kill-effect'].effects['default-kill-effect']) end,
		EmoteType = function() return require(replicatedStorage.TS.locker.emote['emote-type']).EmoteType end,
		EmoteMeta = function() return require(replicatedStorage.TS.locker.emote['emote-meta']).EmoteMeta end,
		GameAnimationUtil = function() return require(replicatedStorage.TS.animation['animation-util']).GameAnimationUtil end,
		NotificationController = function() return Flamework.resolveDependency('@easy-games/game-core:client/controllers/notification-controller@NotificationController') end,
		MatchHistoryController = function() return require(lplr.PlayerScripts.TS.controllers.global['match-history']['match-history-controller']) end,
		PlayerProfileUIController = function() return require(lplr.PlayerScripts.TS.controllers.global['player-profile']['player-profile-ui-controller']) end,
		HudAliveCount = function() return require(lplr.PlayerScripts.TS.controllers.global['top-bar'].ui.game['hud-alive-player-counts']).HudAlivePlayerCounts end,
		KillEffectMeta = function() return require(replicatedStorage.TS.locker['kill-effect']['kill-effect-meta']).KillEffectMeta end,
		KillFeedController = function() return Flamework.resolveDependency('client/controllers/game/kill-feed/kill-feed-controller@KillFeedController') end,
		KnockbackUtil = function() return require(replicatedStorage.TS.damage['knockback-util']).KnockbackUtil end,
		MageKitUtil = function() return require(replicatedStorage.TS.games.bedwars.kit.kits.mage['mage-kit-util']).MageKitUtil end,
		NametagController = function() return Knit.Controllers.NametagController end,
		PartyController = function() return Flamework.resolveDependency("@easy-games/lobby:client/controllers/party-controller@PartyController") end,
		ProjectileMeta = function() return require(replicatedStorage.TS.projectile['projectile-meta']).ProjectileMeta end,
		QueryUtil = function() return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out).GameQueryUtil end,
		QueueCard = function() return require(lplr.PlayerScripts.TS.controllers.global.queue.ui['queue-card']).QueueCard end,
		QueueMeta = function() return require(replicatedStorage.TS.game['queue-meta']).QueueMeta end,
		Roact = function() return require(replicatedStorage['rbxts_include']['node_modules']['@rbxts']['roact'].src) end,
		RuntimeLib = function() return require(replicatedStorage['rbxts_include'].RuntimeLib) end,
		SoundList = function() return require(replicatedStorage.TS.sound['game-sound']).GameSound end,
		SoundManager = function() return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out).SoundManager end,
		Store = function() return require(lplr.PlayerScripts.TS.ui.store).ClientStore end,
		TeamUpgradeMeta = function() return debug.getupvalue(require(replicatedStorage.TS.games.bedwars['team-upgrade']['team-upgrade-meta']).getTeamUpgradeMetaForQueue, 2) or {} end,
		UILayers = function() return require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out).UILayers end,
		VisualizerUtils = function() return require(lplr.PlayerScripts.TS.lib.visualizer['visualizer-utils']).VisualizerUtils end,
		WeldTable = function() return require(replicatedStorage.TS.util['weld-util']).WeldUtil end,
		WinEffectMeta = function() return require(replicatedStorage.TS.locker['win-effect']['win-effect-meta']).WinEffectMeta end,
		ZapNetworking = function() return require(lplr.PlayerScripts.TS.lib.network) end,
		ItemMeta = function()
			local fn = require(replicatedStorage.TS.item['item-meta']).getItemMeta
			for i = 1, 6 do
				local v = debug.getupvalue(fn, i)
				if type(v) == 'table' and next(v) then return v end
			end
		end,
	}

	local loaded = {}
	for name, loader in loaders do
		local ok, res = pcall(loader)
		if ok then
			loaded[name] = res
		else
			warn('bedwars.' .. name .. ' failed to load: ' .. tostring(res))
		end
	end
	loaded.ItemMeta = loaded.ItemMeta or {}
	loaded.BowConstantsTable = loaded.BowConstantsTable or {}
	loaded.TeamUpgradeMeta = loaded.TeamUpgradeMeta or {}
	loaded.Client = Client
	loaded.Knit = Knit
	loaded.getIcon = function(item, showinv)
		local itemmeta = bedwars.ItemMeta[item.itemType]
		return itemmeta and showinv and itemmeta.image or ''
	end
	loaded.getInventory = function(plr)
		local suc, res = pcall(InventoryUtil.getInventory, plr)
		return suc and res or {
			items = {},
			armor = {}
		}
	end

	bedwars = setmetatable(loaded, {
		__index = function(self, ind)
			rawset(self, ind, Knit.Controllers[ind])
			return rawget(self, ind)
		end
	})
	getgenv().bedwars = bedwars

	prediction.Raycast = function(origin, direction, params)
		return bedwars.QueryUtil:raycast(origin, direction, params)
	end

	local function combatActive()
		local modules = vape.Modules
		if not modules then return false end
		for _, name in {'Killaura', 'SilentAim', 'ProjectileAimbot', 'AimAssist'} do
			local mod = modules[name]
			if mod and mod.Enabled then
				return true
			end
		end
		return false
	end

	local function observeEntities()
		if not entitylib.isAlive then return end
		local here = entitylib.character.RootPart.Position
		for _, v in entitylib.List do
			local root = v.RootPart
			if root and root.Parent and v.Targetable then
				local vel = root.AssemblyLinearVelocity
				local air = (v.Humanoid and v.Humanoid.FloorMaterial == Enum.Material.Air) or math.abs(vel.Y) > 2
				pcall(prediction.Observe, root, root.Position, vel, air, workspace.Gravity, here, v.HipHeight, v.Jumping and 42.6 or nil)
			end
		end
	end

	task.spawn(function()
		repeat
			pcall(observeEntities)
			task.wait(combatActive() and 0.025 or 0.15)
		until vape.Loaded == nil
	end)

	store.ping = store.ping or {total = 0.1, raw = 0.1}
	local statsService = cloneref(game:GetService('Stats'))
	local function readPing()
		local ok, ping = pcall(lplr.GetNetworkPing, lplr)
		if ok and type(ping) == 'number' and ping >= 0 then
			return ping
		end
		local ok2, dataPing = pcall(function()
			return statsService.Network.ServerStatsItem['Data Ping']:GetValue()
		end)
		if ok2 and type(dataPing) == 'number' and dataPing > 0 then
			return dataPing / 2000
		end
		return nil
	end
	task.spawn(function()
		repeat
			local ping = readPing()
			if ping then
				ping = math.clamp(ping, 0.005, 1)
				store.ping.raw = ping
				store.ping.total = store.ping.total * 0.7 + ping * 0.3
			end
			task.wait(0.5)
		until vape.Loaded == nil
	end)

	vape:Clean(vapeEvents.EntityDamageEvent.Event:Connect(function(damageTable)
		local character = damageTable.entityInstance
		if typeof(character) ~= 'Instance' then return end
		local root = character:IsA('Model') and character.PrimaryPart or character:IsA('BasePart') and character or nil
		local multiplier = damageTable.knockbackMultiplier
		if not (multiplier and multiplier.disabled) then
			local impulse
			local from = damageTable.fromPosition
			if root and typeof(from) == 'Vector3' then
				pcall(function()
					local direction = bedwars.KnockbackUtil.getDirection(root.Position, from)
					if direction.Magnitude > 0 then
						impulse = bedwars.KnockbackUtil.calculateKnockbackVelocity(direction, 1, multiplier)
					end
				end)
			end
			pcall(prediction.markKnockback, character, multiplier, impulse)
		end
		local attacker = damageTable.fromEntity
		if root and damageTable.damageType ~= 0 and (attacker == lplr.Character or attacker == lplr) then
			pcall(prediction.reportHit, root)
		end
	end))

	local controllers = Knit.Controllers
	local remoteNames = {
		AfkStatus = function() return safeGetProto(controllers.AfkController.KnitStart, 1) end,
		AttackEntity = function() return controllers.SwordController.sendServerRequest end,
		BeePickup = function() return controllers.BeeNetController.trigger end,
		ConsumeItem = function() return safeGetProto(controllers.ConsumeController.onEnable, 1) end,
		ConsumeSoul = function() return controllers.GrimReaperController.consumeSoul end,
		DropItem = function() return controllers.ItemDropController.dropItemInHand end,
		EquipItem = function() return safeGetProto(require(replicatedStorage.TS.entity.entities['inventory-entity']).InventoryEntity.equipItem, 3) end,
		FireProjectile = function() return safeGetProto(controllers.ProjectileController.launchProjectileWithValues, 2) end,
		GuitarHeal = function() return controllers.GuitarController.performHeal end,
		PickupItem = function() return controllers.ItemDropController.checkForPickup end,
		SummonerClawAttack = function() return controllers.SummonerClawHandController.attack end,
		WarlockTarget = function() return safeGetProto(controllers.WarlockStaffController.KnitStart, 2) end
	}

	local preDumped = {
		ConsumeItem = 'ConsumeItem',
		WarlockTarget = 'WarlockLinkTarget',
		BeePickup = 'PickUpBee',
		ConsumeSoul = 'ConsumeGrimReaperSoul',
		DropItem = 'DropItem',
		AfkStatus = 'AfkInfo',
		GuitarHeal = 'PlayGuitar',
		PickupItem = 'PickupItemDrop',
		SummonerClawAttack = 'SummonerClawAttackRequest',
		EquipItem = 'SetInvItem',
		ActivateGravestone = 'ActivateGravestone',
		CollectCollectableEntity = 'CollectCollectableEntity',
		DefenderRequestPlaceBlock = 'DefenderRequestPlaceBlock',
		Harvest = 'CropHarvest',
		DepositCoins = 'DepositCoins',
		BedwarsPurchaseItem = 'BedwarsPurchaseItem',
		BedBreakEffectTriggered = 'BedBreakEffectTriggered',
		BloodAssassinSelectContract = 'BloodAssassinSelectContract',
		Mimic = 'MimicBlock',
		StyxPortal = 'UseStyxPortalFromClient',
		StyxExitPortal = 'StyxOpenExitPortalFromServer',
		StyxSpawnExitPortal = 'StyxSpawnExitPortalFromServer',
		StyxSpawnEntrancePortal = 'StyxSpawnEntrancePortalFromServer',
		TryOpenStyxPortalExit = 'StyxTryOpenExitPortalFromClient',
		TeleportToLobby = 'TeleportToLobby',
		FishCaught = 'FishCaught',
		BountyHunterTargetChanged = 'BountyHunterTargetChanged',
		SpawnRaven = 'SpawnRaven',
		PaladinAbilityRequest = 'PaladinAbilityRequest',
		OwlActionAbilities = 'OwlActionAbilities',
		DrillAttack = 'DrillAttack',
		UpgradeFrostyHammer = 'UpgradeFrostyHammer',
		UpgradeFlamethrower = 'UpgradeFlamethrower',
		TryBlockKick = 'TryBlockKick',
		Ranks = 'FetchRanks',
		ResearchEnchant = 'EnchantTableResearch',
		DropDroneItem = 'DropDroneItem',
		AttemptFireOasisProjectiles = 'AttemptFireOasisProjectiles',
		WinEffectTriggered = 'WinEffectTriggered',
		ExtractFromDrill = 'ExtractFromDrill',
		HannahPromptTrigger = 'HannahPromptTrigger',
		DragonFlap = 'DragonFlap',
		DragonBreath = 'DragonBreath',
		LearnElementTome = 'LearnElementTome',
		RequestMoveSlime = 'RequestMoveSlime',
		SummonOwl = 'SummonOwl',
		RemoveOwl = 'RemoveOwl',
		OwlFireProjectile = 'OwlFireProjectile',
		OwlAiming = 'OwlAiming',
		MimicBlockPickPocketPlayer = 'MimicBlockPickPocketPlayer',
		DestroyPetrifiedPlayer = 'DestroyPetrifiedPlayer',
		FishFound = 'FishFound'
	}
	local knownFixes = {
		FireProjectile = 'ProjectileFire',
		AttackEntity = 'SwordHit'
	}

	local function dumpRemote(func)
		local ok, consts = pcall(debug.getconstants, func)
		if not ok or type(consts) ~= 'table' then return '' end
		local ind = table.find(consts, 'Client')
		local name = ind and consts[ind + 1]
		return type(name) == 'string' and name or ''
	end

	for name, value in preDumped do
		remotes[name] = value
	end
	for name, getter in remoteNames do
		local ok, value = pcall(getter)
		local remote = ''
		if ok and type(value) == 'string' then
			remote = value
		elseif ok and type(value) == 'function' then
			remote = dumpRemote(value)
		end
		remotes[name] = remote ~= '' and remote or preDumped[name] or ''
	end

	local net = getNetManaged(false)
	if net then
		if net:FindFirstChild('SwordHit') then
			remotes.AttackEntity = 'SwordHit'
		end
		for name, value in remotes do
			if value == '' or not net:FindFirstChild(value) then
				local fix = knownFixes[name] or preDumped[name]
				if fix and net:FindFirstChild(fix) then
					remotes[name] = fix
				end
			end
		end
	end
	getgenv().remotes = remotes
	task.spawn(function()
		while shared.vape == vape and not vape.Loaded do
			task.wait(0.1)
		end
		if shared.vape ~= vape then return end
		for name in remoteNames do
			if remotes[name] == '' then
				notif('aerov4', 'couldnt grab remote ' .. name:lower() .. ' so some stuff might not work rn', 10, 'alert')
			end
		end
	end)

	Client.Get = function(self, remoteName, ...)
		local call = OldGet(self, remoteName, ...)

		if remoteName == 'SwordHit' or remoteName == remotes.AttackEntity then
			return {
				instance = call.instance,
				SendToServer = function(_, attackTable, ...)
					if (store.KillauraTarget or tick() - (store.kaTargetAt or 0) < 0.2) and not store.kaSending then
						return
					end
					local validate = type(attackTable) == 'table' and attackTable.validate
					if validate and validate.selfPosition and validate.targetPosition then
						local selfpos = validate.selfPosition.value
						local targetpos = validate.targetPosition.value
						local dist = (selfpos - targetpos).Magnitude
						store.attackReach = (dist * 100) // 1 / 100
						store.attackReachUpdate = tick() + 1

						local serverReach = getReach(attackTable.weapon) - 0.001
						if (Reach.Enabled or HitBoxes.Enabled) and dist > serverReach then
							validate.raycast = validate.raycast or {}
							validate.selfPosition.value += CFrame.lookAt(selfpos, targetpos).LookVector * (dist - serverReach)
						end
					end
					return call:SendToServer(attackTable, ...)
				end
			}
		elseif remoteName == 'OwlAiming' then
			return {
				instance = call.instance,
				SendToServer = function(_, data, ...)
					store.owlAiming = type(data) == 'table' and data.starting == true
					return call:SendToServer(data, ...)
				end
			}
		elseif TrapDisabler and TrapDisabler.Enabled and (
			remoteName == 'StepOnSnapTrap' and TrapSnap.Enabled
			or remoteName == 'TriggerInvisibleLandmine' and TrapMine.Enabled
			or remoteName == 'StepOnTeleportBlock' and TrapTeleport.Enabled
			or remoteName == 'StepOnVoidPortal' and TrapPortal.Enabled
		) then
			return {instance = call.instance, SendToServer = function() end}
		end

		return call
	end

	local blockhealthbar = {blockHealth = -1, breakingBlockPosition = Vector3.zero}
	pcall(function()
		store.blockPlacer = bedwars.BlockPlacer.new(bedwars.BlockEngine, 'wool_white')
	end)
	local function getBlockHealth(block, blockpos)
		local blockdata = bedwars.BlockController:getStore():getBlockData(blockpos)
		local health = blockdata and (blockdata:GetAttribute('1') or blockdata:GetAttribute('Health'))

		if health == nil then
			health = block:GetAttribute('Health')
		end

		if health ~= nil then
			return health
		end

		local meta = bedwars.ItemMeta[block.Name]
		return (meta and meta.block and meta.block.health) or 10
	end

	local function getBreakType(block)
		if not block then return nil end
		if block.Name == 'gumdrop_bounce_pad' then return 'stone' end
		local meta = bedwars.ItemMeta[block.Name]
		return meta and meta.block and meta.block.breakType
	end

	local function getBlockHits(block, blockpos)
		if not block then return 0 end
		local breaktype = getBreakType(block)
		local tool = breaktype and store.tools[breaktype]
		local toolMeta = tool and bedwars.ItemMeta[tool.itemType]
		local dmg = (toolMeta and toolMeta.breakBlock and toolMeta.breakBlock[breaktype]) or 2
		local health = getBlockHealth(block, bedwars.BlockController:getBlockPosition(blockpos)) or 10
		return health / dmg
	end

	local PLAN_FACES = {Vector3.new(3, 0, 0), Vector3.new(-3, 0, 0), Vector3.new(0, 3, 0), Vector3.new(0, -3, 0), Vector3.new(0, 0, 3), Vector3.new(0, 0, -3)}

	local function planHeapPush(heap, node)
		local i = #heap + 1
		heap[i] = node
		while i > 1 do
			local parent = i // 2
			if heap[parent][1] <= node[1] then break end
			heap[i], heap[parent] = heap[parent], node
			i = parent
		end
	end

	local function planHeapPop(heap)
		local top = heap[1]
		local last = table.remove(heap)
		if #heap > 0 then
			heap[1] = last
			local i = 1
			while true do
				local child = i * 2
				if child > #heap then break end
				if child < #heap and heap[child + 1][1] < heap[child][1] then
					child += 1
				end
				if heap[i][1] <= heap[child][1] then break end
				heap[i], heap[child] = heap[child], heap[i]
				i = child
			end
		end
		return top
	end

	local function planCells(target)
		local out = {}
		local ok, handler = pcall(function()
			return bedwars.BlockController:getHandlerRegistry():getHandler(target.Name)
		end)
		if ok and handler then
			local ok2, list = pcall(function()
				return handler:getContainedPositions(target)
			end)
			if ok2 and list then
				for _, v in list do
					table.insert(out, v * 3)
				end
			end
		end
		if #out == 0 then
			table.insert(out, bedwars.BlockController:getBlockPosition(target.Position) * 3)
		end
		return out
	end

	local function planBreakRoute(target, opts)
		opts = opts or {}
		local root = entitylib.character and entitylib.character.RootPart
		if not root or not target then return nil end
		local origin = opts.origin or root.Position
		local anchor = opts.anchor or origin
		local nearFirst = opts.nearFirst
		local filter = opts.filter
		local angle = opts.angle or 360
		local cells = opts.cells or planCells(target)
		local targetCells = {}
		for _, cell in cells do
			targetCells[cell] = true
		end

		local airMemo = {}
		local function openAir(cell)
			local known = airMemo[cell]
			if known ~= nil then return known end
			local seen, queue, head, open = {[cell] = true}, {cell}, 1, false
			while queue[head] do
				local cur = queue[head]
				head += 1
				if airMemo[cur] ~= nil then
					open = airMemo[cur]
					break
				end
				if (cur - cell).Magnitude > 15 or head > 250 then
					open = true
					break
				end
				for _, f in PLAN_FACES do
					local nxt = cur + f
					if not seen[nxt] and not getPlacedBlock(nxt) then
						seen[nxt] = true
						table.insert(queue, nxt)
					end
				end
			end
			for c in seen do
				airMemo[c] = open
			end
			return open
		end
		local function exposed(cell)
			for _, f in PLAN_FACES do
				local nxt = cell + f
				if not targetCells[nxt] and not getPlacedBlock(nxt) and openAir(nxt) then
					return true
				end
			end
			return false
		end
		local hitMemo = {}
		local function hits(blk, cell)
			local known = hitMemo[cell]
			if known then return known end
			known = math.max(math.ceil(getBlockHits(blk, cell)), 1)
			hitMemo[cell] = known
			return known
		end

		local direct, directDist
		for _, cell in cells do
			local d = (cell - anchor).Magnitude
			if (cell - origin).Magnitude <= 30 and exposed(cell) and (not direct or d < directDist) then
				direct, directDist = cell, d
			end
		end
		if direct then
			return {direct}, 0
		end

		local camFlat = gameCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
		local useAngle = angle < 360 and camFlat.Magnitude > 0.01
		local halfAngle = math.rad(angle) / 2
		local function passable(blk, cell)
			if (cell - origin).Magnitude > 30 or blk:GetAttribute('NoBreak') then
				return false
			end
			if filter then
				local ok, allowed = pcall(filter, blk)
				if not ok or not allowed then
					return false
				end
			end
			if useAngle then
				local flat = (cell - origin) * Vector3.new(1, 0, 1)
				if flat.Magnitude > 0.01 and math.acos(math.clamp(camFlat.Unit:Dot(flat.Unit), -1, 1)) > halfAngle then
					return false
				end
			end
			return true
		end

		if nearFirst then
			local function bound(index, component, delta)
				if delta == 0 then
					return 0, math.huge, math.huge
				end
				local step = delta > 0 and 1 or -1
				return step, (((index + step * 0.5) * 3) - component) / delta, 3 / math.abs(delta)
			end
			local function traceLine(from, aim)
				local start = bedwars.BlockController:getBlockPosition(from)
				local dir = aim - from
				local x, y, z = start.X, start.Y, start.Z
				local sx, nx, dx = bound(x, from.X, dir.X)
				local sy, ny, dy = bound(y, from.Y, dir.Y)
				local sz, nz, dz = bound(z, from.Z, dir.Z)
				local route, cost = {}, 0
				for _ = 1, 120 do
					local cell = Vector3.new(x, y, z) * 3
					if targetCells[cell] then
						table.insert(route, cell)
						return route, cost
					end
					local blk = getPlacedBlock(cell)
					if blk then
						if blk == target then
							table.insert(route, cell)
							return route, cost
						end
						if not passable(blk, cell) then
							return nil
						end
						cost += hits(blk, cell)
						table.insert(route, cell)
					end
					if nx > 1 and ny > 1 and nz > 1 then
						return nil
					end
					if nx <= ny and nx <= nz then
						x, nx = x + sx, nx + dx
					elseif ny <= nz then
						y, ny = y + sy, ny + dy
					else
						z, nz = z + sz, nz + dz
					end
				end
				return nil
			end
			local eyes = {origin}
			local head = lplr.Character and lplr.Character:FindFirstChild('Head')
			if head then
				table.insert(eyes, head.Position)
			end
			table.insert(eyes, gameCamera.CFrame.Position)
			local bestRoute, bestCost, bestDist
			for _, eye in eyes do
				for _, cell in cells do
					for ox = -1, 1 do
						for oy = -1, 1 do
							for oz = -1, 1 do
								local route, cost = traceLine(eye, cell + Vector3.new(ox, oy, oz) * 1.35)
								if route and route[1] then
									local d = (route[1] - anchor).Magnitude
									if (route[1] - origin).Magnitude <= 30 and (not bestCost or cost < bestCost or (cost == bestCost and d < bestDist)) then
										bestRoute, bestCost, bestDist = route, cost, d
									end
								end
							end
						end
					end
				end
			end
			if bestRoute then
				return bestRoute, bestCost
			end
		end

		local dist, prev, visited, heap = {}, {}, {}, {}
		for _, cell in cells do
			dist[cell] = 0
			planHeapPush(heap, {0, cell})
		end
		local bestEntry, bestScore, bestCost
		local steps = 0
		while #heap > 0 and steps < 6000 do
			steps += 1
			local node = planHeapPop(heap)
			local d, cell = node[1], node[2]
			if visited[cell] then continue end
			visited[cell] = true
			if not nearFirst and bestScore and d >= bestScore then break end
			if not targetCells[cell] and getPlacedBlock(cell) and exposed(cell) then
				local near = (cell - anchor).Magnitude
				local score = nearFirst and (near + d * 0.25) or (d + near * 0.01)
				if not bestScore or score < bestScore then
					bestEntry, bestScore, bestCost = cell, score, d
				end
			end
			for _, f in PLAN_FACES do
				local nxt = cell + f
				if visited[nxt] or targetCells[nxt] then continue end
				local blk = getPlacedBlock(nxt)
				local step
				if blk then
					if blk == target or not passable(blk, nxt) then continue end
					step = hits(blk, nxt)
				else
					if openAir(nxt) then continue end
					step = 0
				end
				local nd = d + step
				if nd < (dist[nxt] or math.huge) then
					dist[nxt], prev[nxt] = nd, cell
					planHeapPush(heap, {nd, nxt})
				end
			end
		end
		if not bestEntry then
			return nil
		end
		local route, cur, guard = {}, bestEntry, 0
		while cur and guard < 128 do
			table.insert(route, cur)
			if targetCells[cur] then break end
			cur = prev[cur]
			guard += 1
		end
		return route, bestCost
	end
	bedwars.planBreakRoute = planBreakRoute

	local function calculatePath(target, blockpos, angle, anchor, weight, blockFilter)
		local route, cost = planBreakRoute(target, {
			cells = {blockpos},
			angle = angle,
			anchor = anchor,
			nearFirst = anchor ~= nil and (not weight or weight >= 1),
			filter = blockFilter
		})
		if not route then return end
		local path = {}
		for i = 1, #route - 1 do
			path[route[i]] = route[i + 1]
		end
		return route[1], cost, path
	end
	bedwars.calculatePath = calculatePath

	bedwars.placeBlock = function(pos, item)
		if store.blockPlacer and getItem(item) then
			store.blockPlacer.blockType = item
			local ok, result = pcall(function()
				return store.blockPlacer:placeBlock(bedwars.BlockController:getBlockPosition(pos))
			end)
			if ok then return result end
		end
	end

	local function playBreakAnimation()
		local animation
		pcall(function()
			animation = bedwars.AnimationUtil:playAnimation(lplr, bedwars.BlockController:getAnimationController():getAssetId(1))
		end)
		pcall(function()
			bedwars.ViewmodelController:playAnimation(15)
		end)
		task.wait(0.3)
		if animation then
			pcall(function()
				animation:Stop()
				animation:Destroy()
			end)
		end
	end

	bedwars.breakBlock = function(block, effects, anim, customHealthbar, visualise, angle, anchor, weight, blockFilter, lockedTarget)
		if lplr:GetAttribute('DenyBlockBreak') or not entitylib.isAlive then return end
		local handler = bedwars.BlockController:getHandlerRegistry():getHandler(block.Name)
		local cost, pos, target, mag, path = math.huge, nil, nil, 9e9, nil
		local playerPos = entitylib.character.RootPart.Position

		for _, v in (handler and handler:getContainedPositions(block) or {block.Position / 3}) do
			local worldTarget = v * 3
			if lockedTarget and (worldTarget - lockedTarget).Magnitude > 0.1 then
				continue
			end
			local dpos, dcost, dpath = calculatePath(block, worldTarget, angle or 360, anchor, weight, blockFilter)
			local dmag = dpos and (playerPos - dpos).Magnitude or 9e9
			if dpos and (dcost < cost or (dcost == cost and dmag < mag)) then
				cost, pos, target, path, mag = dcost, dpos, worldTarget, dpath, dmag
			end
		end

		if not pos then return end
		if (entitylib.character.RootPart.Position - pos).Magnitude > 30 then return end
		local dblock, dpos = getPlacedBlock(pos)
		if not dblock and target then
			dblock, dpos = getPlacedBlock(target)
		end
		if not dblock then
			dblock, dpos = block, bedwars.BlockController:getBlockPosition(block.Position)
		end
		if not dblock or not dpos then return end

		if blockFilter then
			local ok, allowed = pcall(blockFilter, dblock)
			if not ok or not allowed then return end
		end

		local hitType = store.hand and store.hand.tool and store.hand.tool.Name
		if (workspace:GetServerTimeNow() - (bedwars.SwordController.lastAttack or 0)) > 0.4 then
			local breaktype = getBreakType(dblock)
			local tool = breaktype and store.tools[breaktype]
			local handMeta = hitType and bedwars.ItemMeta[hitType]
			if tool and visualise and handMeta and handMeta.breakBlock then
				local hotbar = store.inventory and store.inventory.hotbar or {}
				for i, v in hotbar do
					if v.item and v.item.itemType == tool.itemType then
						hotbarSwitch(i - 1)
						hitType = tool.itemType
						break
					end
				end
			end
		end

		if blockhealthbar.blockHealth == -1 or dpos ~= blockhealthbar.breakingBlockPosition then
			blockhealthbar.blockHealth = getBlockHealth(dblock, dpos) or 0
			blockhealthbar.breakingBlockPosition = dpos
		end

		if anim and (tick() - (store.lastBreakerAnimation or 0)) >= 0.18 then
			store.lastBreakerAnimation = tick()
			task.spawn(playBreakAnimation)
		end

		bedwars.ClientDamageBlock:Get('DamageBlock'):CallServerAsync({
			blockRef = {blockPosition = dpos},
			hitPosition = pos,
			hitNormal = Vector3.FromNormalId(Enum.NormalId.Top)
		}):andThen(function(result)
			if result == 'cancelled' or not effects then return end
			local hmeta = hitType and bedwars.ItemMeta[hitType]
			local btype = getBreakType(dblock)
			local hitdmg = (hmeta and hmeta.breakBlock and btype and hmeta.breakBlock[btype]) or 2
			local predicted = math.max(blockhealthbar.blockHealth - hitdmg, 1)
			local nowHealth = result == 'destroyed' and 0 or math.min(getBlockHealth(dblock, dpos) or predicted, predicted)
			local blockdmg = math.max(blockhealthbar.blockHealth - nowHealth, 0)
			local dmeta = bedwars.ItemMeta[dblock.Name]
			local maxHealth = dblock:GetAttribute('MaxHealth') or (dmeta and dmeta.block and dmeta.block.health) or math.max(blockhealthbar.blockHealth, 1)
			pcall(customHealthbar or bedwars.BlockBreaker.updateHealthbar, bedwars.BlockBreaker, {blockPosition = dpos}, blockhealthbar.blockHealth, maxHealth, blockdmg, dblock)
			blockhealthbar.blockHealth = math.max(blockhealthbar.blockHealth - blockdmg, 0)
			pcall(function()
				if blockhealthbar.blockHealth <= 0 then
					bedwars.BlockBreaker.breakEffect:playBreak(dblock.Name, dpos, lplr)
					blockhealthbar.breakingBlockPosition = Vector3.zero
					blockhealthbar.blockHealth = -1
					if bedwars.BlockBreaker.healthbarMaid then
						bedwars.BlockBreaker.healthbarMaid:DoCleaning()
					end
				else
					bedwars.BlockBreaker.breakEffect:playHit(dblock.Name, dpos, lplr)
				end
			end)
		end)

		return pos, path, target
	end

	local toolTypes = {'stone', 'wood', 'wool'}
	local function refreshTools()
		store.lastToolUpdate = tick()
		for _, v in toolTypes do
			store.tools[v] = getTool(v)
		end
	end

	local function updateStore(new, old)
		if new.Bedwars ~= old.Bedwars and new.Bedwars then
			store.equippedKit = new.Bedwars.kit ~= 'none' and new.Bedwars.kit or ''
		end
		if new.Game ~= old.Game and new.Game then
			store.matchState = new.Game.matchState
			store.queueType = new.Game.queueType or 'bedwars_test'
		end
		if new.Inventory == old.Inventory then return end

		local newinv = new.Inventory and new.Inventory.observedInventory or {inventory = {}}
		local oldinv = old.Inventory and old.Inventory.observedInventory or {inventory = {}}
		store.inventory = newinv
		if newinv ~= oldinv then
			fireInventoryChanged()
		end

		if newinv.inventory.items ~= oldinv.inventory.items then
			vapeEvents.InventoryAmountChanged:Fire()
			store.tools.sword = getSword()
			if tick() - (store.lastToolUpdate or 0) > 0.5 then
				refreshTools()
			elseif not store.toolUpdatePending then
				store.toolUpdatePending = true
				task.delay(0.5, function()
					store.toolUpdatePending = false
					refreshTools()
				end)
			end
		end

		if newinv.inventory.hand ~= oldinv.inventory.hand then
			store.tools.sword = getSword()
			refreshTools()
			local currentHand, toolType = newinv.inventory.hand, ''
			if currentHand then
				local handData = bedwars.ItemMeta[currentHand.itemType]
				if handData and handData.sword then
					toolType = 'sword'
				elseif handData and handData.block then
					toolType = 'block'
				elseif tostring(currentHand.itemType):find('bow') then
					toolType = 'bow'
				end
			end
			store.hand = {
				tool = currentHand and currentHand.tool,
				amount = currentHand and currentHand.amount or 0,
				toolType = toolType
			}
		end
	end

	local function safeUpdateStore(new, old)
		local ok, err = pcall(updateStore, new, old)
		if not ok then
			warn('store update failed: ' .. tostring(err))
		end
	end
	local storeChanged = bedwars.Store.changed:connect(safeUpdateStore)
	safeUpdateStore(bedwars.Store:getState(), {})

	for _, event in {'MatchEndEvent', 'BedwarsBedBreak', 'BalloonPopped', 'AngelProgress', 'GrapplingHookFunctions'} do
		bedwars.Client:WaitFor(event):andThen(function(connection)
			vape:Clean(connection:Connect(function(...)
				vapeEvents[event]:Fire(...)
			end))
		end):catch(function(err)
			warn('testing... ' .. event:lower() .. ': ' .. tostring(err))
		end)
	end

	vape:Clean(bedwars.ZapNetworking.EntityDamageEventZap.On(function(...)
		local args = table.pack(...)
		vapeEvents.EntityDamageEvent:Fire({
			entityInstance = args[1],
			damage = args[2],
			damageType = args[3],
			fromPosition = args[4],
			fromEntity = args[5],
			knockbackMultiplier = args[6],
			knockbackId = args[7],
			swingInfo = args[8],
			disableDamageHighlight = args[13]
		})
	end))

	pcall(function()
		local deathZap = bedwars.ZapNetworking and bedwars.ZapNetworking.EntityDeathEventZap
		if deathZap and deathZap.On then
			vape:Clean(deathZap.On(function(data)
				if type(data) == 'table' then
					vapeEvents.EntityDeathEvent:Fire(data)
				else
					local args = table.pack(data, select(2, data))
					vapeEvents.EntityDeathEvent:Fire({entityInstance = args[1], fromEntity = args[2], finalKill = args[3]})
				end
			end))
		end
	end)

	vape:Clean(playersService.PlayerRemoving:Connect(function(plr)
		store.inventories[plr] = nil
	end))

	for _, event in {'PlaceBlockEvent', 'BreakBlockEvent'} do
		vape:Clean(bedwars.ZapNetworking[event .. 'Zap'].On(function(...)
			vapeEvents[event]:Fire({blockRef = {blockPosition = (...)}, player = select(5, ...)})
		end))
	end

	store.blocks = collection('block', vape)
	store.shop = collection({'BedwarsItemShop', 'TeamUpgradeShopkeeper'}, vape, function(tab, obj)
		for _, entry in tab do
			if entry.RootPart == obj then
				entry.Id = obj.Name
				entry.Shop = obj:HasTag('BedwarsItemShop')
				entry.Upgrades = obj:HasTag('TeamUpgradeShopkeeper')
				return
			end
		end
		table.insert(tab, {
			Id = obj.Name,
			RootPart = obj,
			Shop = obj:HasTag('BedwarsItemShop'),
			Upgrades = obj:HasTag('TeamUpgradeShopkeeper')
		})
	end, function(tab, obj)
		local active = obj:IsDescendantOf(game)
		local shop = active and obj:HasTag('BedwarsItemShop')
		local upgrades = active and obj:HasTag('TeamUpgradeShopkeeper')
		for i = #tab, 1, -1 do
			local entry = tab[i]
			if entry.RootPart == obj then
				if shop or upgrades then
					entry.Shop = shop
					entry.Upgrades = upgrades
				else
					table.remove(tab, i)
				end
				break
			end
		end
	end)
	store.enchant = collection({'enchant-table', 'broken-enchant-table'}, vape, nil, function(tab, obj, tag)
		if obj:HasTag('enchant-table') and tag == 'broken-enchant-table' then return end
		local ind = table.find(tab, obj)
		if ind then
			table.remove(tab, ind)
		end
	end)

	local kills = sessioninfo:AddItem('Kills')
	local beds = sessioninfo:AddItem('Beds')
	local wins = sessioninfo:AddItem('Wins')
	local games = sessioninfo:AddItem('Games')

	local mapname = 'unknown'
	sessioninfo:AddItem('Map', 0, function()
		return mapname
	end, false)

	task.delay(1, function()
		games:Increment()
	end)

	task.spawn(function()
		repeat
			task.wait(0.25)
		until store.matchState ~= 0 or vape.Loaded == nil
		if vape.Loaded == nil then return end
		pcall(function()
			local map = workspace:WaitForChild('Map', 30)
			local worlds = map and map:WaitForChild('Worlds', 30)
			local world
			for _ = 1, 40 do
				world = worlds and worlds:GetChildren()[1]
				if world or vape.Loaded == nil then break end
				task.wait(0.25)
			end
			if world then
				mapname = string.gsub(string.split(world.Name, '_')[2] or world.Name, '-', '')
			end
		end)
	end)

	vape:Clean(vapeEvents.BedwarsBedBreak.Event:Connect(function(bedTable)
		if bedTable.player and bedTable.player.UserId == lplr.UserId then
			beds:Increment()
		end
	end))

	vape:Clean(vapeEvents.MatchEndEvent.Event:Connect(function(winTable)
		if (bedwars.Store:getState().Game.myTeam or {}).id == winTable.winningTeamId or lplr.Neutral then
			wins:Increment()
		end
	end))

	vape:Clean(vapeEvents.EntityDeathEvent.Event:Connect(function(deathTable)
		local killer = playersService:GetPlayerFromCharacter(deathTable.fromEntity)
		local killed = playersService:GetPlayerFromCharacter(deathTable.entityInstance)
		if killer == lplr and killed and killed ~= lplr then
			kills:Increment()
		end
	end))

	pcall(function()
		bedwars.Shop = require(replicatedStorage.TS.games.bedwars.shop['bedwars-shop']).BedwarsShop
		bedwars.ShopItems = bedwars.Shop.ShopItems
		bedwars.Shop.getShopItem('iron_sword', lplr)
		store.shopLoaded = true
	end)

	vape:Clean(function()
		Client.Get = OldGet
		pcall(function()
			storeChanged:disconnect()
		end)
		pcall(function()
			store.blockPlacer:disable()
		end)
		for _, v in vapeEvents do
			v:Destroy()
		end
		table.clear(vapeEvents)
		pcall(entitylib.stop)
		if store.blockPlacer then
			table.clear(store.blockPlacer)
		end
		table.clear(bedwars)
		table.clear(store)
		table.clear(remotes)
	end)
end)

for _, v in {'AntiRagdoll', 'TriggerBot','Gravity','SafeWalk','Arrows', 'Invisible', 'Phase', 'Spider', 'SpinBot', 'TargetStrafe', 'GamingChair', 'MotionBlur', 'Tracers', 'ChatSpammer', 'InfiniteJump', 'InfiniteZoom', 'Parkour','WaterAmbient', 'Xray', 'SilentAim', 'AutoRejoin', 'Rejoin', 'Disabler', 'Timer', 'ServerHop', 'MouseTP', 'MurderMystery', 'NameTags', 'Killaura', 'AimAssist', 'AutoClicker', 'Reach', 'AntiFall', 'Fly', 'HitBoxes', 'LongJump', 'Speed', 'Swim', 'PlayerModel', 'Search', 'Waypoints', 'Blink', 'StaffDetector', 'PromptTime'} do
	vape:Remove(v)
end


local moduleRuns = setmetatable({}, {__mode = 'k'})
local function newRun(module)
	local id = (moduleRuns[module] or 0) + 1
	moduleRuns[module] = id
	return function()
		return module.Enabled and moduleRuns[module] == id
	end
end

local kitImageIds = {
	['none'] = "rbxassetid://16493320215",
	["random"] = "rbxassetid://79773209697352",
	["cowgirl"] = "rbxassetid://9155462968",
	["davey"] = "rbxassetid://9155464612",
	["warlock"] = "rbxassetid://15186338366",
	["ember"] = "rbxassetid://9630017904",
	["black_market_trader"] = "rbxassetid://18922642482",
	["yeti"] = "rbxassetid://9166205917",
	["scarab"] = "rbxassetid://137137517627492",
	["defender"] = "rbxassetid://131690429591874",
	["cactus"] = "rbxassetid://104436517801089",
	["oasis"] = "rbxassetid://120283205213823",
	["berserker"] = "rbxassetid://90258047545241",
	["sword_shield"] = "rbxassetid://131690429591874",
	["airbender"] = "rbxassetid://74712750354593",
	["gun_blade"] = "rbxassetid://138231219644853",
	["frost_hammer_kit"] = "rbxassetid://11838567073",
	["spider_queen"] = "rbxassetid://95237509752482",
	["archer"] = "rbxassetid://9224796984",
	["axolotl"] = "rbxassetid://9155466713",
	["baker"] = "rbxassetid://9155463919",
	["barbarian"] = "rbxassetid://9166207628",
	["builder"] = "rbxassetid://9155463708",
	["necromancer"] = "rbxassetid://11343458097",
	["cyber"] = "rbxassetid://9507126891",
	["sorcerer"] = "rbxassetid://97940108361528",
	["bigman"] = "rbxassetid://9155467211",
	["spirit_assassin"] = "rbxassetid://10406002412",
	["farmer_cletus"] = "rbxassetid://9155466936",
	["ice_queen"] = "rbxassetid://9155466204",
	["grim_reaper"] = "rbxassetid://9155467410",
	["spirit_gardener"] = "rbxassetid://132108376114488",
	["hannah"] = "rbxassetid://10726577232",
	["shielder"] = "rbxassetid://9155464114",
	["summoner"] = "rbxassetid://18922378956",
	["glacial_skater"] = "rbxassetid://84628060516931",
	["dragon_sword"] = "rbxassetid://16215630104",
	["lumen"] = "rbxassetid://9630018371",
	["flower_bee"] = "rbxassetid://101569742252812",
	["jellyfish"] = "rbxassetid://18129974852",
	["melody"] = "rbxassetid://9155464915",
	["mimic"] = "rbxassetid://14783283296",
	["miner"] = "rbxassetid://9166208461",
	["nazar"] = "rbxassetid://18926951849",
	["seahorse"] = "rbxassetid://11902552560",
	["elk_master"] = "rbxassetid://15714972287",
	["rebellion_leader"] = "rbxassetid://18926409564",
	["void_hunter"] = "rbxassetid://122370766273698",
	["taliyah"] = "rbxassetid://13989437601",
	["angel"] = "rbxassetid://9166208240",
	["harpoon"] = "rbxassetid://18250634847",
	["void_walker"] = "rbxassetid://78915127961078",
	["spirit_summoner"] = "rbxassetid://95760990786863",
	["triple_shot"] = "rbxassetid://9166208149",
	["void_knight"] = "rbxassetid://73636326782144",
	["regent"] = "rbxassetid://9166208904",
	["vulcan"] = "rbxassetid://9155465543",
	["owl"] = "rbxassetid://12509401147",
	["dasher"] = "rbxassetid://9155467645",
	["disruptor"] = "rbxassetid://11596993583",
	["wizard"] = "rbxassetid://13353923546",
	["aery"] = "rbxassetid://9155463221",
	["agni"] = "rbxassetid://17024640133",
	["alchemist"] = "rbxassetid://9155462512",
	["spearman"] = "rbxassetid://9166207341",
	["beekeeper"] = "rbxassetid://9312831285",
	["falconer"] = "rbxassetid://17022941869",
	["bounty_hunter"] = "rbxassetid://9166208649",
	["blood_assassin"] = "rbxassetid://12520290159",
	["battery"] = "rbxassetid://10159166528",
	["steam_engineer"] = "rbxassetid://15380413567",
	["vesta"] = "rbxassetid://9568930198",
	["beast"] = "rbxassetid://9155465124",
	["dino_tamer"] = "rbxassetid://9872357009",
	["drill"] = "rbxassetid://12955100280",
	["elektra"] = "rbxassetid://13841413050",
	["fisherman"] = "rbxassetid://9166208359",
	["queen_bee"] = "rbxassetid://12671498918",
	["card"] = "rbxassetid://13841410580",
	["frosty"] = "rbxassetid://9166208762",
	["gingerbread_man"] = "rbxassetid://9155464364",
	["ghost_catcher"] = "rbxassetid://9224802656",
	["tinker"] = "rbxassetid://17025762404",
	["ignis"] = "rbxassetid://13835258938",
	["oil_man"] = "rbxassetid://9166206259",
	["jade"] = "rbxassetid://9166306816",
	["dragon_slayer"] = "rbxassetid://10982192175",
	["paladin"] = "rbxassetid://11202785737",
	["pinata"] = "rbxassetid://10011261147",
	["merchant"] = "rbxassetid://9872356790",
	["metal_detector"] = "rbxassetid://9378298061",
	["slime_tamer"] = "rbxassetid://15379766168",
	["nyoka"] = "rbxassetid://17022941410",
	["midnight"] = "rbxassetid://9155462763",
	["pyro"] = "rbxassetid://9155464770",
	["raven"] = "rbxassetid://9166206554",
	["santa"] = "rbxassetid://9166206101",
	["sheep_herder"] = "rbxassetid://9155465730",
	["smoke"] = "rbxassetid://9155462247",
	["spirit_catcher"] = "rbxassetid://9166207943",
	["star_collector"] = "rbxassetid://9872356516",
	["styx"] = "rbxassetid://17014536631",
	["block_kicker"] = "rbxassetid://15382536098",
	["trapper"] = "rbxassetid://9166206875",
	["hatter"] = "rbxassetid://12509388633",
	["ninja"] = "rbxassetid://15517037848",
	["jailor"] = "rbxassetid://11664116980",
	["warrior"] = "rbxassetid://9166207008",
	["mage"] = "rbxassetid://10982191792",
	["void_dragon"] = "rbxassetid://10982192753",
	["cat"] = "rbxassetid://15350740470",
	["wind_walker"] = "rbxassetid://9872355499",
	['skeleton'] = "rbxassetid://120123419412119",
	['winter_lady'] = "rbxassetid://83274578564074",
	['soul_broker'] = 'rbxassetid://130409166262430'
}

local function isFirstPerson()
	local head = lplr.Character and lplr.Character:FindFirstChild('Head')
	if not head then
		return false
	end
	return (head.Position - gameCamera.CFrame.Position).Magnitude < 2
end

local function isFrozen(entity, threshold)
	threshold = threshold or 10
	local char
	if type(entity) == 'table' and entity.Character then
		char = entity.Character
	elseif typeof(entity) == 'Instance' and entity:IsA('Model') then
		char = entity
	elseif entity == nil then
		if not entitylib.isAlive then return false end
		char = entitylib.character.Character
	else
		return false
	end

	local stacks = char:GetAttribute('ColdStacks') or char:GetAttribute('FrostStacks')
		or char:GetAttribute('FreezeStacks') or char:GetAttribute('FROZEN_STACKS')
	if type(stacks) == 'number' and stacks >= threshold then return true end

	if char:FindFirstChild('IceBlock') or char:FindFirstChild('FrozenBlock') or char:FindFirstChild('IceShell') then
		return true
	end

	local humanoid = char:FindFirstChildOfClass('Humanoid')
	return humanoid ~= nil and humanoid.WalkSpeed <= 2
end

local sharedRaycast = RaycastParams.new()
sharedRaycast.FilterType = Enum.RaycastFilterType.Include
local function updateSharedRaycast()
	sharedRaycast.FilterDescendantsInstances = {workspace:FindFirstChild('Map') or workspace}
end
updateSharedRaycast()
vape:Clean(workspace.ChildAdded:Connect(function(child)
	if child.Name == 'Map' then
		updateSharedRaycast()
	end
end))

local function cloneRaycast()
	local r = RaycastParams.new()
	r.FilterType = sharedRaycast.FilterType
	r.FilterDescendantsInstances = sharedRaycast.FilterDescendantsInstances
	r.RespectCanCollide = sharedRaycast.RespectCanCollide
	return r
end

local aimPeekParts = {'Head', 'UpperTorso', 'HumanoidRootPart', 'LowerTorso', 'LeftUpperArm', 'RightUpperArm', 'LeftUpperLeg', 'RightUpperLeg', 'LeftLowerLeg', 'RightLowerLeg', 'Torso'}
local aimPeekCast = RaycastParams.new()
aimPeekCast.FilterType = Enum.RaycastFilterType.Include

local shotTagService = game:GetService('CollectionService')
local shotPlanCache = setmetatable({}, {__mode = 'k'})
local headshotMetaCache = {}
local shotBodyParts = {
	Head = true, UpperTorso = true, LowerTorso = true, Torso = true,
	LeftUpperArm = true, RightUpperArm = true, LeftLowerArm = true, RightLowerArm = true,
	LeftHand = true, RightHand = true, LeftUpperLeg = true, RightUpperLeg = true,
	LeftLowerLeg = true, RightLowerLeg = true, LeftFoot = true, RightFoot = true,
	['Left Arm'] = true, ['Right Arm'] = true, ['Left Leg'] = true, ['Right Leg'] = true
}
local headshotMinChance = 0.2
local splashPad = 3
local projectilePad = 0.25

local function normalCdf(x)
	local sign = x < 0 and -1 or 1
	local z = math.abs(x) / math.sqrt(2)
	local t = 1 / (1 + 0.3275911 * z)
	local y = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * math.exp(-z * z)
	return 0.5 * (1 + sign * y)
end

local function bandChance(lo, hi, sigma)
	if hi <= lo then
		return 0
	end
	if sigma <= 1e-6 then
		return (lo <= 0 and hi >= 0) and 1 or 0
	end
	return math.max(normalCdf(hi / sigma) - normalCdf(lo / sigma), 0)
end

local function headshotWord(val)
	if type(val) ~= 'string' then
		return false
	end
	val = val:lower()
	return val:find('headhunter', 1, true) ~= nil or val:find('headshot', 1, true) ~= nil
end

local function metaHasHeadshot(tbl, depth, seen)
	if type(tbl) ~= 'table' or depth > 3 or seen[tbl] then
		return false
	end
	seen[tbl] = true
	for key, val in tbl do
		if headshotWord(tostring(key)) and val and val ~= 0 then
			return true
		end
		if headshotWord(val) then
			return true
		end
		if type(val) == 'table' and metaHasHeadshot(val, depth + 1, seen) then
			return true
		end
	end
	return false
end

local function isHeadshotShot(tool, projType, extraMeta)
	local toolName = typeof(tool) == 'Instance' and tool.Name or tostring(tool or '')
	projType = tostring(projType or '')
	if headshotWord(toolName) or headshotWord(projType) then
		return true
	end

	if typeof(tool) == 'Instance' then
		for key, val in tool:GetAttributes() do
			if (headshotWord(key) and val and val ~= 0) or headshotWord(val) then
				return true
			end
		end
	end

	local me = lplr or game:GetService('Players').LocalPlayer
	local kit = tostring(me and me:GetAttribute('PlayingAsKit') or ''):lower()
	if kit:find('archer', 1, true) then
		return true
	end
	if type(getLocalKits) == 'function' then
		local ok, kits = pcall(getLocalKits)
		if ok and type(kits) == 'table' then
			for _, equipped in kits do
				if tostring(equipped):lower():find('archer', 1, true) then
					return true
				end
			end
		end
	end

	local key = toolName .. '|' .. projType
	local cached = headshotMetaCache[key]
	if cached == nil then
		cached = false
		pcall(function()
			local seen = {}
			local itemMeta = bedwars.ItemMeta and bedwars.ItemMeta[toolName]
			local projMeta = bedwars.ProjectileMeta and bedwars.ProjectileMeta[projType]
			cached = metaHasHeadshot(itemMeta, 0, seen) or metaHasHeadshot(projMeta, 0, seen)
		end)
		headshotMetaCache[key] = cached
	end
	if cached then
		return true
	end

	if extraMeta ~= nil then
		local ok, found = pcall(metaHasHeadshot, extraMeta, 0, {})
		if ok and found then
			return true
		end
	end
	return false
end

local function projectedExtent(part, axis)
	local cf, size = part.CFrame, part.Size
	return math.abs(axis:Dot(cf.RightVector)) * size.X * 0.5
		+ math.abs(axis:Dot(cf.UpVector)) * size.Y * 0.5
		+ math.abs(axis:Dot(cf.LookVector)) * size.Z * 0.5
end

local function partTakesProjectiles(part)
	return part:IsA('BasePart')
		and part:GetAttribute('IgnoreProjectileCollision') ~= true
		and not shotTagService:HasTag(part, 'ProjectilesIgnore')
		and not shotTagService:HasTag(part, 'ProjectilesIgnored')
end

local function shotTrimLead(origin, aim, impact, velocity, flight, speed, gravity, distance, ping)
	if typeof(origin) ~= 'Vector3' or typeof(aim) ~= 'Vector3'
		or typeof(impact) ~= 'Vector3' or typeof(velocity) ~= 'Vector3'
		or type(flight) ~= 'number' or flight <= 0
		or type(speed) ~= 'number' or speed <= 0 then
		return aim, impact, flight, 0
	end

	local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
	local horizontalSpeed = horizontal.Magnitude
	if horizontalSpeed < 3 then
		return aim, impact, flight, 0
	end

	local maxCorrection = distance < 30 and 0.65 or (distance < 80 and 1.3 or 1.6)
	local latency = math.clamp(tonumber(ping) or 0, 0, 0.3)
	local trim = math.min(latency * 0.45, 0.08, maxCorrection / horizontalSpeed)
	if trim <= 0 then
		return aim, impact, flight, 0
	end

	local correctedImpact = impact - horizontal * trim
	local t = flight
	local g = math.max(tonumber(gravity) or 0, 0)

	for _ = 1, 3 do
		local needed = correctedImpact - origin + Vector3.new(0, 0.5 * g * t * t, 0)
		t = math.max(needed.Magnitude / speed, 0.005)
	end

	local needed = correctedImpact - origin + Vector3.new(0, 0.5 * g * t * t, 0)
	if needed.Magnitude < 0.01 then
		return aim, impact, flight, 0
	end

	return origin + needed.Unit * speed, correctedImpact, t, trim
end

local function shotAimCandidates(parts, origin)
	local large, small, result = {}, {}, {}
	for _, part in parts do
		if partTakesProjectiles(part) then
			if part.Name == 'UpperTorso' or part.Name == 'Torso' or part.Name == 'Head' or part.Name == 'LowerTorso' then
				table.insert(large, part)
			else
				table.insert(small, part)
			end
		end
	end
	local function addCenters(group)
		for _, part in group do
			table.insert(result, {part = part, point = part.Position, phase = 'center'})
		end
	end
	local function addSurfaces(group, faceInset, spread, phase, centerOnly)
		local offsets = centerOnly and {{0, 0}} or {
			{-spread, 0}, {spread, 0}, {0, -spread}, {0, spread},
			{-spread, -spread}, {-spread, spread}, {spread, -spread}, {spread, spread}
		}
		if phase == 'inset' and not centerOnly then
			table.insert(offsets, 1, {0, 0})
		end
		for _, part in group do
			local direction = part.CFrame:PointToObjectSpace(origin)
			local dx = math.abs(direction.X / math.max(part.Size.X, 0.01))
			local dy = math.abs(direction.Y / math.max(part.Size.Y, 0.01))
			local dz = math.abs(direction.Z / math.max(part.Size.Z, 0.01))
			local faceY = dy >= dx and dy >= dz
			local faceX = not faceY and dx >= dz
			local axis = faceY and direction.Y or (faceX and direction.X or direction.Z)
			local face = axis >= 0 and faceInset or -faceInset
			for _, uv in offsets do
				local localPoint
				if faceY then
					localPoint = Vector3.new(part.Size.X * uv[1], part.Size.Y * face, part.Size.Z * uv[2])
				elseif faceX then
					localPoint = Vector3.new(part.Size.X * face, part.Size.Y * uv[2], part.Size.Z * uv[1])
				else
					localPoint = Vector3.new(part.Size.X * uv[1], part.Size.Y * uv[2], part.Size.Z * face)
				end
				table.insert(result, {part = part, point = part.CFrame:PointToWorldSpace(localPoint), phase = phase})
			end
		end
	end
	addCenters(large)
	addCenters(small)
	addSurfaces(large, 0.37, 0.33, 'peek', true)
	addSurfaces(small, 0.37, 0.33, 'peek', true)
	addSurfaces(large, 0.37, 0.33, 'peek')
	addSurfaces(small, 0.37, 0.33, 'peek')
	addSurfaces(large, 0.26, 0.22, 'inset')
	addSurfaces(small, 0.26, 0.22, 'inset')
	return result
end

local function shotWithinReturnDistance(origin, aim, speed, gravity, flight, limit)
	if not limit or limit <= 0 then return true end
	if typeof(origin) ~= 'Vector3' or typeof(aim) ~= 'Vector3' or type(flight) ~= 'number' or flight <= 0 then return false end

	local root = entitylib.character and entitylib.character.RootPart
	if not root then return false end

	local delta = aim - origin
	if delta.Magnitude < 0.01 then return false end

	local velocity = delta.Unit * speed
	local selfVelocity = root.AssemblyLinearVelocity or Vector3.zero
	local start = root.Position
	local steps = math.clamp(math.ceil(flight / 0.04), 4, 24)

	for i = 0, steps do
		local t = flight * i / steps
		local projectile = origin + velocity * t - Vector3.new(0, gravity * t * t * 0.5, 0)
		local shooter = start + selfVelocity * t

		if (projectile - shooter).Magnitude >= limit - 1 then
			return false
		end
	end

	return true
end

local function shotPeekSolve(target, origin, solve, speed, gravity, cast, lifetime, headOnly)
	local char = target and target.Character
	if not char then return nil end

	local parts = {}
	for _, part in char:GetChildren() do
		if shotBodyParts[part.Name] and partTakesProjectiles(part)
			and (not headOnly or part.Name == 'Head') then
			table.insert(parts, part)
		end
	end

	if #parts == 0 then return nil end

	local open, blocked = {}, {}
	for index, candidate in shotAimCandidates(parts, origin) do
		candidate.order = index
		local part = candidate.part
		local localPoint = part.CFrame:PointToObjectSpace(candidate.point)
		local half = part.Size * 0.5
		candidate.margin = math.max(0, math.min(
			half.X - math.abs(localPoint.X),
			half.Y - math.abs(localPoint.Y),
			half.Z - math.abs(localPoint.Z)
		))
		local delta = candidate.point - origin
		local visible = delta.Magnitude > 0.01 and not workspace:Raycast(origin, delta, cast)
		table.insert(visible and open or blocked, candidate)
	end

	local torso = {
		UpperTorso = true,
		Torso = true,
		LowerTorso = true
	}

	local function rank(a, b)
		local aPhase = a.phase == 'center' and 0.2 or a.phase == 'inset' and 0.08 or 0
		local bPhase = b.phase == 'center' and 0.2 or b.phase == 'inset' and 0.08 or 0

		local aScore = a.margin + (torso[a.part.Name] and 0.15 or 0) + aPhase
		local bScore = b.margin + (torso[b.part.Name] and 0.15 or 0) + bPhase

		if aScore ~= bScore then
			return aScore > bScore
		end

		return a.order < b.order
	end
	table.sort(open, rank)
	table.sort(blocked, rank)

	for _, group in {open, blocked} do
		local limit = group == open and 24 or (gravity > 0 and 8 or 0)

		for checked = 1, math.min(#group, limit) do
			local candidate = group[checked]
			local aim, flight, start, impact = solve(candidate.point)

			if aim and flight and typeof(start) == 'Vector3' and flight > 0 and flight <= lifetime then
				local direction = aim - start

				if direction.Magnitude > 0.01
					and prediction.IsTrajectoryClear(start, direction.Unit * speed, gravity, flight, cast) then
					return aim, flight, start, impact
				end
			end
		end
	end

	return nil
end

local function shotSafeFlight(origin, aim, impact, speed, gravity, flight, cast)
	if typeof(origin) ~= 'Vector3' or typeof(aim) ~= 'Vector3'
		or type(flight) ~= 'number' or flight <= 0
		or type(speed) ~= 'number' or speed <= 0 then
		return false
	end
	local delta = aim - origin
	if delta.Magnitude < 1e-5 then return false end
	local velocity = delta.Unit * speed
	local endPoint = origin + velocity * flight - Vector3.new(0, 0.5 * gravity * flight * flight, 0)
	if typeof(impact) == 'Vector3' and (endPoint - impact).Magnitude > 0.65 then
		return false
	end
	return prediction.IsTrajectoryClear(origin, velocity, gravity, flight, cast, nil, nil, 0.1)
end

local function shotBodyFovTarget(origin, radius, maxRange, playersEnabled, npcsEnabled)
	if not gameCamera or typeof(origin) ~= 'Vector3' then return nil end

	local cursor = inputService.TouchEnabled
		and gameCamera.ViewportSize / 2
		or inputService:GetMouseLocation()

	local best = nil
	local bestDistance = math.max(tonumber(radius) or 0, 0)

	for _, ent in entitylib.List do
		local root = ent.RootPart
		local char = ent.Character
		local allowed = (ent.Player and playersEnabled)
			or (not ent.Player and npcsEnabled)

		if allowed and ent.Targetable and root and char and char.Parent
			and (root.Position - origin).Magnitude <= maxRange then
			local rootScreen, rootVisible = gameCamera:WorldToViewportPoint(root.Position)
			if rootVisible and rootScreen.Z > 0 then
				local rootDistance = (Vector2.new(rootScreen.X, rootScreen.Y) - cursor).Magnitude
				if rootDistance <= bestDistance then
					best = ent
					bestDistance = rootDistance
				end
			end
			for _, part in char:GetChildren() do
				if shotBodyParts[part.Name] and partTakesProjectiles(part) then
					local screen, visible = gameCamera:WorldToViewportPoint(part.Position)
					if visible and screen.Z > 0 then
						local distance = (Vector2.new(screen.X, screen.Y) - cursor).Magnitude
						if distance <= bestDistance then
							best = ent
							bestDistance = distance
						end
					end
				end
			end
		end
	end

	return best
end

local function growRect(rect, other)
	if not rect then
		return {other[1], other[2], other[3], other[4]}
	end
	rect[1] = math.min(rect[1], other[1])
	rect[2] = math.max(rect[2], other[2])
	rect[3] = math.min(rect[3], other[3])
	rect[4] = math.max(rect[4], other[4])
	return rect
end

local function padRect(rect, pad)
	return rect and {rect[1] - pad, rect[2] + pad, rect[3] - pad, rect[4] + pad} or nil
end

local function overlapRect(a, b)
	if not a or not b then
		return nil
	end
	local rect = {math.max(a[1], b[1]), math.min(a[2], b[2]), math.max(a[3], b[3]), math.min(a[4], b[4])}
	if rect[2] <= rect[1] or rect[4] <= rect[3] then
		return nil
	end
	return rect
end

local function rectChance(rect, x, y, sh, sv)
	if not rect then
		return 0
	end
	return bandChance(rect[1] - x, rect[2] - x, sh) * bandChance(rect[3] - y, rect[4] - y, sv)
end

local function buildBodyModel(ent, origin)
	local char, root = ent.Character, ent.RootPart
	if not char or not root then return nil end
	local flat = (root.Position - origin) * Vector3.new(1, 0, 1)
	local forward = flat.Magnitude > 1e-3 and flat.Unit or Vector3.new(0, 0, -1)
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local head, body, parts = nil, nil, {}
	for _, part in char:GetChildren() do
		if shotBodyParts[part.Name] and partTakesProjectiles(part) then
			local rel = part.Position - root.Position
			local cx, cy = rel:Dot(right), rel.Y
			local hx = projectedExtent(part, right)
			local hy = projectedExtent(part, Vector3.yAxis)
			local rect = {cx - hx, cx + hx, cy - hy, cy + hy}
			table.insert(parts, {part = part, rect = rect})
			if part.Name == 'Head' then
				head = growRect(head, rect)
			else
				body = growRect(body, rect)
			end
		end
	end
	if not head and not body then return nil end
	return {head = head, body = body, parts = parts, right = right, origin = origin, root = root.Position}
end

local function addSpot(list, x, y)
	for _, spot in list do
		if math.abs(spot.x - x) < 0.15 and math.abs(spot.y - y) < 0.15 then
			return
		end
	end
	table.insert(list, {x = x, y = y})
end

local function bodySpots(model, splash)
	local list = {}
	for _, record in model.parts do
		local part = record.part
		local localDir = part.CFrame:VectorToObjectSpace(model.origin - part.Position)
		local sideX = math.abs(localDir.X) > math.abs(localDir.Z)
		local face = (sideX and localDir.X or localDir.Z) >= 0 and 0.25 or -0.25
		for _, offset in {{0, 0}, {-0.28, 0}, {0.28, 0}, {0, 0.28}, {0, -0.28}, {-0.28, 0.28}, {0.28, 0.28}, {-0.28, -0.28}, {0.28, -0.28}} do
			local localPoint
			if sideX then
				localPoint = Vector3.new(part.Size.X * face, part.Size.Y * offset[2], part.Size.Z * offset[1])
			else
				localPoint = Vector3.new(part.Size.X * offset[1], part.Size.Y * offset[2], part.Size.Z * face)
			end
			local point = part.CFrame:PointToWorldSpace(localPoint)
			local rel = point - model.root
			table.insert(list, {
				x = rel:Dot(model.right), y = rel.Y, point = point, part = part.Name,
				weight = part.Name == 'Head' and 0.75
					or part.Name:find('Foot') and 0.4
					or part.Name:find('LowerLeg') and 0.55
					or part.Name:find('UpperLeg') and 0.8
					or part.Name:find('Hand') and 0.75
					or part.Name:find('Arm') and 0.9
					or 1
			})
		end
	end
	return list
end

local function shotSigmas(lib, root, vel, airborne, flight)
	local lag = type(lib.getlag) == 'function' and lib.getlag() or 0
	local horizon = lag + flight
	local flatSpeed = (vel * Vector3.new(1, 0, 1)).Magnitude
	local missRate = type(lib.GetMissRate) == 'function' and lib.GetMissRate(root) or nil
	local sideErr = (missRate and missRate > 0) and math.max(missRate, 1) or (2 + flatSpeed * 0.3)
	local riseErr = airborne and (4 + math.abs(vel.Y) * 0.2) or (flatSpeed > 4 and 2.5 or 1)
	local sh = math.sqrt(0.04 + (sideErr * horizon) ^ 2)
	local sv = math.min(math.sqrt(0.04 + (riseErr * horizon) ^ 2), 6)
	return sh, sv
end

local function endOcclusion(impact, launch, gravity, flight, from, right, sh, sv, cast, char)
	local arrive = launch + Vector3.new(0, -gravity * flight, 0)
	if arrive.Magnitude < 1e-3 then
		return 1
	end
	local dir = arrive.Unit
	local span = math.clamp((impact - from).Magnitude * 0.5, 1, 8)
	local function open(offset)
		local stop = impact + offset
		local hit = workspace:Raycast(stop - dir * span, dir * span, cast)
		return not hit or (char ~= nil and hit.Instance:IsDescendantOf(char))
	end
	if not open(Vector3.zero) then
		return 0
	end
	local ox = math.clamp(sh, 0.4, 1.5)
	local oy = math.clamp(sv, 0.4, 1.5)
	local count = 2
	for _, offset in {right * ox, right * -ox, Vector3.new(0, oy, 0), Vector3.new(0, -oy, 0)} do
		if open(offset) then
			count += 1
		end
	end
	return count / 6
end

local function planProjectileShot(lib, opts)
	local ent, origin = opts.target, opts.origin
	local root = ent and ent.RootPart
	if not root or not root.Parent or typeof(origin) ~= 'Vector3' then
		return nil
	end
	local speed, gravity = tonumber(opts.speed) or 0, tonumber(opts.gravity) or 0
	if speed <= 0 then
		return nil
	end

	local model = buildBodyModel(ent, origin)
	if not model then
		return nil
	end

	local vel = typeof(opts.velocity) == 'Vector3' and opts.velocity or root.AssemblyLinearVelocity
	local rootPos = root.Position
	local right = model.right
	local pad = opts.splash and splashPad or (opts.radius or projectilePad)
	local head = padRect(model.head, pad)
	if opts.headshot and not head then return nil end
	local headshot = opts.headshot == true
	local cast = opts.cast
	local rects = {}
	for _, record in model.parts do
		table.insert(rects, padRect(record.rect, pad))
	end

	local flightGuess = (rootPos - origin).Magnitude / speed
	if gravity > 0 then flightGuess *= 1.05 end
	local sh, sv = shotSigmas(lib, root, vel, opts.airborne, flightGuess)
	local function hitChance(x, y)
		local best = 0
		for _, rect in rects do
			best = math.max(best, rectChance(rect, x, y, sh, sv))
		end
		return math.clamp(best, 0, 1)
	end

	local spots = bodySpots(model, opts.splash)
	for _, spot in spots do
		spot.head = spot.part == 'Head' and rectChance(head, spot.x, spot.y, sh, sv) or 0
		spot.any = hitChance(spot.x, spot.y) * spot.weight
	end

	local lastSolved
	local function solve(spot)
		lastSolved = spot
		local point = spot.point
		local function run(from)
			return lib.SolveTrajectory(from, speed, gravity, point, vel, opts.playerGravity, opts.hipHeight, opts.jump, cast, opts.airborne, rootPos, root, nil, true)
		end
		local aim, impact, flight = run(origin)
		if not aim or not flight then
			if not tostring(opts.projectile or ''):find('arrow', 1, true) then return nil end
			local lag = math.clamp(type(lib.getlag) == 'function' and lib.getlag() or 0, 0, 0.12)
			local t = math.max((point - origin).Magnitude / speed, 0.01)
			local future = point
			local correction
			for _ = 1, 6 do
				local horizon = t + lag
				local horizontalHorizon = math.max(horizon - 0.04, t)
				local vertical = opts.airborne and (vel.Y * horizon - 0.5 * (tonumber(opts.playerGravity) or workspace.Gravity) * horizon * horizon) or 0
				future = point + Vector3.new(vel.X * horizontalHorizon, vertical, vel.Z * horizontalHorizon)
				correction = future - origin + Vector3.new(0, 0.5 * gravity * t * t, 0)
				t = correction.Magnitude / speed
			end
			if not correction or t <= 0 or t > (opts.lifetime or math.huge) then return nil end
			aim, impact, flight = origin + correction, future, t
			spot.fallback = true
		end
		if opts.spawn then
			local spawn = opts.spawn(origin, aim)
			if typeof(spawn) == 'Vector3' and (spawn - origin).Magnitude > 1e-3 then
				local aim2, impact2, flight2 = run(spawn)
				if not aim2 or not flight2 then
					return nil
				end
				aim, impact, flight = origin + (aim2 - spawn), impact2, flight2
			end
		end
		if flight > (opts.lifetime or math.huge) then
			return nil
		end
		if opts.maxDistance and speed * flight > opts.maxDistance then
			return nil
		end
		local dir = aim - origin
		if dir.Magnitude <= 0.01 then
			return nil
		end
		local launch = dir.Unit * speed
		local from = origin
		if opts.spawn then
			local spawn = opts.spawn(origin, origin + launch)
			if typeof(spawn) == 'Vector3' then
				from = spawn
			end
		end
		return launch, flight, impact, from
	end

	local function inspect(spot)
		if spot.result ~= nil then return spot.result end
		spot.result = false
		local launch, flight, impact, from = solve(spot)
		if not launch then return false end
		if not opts.skipClear then
			local clear = lib.IsTrajectoryClear(from, launch, gravity, flight, cast, ent.Character)
			if not clear then return false end
		end
		local frac = 1
		if typeof(impact) == 'Vector3' and cast then
			frac = endOcclusion(impact, launch, gravity, flight, from, right, sh, sv, cast, ent.Character)
		end
		if frac <= 0 then return false end
		spot.result = {launch = launch, flight = flight, impact = impact, from = from, frac = frac}
		return spot.result
	end

	local checked = 0
	local function pick(metric)
		local order = table.clone(spots)
		table.sort(order, function(a, b)
			return a[metric] > b[metric]
		end)
		local best, bestScore = nil, 0
		for _, spot in order do
			if spot[metric] <= bestScore or checked >= 80 then
				break
			end
			checked += 1
			local result = inspect(spot)
			if result then
				local score = spot[metric] * result.frac
				if score > bestScore then
					best, bestScore = spot, score
				end
			end
		end
		return best, bestScore
	end

	local chosen
	if headshot then
		chosen = pick('head')
	else
		chosen = pick('any')
	end
	if not chosen or not chosen.result then
		return nil
	end

	local result = chosen.result
	return {
		velocity = result.launch,
		flight = result.flight,
		impact = result.impact,
		from = result.from,
		point = chosen.point,
		part = chosen.part,
		fallback = chosen.fallback == true,
		checked = checked,
		chance = chosen.any * result.frac,
		headChance = chosen.head * result.frac,
		headshot = headshot
	}
end

local function projectileSpawnFrom(lib, from, toward, rel)
	local bow = bedwars.BowConstantsTable or {}
	local rx, ry, rz = bow.RelX or 0.8, bow.RelY or -0.6, bow.RelZ or 0
	if type(rel) == 'table' then
		rx, ry, rz = rel.relX or 0, rel.relY or 0, rel.relZ or 0
	end
	return lib.GetSpawnPosition(from, toward, rx, ry, rz)
end

local function observeProjectileTargets(lib, origin, range, gravityOf)
	if type(lib) ~= 'table' or type(lib.Observe) ~= 'function' then
		return
	end
	for _, ent in entitylib.List do
		local root = ent.Targetable and ent.RootPart
		if root and root.Parent and (root.Position - origin).Magnitude <= range then
			local vel = root.AssemblyLinearVelocity
			local inair = (ent.Humanoid and ent.Humanoid.FloorMaterial == Enum.Material.Air) or math.abs(vel.Y) > 0.01
			lib.Observe(root, root.Position, vel, inair, gravityOf(ent), origin, ent.HipHeight, ent.Jumping and 42.6 or nil)
		end
	end
end

local function isSword()
	return store.hand and store.hand.toolType == 'sword'
end

local function hasValidWeapon()
	if not store.hand or not store.hand.tool then return false end
	local toolType = store.hand.toolType
	if store.hand.tool.Name:lower():find('headhunter') then return true end
	return toolType == 'sword' or toolType == 'bow' or toolType == 'crossbow'
end

local function fixPosition(pos)
	if bedwars.BlockController and bedwars.BlockController.getBlockPosition then
		return bedwars.BlockController:getBlockPosition(pos) * 3
	end
	return pos * 3
end

local function isHoldingItem(keywords, includeProjectileSource)
	if not store.hand or not store.hand.tool then return false end
	local toolName = store.hand.tool.Name
	local lowered = toolName:lower()
	for _, kw in keywords do
		if lowered:find(kw) then return true end
	end
	if includeProjectileSource then
		local meta = bedwars.ItemMeta[toolName]
		return meta and meta.projectileSource and true or false
	end
	return false
end

local function isHoldingPickaxe()
	return isHoldingItem({'pickaxe'})
end

local function isEnemy(ent)
	if not ent then return false end
	if ent.Character and ent.Character:HasTag('petrified-player') then return false end
	local myTeam = lplr:GetAttribute('Team')
	if ent.Player then
		local theirTeam = ent.Player:GetAttribute('Team')
		return myTeam ~= nil and theirTeam ~= nil and myTeam ~= theirTeam
	elseif ent.NPC then
		local npcTeam = ent.Character:GetAttribute('Team')
		return not npcTeam or myTeam ~= npcTeam
	end
	return false
end

local blockFaces = {
	Vector3.new(3, 0, 0), Vector3.new(-3, 0, 0), Vector3.new(0, 3, 0),
	Vector3.new(0, -3, 0), Vector3.new(0, 0, 3), Vector3.new(0, 0, -3)
}
local sideFaces = {Vector3.new(3, 0, 0), Vector3.new(-3, 0, 0), Vector3.new(0, 0, 3), Vector3.new(0, 0, -3)}

local function checkFaceAdjacent(pos, faces)
	for _, v in (faces or blockFaces) do
		if getPlacedBlock(pos + v) then return true end
	end
	return false
end

local voidParams = RaycastParams.new()
voidParams.FilterType = Enum.RaycastFilterType.Exclude
local function isAboveVoid(position)
	if not entitylib.isAlive then return false end
	voidParams.FilterDescendantsInstances = {entitylib.character.Character}
	return workspace:Raycast(position, Vector3.new(0, -500, 0), voidParams) == nil
end

local function hasFaceBelowOrSide(pos)
	if getPlacedBlock(pos - Vector3.new(0, 3, 0)) then return true end
	return checkFaceAdjacent(pos, sideFaces)
end

local function nearCorner(poscheck, pos)
	local start = poscheck - Vector3.new(3, 3, 3)
	local fin = poscheck + Vector3.new(3, 3, 3)
	local diff = pos - poscheck
	if diff.Magnitude < 0.001 then
		return poscheck
	end
	local check = poscheck + diff.Unit * 100
	return Vector3.new(
		math.clamp(check.X, start.X, fin.X),
		math.clamp(check.Y, start.Y, fin.Y),
		math.clamp(check.Z, start.Z, fin.Z)
	)
end

local function blockProximity(pos, rangeBlocks)
	rangeBlocks = rangeBlocks or 21
	local range = Vector3.new(rangeBlocks, rangeBlocks, rangeBlocks)
	local mag, best = 60, nil
	local blocks = getBlocksInPoints(
		bedwars.BlockController:getBlockPosition(pos - range),
		bedwars.BlockController:getBlockPosition(pos + range)
	)
	for _, v in blocks do
		local bp = nearCorner(v, pos)
		local d = (pos - bp).Magnitude
		if d < mag and hasFaceBelowOrSide(bp) then
			mag, best = d, bp
		end
	end
	return best
end

local function guiBlocked()
	if bedwars.AppController:isLayerOpen(bedwars.UILayers.MAIN) then return true end
	if vape.IsGuiOpen and vape:IsGuiOpen() then return true end
	return false
end

local function getTargetGravity(ent)
	local char = ent.Character
	local gravity = workspace.Gravity
	local balloons = char and char:GetAttribute('InflatedBalloons')
	if balloons and balloons > 0 then
		gravity = balloonGravity(balloons, char)
	end
	if char and char.PrimaryPart and char.PrimaryPart:FindFirstChild('rbxassetid://8200754399') then
		gravity = 6
	end
	if ent.Player and ent.Player:GetAttribute('IsOwlTarget') then
		for _, owl in collectionService:GetTagged('Owl') do
			if owl:GetAttribute('Target') == ent.Player.UserId and owl:GetAttribute('Status') == 2 then
				gravity = 0
				break
			end
		end
	end
	return gravity
end

local function getTargetVelocity(ent, projType)
	if projType == 'telepearl' then return Vector3.zero end
	return ent.RootPart.AssemblyLinearVelocity or ent.RootPart.Velocity or Vector3.zero
end

local function solveShot(shot, point)
	local plr = shot.plr
	local root = plr.RootPart
	local airborne = shot.airborne
	if airborne == nil then
		airborne = (plr.Humanoid and plr.Humanoid.FloorMaterial == Enum.Material.Air) or math.abs(shot.velocity.Y) > 0.01
	end
	local jump = shot.jump
	if jump == nil then
		jump = plr.Jumping and 42.6 or nil
	end
	local c1, i1, f1 = prediction.SolveTrajectory(shot.origin, shot.speed, shot.gravity, point, shot.velocity, shot.playerGravity, plr.HipHeight, jump, shot.rayCheck, airborne, root.Position, root, nil, true, shot.leadAlpha)
	if not c1 then return nil end
	local s1 = prediction.GetSpawnPosition(shot.origin, c1, shot.rx, shot.ry, shot.rz)
	local c2, i2, f2 = prediction.SolveTrajectory(s1, shot.speed, shot.gravity, point, shot.velocity, shot.playerGravity, plr.HipHeight, jump, shot.rayCheck, airborne, root.Position, root, nil, true, shot.leadAlpha)
	if c2 and f2 then
		c1, i1, f1 = shot.origin + (c2 - s1), i2, f2
		s1 = prediction.GetSpawnPosition(shot.origin, c1, shot.rx, shot.ry, shot.rz)
	end
	return c1, f1, s1, i1
end

local function isGUIOpen()
	local app = bedwars.AppController
	local layers = bedwars.UILayers
	if app:isLayerOpen(layers.MAIN) or app:isLayerOpen(layers.DIALOG) or app:isLayerOpen(layers.POPUP) or app:isAppOpen('BedwarsItemShopApp') then
		return true
	end
	local inv = bedwars.Store:getState().Inventory
	return inv and inv.open
end

local isMobile = inputService.TouchEnabled and not inputService.KeyboardEnabled and not inputService.MouseEnabled

local function getTeammates(namesOnly)
	local result = {}
	local myTeam = lplr:GetAttribute('Team')
	if not myTeam then return result end
	for _, player in playersService:GetPlayers() do
		if player ~= lplr and player:GetAttribute('Team') == myTeam then
			if namesOnly then
				table.insert(result, player.Name)
			else
				local hum = player.Character and player.Character:FindFirstChild('Humanoid')
				if hum and hum.Health > 0 then
					table.insert(result, player)
				end
			end
		end
	end
	if namesOnly then
		table.sort(result)
	end
	return result
end

local function getPlayerHealth(player)
	local char = player and player.Character
	if not char then return 0, 100 end
	local hum = char:FindFirstChildOfClass('Humanoid')
	local health = char:GetAttribute('Health') or (hum and hum.Health) or 0
	local maxHealth = char:GetAttribute('MaxHealth') or (hum and hum.MaxHealth) or 100
	return health, maxHealth
end

local function getWorldFolder()
	local map = workspace:FindFirstChild('Map')
	local worlds = map and map:FindFirstChild('Worlds')
	return worlds and worlds:GetChildren()[1] or nil
end

local function getPickaxeSlot()
	for i, v in store.inventory.hotbar do
		local meta = v.item and bedwars.ItemMeta[v.item.itemType]
		if meta and meta.breakBlock then
			return i - 1
		end
	end
	return nil
end

local function getScaffoldBlockForModule(limitItem)
	if limitItem.Enabled then
		if store.hand.toolType == 'block' then
			return store.hand.tool.Name
		end
		return nil
	end
	local wool = getWool()
	if wool then
		return wool
	end
	for _, item in invItems() do
		local meta = bedwars.ItemMeta[item.itemType]
		if meta and meta.block then
			return item.itemType
		end
	end
	return nil
end

task.spawn(function()
	local STORE_GUARD = true

	local alive = true
	local running = false
	local cleanup = {}
	local jobs = {}
	local heartbeatConnection
	local tracks = setmetatable({}, {__mode = 'k'})
	local sourceCache = setmetatable({}, {__mode = 'k'})
	local skippedListeners = setmetatable({}, {__mode = 'k'})
	local warned = {}
	local caps = {toggle = false, connected = false, source = false}
	local handSkip

	local function logOnce(key, err)
		if warned[key] then return end
		warned[key] = true
		warn('optimizer ' .. key .. ': ' .. tostring(err))
	end

	local function collect(dispose)
		table.insert(cleanup, dispose)
		return dispose
	end

	local function connect(signal, fn)
		local c = signal:Connect(fn)
		collect(function()
			if c.Connected then c:Disconnect() end
		end)
		return c
	end

	local function schedule(seconds, fn, onFailure)
		local job = {interval = seconds, accumulator = 0, callback = fn, fallback = onFailure, active = true}
		table.insert(jobs, job)
		return function()
			job.active = false
		end
	end

	local function tickJobs(dt)
		if not running then return end
		dt = math.min(dt, 0.5)
		for index = #jobs, 1, -1 do
			local job = jobs[index]
			if not job.active then
				table.remove(jobs, index)
			else
				job.accumulator += dt
				if job.accumulator >= job.interval then
					local elapsed = job.accumulator
					job.accumulator = 0
					local ok, result = pcall(job.callback, elapsed)
					if not ok then
						logOnce('scheduled task', result)
						job.active = false
						if job.fallback then pcall(job.fallback) end
					elseif result == false then
						job.active = false
						if job.fallback then pcall(job.fallback) end
					elseif result == 'retire' then
						job.active = false
					elseif type(result) == 'number' and result > 0 then
						job.interval = result
					end
				end
			end
		end
	end

	local function functionSource(fn)
		if type(fn) ~= 'function' then return '' end
		local old = sourceCache[fn]
		if old then return old end
		local source = ''
		if debug and type(debug.info) == 'function' then
			local ok, value = pcall(debug.info, fn, 's')
			if ok and type(value) == 'string' then source = value:lower() end
		end
		sourceCache[fn] = source
		return source
	end

	local function constantsContain(fn, token)
		if not token then return true end
		if not debug or type(debug.getconstants) ~= 'function' then return false end
		local ok, constants = pcall(debug.getconstants, fn)
		return ok and type(constants) == 'table' and table.find(constants, token) ~= nil
	end

	local function upvalue(fn, index)
		if not debug or type(debug.getupvalue) ~= 'function' then return nil end
		local ok, value = pcall(debug.getupvalue, fn, index)
		return ok and value or nil
	end

	local function upvalues(fn)
		if not debug or type(debug.getupvalues) ~= 'function' then return {} end
		local ok, value = pcall(debug.getupvalues, fn)
		return ok and type(value) == 'table' and value or {}
	end

	local function connectionList(signal)
		if not caps.toggle or not caps.source then return {} end
		local ok, list = pcall(getconnections, signal)
		return ok and type(list) == 'table' and list or {}
	end

	local function findConnections(signal, marker, constant)
		local matches = {}
		for _, connection in connectionList(signal) do
			local fn = connection.Function
			if type(fn) == 'function'
				and type(connection.Disable) == 'function'
				and type(connection.Enable) == 'function'
				and functionSource(fn):find(marker, 1, true)
				and constantsContain(fn, constant) then
				table.insert(matches, connection)
			end
		end
		return matches
	end

	local function trackConnection(connection)
		local record = tracks[connection]
		if record then return record end
		if connection.Connected == false or connection.Enabled == false then return nil end
		record = {connection = connection, disabled = false}
		tracks[connection] = record
		return record
	end

	local function setConnectionActive(record, enabled)
		if not running or not record then return end
		local connection = record.connection
		if connection.Connected == false then return end
		if enabled and record.disabled then
			local ok = pcall(connection.Enable, connection)
			if ok then record.disabled = false end
		elseif not enabled and not record.disabled then
			local ok = pcall(connection.Disable, connection)
			if ok then record.disabled = true end
		end
	end

	local function tableWithEntries(container)
		return type(container) == 'table' and next(container) ~= nil
	end

	local function getState()
		local ok, rodux = pcall(function() return bedwars.Store end)
		if not ok or type(rodux) ~= 'table' or type(rodux.getState) ~= 'function' then return nil end
		local suc, state = pcall(rodux.getState, rodux)
		return suc and state or nil
	end

	local function probe()
		if type(getconnections) ~= 'function' then return end
		local be = Instance.new('BindableEvent')
		local hits = 0
		local real = be.Event:Connect(function() hits += 1 end)
		local ok = pcall(function()
			local list = getconnections(be.Event)
			local wrapper = list and list[1]
			if not wrapper or type(wrapper.Disable) ~= 'function' or type(wrapper.Enable) ~= 'function' then return end
			be:Fire()
			task.wait()
			if hits ~= 1 then return end
			wrapper:Disable()
			be:Fire()
			task.wait()
			local stayedOff = hits == 1
			wrapper:Enable()
			be:Fire()
			task.wait()
			caps.toggle = stayedOff and hits == 2
			local suc, value = pcall(function() return debug.info(bedwars.Store.flush, 's') end)
			caps.source = suc and type(value) == 'string' and value:lower():find('rodux', 1, true) ~= nil
			real:Disconnect()
			task.wait()
			caps.connected = wrapper.Connected == false
		end)
		if real.Connected then real:Disconnect() end
		be:Destroy()
		if not ok then
			caps.toggle, caps.connected, caps.source = false, false, false
		end
	end

	local function rateLimitNative(connection, seconds)
		if not caps.connected then return end
		local record = trackConnection(connection)
		if not record then return end
		setConnectionActive(record, false)
		schedule(seconds, function(dt)
			if connection.Connected == false then return false end
			connection.Function(dt)
		end, function()
			setConnectionActive(record, true)
		end)
	end

	local idleGates = {
		{'Stepped', 'dodo-bird-sitting-controller', 'dodo-bird-mount', 'dodo-bird-mount'},
		{'Heartbeat', 'dodo-bird-animation-controller', 'dodo-bird', 'dodo-bird'},
		{'Heartbeat', 'bee-wander-controller', 'bee', 'bee'},
		{'Heartbeat', 'launch-pad-controller', 'SearchRadius', 'launch-pad'},
		{'RenderStepped', 'ballista-controller', 'ballista', 'Ballista'},
		{'Heartbeat', 'ballista-controller', 'ballistaDriverMap', 'Ballista'},
	}

	local function installIdleGates()
		for _, spec in idleGates do
			local signalName, source, constant, tag = unpack(spec)
			local matches = findConnections(runService[signalName], source, constant)
			if #matches == 0 then continue end
			local records = {}
			for _, c in matches do
				local record = trackConnection(c)
				if record then table.insert(records, record) end
			end
			local revision = 0
			local function sync()
				local present = #collectionService:GetTagged(tag) > 0
				for _, record in records do setConnectionActive(record, present) end
			end
			connect(collectionService:GetInstanceAddedSignal(tag), function()
				revision += 1
				sync()
			end)
			connect(collectionService:GetInstanceRemovedSignal(tag), function()
				revision += 1
				local current = revision
				task.delay(0.1, function()
					if running and current == revision then sync() end
				end)
			end)
			sync()
		end
	end

	local modeSpecs = {
		{'Heartbeat', 'gun-game-controller', 'rayMap', 'gun'},
		{'Heartbeat', 'flag-capture-controller', 'rayMap', 'flag'},
		{'Heartbeat', 'turret-camera-controller', 'selectedTurret', 'turret'},
		{'RenderStepped', 'turret-camera-controller', 'selectedTurret', 'turret'},
	}

	local function installModeGates(rodux)
		local gates = {}
		for _, spec in modeSpecs do
			local signalName, source, constant, mode = unpack(spec)
			for _, c in findConnections(runService[signalName], source, constant) do
				local record = trackConnection(c)
				if record then table.insert(gates, {record = record, mode = mode}) end
			end
		end
		if #gates == 0 then return end
		local function sync(state)
			state = state or getState()
			if not state then return end
			local gameState = state.Game or {}
			local queue = tostring(gameState.queueType or ''):lower()
			for _, gate in gates do
				local active = (gate.mode == 'gun' and queue == 'gun_game')
					or (gate.mode == 'flag' and queue:find('flag', 1, true) ~= nil)
					or (gate.mode == 'turret' and gameState.selectedTurret ~= nil)
				setConnectionActive(gate.record, active)
			end
		end
		sync()
		if type(rodux) == 'table' and type(rodux.changed) == 'table' and type(rodux.changed.connect) == 'function' then
			local ok, handle = pcall(rodux.changed.connect, rodux.changed, function(newState) sync(newState) end)
			if ok and type(handle) == 'table' and type(handle.disconnect) == 'function' then
				collect(function() pcall(handle.disconnect) end)
			end
		end
		schedule(0.5, function() sync() end)
	end

	local function installTrainingRoom()
		if not caps.toggle then return end
		local seen = setmetatable({}, {__mode = 'k'})
		local function trainingActive()
			local state = getState()
			local queue = tostring(state and (state.Game or {}).queueType or ''):lower()
			return queue:find('training', 1, true) ~= nil or #collectionService:GetTagged('trainingRoomDummy') > 0
		end
		local function scan()
			if not trainingActive() then return end
			for _, connection in findConnections(runService.Heartbeat, 'training-room-') do
				local fn = connection.Function
				if seen[fn] then continue end
				local origin = functionSource(fn)
				if origin:find('training-room-entity-controller', 1, true) then
					local dummy = upvalue(fn, 1)
					local animTracks = upvalue(fn, 4)
					if typeof(dummy) == 'Instance' and type(animTracks) == 'table' and (animTracks.idle or animTracks.walk) then
						seen[fn] = true
						local root = dummy:FindFirstChild('HumanoidRootPart')
						local active = upvalue(fn, 3)
						local record = trackConnection(connection)
						if record then
							setConnectionActive(record, false)
							schedule(0.2, function()
								if not dummy.Parent then
									tracks[connection] = nil
									if type(connection.Disconnect) == 'function' then pcall(connection.Disconnect, connection) end
									return 'retire'
								end
								if not root or not root.Parent then
									root = dummy:FindFirstChild('HumanoidRootPart')
									if not root then return end
								end
								local nextTrack = root.AssemblyLinearVelocity.Magnitude > 1 and animTracks.walk or animTracks.idle
								if nextTrack ~= active then
									if active then pcall(active.Stop, active) end
									if nextTrack then pcall(nextTrack.Play, nextTrack) end
									active = nextTrack
								end
							end, function()
								setConnectionActive(record, true)
							end)
						end
					end
				elseif origin:find('training-room-hud-side', 1, true)
					or origin:find('training-room-entity-dps-billboard', 1, true) then
					seen[fn] = true
					rateLimitNative(connection, 0.1)
				end
			end
		end
		scan()
		schedule(4, function() scan() end)
		connect(collectionService:GetInstanceAddedSignal('trainingRoomDummy'), function()
			task.delay(0.4, function() if running then scan() end end)
		end)
	end

	local supplementary = {
		{source = 'afk-controller', period = 0.25},
		{source = 'ice-queen-bar-controller', period = 0.5},
		{source = 'player-vacuum-controller', period = 0.25, field = 'activeVacuumingEffects'},
		{source = 'world.world-controller', period = 0.1, constant = 'getWorldFromPosition'},
		{source = 'ability-controller', field = 'enabledAbilities', constant = 'isAbilityBlocked', gate = true, poll = 0.05},
		{source = 'mount-controller', period = 0.5, field = 'activeMounts'},
		{source = 'owl-visual-controller', field = 'userOwlMap', gate = true},
		{source = 'stopwatch-controller', field = 'stopwatchAbilities', gate = true},
		{source = 'life-steal-controller', field = 'hitTimeMap', gate = true},
		{source = 'mage-nature-controller', field = 'hitTimeMap', gate = true},
		{source = 'cloud-enchant-controller', field = 'cloudMap', gate = true},
	}

	local function findOwner(fn, field)
		for _, up in upvalues(fn) do
			if type(up) == 'table' and type(rawget(up, field)) == 'table' then
				return up
			end
		end
		return nil
	end

	local function installSupplementary()
		if not caps.toggle or not caps.source then return end
		local seen = setmetatable({}, {__mode = 'k'})
		local function scan()
			for _, connection in connectionList(runService.Heartbeat) do
				local fn = connection.Function
				if type(fn) ~= 'function' or seen[fn] then continue end
				local source = functionSource(fn)
				if source:find('training-room', 1, true) then continue end
				for _, spec in supplementary do
					if not source:find(spec.source, 1, true) then continue end
					if type(connection.Disable) ~= 'function' or type(connection.Enable) ~= 'function' then break end
					if not spec.gate and not caps.connected then break end
					if spec.constant and not constantsContain(fn, spec.constant) then continue end
					local owner = spec.field and findOwner(fn, spec.field)
					if spec.field and not owner then continue end
					local function hasWork()
						return not owner or tableWithEntries(rawget(owner, spec.field))
					end
					local record = trackConnection(connection)
					if record then
						seen[fn] = true
						if spec.gate then
							setConnectionActive(record, hasWork())
							schedule(spec.poll or 0.1, function()
								if connection.Connected == false then return false end
								setConnectionActive(record, hasWork())
							end, function()
								setConnectionActive(record, true)
							end)
						else
							setConnectionActive(record, false)
							schedule(spec.period, function(dt)
								if connection.Connected == false then return false end
								if hasWork() then
									fn(dt)
								end
							end, function()
								setConnectionActive(record, true)
							end)
						end
					end
					break
				end
			end
		end
		scan()
		schedule(8, function() scan() end)
	end

	local function equivalent(a, b, maxDepth)
		if a == b then return true end
		if maxDepth < 1 or type(a) ~= 'table' or type(b) ~= 'table' then return false end
		for key, value in a do
			if not equivalent(value, b[key], maxDepth - 1) then return false end
		end
		for key in b do
			if a[key] == nil then return false end
		end
		return true
	end

	local function installStoreGuard(rodux)
		if not STORE_GUARD or type(rodux) ~= 'table' then return end
		local baseReducer = rawget(rodux, '_reducer')
		local baseFlush = rodux.flush
		if type(baseReducer) ~= 'function' or type(baseFlush) ~= 'function' then return end
		local ownFlush = rawget(rodux, 'flush')

		local function reducer(previous, action)
			local nextState = baseReducer(previous, action)
			if nextState ~= previous and (type(action) ~= 'table' or action.type ~= 'SetDraft')
				and equivalent(nextState, previous, 6) then
				return previous
			end
			return nextState
		end
		local function flush(self, ...)
			if self._state == self._lastState then
				self._mutatedSinceFlush = false
				return
			end
			return baseFlush(self, ...)
		end

		rodux._reducer = reducer
		rodux.flush = flush
		collect(function()
			if rawget(rodux, '_reducer') == reducer then rodux._reducer = baseReducer end
			if rawget(rodux, 'flush') == flush then rodux.flush = ownFlush end
		end)
	end

	local function installHandSkip(rodux)
		if type(rodux) ~= 'table' or type(islclosure) ~= 'function' then return end
		if not caps.source or not debug or type(debug.getupvalue) ~= 'function' then return end
		local changed = rodux.changed
		if type(changed) ~= 'table' or type(changed._listeners) ~= 'table' or type(changed.fire) ~= 'function' then return end
		local ownFire = rawget(changed, 'fire')
		local owners = setmetatable({}, {__mode = 'k'})
		local lastNew, lastOld, lastSame, lastTool

		local function getHand(state)
			local inventory = type(state) == 'table' and state.Inventory or nil
			local observed = type(inventory) == 'table' and inventory.observedInventory or nil
			local inner = type(observed) == 'table' and observed.inventory or nil
			return type(inner) == 'table' and inner.hand or nil
		end

		local function resolveOwner(listener)
			local known = owners[listener]
			if known ~= nil then return known end
			local owner = false
			local callback = listener.callback
			if type(callback) == 'function' and islclosure(callback) and functionSource(callback):sub(-20) == 'hand-knit-controller' then
				local candidate = upvalue(callback, 1)
				if type(candidate) == 'table' and rawget(candidate, 'enabled') ~= nil then
					owner = candidate
				end
			end
			owners[listener] = owner
			return owner
		end

		local function skip(listener, nextState, oldState)
			if nextState ~= lastNew or oldState ~= lastOld then
				lastNew, lastOld = nextState, oldState
				local hand = getHand(nextState)
				lastSame = hand == getHand(oldState)
				lastTool = type(hand) == 'table' and hand.tool or nil
			end
			if not lastSame then return false end
			local owner = resolveOwner(listener)
			if not owner then return false end
			if not owner.enabled then return true end
			local item = owner.handItem
			return not item or (type(item) == 'table' and item.tool == lastTool)
		end

		local function fire(self, nextState, oldState, ...)
			for _, listener in ipairs(self._listeners) do
				if not listener.disconnected and not skip(listener, nextState, oldState) then
					listener.callback(nextState, oldState, ...)
				end
			end
		end

		handSkip = skip
		changed.fire = fire
		collect(function()
			handSkip = nil
			lastNew, lastOld = nil, nil
			if rawget(changed, 'fire') == fire then changed.fire = ownFire end
		end)
	end

	local function installTablist(rodux)
		if type(rodux) ~= 'table' then return end
		local changed = rodux.changed
		if type(changed) ~= 'table' or type(changed._listeners) ~= 'table'
			or type(changed.fire) ~= 'function' or type(rodux.getState) ~= 'function' then
			return
		end
		local bound = false
		pcall(function()
			bound = contextActionService:GetAllBoundActionInfo()['tab_list-toggle'] ~= nil
		end)
		if not bound then return end

		local okc, tablist = pcall(function() return bedwars.TablistController end)
		if not okc or type(tablist) ~= 'table'
			or type(tablist.openTablist) ~= 'function' or type(tablist.closeTablist) ~= 'function' then
			return
		end

		local originalOpen = tablist.openTablist
		local originalClose = tablist.closeTablist
		local originalFire = changed.fire
		local ownFire = rawget(changed, 'fire')
		local ownListeners = {}
		local cachedGui
		local dirty = false
		local previousState
		local warming = false

		local function captureBefore()
			local snapshot = {}
			for _, listener in changed._listeners do snapshot[listener] = true end
			return snapshot
		end
		local function collectAfter(before)
			for _, listener in changed._listeners do
				if not before[listener] and not listener.disconnected then
					ownListeners[listener] = true
				end
			end
		end
		local function setPaused(paused)
			for listener in ownListeners do
				if listener.disconnected then
					ownListeners[listener] = nil
					skippedListeners[listener] = nil
				else
					skippedListeners[listener] = paused or nil
				end
			end
		end

		local function fire(self, nextState, oldState, ...)
			if not next(ownListeners) then
				return originalFire(self, nextState, oldState, ...)
			end
			local hasPaused = false
			for _, listener in ipairs(self._listeners) do
				if not listener.disconnected then
					if skippedListeners[listener] then
						hasPaused = true
					elseif handSkip and handSkip(listener, nextState, oldState) then
						continue
					elseif type(listener.callback) == 'function' then
						listener.callback(nextState, oldState, ...)
					end
				end
			end
			if hasPaused then
				dirty = true
				previousState = previousState or oldState
			end
		end
		changed.fire = fire

		local function flushDirty()
			if not dirty then return end
			dirty = false
			local state = rodux:getState()
			local previous = previousState or state
			previousState = nil
			for listener in ownListeners do
				if not listener.disconnected and type(listener.callback) == 'function' then
					local succeeded, err = pcall(listener.callback, state, previous)
					if not succeeded then logOnce('tablist listener', err) end
				end
			end
		end

		local function mount(visible)
			if warming then return end
			warming = true
			for listener in ownListeners do skippedListeners[listener] = nil end
			table.clear(ownListeners)
			local before = captureBefore()
			local didOpen, err = pcall(originalOpen)
			collectAfter(before)
			warming = false
			if not didOpen then
				logOnce('tablist open', err)
				return
			end
			local playerGui = lplr:FindFirstChildOfClass('PlayerGui')
			local gui = playerGui and playerGui:FindFirstChild('TabListScreenGui')
			if gui and gui:IsA('ScreenGui') then
				cachedGui = gui
				cachedGui.Enabled = visible
				tablist.tablistOpen = visible
				setPaused(not visible)
			elseif not visible then
				pcall(originalClose)
				table.clear(ownListeners)
			end
		end

		local function open()
			if not running then return originalOpen() end
			if cachedGui and cachedGui.Parent then
				setPaused(false)
				flushDirty()
				cachedGui.Enabled = true
				tablist.tablistOpen = true
			else
				mount(true)
			end
		end
		local function close()
			if not running then return originalClose() end
			if cachedGui and cachedGui.Parent then
				cachedGui.Enabled = false
				tablist.tablistOpen = false
				setPaused(true)
			else
				originalClose()
			end
		end

		tablist.openTablist = open
		tablist.closeTablist = close
		task.delay(0.6, function()
			if not running or tablist.tablistOpen or cachedGui then return end
			local playerGui = lplr:FindFirstChildOfClass('PlayerGui')
			if playerGui and not playerGui:FindFirstChild('TabListScreenGui') then
				mount(false)
			end
		end)

		collect(function()
			setPaused(false)
			for listener in ownListeners do skippedListeners[listener] = nil end
			if tablist.openTablist == open then tablist.openTablist = originalOpen end
			if tablist.closeTablist == close then tablist.closeTablist = originalClose end
			if rawget(changed, 'fire') == fire then changed.fire = ownFire end
			if cachedGui and cachedGui.Parent and not cachedGui.Enabled then
				pcall(originalClose)
			end
			table.clear(ownListeners)
			cachedGui = nil
		end)
	end

	local function restoreAll()
		running = false
		if heartbeatConnection then
			heartbeatConnection:Disconnect()
			heartbeatConnection = nil
		end
		for _, job in jobs do job.active = false end
		table.clear(jobs)
		for connection, record in tracks do
			if record.disabled and connection.Connected ~= false then
				pcall(connection.Enable, connection)
				record.disabled = false
			end
		end
		table.clear(tracks)
		for i = #cleanup, 1, -1 do
			local ok, err = pcall(cleanup[i])
			if not ok then logOnce('cleanup', err) end
		end
		table.clear(cleanup)
	end

	local function start()
		running = true
		heartbeatConnection = runService.Heartbeat:Connect(tickJobs)
		local okStore, rodux = pcall(function() return bedwars.Store end)
		if not okStore then rodux = nil end
		local steps = {
			{'store guard', function() installStoreGuard(rodux) end},
			{'idle gates', installIdleGates},
			{'mode gates', function() installModeGates(rodux) end},
			{'training room', installTrainingRoom},
			{'supplementary', installSupplementary},
			{'hand skip', function() installHandSkip(rodux) end},
		}
		for _, step in steps do
			local ok, err = pcall(step[2])
			if not ok then
				logOnce(step[1], err)
				restoreAll()
				return
			end
		end
	end

	local previous = shared.Aerov4AutomaticOptimizer
	if type(previous) == 'table' and type(previous.Stop) == 'function' then
		pcall(previous.Stop)
	end
	local handle = {Stop = function()
		alive = false
		restoreAll()
	end}
	shared.Aerov4AutomaticOptimizer = handle
	vape:Clean(function()
		handle.Stop()
		if shared.Aerov4AutomaticOptimizer == handle then
			shared.Aerov4AutomaticOptimizer = nil
		end
	end)

	task.spawn(function()
		local ok, err = pcall(probe)
		if not ok then logOnce('probe', err) end
		if not alive then return end
		start()
	end)
end)

run(function()
	local AimAssist
	local Targets
	local Sort
	local AimSpeed
	local Smoothness
	local SmoothnessToggle
	local Distance
	local AngleSlider
	local KillauraTarget
	local ClickAim
	local GUICheck
	local ChatCheck
	local AimPart
	local PriorityMode
	local WorkWithProjectiles
	local projRayCheck = RaycastParams.new()
	projRayCheck.FilterType = Enum.RaycastFilterType.Include

	local function getHeldProjectileMeta()
		local tool = store.hand and store.hand.tool
		local itemMeta = tool and bedwars.ItemMeta[tool.Name]
		local source = itemMeta and itemMeta.projectileSource
		if not source or not source.projectileType then return nil end
		local ammo = tool.Name
		if source.ammoItemTypes and #source.ammoItemTypes > 0 then
			ammo = nil
			for _, item in store.inventory.inventory.items do
				if table.find(source.ammoItemTypes, item.itemType) then
					ammo = item.itemType
					break
				end
			end
		end
		if not ammo then return nil end
		local projType = source.projectileType
		local ok = true
		if type(projType) == 'function' then
			ok, projType = pcall(projType, ammo)
		end
		local projMeta = ok and projType and bedwars.ProjectileMeta[projType]
		if projMeta and type(projMeta.launchVelocity) == 'number' then
			return projMeta
		end
		return nil
	end
	local lockedTarget = nil
	local lastValidTarget = nil
	local lastValidTime = 0
	local GRACE_PERIOD = 0.15
	local lastLook = nil
	local lastLookAt = 0
	local flickUntil = 0
	local FLICK_ANGLE = math.rad(0.6)
	local FLICK_PAUSE = 0.12
	local DEADZONE = math.rad(0.4)

	local function getAimStrength(speedVal, smoothVal)
		local n = math.clamp((speedVal - 1) / 19, 0, 1)
		local alpha = 0.02 * 50 ^ n
		local maxDeg = n >= 1 and math.huge or 120 * 12 ^ n
		if smoothVal then
			local smoothFactor = math.max(1 - ((smoothVal - 1) / 9) * 0.85, 0.05)
			alpha = alpha * smoothFactor
			maxDeg = maxDeg * smoothFactor
		end
		return math.min(alpha, 1), maxDeg, n
	end

	local function getClosestPartToCursor(character)
		local mousePos = inputService.TouchEnabled and (gameCamera.ViewportSize / 2) or inputService:GetMouseLocation()
		local mouseRay = gameCamera:ViewportPointToRay(mousePos.X, mousePos.Y, 0)
		local bestAngle = math.huge
		local bestPart = nil
		local partNames = {
			'Head', 'UpperTorso', 'LowerTorso', 'HumanoidRootPart',
			'LeftUpperArm', 'RightUpperArm', 'LeftLowerArm', 'RightLowerArm',
			'LeftUpperLeg', 'RightUpperLeg', 'LeftLowerLeg', 'RightLowerLeg',
			'LeftFoot', 'RightFoot', 'LeftHand', 'RightHand'
		}
		for _, partName in partNames do
			local part = character:FindFirstChild(partName)
			if part then
				local dirToPart = (part.Position - mouseRay.Origin).Unit
				local angle = math.acos(math.clamp(mouseRay.Direction:Dot(dirToPart), -1, 1))
				if angle < bestAngle then
					bestAngle = angle
					bestPart = part
				end
			end
		end
		return bestPart
	end

	local function isEntValid(ent)
		if not ent or not ent.RootPart or not ent.Character or not ent.Character.Parent then return false end
		if not entitylib.isAlive or not entitylib.character or not entitylib.character.RootPart then return false end
		local hum = ent.Character:FindFirstChildOfClass('Humanoid')
		if not hum or hum.Health <= 0 then return false end
		local dist = (ent.RootPart.Position - entitylib.character.RootPart.Position).Magnitude
		if dist > Distance.Value then return false end
		if not isEnemy(ent) then return false end
		return true
	end

	local function isInAngle(ent)
		if not ent or not ent.RootPart then return false end
		if not entitylib.character or not entitylib.character.RootPart then return false end
		local delta = (ent.RootPart.Position - entitylib.character.RootPart.Position)
		local localFacing = entitylib.character.RootPart.CFrame.LookVector * Vector3.new(1, 0, 1)
		local flatDelta = delta * Vector3.new(1, 0, 1)
		if flatDelta.Magnitude <= 0.001 then return false end
		local angle = math.acos(math.clamp(localFacing:Dot(flatDelta.Unit), -1, 1))
		return angle < math.rad(AngleSlider.Value / 2)
	end

	AimAssist = vape.Categories.Combat:CreateModule({
		Name = 'AimAssist',
		Function = function(callback)
			if callback then
				lockedTarget = nil
				lastValidTarget = nil
				lastValidTime = 0
				lastLook = nil
				flickUntil = 0
				local aimBindName = 'vapeAimAssist'
				AimAssist:Clean(function()
					pcall(function() runService:UnbindFromRenderStep(aimBindName) end)
				end)
				runService:BindToRenderStep(aimBindName, Enum.RenderPriority.Camera.Value + 1, (function(dt)

					if not entitylib.isAlive or not entitylib.character or not entitylib.character.RootPart then
						lockedTarget = nil
						return
					end

					local projMeta
					local validWeapon = store.hand.toolType == 'sword'
					if WorkWithProjectiles and WorkWithProjectiles.Enabled and not validWeapon then
						projMeta = getHeldProjectileMeta()
						validWeapon = projMeta ~= nil
					end
					if not validWeapon then
						lockedTarget = nil
						return
					end

					if ClickAim and ClickAim.Enabled and projMeta then
						if not inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
							return
						end
					elseif ClickAim and ClickAim.Enabled then
						local sc = bedwars.SwordController
						local lastAttack = sc and rawget(sc, 'lastAttack')
						if not lastAttack or (workspace:GetServerTimeNow() - lastAttack) >= 0.4 then
							return
						end
					end

					if not isFirstPerson() then return end
					if GUICheck and GUICheck.Enabled then
						if guiBlocked() then
							lockedTarget = nil
							return
						end
					end
					if ChatCheck and ChatCheck.Enabled and inputService:GetFocusedTextBox() then
						lockedTarget = nil
						return
					end

					local ent = nil

					if KillauraTarget and KillauraTarget.Enabled then
						local ka = store.KillauraTarget
						if ka and ka.RootPart and ka.Character and ka.Character.Parent then
							local hum = ka.Character:FindFirstChildOfClass('Humanoid')
							local dist = ka.RootPart and entitylib.character and entitylib.character.RootPart and (ka.RootPart.Position - entitylib.character.RootPart.Position).Magnitude
							if hum and hum.Health > 0 and dist and dist <= Distance.Value then
								ent = ka
							end
						end
					else
						if PriorityMode and PriorityMode.Enabled and lockedTarget then
							if isEntValid(lockedTarget) and isInAngle(lockedTarget) then
								ent = lockedTarget
							else
								lockedTarget = nil
							end
						end

						if not ent then
							local found = entitylib.EntityPosition({
								Range = Distance.Value,
								Part = 'RootPart',
								Wallcheck = Targets.Walls.Enabled,
								Players = Targets.Players.Enabled,
								NPCs = Targets.NPCs.Enabled,
								Sort = sortmethods[Sort.Value]
							})

							if found then
								lastValidTarget = found
								lastValidTime = tick()
								ent = found
							elseif lastValidTarget and (tick() - lastValidTime) < GRACE_PERIOD then
								local hum = lastValidTarget.Character and lastValidTarget.Character:FindFirstChildOfClass('Humanoid')
								if hum and hum.Health > 0 and lastValidTarget.Character.Parent and isInAngle(lastValidTarget) then
									ent = lastValidTarget
								else
									lastValidTarget = nil
								end
							end

							if ent and PriorityMode and PriorityMode.Enabled then
								lockedTarget = ent
							end
						end
					end	

					if not ent then return end

					if not (KillauraTarget and KillauraTarget.Enabled) then
						if not isEntValid(ent) then
							if PriorityMode and PriorityMode.Enabled then lockedTarget = nil end
							lastValidTarget = nil
							return
						end
						if not isInAngle(ent) then
							if PriorityMode and PriorityMode.Enabled then lockedTarget = nil end
							return
						end
					end

					targetinfo.Targets[ent] = tick() + 1

					local aimPosition
					if AimPart.Value == 'Head' then
						local head = ent.Character and ent.Character:FindFirstChild('Head')
						aimPosition = head and head.Position or ent.RootPart.Position
					elseif AimPart.Value == 'Torso' then
						local torso = ent.Character and (ent.Character:FindFirstChild('UpperTorso') or ent.Character:FindFirstChild('Torso'))
						aimPosition = torso and torso.Position or ent.RootPart.Position
					elseif AimPart.Value == 'Closest' then
						local closest = ent.Character and getClosestPartToCursor(ent.Character)
						aimPosition = closest and closest.Position or ent.RootPart.Position
					else
						aimPosition = ent.RootPart.Position
					end

					if projMeta then
						local heldName = store.hand and store.hand.tool and store.hand.tool.Name or ''
						if heldName:find('fireball') then
							aimPosition = splashAimPoint(ent.RootPart, ent.HipHeight) or aimPosition
						end
						local projSpeed = projMeta.launchVelocity
						local gravity = tonumber(projMeta.gravitationalAcceleration) or 196.2
						if gravity < 1 then gravity = 0 end
						local playerGravity = workspace.Gravity
						local balloons = ent.Character and ent.Character:GetAttribute('InflatedBalloons')
						if balloons and balloons > 0 then
							playerGravity = balloonGravity(balloons, ent.Character)
						end
						local rawVel = ent.RootPart.AssemblyLinearVelocity
						local tHum = ent.Character and ent.Character:FindFirstChildOfClass('Humanoid')
						local airborne = (tHum and tHum.FloorMaterial == Enum.Material.Air) or math.abs(rawVel.Y) > 3
						local map = workspace:FindFirstChild('Map')
						if map then projRayCheck.FilterDescendantsInstances = {map} end
						local bow = bedwars.BowConstantsTable or {}
						local launchPos = entitylib.character.RootPart.Position
						pcall(function()
							local native = bedwars.ProjectileController:getLaunchPosition(store.hand.tool)
							if typeof(native) == 'Vector3' then
								launchPos = native
							end
						end)
						launchPos += Vector3.new(0, 2, 0)
						local spawnPos = prediction.GetSpawnPosition(launchPos, aimPosition, bow.RelX or 0.8, bow.RelY or -0.6, bow.RelZ or 0)
						local calc = prediction.SolveTrajectory(spawnPos, projSpeed, gravity, aimPosition, rawVel, playerGravity, ent.HipHeight, ent.Jumping and 42.6 or nil, projRayCheck, airborne, ent.RootPart.Position, ent.RootPart, nil, true)
						if calc and (calc - spawnPos).Magnitude > 0.01 then
							local shotDir = (calc - spawnPos).Unit
							local camPos = gameCamera.CFrame.Position
							local reach = (camPos - launchPos).Magnitude * (bow.CameraMultiplier or 10)
							local fromCam = launchPos - camPos
							local along = fromCam:Dot(shotDir)
							local disc = along * along - (fromCam:Dot(fromCam) - reach * reach)
							if disc >= 0 then
								local ahead = launchPos + shotDir * (-along + math.sqrt(disc))
								local unit = (ahead - camPos).Unit
								local lift = bow.YTargetOffset or 0.05
								local k = lift * unit.Y
								local scale = k + math.sqrt(math.max(k * k - lift * lift + 1, 0))
								local look = unit * scale - Vector3.new(0, lift, 0)
								if look.Magnitude > 0.01 then
									aimPosition = camPos + look.Unit * 100
								end
							end
						end
					end

					local camCFrame = gameCamera.CFrame
					local look = camCFrame.LookVector
					local toTarget = aimPosition - camCFrame.Position
					if toTarget.Magnitude < 0.001 then return end
					toTarget = toTarget.Unit
					local errAngle = math.acos(math.clamp(look:Dot(toTarget), -1, 1))
					local smoothVal = (SmoothnessToggle and SmoothnessToggle.Enabled and Smoothness) and Smoothness.Value or nil
					local alpha, maxDeg, power = getAimStrength(AimSpeed.Value, smoothVal)
					local now = tick()
					if lastLook and now - lastLookAt < 0.1 then
						local prevErr = math.acos(math.clamp(lastLook:Dot(toTarget), -1, 1))
						if errAngle - prevErr > FLICK_ANGLE then
							flickUntil = now + FLICK_PAUSE * (1 - power)
						end
					end
					lastLook = look
					lastLookAt = now
					if now < flickUntil or errAngle < math.max(DEADZONE * (1 - power), 0.0001) then return end

					alpha = 1 - (1 - alpha) ^ (dt * 60)
					local weight = 1 - 0.6 * (1 - power) * math.clamp(errAngle / math.rad(40), 0, 1)
					local step = math.min(errAngle * alpha * weight, math.rad(maxDeg) * dt)
					local targetCFrame = CFrame.lookAt(camCFrame.Position, aimPosition)
					gameCamera.CFrame = camCFrame:Lerp(targetCFrame, math.clamp(step / errAngle, 0, 1))
					lastLook = gameCamera.CFrame.LookVector
				end))
			else
				lockedTarget = nil
				lastValidTarget = nil
			end
		end,
		Tooltip = 'aa with smooth tracking'
	})

	Targets = AimAssist:CreateTargets({
		Players = true,
		Walls = true
	})

	Sort = AimAssist:CreateDropdown({
		Name = 'Target Mode',
		List = getSortList({'Damage', 'Distance'}),
		Tooltip = 'prioritize targets'
	})

	AimPart = AimAssist:CreateDropdown({
		Name = 'Aim Part',
		List = {'Torso', 'Head', 'Closest'},
		Default = 'Torso'
	})

	AimSpeed = AimAssist:CreateSlider({
		Name = 'Aim Speed',
		Min = 1,
		Max = 20,
		Default = 6,
		Decimal = 10,
		Tooltip = 'how hard aim assist pulls, 1 is a light nudge and 20 locks on'
	})

	Distance = AimAssist:CreateSlider({
		Name = 'Distance',
		Min = 1,
		Max = 30,
		Default = 25,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})

	AngleSlider = AimAssist:CreateSlider({
		Name = 'Max Angle',
		Min = 1,
		Max = 360,
		Default = 60,
	})

	SmoothnessToggle = AimAssist:CreateToggle({
		Name = 'Smoothness',
		Default = false,
		Tooltip = 'makes aim assist feels more legit',
		Function = function(callback)
			if Smoothness then Smoothness.Object.Visible = callback end
		end
	})

	Smoothness = AimAssist:CreateSlider({
		Name = 'Smoothness Amount',
		Min = 1,
		Max = 10,
		Default = 5,
		Visible = false
	})

	PriorityMode = AimAssist:CreateToggle({
		Name = 'Priority Mode',
		Default = false,
		Tooltip = 'stays on one target until target is lost'
	})

	ClickAim = AimAssist:CreateToggle({
		Name = 'Click Aim',
		Default = true,
		Tooltip = 'only aims when clicking'
	})

	KillauraTarget = AimAssist:CreateToggle({
		Name = 'Use Killaura Target',
	})

	GUICheck = AimAssist:CreateToggle({
		Name = 'GUI check',
		Default = true,
		Tooltip = 'wont aim while a menu is open'
	})

	ChatCheck = AimAssist:CreateToggle({
		Name = 'Chat Check',
		Tooltip = 'wont aim while ur typin in chat'
	})

	WorkWithProjectiles = AimAssist:CreateToggle({
		Name = 'Work With Projectiles',
		Default = false,
		Tooltip = 'aims where they gonna be when ur holdin a bow or any projectile'
	})

	task.defer(function()
		if Smoothness and Smoothness.Object then
			Smoothness.Object.Visible = SmoothnessToggle and SmoothnessToggle.Enabled or false
		end
	end)
end)

run(function()
    if isMobile then
        local AutoClicker
        local CPS
        local BlockCPS = {}
        local PlaceBlocksToggle
        local Thread

        local function getSafeCPS()
            if store.hand and store.hand.toolType == 'block' and PlaceBlocksToggle and PlaceBlocksToggle.Enabled and BlockCPS and BlockCPS.GetRandomValue then
                return BlockCPS
            end
            if CPS and CPS.GetRandomValue then
                return CPS
            end
            return nil
        end

        local function AutoClick()
            if Thread then
                task.cancel(Thread)
                Thread = nil
            end

            local initialCPS = getSafeCPS()
            if not initialCPS then return end

            Thread = task.delay(1 / initialCPS.GetRandomValue(), function()
                repeat
                    if not bedwars.AppController:isLayerOpen(bedwars.UILayers.MAIN) then
                        local blockPlacer = bedwars.BlockPlacementController and bedwars.BlockPlacementController.blockPlacer
                        local toolType = store.hand and store.hand.toolType

                        if toolType == 'block' and PlaceBlocksToggle and PlaceBlocksToggle.Enabled and blockPlacer then
                            task.spawn(function()
                                blockPlacer:autoBridge(workspace:GetServerTimeNow() - bedwars.KnockbackController:getLastKnockbackTime() >= 0.2)
                            end)
                        elseif toolType == 'sword' then
                            bedwars.SwordController:swingSwordAtMouse(0.39)
                        end
                    end

                    local currentCPS = getSafeCPS()
                    if not currentCPS then
                        task.wait(0.1)
                    else
                        task.wait(1 / currentCPS.GetRandomValue())
                    end
                until not AutoClicker.Enabled
            end)
        end

        local function StopClick()
            if Thread then
                task.cancel(Thread)
                Thread = nil
            end
        end

        AutoClicker = vape.Categories.Combat:CreateModule({
            Name = 'AutoClicker',
            Function = function(callback)
                if callback then
                    AutoClicker:Clean(inputService.InputBegan:Connect(function(input)
                        if input.UserInputType == Enum.UserInputType.MouseButton1 then
                            AutoClick()
                        end
                    end))

                    AutoClicker:Clean(inputService.InputEnded:Connect(function(input)
                        if input.UserInputType == Enum.UserInputType.MouseButton1 then
                            StopClick()
                        end
                    end))

                    for _, v in {'2', '5'} do
                        pcall(function()
                            AutoClicker:Clean(lplr.PlayerGui.MobileUI[v].MouseButton1Down:Connect(AutoClick))
                            AutoClicker:Clean(lplr.PlayerGui.MobileUI[v].MouseButton1Up:Connect(StopClick))
                        end)
                    end
                else
                    StopClick()
                end
            end,
            Tooltip = 'clicks for you'
        })

        CPS = AutoClicker:CreateTwoSlider({
            Name = 'CPS',
            Min = 1,
            Max = 9,
            DefaultMin = 7,
            DefaultMax = 7
        })

        PlaceBlocksToggle = AutoClicker:CreateToggle({
            Name = 'Place Blocks',
            Default = true,
            Function = function(callback)
                if BlockCPS.Object then
                    BlockCPS.Object.Visible = callback
                end
            end
        })

        BlockCPS = AutoClicker:CreateTwoSlider({
            Name = 'Block CPS',
            Min = 1,
            Max = 20,
            DefaultMin = 12,
            DefaultMax = 12,
            Darker = true
        })

        task.defer(function()
            if BlockCPS and BlockCPS.Object then
                BlockCPS.Object.Visible = PlaceBlocksToggle and PlaceBlocksToggle.Enabled
            end
        end)

    else
        local AutoClicker
        local CPS
        local BlockCPS = {}
        local SwordCPS = {}
        local PlaceBlocksToggle
        local SwingSwordToggle
        local Thread

        local task_wait = task.wait
        local task_spawn = task.spawn
        local padType
        local padStarted = false
        local function isHeld()
            return inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
                or (padType ~= nil and inputService:IsGamepadButtonDown(padType, Enum.KeyCode.ButtonR2))
        end
        local workspace_GetServerTimeNow = function() return workspace:GetServerTimeNow() end

        local function getSafeCPS()
            local toolType = store.hand and store.hand.toolType or nil
            if toolType == 'block' and PlaceBlocksToggle and PlaceBlocksToggle.Enabled and BlockCPS and BlockCPS.GetRandomValue then
                return BlockCPS
            elseif toolType == 'sword' and SwingSwordToggle and SwingSwordToggle.Enabled and SwordCPS and SwordCPS.GetRandomValue then
                return SwordCPS
            elseif CPS and CPS.GetRandomValue then
                return CPS
            end
            return nil
        end

        local function AutoClickskid()
            if Thread then task.cancel(Thread) end
            Thread = task_spawn(function()
                repeat
                    if not bedwars.AppController:isLayerOpen(bedwars.UILayers.MAIN) then
                        local toolType = store.hand and store.hand.toolType
                        if PlaceBlocksToggle.Enabled and toolType == 'block' then
                            local blockPlacer = bedwars.BlockPlacementController and bedwars.BlockPlacementController.blockPlacer
                            if blockPlacer then
                                if (workspace_GetServerTimeNow() - bedwars.BlockCpsController.lastPlaceTimestamp) >= ((1 / 12) * 0.5) then
                                    local mouseinfo = blockPlacer.clientManager:getBlockSelector():getMouseInfo(0)
                                    if mouseinfo and mouseinfo.placementPosition == mouseinfo.placementPosition then
                                        task_spawn(blockPlacer.placeBlock, blockPlacer, mouseinfo.placementPosition)
                                    end
                                end
                            end
                        elseif SwingSwordToggle.Enabled and toolType == 'sword' then
                            local previousSwing = bedwars.SwordController.lastSwing
                            bedwars.SwordController:swingSwordAtMouse(0.39)
                            local currentSwing = bedwars.SwordController.lastSwing
                            if store.kaSwingOnly and type(currentSwing) == 'number' and currentSwing ~= previousSwing then
                                store.kaAutoSwingSerial = (store.kaAutoSwingSerial or 0) + 1
                                store.kaAutoSwingAt = tick()
                            end
                        end
                    end

                    local currentCPS = getSafeCPS()
                    task_wait(1 / (currentCPS and currentCPS.GetRandomValue() or 7))
                until not AutoClicker.Enabled or (padStarted and not isHeld())
            end)
        end

        local function StopAutoClick()
            if Thread then
                task.cancel(Thread)
                Thread = nil
            end
        end

        local MIN_HOLD_TIME = 0.12
        local ActivationScheduled = nil

        AutoClicker = vape.Categories.Combat:CreateModule({
            Name = 'AutoClicker',
            Function = function(callback)
                if callback then
                    AutoClicker:Clean(inputService.InputBegan:Connect(function(input)
                        local pad = input.KeyCode == Enum.KeyCode.ButtonR2
                        if input.UserInputType == Enum.UserInputType.MouseButton1 or pad then
                            if pad then
                                padType = input.UserInputType
                            end
                            if ActivationScheduled then
                                task.cancel(ActivationScheduled)
                            end
                            ActivationScheduled = task.delay(MIN_HOLD_TIME, function()
                                ActivationScheduled = nil
                                if isHeld() then
                                    padStarted = not inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
                                    AutoClickskid()
                                end
                            end)
                        end
                    end))
                    AutoClicker:Clean(inputService.InputEnded:Connect(function(input)
                        local pad = input.KeyCode == Enum.KeyCode.ButtonR2
                        if input.UserInputType == Enum.UserInputType.MouseButton1 or pad then
                            if pad and inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
                                return
                            end
                            if ActivationScheduled then
                                task.cancel(ActivationScheduled)
                                ActivationScheduled = nil
                            end
                            if Thread then
                                task.cancel(Thread)
                                Thread = nil
                            end
                        end
                    end))
                else
                    StopAutoClick()
                end
            end,
            Tooltip = 'clicks for you'
        })

        PlaceBlocksToggle = AutoClicker:CreateToggle({
            Name = 'Place Blocks',
            Default = false,
            Function = function(callback)
                task.defer(function()
                    if BlockCPS and BlockCPS.Object then BlockCPS.Object.Visible = callback end
                end)
            end
        })

        BlockCPS = AutoClicker:CreateTwoSlider({
            Name = 'Block CPS',
            Min = 1,
            Max = 20,
            DefaultMin = 12,
            DefaultMax = 12,
            Darker = true
        })

        SwingSwordToggle = AutoClicker:CreateToggle({
            Name = 'Swing Sword',
            Default = false,
            Function = function(callback)
                if SwordCPS.Object then SwordCPS.Object.Visible = callback end
            end
        })

        SwordCPS = AutoClicker:CreateTwoSlider({
            Name = 'Sword CPS',
            Min = 1,
            Max = 9,
            DefaultMin = 7,
            DefaultMax = 7,
            Darker = true
        })

        task.defer(function()
            if BlockCPS and BlockCPS.Object then
                BlockCPS.Object.Visible = PlaceBlocksToggle and PlaceBlocksToggle.Enabled
            end
            if SwordCPS and SwordCPS.Object then
                SwordCPS.Object.Visible = SwingSwordToggle and SwingSwordToggle.Enabled
            end
        end)
    end
end)  
	
run(function()
	local Attack
	local Mine
	local Place
	local oldAttackReach, oldMineReach, oldPlaceReach
	local oldRegionTarget
	local oldSwingAtMouse
	local lastExtendedAt = 0
	local SwordReach, MineReach, AirReach, AirReachChance

	local function extendedSwordSwing()
		if not Reach.Enabled or not SwordReach.Enabled or not entitylib.isAlive then return end
		local held = store.hand and store.hand.tool
		local metadata = held and bedwars.ItemMeta[held.Name]
		local sword = metadata and metadata.sword
		if not sword or sword.chargedAttack then return end
		local controller = bedwars.SwordController
		if not controller or controller.disableSwingState then return end
		local character = lplr.Character
		local root = character and character.PrimaryPart
		if not root then return end
		local nativeRange = getReach(held)
		if type(nativeRange) ~= 'number' or nativeRange <= 0 then
			nativeRange = 14.4
		end
		if Attack.Value <= nativeRange then return end
		local target = entitylib.EntityPosition({
			Origin = root.Position,
			Range = Attack.Value,
			Wallcheck = true,
			Part = 'RootPart',
			Players = true,
			NPCs = true,
			Sort = sortmethods.Cursor
		})
		local targetRoot = target and target.RootPart
		local targetChar = target and target.Character
		if not targetRoot or not targetChar or not targetChar.Parent then return end
		local targetPosition = targetRoot.Position
		local difference = targetPosition - root.Position
		local distance = difference.Magnitude
		if distance <= nativeRange + 0.05 or distance > Attack.Value then return end
		if AirReach and AirReach.Enabled then
			local humanoid = targetChar:FindFirstChildWhichIsA('Humanoid')
			local airborne = (humanoid and humanoid.FloorMaterial == Enum.Material.Air)
				or math.abs(targetRoot.AssemblyLinearVelocity.Y) > 3

			if airborne and math.random(1, 100) > AirReachChance.Value then
				return
			end
		end
		local active = character:GetAttribute('StatusEffect_fury_potion')
		local fury = (type(active) == 'number' and active > workspace:GetServerTimeNow())
			or active == true

		local delayTime = math.max(0.11, (sword.attackSpeed or 0.3) * (fury and 0.8 or 1))
		local now = os.clock()
		if now - lastExtendedAt < delayTime then return end
		local direction = difference.Unit
		local shifted = root.Position + direction * math.max(distance - nativeRange + 0.001, 0)
		local weapon = held
		local inventory = replicatedStorage:FindFirstChild('Inventories')
		local equippedInventory = inventory and inventory:FindFirstChild(lplr.Name)
		local replicatedWeapon = equippedInventory and equippedInventory:FindFirstChild(held.Name)
		if replicatedWeapon then weapon = replicatedWeapon end

		local payload = {
			weapon = weapon,
			chargedAttack = {chargeRatio = 0},
			entityInstance = targetChar,
			validate = {
				raycast = {
					cameraPosition = {value = gameCamera.CFrame.Position},
					cursorDirection = {value = direction}
				},
				targetPosition = {value = targetPosition},
				selfPosition = {value = shifted}
			}
		}

		local ok = pcall(function()
			local remote = bedwars.Client:Get(remotes.AttackEntity or 'SwordHit')
			if remote.instance and remote.instance.FireServer then
				remote.instance:FireServer(payload)
			else
				remote:SendToServer(payload)
			end
		end)

		if ok then
			lastExtendedAt = now
			store.attackReach = math.floor(distance * 100) / 100
			store.attackReachUpdate = tick() + 1
		end
	end
	local airReachState = false
	local airReachRolled = false
	local _airReachThread

	Reach = vape.Categories.Combat:CreateModule({
		Name = 'Reach',
		Function = function(callback)
			local aeroAlive = newRun(Reach)
			if callback then
				if bedwars.SwordController and not oldSwingAtMouse then
					oldSwingAtMouse = bedwars.SwordController.swingSwordAtMouse

					if type(oldSwingAtMouse) == 'function' then
						bedwars.SwordController.swingSwordAtMouse = function(self, ...)
							if tick() - (self.lastSwing or 0) >= 0.111111111 then
								pcall(extendedSwordSwing)
							end

							return oldSwingAtMouse(self, ...)
						end
					end
				end

				if bedwars.SwordController and not oldRegionTarget then
					oldRegionTarget = bedwars.SwordController.getTargetInRegion
					bedwars.SwordController.getTargetInRegion = function(self, range, ...)
						local cur = bedwars.CombatConstant and bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE
						if SwordReach.Enabled and type(range) == 'number' and cur and cur > (oldAttackReach or 14.4) then
							range = math.max(range, cur - 2)
						end
						return oldRegionTarget(self, range, ...)
					end
				end
				if SwordReach and SwordReach.Enabled then
					task.spawn(function()
						repeat task.wait(0.1) until (bedwars.CombatConstant and bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE) or not Reach.Enabled
						if not Reach.Enabled or not SwordReach.Enabled then return end
						oldAttackReach = bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE
						bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE = Attack.Value + 2
					end)
				end
				
				task.spawn(function()
					repeat task.wait(0.1) until bedwars.BlockBreakController or not Reach.Enabled
					if not Reach.Enabled or not MineReach or not MineReach.Enabled then return end
					
					pcall(function()
						local blockBreaker = bedwars.BlockBreakController:getBlockBreaker()
						if blockBreaker then
							oldMineReach = oldMineReach or blockBreaker:getRange()
							blockBreaker:setRange(Mine.Value)
						end
					end)
				end)
				
				local _reachLoopThread = task.spawn(function()
					while aeroAlive() do
						task.wait(5)
						if not Reach.Enabled then break end
						if SwordReach.Enabled and not (AirReach and AirReach.Enabled) and bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE ~= Attack.Value + 2 then
							bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE = Attack.Value + 2
						end
						if MineReach.Enabled then
							pcall(function()
								local blockBreaker = bedwars.BlockBreakController:getBlockBreaker()
								if blockBreaker and blockBreaker:getRange() ~= Mine.Value then
									oldMineReach = oldMineReach or blockBreaker:getRange()
									blockBreaker:setRange(Mine.Value)
								end
							end)
						end
					end
				end)
				airReachRolled = false
				_airReachThread = task.spawn(function()
					while aeroAlive() do
						task.wait(0.05)
						if not Reach.Enabled then break end
						if not AirReach or not AirReach.Enabled or not SwordReach.Enabled then
							airReachRolled = false
						else
							local ent = store.KillauraTarget
							local tchar = ent and ent.Character
							local hum = tchar and tchar:FindFirstChildOfClass('Humanoid')
							local inAir = false
							if hum then
								inAir = hum.FloorMaterial == Enum.Material.Air
								if not inAir then
									local st = hum:GetState()
									inAir = st == Enum.HumanoidStateType.Jumping or st == Enum.HumanoidStateType.Freefall
								end
								if not inAir then
									local root = tchar.PrimaryPart
									local vy = root and root.AssemblyLinearVelocity.Y or 0
									inAir = math.abs(vy) > 3
								end
							end
							if not inAir then
								airReachRolled = false
								bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE = Attack.Value + 2
							else
								if not airReachRolled then
									airReachRolled = true
									airReachState = math.random(1, 100) <= AirReachChance.Value
								end
								bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE = airReachState and (Attack.Value + 2) or (oldAttackReach or 14.4)
							end
						end
					end
				end)
				Reach:Clean(function()
					if _airReachThread then
						pcall(task.cancel, _airReachThread)
						_airReachThread = nil
					end
					airReachRolled = false
				end)
				Reach:Clean(function()
					if _reachLoopThread then
						pcall(task.cancel, _reachLoopThread)
						_reachLoopThread = nil
					end
				end)
			else
				if oldSwingAtMouse and bedwars.SwordController then
					bedwars.SwordController.swingSwordAtMouse = oldSwingAtMouse
					oldSwingAtMouse = nil
				end

				if oldRegionTarget then
					bedwars.SwordController.getTargetInRegion = oldRegionTarget
					oldRegionTarget = nil
				end
				if oldAttackReach then
					bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE = oldAttackReach
				end
				
				if oldMineReach then
					pcall(function()
						local blockBreaker = bedwars.BlockBreakController:getBlockBreaker()
						if blockBreaker then
							blockBreaker:setRange(oldMineReach)
						end
					end)
				end

				oldAttackReach, oldMineReach = nil, nil
			end
		end,
		Tooltip = 'increases reach for attacking, mining'
	})
	
	SwordReach = Reach:CreateToggle({
		Name = 'Sword Reach',
		Default = true,
		Function = function(v)
			if Attack then Attack.Object.Visible = v end
			if Reach.Enabled then
				if v then
					bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE = Attack.Value + 2
				else
					bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE = oldAttackReach or 14.4
				end
			end
		end
	})

	Attack = Reach:CreateSlider({
		Name = 'Attack Range',
		Darker = true,
		Visible = true,
		Min = 0,
		Max = 20,
		Default = 18,
		Function = function(val)
			if Reach.Enabled then
				bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE = val + 2
			end
		end,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	
	AirReach = Reach:CreateToggle({
		Name = 'Air Reach',
		Default = false,
		Tooltip = 'puts ur reach back to normal when they in the air so it looks legit',
		Function = function(v)
			if AirReachChance then AirReachChance.Object.Visible = v end
			if not v and Reach.Enabled and SwordReach and SwordReach.Enabled then
				bedwars.CombatConstant.RAYCAST_SWORD_CHARACTER_DISTANCE = Attack.Value + 2
			end
		end
	})

	AirReachChance = Reach:CreateSlider({
		Name = 'Air Reach Chance',
		Min = 0,
		Max = 100,
		Default = 50,
		Suffix = '%',
		Darker = true,
		Visible = false,
		Tooltip = 'how often u still get reach while they jumpin'
	})

	MineReach = Reach:CreateToggle({
		Name = 'Mine Reach',
		Default = false,
		Function = function(v)
			if Mine then Mine.Object.Visible = v end
			if Reach.Enabled then
				pcall(function()
					local blockBreaker = bedwars.BlockBreakController:getBlockBreaker()
					if blockBreaker then
						if v then
							oldMineReach = oldMineReach or blockBreaker:getRange()
							blockBreaker:setRange(Mine.Value)
						elseif oldMineReach then
							blockBreaker:setRange(oldMineReach)
						end
					end
				end)
			end
		end
	})

	Mine = Reach:CreateSlider({
		Name = 'Mine Range',
		Darker = true,
		Visible = false,
		Min = 0,
		Max = 30,
		Default = 18,
		Function = function(val)
			if Reach.Enabled then
				pcall(function()
					local blockBreaker = bedwars.BlockBreakController:getBlockBreaker()
					if blockBreaker then
						blockBreaker:setRange(val)
					end
				end)
			end
		end,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
end)

run(function()
	local Sprint
	local old
	local sprintSession = 0
	
	Sprint = vape.Categories.Combat:CreateModule({
		Name = 'Sprint',
		Function = function(callback)
			if callback ~= Sprint.Enabled then return end
			sprintSession = sprintSession + 1
			local session = sprintSession
			local controller = bedwars.SprintController
			if callback then
				if inputService.TouchEnabled then 
					pcall(function() 
						lplr.PlayerGui.MobileUI['4'].Visible = false 
					end) 
				end
				old = nil
				task.spawn(function()
					while Sprint.Enabled and sprintSession == session do
						if entitylib.isAlive then
							pcall(function()
								if not controller:isSprinting() then
									controller:startSprinting()
								end
							end)
						end
						task.wait(0.12)
					end
				end)
			else
				if inputService.TouchEnabled then 
					pcall(function() 
						lplr.PlayerGui.MobileUI['4'].Visible = true 
					end) 
				end
				pcall(function()
					controller:stopSprinting()
				end)
			end
		end,
	})
end)

run(function()
	local Velocity
	local Vertical
	local Horizontal
	local Targetting
	local Chance
	local VoidKB
	local VoidHorizontal
	local VoidVertical
	local old = nil
	local rand = Random.new()
	local lastVoidCheck = 0
	local lastVoidPosition
	local lastVoidResult = false

	local function loneBlockUnderFeet(root)
		local controller = bedwars.BlockController
		local blocks = controller and controller:getStore()
		if not blocks then return false end
		local hip = entitylib.character and entitylib.character.HipHeight or 3
		local feet = root.Position - Vector3.new(0, hip, 0)
		local center = controller:getBlockPosition(feet - Vector3.new(0, 0.5, 0))
		local best, bestDist
		for dy = 1, -6, -1 do
			for dx = -1, 1 do
				for dz = -1, 1 do
					local cell = center + Vector3.new(dx, dy, dz)
					if blocks:getBlockAt(cell) then
						local dist = (cell * 3 - feet).Magnitude
						if not bestDist or dist < bestDist then
							best, bestDist = cell, dist
						end
					end
				end
			end
		end
		if not best then return true end
		for dx = -1, 1 do
			for dy = -1, 1 do
				for dz = -1, 1 do
					if (dx ~= 0 or dy ~= 0 or dz ~= 0) and blocks:getBlockAt(best + Vector3.new(dx, dy, dz)) then
						return false
					end
				end
			end
		end
		return true
	end

	local function nearVoid(root)
		if not VoidKB or not VoidKB.Enabled then return false end
		local character = lplr.Character
		if typeof(root) ~= 'Instance' or not root:IsA('BasePart') or not character or not root:IsDescendantOf(character) then return false end
		local now = os.clock()
		if lastVoidPosition and now - lastVoidCheck < 0.08 and (root.Position - lastVoidPosition).Magnitude < 1.5 then
			return lastVoidResult
		end
		lastVoidCheck = now
		lastVoidPosition = root.Position
		local world = getWorldFolder()
		local blocksFolder = world and world:FindFirstChild('Blocks')
		local overlap = OverlapParams.new()
		if blocksFolder then
			overlap.FilterType = Enum.RaycastFilterType.Include
			overlap.FilterDescendantsInstances = {blocksFolder}
		else
			overlap.FilterType = Enum.RaycastFilterType.Exclude
			overlap.FilterDescendantsInstances = {character, gameCamera}
		end
		local dangerous = true
		for _, part in workspace:GetPartBoundsInRadius(root.Position, 9, overlap) do
			if part.CanCollide then
				dangerous = false
				break
			end
		end
		if not dangerous then
			dangerous = loneBlockUnderFeet(root)
		end
		lastVoidResult = dangerous
		return dangerous
	end

	Velocity = vape.Categories.Combat:CreateModule({
		Name = 'Velocity',
		Tooltip = 'control you to edit ur knockback',
		Function = function(callback)
			if callback then
				old = bedwars.KnockbackUtil.applyKnockback

				bedwars.KnockbackUtil.applyKnockback = function(root, mass, dir, knockback, ...)
					if nearVoid(root) then
						local modified = table.clone(knockback or {})
						modified.horizontal = (modified.horizontal or 1) * (VoidHorizontal.Value / 100)
						modified.vertical = (modified.vertical or 1) * (VoidVertical.Value / 100)
						if modified.horizontal == 0 and modified.vertical == 0 then return end
						return old(root, mass, dir, modified, ...)
					end
					local check = (not Targetting.Enabled) or entitylib.EntityPosition({
						Range = 50,
						Part = 'RootPart',
						Players = true
					})

					local chance = rand:NextNumber(0, 100)
					chance = math.floor(chance)
					if chance >= Chance.Value then return old(root, mass, dir, knockback, ...) end

					if check then
						knockback = knockback or {}
						if Horizontal.Value == 0 and Vertical.Value == 0 then return end
						knockback.horizontal = (knockback.horizontal or 1) * (Horizontal.Value / 100)
						knockback.vertical = (knockback.vertical or 1) * (Vertical.Value / 100)
					end

					return old(root, mass, dir, knockback, ...)
				end
			else
				bedwars.KnockbackUtil.applyKnockback = old
				old = nil
			end
		end
	})
	Vertical = Velocity:CreateSlider({
		Name = "Vertical",
		Min = 0,
		Max = 100,
		Default = 100,
		Decimal = 1
	})
	Horizontal = Velocity:CreateSlider({
		Name = "Horizontal",
		Min = 0,
		Max = 100,
		Default = 100,
		Decimal = 1
	})
	Targetting = Velocity:CreateToggle({
		Name = 'Only when targetting',
		Default = false
	})
	Chance = Velocity:CreateSlider({
		Name = "Chance",
		Min = 0,
		Max = 100,
		Default = 100,
		Decimal = 1,
		Suffix = '%',
		Tooltip = 'how often it actually changes ur knockback, 100 means every hit'
	})
	VoidKB = Velocity:CreateToggle({
		Name = 'Void KB',
		Default = false,
		Function = function(enabled)
			if VoidHorizontal and VoidHorizontal.Object then VoidHorizontal.Object.Visible = enabled end
			if VoidVertical and VoidVertical.Object then VoidVertical.Object.Visible = enabled end
			lastVoidPosition = nil
		end
	})
	VoidHorizontal = Velocity:CreateSlider({
		Name = 'Void Horizontal',
		Min = 0,
		Max = 100,
		Default = 0,
		Decimal = 1,
		Suffix = '%',
		Darker = true,
		Visible = false
	})
	VoidVertical = Velocity:CreateSlider({
		Name = 'Void Vertical',
		Min = 0,
		Max = 100,
		Default = 100,
		Decimal = 1,
		Suffix = '%',
		Darker = true,
		Visible = false
	})
end)


local function watchTargets()
	return runService.Heartbeat:Connect(function()
		if not entitylib.isAlive or not prediction.Observe then return end
		local here = entitylib.character.RootPart.Position
		for _, ent in entitylib.List do
			local root = ent.RootPart
			if root and root.Parent and ent.Targetable and (root.Position - here).Magnitude < 250 then
				local vel = root.AssemblyLinearVelocity
				local air = (ent.Humanoid and ent.Humanoid.FloorMaterial == Enum.Material.Air) or math.abs(vel.Y) > 2
				pcall(prediction.Observe, root, root.Position, vel, air, workspace.Gravity, here, ent.HipHeight, ent.Jumping and 42.6 or nil)
			end
		end
	end)
end

run(function()
	local SilentAim
	local ShotDump
	local dumpRec
	local function dump(name, ...)
		return shotdump and shotdump.call(name, ...)
	end
	local function dnote(key, value)
		if dumpRec then dumpRec.solver[key] = value end
	end
	local function dattempt(point, why)
		if dumpRec then
			local list = dumpRec.solver.attempts
			if why == 'ok' or #list < 14 then
				list[#list + 1] = {point, why}
			end
		end
		return false
	end
	local function dumpState(on)
		if not shotdump then
			if on then notif('SilentAim', 'shotdump.lua is missing in aerov4/libraries', 6, 'alert') end
			return
		end
		shotdump.use('SilentAim', on, {entitylib = entitylib, bedwars = bedwars, vapeEvents = vapeEvents, notif = notif, prediction = prediction})
	end
	local Targets
	local SortMethod
	local Range
	local FOV
	local SAFOVCircle
	local OtherProjectiles
	local Blacklist
	local AutoCharge
	local skidChargePercent
	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Include
	rayCheck.FilterDescendantsInstances = {workspace:FindFirstChild('Map')}
	local namecall
	local namecallHooked = false
	local _saVelHistory = {}
	local _saVelStamp = {}
	local fovConn

	local function getMousePosition()
		if inputService.TouchEnabled then
			return gameCamera.ViewportSize / 2
		end
		return inputService:GetMouseLocation()
	end

	local shotTool, shotProj
	local function getTargetPart(plr)
		local tool = (typeof(shotTool) == 'Instance' and shotTool) or (store.hand and store.hand.tool)
		local head = plr.Character and plr.Character:FindFirstChild('Head')
		if head and isHeadshotShot(tool, shotProj) then
			return head
		end
		return plr.RootPart
	end

	local function isBlacklisted(projType)
		local key = (projType == 'glue_trap' or projType == 'glue_projectile') and 'gloop' or projType
		if Blacklist and table.find(Blacklist.ListEnabled or Blacklist.Value or {}, key) then
			return true
		end
		return false
	end

	local fovDrawing
	local function isHoldingProjectile()
		local tool = store.hand and store.hand.tool
		local itemType = tool and tool.Name or ''
		local itemMeta = bedwars.ItemMeta and bedwars.ItemMeta[itemType]
		if not (itemMeta and itemMeta.projectileSource) then return false end
		local src = itemMeta.projectileSource
		local isArrow = src.ammoItemTypes and table.find(src.ammoItemTypes, 'arrow')
		local isHeadhunter = itemType:find('headhunter')
		if isArrow or isHeadhunter then return true end
		if OtherProjectiles and OtherProjectiles.Enabled then
			local projectileType = src.projectileType and (type(src.projectileType) == 'function' and src.projectileType('arrow') or src.projectileType) or ''
			for _, black in ipairs(Blacklist and Blacklist.ListEnabled or {}) do
				if tostring(projectileType):find(black) then return false end
			end
			return true
		end
		return false
	end
	local function runFOVCircle(state)
		if fovConn then fovConn:Disconnect() fovConn = nil end
		if fovDrawing then fovDrawing:Destroy() fovDrawing = nil end
		if not state then return end
		fovDrawing = Instance.new('Frame')
		fovDrawing.Name = 'SAFOVCircle'
		fovDrawing.BackgroundTransparency = 1
		fovDrawing.AnchorPoint = Vector2.new(0.5, 0.5)
		fovDrawing.Visible = false
		local stroke = Instance.new('UIStroke')
		stroke.Thickness = 1
		stroke.Color = Color3.fromRGB(255, 255, 255)
		stroke.Parent = fovDrawing
		local corner = Instance.new('UICorner')
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = fovDrawing
		fovDrawing.Parent = vape.gui
		fovConn = runService.RenderStepped:Connect(function()
			if not fovDrawing or not FOV or not FOV.Value then return end
			local shouldShow = SilentAim and SilentAim.Enabled and SAFOVCircle and SAFOVCircle.Enabled and isHoldingProjectile()
			fovDrawing.Visible = shouldShow
			if shouldShow then
				local mousePos
				if inputService.TouchEnabled then
					mousePos = gameCamera.ViewportSize / 2
				else
					local mp = inputService:GetMouseLocation()
					mousePos = Vector2.new(mp.X, mp.Y)
				end
				fovDrawing.Position = UDim2.fromOffset(mousePos.X, mousePos.Y)
				fovDrawing.Size = UDim2.fromOffset(FOV.Value * 2, FOV.Value * 2)
			end
		end)
	end

	local function solveSilent(args)
		local origin, velocity, projType = args[4], args[6], args[3]
		shotTool, shotProj = args[1], projType
		if typeof(origin) ~= 'Vector3' then
			origin = args[5]
		end
		if typeof(origin) ~= 'Vector3' or typeof(velocity) ~= 'Vector3' or type(projType) ~= 'string' then
			return
		end

		if (not OtherProjectiles.Enabled) and not projType:find('arrow') then
			return
		end

		if isBlacklisted(projType) then return end
		dnote('stage', 'filter ok')
		local meta = bedwars.ProjectileMeta[projType]
		if not meta then return end
		local projSpeed = velocity.Magnitude
		if projSpeed <= 0 then return end

		if AutoCharge and AutoCharge.Enabled then
			local sourceTool = args[1]
			local itemMeta = sourceTool and bedwars.ItemMeta[sourceTool.Name]
			local sourceMeta = itemMeta and itemMeta.projectileSource
			local overrides

			if meta.getProjectileOverridesFunction then
				pcall(function()
					overrides = meta.getProjectileOverridesFunction(lplr)
				end)
			end

			overrides = type(overrides) == 'table' and overrides or {}

			local baseSpeed = tonumber(overrides.launchVelocityOverride) or tonumber(meta.launchVelocity) or projSpeed
			local minScalar = tonumber(sourceMeta and sourceMeta.minStrengthScalar) or 1
			local chargeRatio = math.clamp(skidChargePercent.Value / 100, 0, 1)

			projSpeed = baseSpeed * (minScalar + (1 - minScalar) * chargeRatio)
		end

		local gravity = tonumber(meta.gravitationalAcceleration)
		if gravity == nil then gravity = 196.2 end
		if gravity < 1 then gravity = 0 end

		local plr = entitylib.EntityMouse({
			Part = 'RootPart',
			Range = FOV.Value,
			Players = Targets.Players.Enabled,
			NPCs = (Targets.NPCs and Targets.NPCs.Enabled) or false,
			Wallcheck = false,
			Sort = sortmethods[SortMethod.Value or 'Cursor'],
			Origin = origin,
		})
		if not plr then return end
		dnote('stage', 'target')

		local targetBodyPart = getTargetPart(plr)
		if not targetBodyPart then return end
		local dist = (targetBodyPart.Position - origin).Magnitude
		if dist > Range.Value then return end
		local playerGravity = getTargetGravity(plr)
		local rawVel = getTargetVelocity(plr, projType)
		local _velKey = tostring(plr)
		_saVelHistory[_velKey] = rawVel
		_saVelStamp[_velKey] = tick()
		local aimTarget = targetBodyPart.Position
		if tostring(projType):find('fireball') then
			aimTarget = splashAimPoint(plr.RootPart, plr.HipHeight) or aimTarget
		end
		local _map = workspace:FindFirstChild('Map')
		if _map then rayCheck.FilterDescendantsInstances = {_map} end
		dump('setTarget', dumpRec, plr, targetBodyPart, aimTarget, rayCheck)
		local lifetime = tonumber(meta.predictionLifetimeSec) or tonumber(meta.lifetimeSec) or (projSpeed > 0 and math.min(3, 120 / projSpeed) or 3)
		local spawnPos = origin
		local bow = bedwars.BowConstantsTable or {}
		local rx, ry, rz = bow.RelX or 0.8, bow.RelY or -0.6, bow.RelZ or 0
		local srcMeta = typeof(args[1]) == 'Instance' and bedwars.ItemMeta[args[1].Name]
		local rel = srcMeta and srcMeta.projectileSource and srcMeta.projectileSource.relativeOverride
		if type(rel) == 'table' then
			rx, ry, rz = rel.relX or 0, rel.relY or 0, rel.relZ or 0
		end
		local shot = {
			plr = plr,
			origin = spawnPos,
			speed = projSpeed,
			gravity = gravity,
			velocity = rawVel,
			playerGravity = playerGravity,
			rayCheck = rayCheck,
			rx = rx,
			ry = ry,
			rz = rz
		}
		local function aimAt(point)
			return solveShot(shot, point)
		end
		local headOnly = tostring(projType):lower():find('headhunter', 1, true) ~= nil
			or (typeof(args[1]) == 'Instance' and args[1].Name:lower():find('headhunter', 1, true) ~= nil)
		local body = plr.Character
		local preferred = targetBodyPart
		if not preferred:IsA('BasePart') or not shotBodyParts[preferred.Name] then
			preferred = body and (body:FindFirstChild('UpperTorso') or body:FindFirstChild('Torso') or body:FindFirstChild('Head'))
		end
		local names = headOnly and {'Head'} or {
			'Head', 'UpperTorso', 'Torso',
			'LeftUpperArm', 'RightUpperArm',
			'LeftLowerArm', 'RightLowerArm',
			'LeftHand', 'RightHand',
			'Left Arm', 'Right Arm'
		}
		local parts, seen = {}, {}
		local function addPart(part)
			if part and not seen[part] and partTakesProjectiles(part) then
				seen[part] = true
				table.insert(parts, part)
			end
		end
		if headOnly then
			addPart(body and body:FindFirstChild('Head'))
		else
			if preferred and table.find(names, preferred.Name) then
				addPart(preferred)
			end
			for _, name in names do
				addPart(body and body:FindFirstChild(name))
			end
		end
		if dumpRec then
			local s = dumpRec.solver
			s.speed, s.grav, s.life, s.pgrav, s.rawVel, s.headOnly, s.parts = projSpeed, gravity, lifetime, playerGravity, rawVel, headOnly, #parts
			s.preferred = preferred and preferred.Name
			s.stage = 'solving'
		end
		local calc, flightTime, impact
		local checks, solves = 0, 0
		local function tryPoint(point)
			if checks >= 220 or solves >= 48 then return false end
			checks += 1
			if workspace:Raycast(spawnPos, point - spawnPos, rayCheck) then return dattempt(point, 'blocked') end
			solves += 1
			local c, f, shotStart, i = aimAt(point)
			if not c or not f or f <= 0 then return dattempt(point, 'nosolve') end
			if f > lifetime then return dattempt(point, 'flight ' .. tostring(f)) end
			local delta = c - spawnPos
			if delta.Magnitude <= 0.01 then return dattempt(point, 'tiny') end
			if not prediction.IsTrajectoryClear(shotStart, delta.Unit * projSpeed, gravity, f, rayCheck) then
				dattempt(point, 'arc blocked')
				return false
			end
			calc, flightTime, impact = c, f, i
			dattempt(point, 'ok')
			return true
		end
		for _, part in parts do
			if tryPoint(part.Position) then break end
		end
		if not calc then
			local passes = {
				{{0, 0}, {-0.46, 0}, {0.46, 0}, {0, -0.46}, {0, 0.46}},
				{{-0.46, -0.46}, {-0.46, 0.46}, {0.46, -0.46}, {0.46, 0.46}},
				{{-0.23, 0}, {0.23, 0}, {0, -0.23}, {0, 0.23},
				 {-0.23, -0.46}, {0.23, -0.46}, {-0.23, 0.46}, {0.23, 0.46},
				 {-0.46, -0.23}, {-0.46, 0.23}, {0.46, -0.23}, {0.46, 0.23}}
			}
			for _, offsets in passes do
				if calc or checks >= 220 or solves >= 48 then break end
				for _, part in parts do
					if calc or checks >= 220 or solves >= 48 then break end
					local direction = part.CFrame:PointToObjectSpace(spawnPos)
					local faceX = math.abs(direction.X / math.max(part.Size.X, 0.01))
						> math.abs(direction.Z / math.max(part.Size.Z, 0.01))
					local face = (faceX and direction.X or direction.Z) >= 0 and 0.48 or -0.48
					for _, offset in offsets do
						local localPoint = faceX
							and Vector3.new(part.Size.X * face, part.Size.Y * offset[2], part.Size.Z * offset[1])
							or Vector3.new(part.Size.X * offset[1], part.Size.Y * offset[2], part.Size.Z * face)
						if tryPoint(part.CFrame:PointToWorldSpace(localPoint)) then break end
						if checks >= 220 or solves >= 48 then break end
					end
				end
			end
		end
		if dumpRec then
			local s = dumpRec.solver
			s.stage = calc and 'solved' or 'no solution'
			s.checks, s.solves, s.calc, s.flight, s.impact, s.spawn = checks, solves, calc, flightTime, impact, spawnPos
		end
		if not calc or not flightTime then return end

		if targetinfo and targetinfo.Targets then
			targetinfo.Targets[plr] = tick() + 1
		end

		return (calc - spawnPos).Unit * projSpeed
	end

	SilentAim = vape.Categories.Blatant:CreateModule({
		Name = 'SilentAim',
		Function = function(callback)
			if callback then
				if SAFOVCircle and SAFOVCircle.Enabled then
					runFOVCircle(true)
				end
				SilentAim:Clean(watchTargets())
				dumpState(ShotDump and ShotDump.Enabled)
				if not namecallHooked then
					namecallHooked = true
					namecall = hookmetamethod(game, '__namecall', newcclosure(function(...)
						if not SilentAim.Enabled or checkcaller() or getnamecallmethod() ~= 'InvokeServer' then
							return namecall(...)
						end
						local remote = ...
						if typeof(remote) == 'Instance' and remote.Name == 'ProjectileFire' then
							local args = table.pack(select(2, ...))
							dumpRec = dump('begin', 'SilentAim', args, {range = Range.Value, fov = FOV.Value, sort = SortMethod.Value, autocharge = AutoCharge.Enabled, charge = skidChargePercent.Value, other = OtherProjectiles.Enabled})
							local ok, newVelocity = pcall(solveSilent, args)
							if dumpRec and not ok then dumpRec.solver.error = tostring(newVelocity) end
							if ok and typeof(newVelocity) == 'Vector3' then
								args[6] = newVelocity
								if AutoCharge.Enabled and typeof(args[8]) == 'table' then
									local sourceTool = args[1]
									local itemMeta = sourceTool and bedwars.ItemMeta[sourceTool.Name]
									local sourceMeta = itemMeta and itemMeta.projectileSource
									local maxCharge = tonumber(sourceMeta and sourceMeta.maxStrengthChargeSec)
										or tonumber(sourceMeta and sourceMeta.maxDrawDurationSeconds)

									if maxCharge then
										args[8].drawDurationSec = maxCharge * math.clamp(skidChargePercent.Value / 100, 0, 1)
										if dumpRec then dumpRec.drawOut = args[8].drawDurationSec end
									end
								end
							end
							if dumpRec then
								dump('finish', dumpRec, ok and typeof(newVelocity) == 'Vector3' and newVelocity or nil)
								dumpRec = nil
							end
							local self = ...
							return self.InvokeServer(self, table.unpack(args, 1, args.n))
						end
						return namecall(...)
					end))
				end
			else
				table.clear(_saVelHistory)
				table.clear(_saVelStamp)
				dumpState(false)
				runFOVCircle(false)
			end
		end,
		Tooltip = 'hooks the projectile remote n sends diff args so it hits em where u aim on ur screen'
	})

	Targets = SilentAim:CreateTargets({
		Players = true,
		NPCs = true,
		Walls = true
	})

	SortMethod = SilentAim:CreateDropdown({
		Name = 'Sort Method',
		List = getSortList({'Distance', 'Damage', 'Cursor'}),
		Default = 'Cursor',
	})

	Range = SilentAim:CreateSlider({
		Name = 'Range',
		Min = 10,
		Max = 500,
		Default = 100,
	})

	FOV = SilentAim:CreateSlider({
		Name = 'FOV',
		Min = 1,
		Max = 1000,
		Default = 300,
	})

	SAFOVCircle = SilentAim:CreateToggle({
		Name = 'FOV Circle',
		Function = function(call)
			if SilentAim.Enabled then
				runFOVCircle(call)
			end
		end
	})

	OtherProjectiles = SilentAim:CreateToggle({
		Name = 'Other Projectiles',
		Default = true,
		Function = function(call)
			if Blacklist then Blacklist.Object.Visible = call end
		end
	})
	Blacklist = SilentAim:CreateTextList({
		Name = 'Blacklist',
		Darker = true,
		Default = {'telepearl', 'fireball'},
		Visible = OtherProjectiles.Enabled
	})
	AutoCharge = SilentAim:CreateToggle({
		Name = 'AutoCharge',
		Default = true,
		Function = function(v)
			if skidChargePercent and skidChargePercent.Object then skidChargePercent.Object.Visible = v end
		end
	})
	skidChargePercent = SilentAim:CreateSlider({
		Name = 'Charge Percent',
		Min = 1,
		Max = 100,
		Default = 100,
	})
end)

run(function()
    local _sharedHitBlock = nil
    local _hitBlockPatchers = {}

    getgenv().registerHitBlockPatch = function(key, fn)
        _hitBlockPatchers[key] = fn
        if not _sharedHitBlock and bedwars.BlockBreaker then
            _sharedHitBlock = bedwars.BlockBreaker.hitBlock
        end
        if not bedwars.BlockBreaker then return end
        bedwars.BlockBreaker.hitBlock = function(self, maid, raycastparams, ...)
            for _, patcher in _hitBlockPatchers do
                local result = patcher(self, maid, raycastparams, ...)
                if result ~= nil then return result end
            end
            if _sharedHitBlock then return _sharedHitBlock(self, maid, raycastparams, ...) end
        end
    end

    getgenv().unregisterHitBlockPatch = function(key)
        _hitBlockPatchers[key] = nil
        if not next(_hitBlockPatchers) then
            if bedwars.BlockBreaker then
                bedwars.BlockBreaker.hitBlock = _sharedHitBlock
            end
            _sharedHitBlock = nil
        end
    end

    local FastBreak
    local Time
    local BedCheck
    local Blacklist
    local blocks
    local string_lower = string.lower
    local string_find = string.find
    local task_wait = task.wait
    local currentBlock = nil
    local oldHitBlock = nil
    local lastHotbarSlot = nil
    local bedCache = {}
    local blacklistCache = {}
    local lastCacheClean = 0
    local cacheCleanInterval = 5 
    
    local function isBed(block)
        if not block then return false end
        local cached = bedCache[block]
        if cached ~= nil then return cached end
        
        local result = false
        pcall(function()
            if collectionService:HasTag(block, 'bed') or (block.Parent and collectionService:HasTag(block.Parent, 'bed')) then
                result = true
            elseif string_find(string_lower(block.Name), 'bed', 1, true) then
                result = true
            end
        end)
        
        if result then bedCache[block] = true end
        return result
    end
    
    local cachedBlacklistLower = {}
    local function updateBlacklistCache()
        if not blocks or not blocks.ListEnabled then return end
        
        cachedBlacklistLower = {}
        for _, v in pairs(blocks.ListEnabled) do
            table.insert(cachedBlacklistLower, string_lower(v))
        end
    end
    
    local function isBlacklisted(block)
        if not block or #cachedBlacklistLower == 0 then return false end
        local cached = blacklistCache[block]
        if cached ~= nil then return cached end
        
        local name = string_lower(block.Name)
        local result = false
        for i = 1, #cachedBlacklistLower do
            if string_find(name, cachedBlacklistLower[i], 1, true) then
                result = true
                break
            end
        end
        
        blacklistCache[block] = result
        return result
    end
    
    local function shouldSkip(block)
        if not block then return false end
        if BedCheck and BedCheck.Enabled and isBed(block) then return true end
        if Blacklist and Blacklist.Enabled and isBlacklisted(block) then return true end
        return false
    end
    
    local lastBreakUpdate = 0
    local breakUpdateCooldown = 0.05
    local pendingUpdate = false
    
    local function updateBreakSpeed()
        if not FastBreak or not FastBreak.Enabled then return end
        local now = tick()
        if now - lastBreakUpdate < breakUpdateCooldown then
            pendingUpdate = true
            return
        end
        lastBreakUpdate = now
        pendingUpdate = false
        
        pcall(function()
            local cooldown = (shouldSkip(currentBlock)) and 0.3 or Time.Value
            bedwars.BlockBreakController.blockBreaker:setCooldown(cooldown)
        end)
    end
    
    FastBreak = vape.Categories.Blatant:CreateModule({
        Name = 'FastBreak',
        Function = function(callback)
            local aeroAlive = newRun(FastBreak)
            if callback then
                lastHotbarSlot = nil

				getgenv().registerHitBlockPatch('FastBreak', function(self, maid, raycastparams, ...)
					local block = nil
					pcall(function()
						local blockInfo = self.clientManager:getBlockSelector():getMouseInfo(1, {ray = raycastparams})
						if blockInfo and blockInfo.target and blockInfo.target.blockInstance then
							block = blockInfo.target.blockInstance
						end
					end)
					
					local currentSlot = store.inventory and store.inventory.hotbarSlot
					local slotChanged = currentSlot ~= lastHotbarSlot
					if slotChanged then
						lastHotbarSlot = currentSlot
					end

					if block ~= currentBlock or slotChanged then
						currentBlock = block
						updateBreakSpeed()
					end
					end)
                
                updateBlacklistCache()
                
                task.spawn(function()
                    while aeroAlive() do
                        if tick() - lastCacheClean > cacheCleanInterval then
                            lastCacheClean = tick()
                            bedCache = {}
                            blacklistCache = {}
                        end
                        if pendingUpdate then updateBreakSpeed() end
                        task_wait(0.05) 
                    end
                end)
			else
				pcall(function() bedwars.BlockBreakController.blockBreaker:setCooldown(0.3) end)
				getgenv().unregisterHitBlockPatch('FastBreak')
				currentBlock = nil
				lastHotbarSlot = nil
				bedCache, blacklistCache, cachedBlacklistLower = {}, {}, {}
			end
        end,
        Tooltip = 'mine faster'
    })
    
    Time = FastBreak:CreateSlider({
        Name = 'Break speed',
        Min = 0, Max = 0.3, Default = 0.25, Decimal = 100, Suffix = 'seconds',
        Function = function() updateBreakSpeed() end
    })
    
    BedCheck = FastBreak:CreateToggle({
        Name = 'Bed Check',
        Default = false,
        Tooltip = 'mining is normal when breaking beds',
        Function = function() bedCache = {}; updateBreakSpeed() end
    })
    
    Blacklist = FastBreak:CreateToggle({
        Name = 'Blacklist Blocks',
        Default = false,
        Tooltip = 'mining is normal for blacklisted blocks',
        Function = function(v)
            if blocks then blocks.Object.Visible = v end
            blacklistCache = {}
            if v then updateBlacklistCache() end
            updateBreakSpeed()
        end
    })
    
    blocks = FastBreak:CreateTextList({
        Name = 'Blacklisted Blocks',
        Placeholder = 'bed',
        Visible = false,
        Function = function()
            updateBlacklistCache()
            blacklistCache = {}
            updateBreakSpeed()
        end
    })
end)

run(function()
	local NoSlowdown
	local SophiaCheck
	local modifier
	local originalAdd
	local patchedAdd
	local savedSlow = setmetatable({}, {__mode = 'k'})

	local function respectFrozen()
		return SophiaCheck and SophiaCheck.Enabled and isFrozen(nil, 10)
	end

	local function removeSlow(data)
		if type(data) ~= 'table' then return false end

		local speed = tonumber(data.moveSpeedMultiplier)
		if not speed or speed >= 1 then return false end

		if savedSlow[data] == nil then
			savedSlow[data] = data.moveSpeedMultiplier
		end

		data.moveSpeedMultiplier = 1
		return true
	end

	local function restoreSlow()
		for data, speed in savedSlow do
			data.moveSpeedMultiplier = speed
		end

		table.clear(savedSlow)

		if modifier and type(modifier.updateModifiers) == 'function' then
			pcall(modifier.updateModifiers, modifier)
		end
	end

	NoSlowdown = vape.Categories.Blatant:CreateModule({
		Name = 'NoSlowdown',
		Function = function(enabled)
			if enabled then
				local sprint = bedwars.SprintController
				if not sprint then return end

				modifier = sprint:getMovementStatusModifier()
				if not modifier or type(modifier.addModifier) ~= 'function' then
					return
				end

				originalAdd = modifier.addModifier
				local savedAdd = originalAdd

				patchedAdd = function(self, data)
					if not respectFrozen() then
						removeSlow(data)
					end
					return savedAdd(self, data)
				end

				modifier.addModifier = patchedAdd

				if not respectFrozen() then
					local changed = false

					for key, value in modifier.modifiers or {} do
						local data = type(value) == 'table' and value or (type(key) == 'table' and key or nil)

						if data and removeSlow(data) then
							changed = true
						end
					end

					if changed and type(modifier.updateModifiers) == 'function' then
						pcall(modifier.updateModifiers, modifier)
					end
				end
			else
				if modifier and modifier.addModifier == patchedAdd then
					modifier.addModifier = originalAdd
				end

				restoreSlow()
				modifier = nil
				originalAdd = nil
				patchedAdd = nil
			end
		end,
		Tooltip = 'prevents slowing down when using items.'
	})

	SophiaCheck = NoSlowdown:CreateToggle({
		Name = 'Sophia Check',
		Default = false
	})
end)

run(function()
	local NoFall
	local Chance
	local voidParams = RaycastParams.new()
	voidParams.FilterType = Enum.RaycastFilterType.Exclude
	voidParams.IgnoreWater = true
	local lastVoidCheck = 0
	local cachedVoid = false

	local voidOffsets = {
		Vector3.new(0, 0, 0),
		Vector3.new(2, 0, 0),
		Vector3.new(-2, 0, 0),
		Vector3.new(0, 0, 2),
		Vector3.new(0, 0, -2)
	}

	local function nearVoid(position)
		if not entitylib.isAlive then return false end
		local now = tick()
		if (now - lastVoidCheck) < 0.1 then
			return cachedVoid
		end
		lastVoidCheck = now
		voidParams.FilterDescendantsInstances = {entitylib.character.Character, gameCamera}

		local down = Vector3.new(0, -600, 0)
		for _, off in voidOffsets do
			if workspace:Raycast(position + off, down, voidParams) then
				cachedVoid = false
				return false
			end
		end

		cachedVoid = true
		return true
	end

	NoFall = vape.Categories.Blatant:CreateModule({
		Name = 'NoFall',
		Function = function(callback)
			if callback then
				NoFall:Clean(runService.Heartbeat:Connect(function(dt)
					if entitylib.isAlive and store.matchState == 1 then
						local root = entitylib.character.RootPart
						local v = root.Velocity

						if root.Velocity.Y < -35 and not nearVoid(root.Position) then
							if math.random(1, 100) <= Chance.Value then
								root.Velocity = Vector3.new(0,2.5,0)
								entitylib.character.Humanoid:ChangeState(Enum.HumanoidStateType.Landed)
								runService.PreRender:Wait()
								root.Velocity = v
							end
						end
					end
				end))

				NoFall:Clean(entitylib.Events.LocalAdded:Connect(function(char)
					local animator = char.Humanoid:WaitForChild('Animator', 1)
					if animator and NoFall.Enabled then
						task.wait(.5)
						NoFall:Toggle()
						NoFall:Toggle()
					end
				end))
			end
		end,
		Tooltip = 'take no fall damage'
	})

	Chance = NoFall:CreateSlider({
		Name = 'Chance',
		Min = 1,
		Max = 100,
		Default = 100,
		Suffix = '%'
	})
end)

run(function()
	local ProjectileAimbot
	local Targets
	local FOV
	local Range
	local OtherProjectiles
	local Blacklist
	local SortMethod
	local skidPAChargePercent
	local DesirePAWorkMode
	local rayCheck = RaycastParams.new()
	rayCheck.FilterType = Enum.RaycastFilterType.Include
	local _rayMap = nil
	local function refreshRayCheck()
		local map = workspace:FindFirstChild('Map')
		if map ~= _rayMap or not map or not map.Parent then
			_rayMap = map
			if map and map.Parent then
				rayCheck.FilterDescendantsInstances = {map}
			else
				rayCheck.FilterType = Enum.RaycastFilterType.Exclude
				rayCheck.FilterDescendantsInstances = {lplr.Character, gameCamera}
				return
			end
			rayCheck.FilterType = Enum.RaycastFilterType.Include
		end
	end
	refreshRayCheck()
	local old
	local math_sqrt = math.sqrt
	local math_rad = math.rad
	local math_cos = math.cos
	local math_clamp = math.clamp
	local math_min = math.min
	local math_max = math.max
	local wasHovering = false
	local _paVelHistory = {}
	local CustomPredictions
	local PredictHorizontal
	local PredictVertical
	local PAFOVCircle
	local AutoCharge
	local paFOVCircleDrawing = nil
	local paFOVCircleConnection = nil

	local function runPAFOVCircle(call)
		if paFOVCircleConnection then
			paFOVCircleConnection:Disconnect()
			paFOVCircleConnection = nil
		end
		if paFOVCircleDrawing then
			paFOVCircleDrawing:Destroy()
			paFOVCircleDrawing = nil
		end
		if not call then return end

		paFOVCircleDrawing = Instance.new('Frame')
		paFOVCircleDrawing.Name = 'PAFOVCircle'
		paFOVCircleDrawing.BackgroundTransparency = 1
		paFOVCircleDrawing.AnchorPoint = Vector2.new(0.5, 0.5)
		paFOVCircleDrawing.Visible = false
		local stroke = Instance.new('UIStroke')
		stroke.Thickness = 2
		stroke.Color = Color3.fromRGB(255, 255, 255)
		stroke.Parent = paFOVCircleDrawing
		local corner = Instance.new('UICorner')
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = paFOVCircleDrawing
		local outline = Instance.new('Frame')
		outline.BackgroundTransparency = 1
		outline.AnchorPoint = Vector2.new(0.5, 0.5)
		outline.Position = UDim2.fromScale(0.5, 0.5)
		outline.Size = UDim2.new(1, 4, 1, 4)
		outline.Parent = paFOVCircleDrawing
		local outlineStroke = Instance.new('UIStroke')
		outlineStroke.Thickness = 1
		outlineStroke.Color = Color3.fromRGB(0, 0, 0)
		outlineStroke.Transparency = 0.35
		outlineStroke.Parent = outline
		local outlineCorner = Instance.new('UICorner')
		outlineCorner.CornerRadius = UDim.new(1, 0)
		outlineCorner.Parent = outline
		paFOVCircleDrawing.Parent = vape.gui

		paFOVCircleConnection = runService.RenderStepped:Connect(function()
			if not paFOVCircleDrawing then return end
			if not FOV or not FOV.Value then
				paFOVCircleDrawing.Visible = false
				return
			end

			local shouldShow = false
			if PAFOVCircle and PAFOVCircle.Enabled and ProjectileAimbot and ProjectileAimbot.Enabled then
				local tool = store.hand and store.hand.tool
				local itemType = tool and tool.Name or ""
				local itemMeta = bedwars.ItemMeta and bedwars.ItemMeta[itemType]
				if store.owlAiming or itemType == 'owl_orb' then
					shouldShow = true
				elseif itemMeta and itemMeta.projectileSource then
					local src = itemMeta.projectileSource
					local isArrow = src.ammoItemTypes and table.find(src.ammoItemTypes, 'arrow')
					local isHeadhunter = itemType:find('headhunter')
					if isArrow or isHeadhunter then
						shouldShow = true
					elseif OtherProjectiles and OtherProjectiles.Enabled then
						local projectileType = src.projectileType and (type(src.projectileType) == 'function' and src.projectileType('arrow') or src.projectileType) or ""
						local blacklisted = false
						for _, black in ipairs(Blacklist and Blacklist.ListEnabled or {}) do
							if tostring(projectileType):find(black) then
								blacklisted = true
								break
							end
						end
						if not blacklisted then
							shouldShow = true
						end
					end
				end
			end

			paFOVCircleDrawing.Visible = shouldShow

			if shouldShow then
				local mousePos
				if inputService.TouchEnabled then
					mousePos = gameCamera.ViewportSize / 2
				else
					local mp = inputService:GetMouseLocation()
					mousePos = Vector2.new(mp.X, mp.Y)
				end
				paFOVCircleDrawing.Position = UDim2.fromOffset(mousePos.X, mousePos.Y)
				paFOVCircleDrawing.Size = UDim2.fromOffset(FOV.Value * 2, FOV.Value * 2)
			end
		end)
	end

	local paLockedTarget = nil
	local paLockTime = 0
	local paLeadStart = 0
	local paVelSmooth = setmetatable({}, {__mode = 'k'})

	local function paValidLock(originPos)
		local t = paLockedTarget
		if not t then return nil end
		if tick() - paLockTime > 0.4 then return nil end
		if not t.Character or not t.Character.Parent then return nil end
		if not t.RootPart or not t.RootPart.Parent then return nil end
		local hp = t.Humanoid and t.Humanoid.Health or t.Health
		if type(hp) == 'number' and hp <= 0 then return nil end
		if (t.RootPart.Position - originPos).Magnitude > Range.Value then return nil end
		local _, visible = gameCamera:WorldToViewportPoint(t.RootPart.Position)
		if not visible then return nil end
		return t
	end

	local function shouldPAWork()
		if not DesirePAWorkMode then return true end
		local inFirstPerson = isFirstPerson()
		if DesirePAWorkMode.Value == 'First Person' then return inFirstPerson
		elseif DesirePAWorkMode.Value == 'Third Person' then return not inFirstPerson
		end
		return true
	end

	local function isBlacklisted(projectileName)
		if not OtherProjectiles or not OtherProjectiles.Enabled then
			local isTurret = projectileName:find('turret') ~= nil or projectileName:find('vulcan') ~= nil
			return not projectileName:find('arrow') and not isTurret and not projectileName:find('owl')
		end
		for _, black in ipairs(Blacklist and Blacklist.ListEnabled or {}) do
			if projectileName:find(black) then
				return true
			end
		end
		return false
	end

	ProjectileAimbot = vape.Categories.Blatant:CreateModule({
		Name = 'ProjectileAimbot',
		Function = function(callback)
			if callback then
				local silent = vape.Modules.SilentAim
				if vape.Loaded and silent and silent.Enabled then
					silent:Toggle(false)
					notif('ProjectileAimbot', 'turned off SilentAim, they cant both run at once gng', 4)
				end
				if PAFOVCircle then
					runPAFOVCircle(PAFOVCircle.Enabled)
				end
				ProjectileAimbot:Clean(watchTargets())
				old = bedwars.ProjectileController.calculateImportantLaunchValues
				bedwars.ProjectileController.calculateImportantLaunchValues = function(...)
					local self, projmeta, worldmeta, origin, shootpos = ...
					local originPos = entitylib.isAlive and (shootpos or (entitylib.character and entitylib.character.RootPart and entitylib.character.RootPart.Position)) or Vector3.zero
					if not originPos then return old(...) end

					local plr = entitylib.EntityMouse({
						Part = 'RootPart',
						Range = FOV.Value,
						Players = Targets.Players.Enabled,
						NPCs = (Targets.NPCs and Targets.NPCs.Enabled) or false,
						Wallcheck = Targets.Walls.Enabled,
						Sort = sortmethods[SortMethod.Value or 'Cursor'],
						Origin = originPos
					})
					if plr and plr ~= paLockedTarget then
						paLeadStart = tick()
					end
					if plr then
						paLockedTarget = plr
						paLockTime = tick()
					end

					if not plr then
						paLockedTarget = nil
						paLeadStart = 0
						wasHovering = false
						return old(...)
					end
					
					if not shouldPAWork() then
						wasHovering = false
						return old(...)
					end

					local targetBodyPart = plr.RootPart
					local headTool = (typeof(origin) == 'Instance' and origin) or (store.hand and store.hand.tool)
					local headPart = plr.Character and plr.Character:FindFirstChild('Head')
					if headPart and isHeadshotShot(headTool, projmeta.projectile) then
						targetBodyPart = headPart
					end
					if not targetBodyPart then
						wasHovering = false
						return old(...)
					end
					local dist = (targetBodyPart.Position - originPos).Magnitude
					if dist > Range.Value then
						wasHovering = false
						return old(...)
					end
					local pos = shootpos or self:getLaunchPosition(origin)
					if not pos then
						wasHovering = false
						return old(...)
					end
					local projectileName = projmeta.projectile or ""
					if isBlacklisted(projectileName) then
						wasHovering = false
						return old(...)
					end
					refreshRayCheck()
					local meta = projmeta:getProjectileMeta()
					local overrides

					if meta.getProjectileOverridesFunction then
						pcall(function()
							overrides = meta.getProjectileOverridesFunction(lplr)
						end)
					end

					overrides = type(overrides) == 'table' and overrides or {}

					local predictionLifetime = tonumber(overrides.predictionLifetimeOverride) or tonumber(meta.predictionLifetimeSec)
					local normalLifetime = tonumber(overrides.lifetimeOverride) or tonumber(meta.lifetimeSec) or 3
					local lifetime = worldmeta and (predictionLifetime or normalLifetime) or normalLifetime
					local gravityMultiplier = tonumber(projmeta.gravityMultiplier) or 1
					local gravity = (tonumber(meta.gravitationalAcceleration) or 196.2) * gravityMultiplier

					local toolMeta = origin and bedwars.ItemMeta[origin.Name]
					local sourceMeta = toolMeta and toolMeta.projectileSource
					local maxDraw = tonumber(sourceMeta and sourceMeta.maxStrengthChargeSec)
						or tonumber(sourceMeta and sourceMeta.maxDrawDurationSeconds)
						or (tostring(projmeta.projectile):find('arrow') and 0.65 or 0.8)

					local paMinScalar = tonumber(sourceMeta and sourceMeta.minStrengthScalar) or 1
					local baseSpeed = tonumber(overrides.launchVelocityOverride) or tonumber(meta.launchVelocity) or 100
					local nativeValues = old(...)
					local projSpeed
					local customDrawDuration
					local offsetpos

					if nativeValues and typeof(nativeValues.positionFrom) == 'Vector3' then
						offsetpos = nativeValues.positionFrom
					else
						local safeOffset = projmeta.fromPositionOffset

						if typeof(safeOffset) ~= 'Vector3' then
							safeOffset = Vector3.new(0, 2, 0)
						end

						offsetpos = pos + safeOffset
					end

					if nativeValues and type(nativeValues.gravitationalAcceleration) == 'number' then
						gravity = nativeValues.gravitationalAcceleration
					end

					if AutoCharge.Enabled then
						local drawPct = math.clamp(skidPAChargePercent.Value / 100, 0, 1)

						projSpeed = baseSpeed * (paMinScalar + (1 - paMinScalar) * drawPct)
						customDrawDuration = maxDraw * drawPct
					else
						if nativeValues
							and typeof(nativeValues.initialVelocity) == 'Vector3'
							and nativeValues.initialVelocity.Magnitude > 0 then

							projSpeed = nativeValues.initialVelocity.Magnitude
						else
							local liveDraw = tonumber(projmeta.drawDurationSeconds) or 0
							local livePct = maxDraw > 0 and math.clamp(liveDraw / maxDraw, 0, 1) or 0

							projSpeed = baseSpeed * (paMinScalar + (1 - paMinScalar) * livePct)
						end

						customDrawDuration = nativeValues
							and tonumber(nativeValues.drawDurationSeconds)
							or tonumber(projmeta.drawDurationSeconds)
							or 0
					end
					local playerGravity = getTargetGravity(plr)
					local rawVel = plr.RootPart.AssemblyLinearVelocity or plr.RootPart.Velocity or Vector3.zero
					local aimTarget = targetBodyPart.Position
					if tostring(projmeta.projectile):find('fireball') then
						aimTarget = splashAimPoint(plr.RootPart, plr.HipHeight) or aimTarget
					end
					local solverVelocity = projmeta.projectile == 'telepearl' and Vector3.zero or rawVel
					local tAirborne = (plr.Humanoid and plr.Humanoid.FloorMaterial == Enum.Material.Air) or math.abs(rawVel.Y) > 0.01
					local tJump = plr.Jumping and 42.6 or nil
					local horizLead = 1
					local vertLead = 1
					if CustomPredictions and CustomPredictions.Enabled and projmeta.projectile ~= 'telepearl' then
						horizLead = PredictHorizontal.Value / 100
						vertLead = PredictVertical.Value / 100
					end
					if horizLead ~= 1 or vertLead ~= 1 then
						solverVelocity = Vector3.new(
							solverVelocity.X * horizLead,
							solverVelocity.Y * vertLead,
							solverVelocity.Z * horizLead
						)
					end

					local leadAlpha = nil
					local launchOrigin = offsetpos
					local solveOrigin = offsetpos
					local calc, _, flightTime = prediction.SolveTrajectory(
						solveOrigin, projSpeed, gravity,
						aimTarget,
						solverVelocity,
						playerGravity, plr.HipHeight,
						tJump,
						rayCheck,
						tAirborne,
						plr.RootPart.Position,
						plr.RootPart,
						nil,
						true,
						leadAlpha
					)

					if calc then
						local bow = bedwars.BowConstantsTable or {}
						local rel = sourceMeta and sourceMeta.relativeOverride
						local rx, ry, rz = bow.RelX or 0.8, bow.RelY or -0.6, bow.RelZ or 0
						if type(rel) == 'table' then
							rx, ry, rz = rel.relX or 0, rel.relY or 0, rel.relZ or 0
						end
						local shot = {
							plr = plr,
							origin = solveOrigin,
							speed = projSpeed,
							gravity = gravity,
							velocity = solverVelocity,
							playerGravity = playerGravity,
							rayCheck = rayCheck,
							airborne = tAirborne,
							jump = tJump,
							leadAlpha = leadAlpha,
							rx = rx,
							ry = ry,
							rz = rz
						}
						local function aimFrom(offset)
							local point = aimTarget + (typeof(offset) == 'Vector3' and offset or Vector3.new(0, offset, 0))
							local c1, f1, s1 = solveShot(shot, point)
							return c1, f1, s1
						end
						local c0, f0, s0 = aimFrom(0)
						if c0 and f0 then
							calc, flightTime = c0, f0
							if not worldmeta and not prediction.IsTrajectoryClear(s0, (c0 - solveOrigin).Unit * projSpeed, gravity, f0 * 0.97, rayCheck) then
								local los = (aimTarget - solveOrigin) * Vector3.new(1, 0, 1)
								local side = los.Magnitude > 0.01 and Vector3.new(-los.Z, 0, los.X).Unit or Vector3.new(1, 0, 0)
								local up = Vector3.new(0, 1, 0)
								for _, offset in {up * 0.8, up * -0.8, side * 0.9, side * -0.9, up * 1.6, up * -1.6, side * 0.9 + up * 1.2, side * -0.9 + up * 1.2, up * 2.1, up * -2.4, side * 0.9 - up * 1.2, side * -0.9 - up * 1.2} do
									local c3, f3, s3 = aimFrom(offset)
									if c3 and f3 and prediction.IsTrajectoryClear(s3, (c3 - solveOrigin).Unit * projSpeed, gravity, f3 * 0.97, rayCheck) then
										calc, flightTime = c3, f3
										break
									end
								end
							end
						end
					end
					local returnDist = tonumber(overrides.returnDistanceOverride) or tonumber(meta.returnDistance)
					if calc and flightTime and flightTime <= lifetime and (not returnDist or projSpeed * flightTime <= returnDist - 2) then
						paLockedTarget = plr
						paLockTime = tick()

						if targetinfo and targetinfo.Targets then
							targetinfo.Targets[plr] = tick() + 1
						end

						wasHovering = false
						return {
							initialVelocity = CFrame.lookAt(solveOrigin, calc).LookVector * projSpeed,
							positionFrom = launchOrigin,
							deltaT = lifetime,
							gravitationalAcceleration = gravity,
							drawDurationSeconds = customDrawDuration
						}
					end
					wasHovering = false
					return old(...)
				end
			else
				bedwars.ProjectileController.calculateImportantLaunchValues = old
				paLockedTarget = nil
				paLeadStart = 0
				wasHovering = false
				table.clear(_paVelHistory)
				runPAFOVCircle(false)
			end
		end,
		Tooltip = 'helps your shitty ass aim'
	})

	Targets = ProjectileAimbot:CreateTargets({
		Players = true,
		NPCs = true,
		Walls = true
	})

	SortMethod = ProjectileAimbot:CreateDropdown({
		Name = 'Sort Method',
		List = getSortList({'Distance', 'Damage', 'Cursor'}),
		Default = 'Cursor',
	})

	DesirePAWorkMode = ProjectileAimbot:CreateDropdown({
		Name = 'PA Work Mode',
		List = {'First Person', 'Third Person', 'Both'},
		Default = 'Both',
	})

	Range = ProjectileAimbot:CreateSlider({
		Name = 'Range',
		Min = 10,
		Max = 500,
		Default = 100,
	})

	FOV = ProjectileAimbot:CreateSlider({
		Name = 'FOV',
		Min = 1,
		Max = 1000,
		Default = 300,
	})

	PAFOVCircle = ProjectileAimbot:CreateToggle({
		Name = 'FOV Circle',
		Default = true,
		Function = function(call)
			runPAFOVCircle(call and ProjectileAimbot.Enabled)
		end
	})

	OtherProjectiles = ProjectileAimbot:CreateToggle({
		Name = 'Other Projectiles',
		Default = true,
		Function = function(call)
			if Blacklist then Blacklist.Object.Visible = call end
		end
	})

	Blacklist = ProjectileAimbot:CreateTextList({
		Name = 'Blacklist',
		Darker = true,
		Default = {'telepearl', 'fireball'},
		Visible = OtherProjectiles.Enabled
	})

	CustomPredictions = ProjectileAimbot:CreateToggle({
		Name = 'Custom Predictions',
		Default = false,
		Tooltip = 'lets u control how much it leads the target urself',
		Function = function(callback)
			if PredictHorizontal then PredictHorizontal.Object.Visible = callback end
			if PredictVertical then PredictVertical.Object.Visible = callback end
		end
	})
	PredictHorizontal = ProjectileAimbot:CreateSlider({
		Name = 'Horizontal',
		Min = 0,
		Max = 300,
		Default = 100,
		Suffix = '%',
		Darker = true,
		Visible = false
	})
	PredictVertical = ProjectileAimbot:CreateSlider({
		Name = 'Vertical',
		Min = 0,
		Max = 300,
		Default = 100,
		Suffix = '%',
		Darker = true,
		Visible = false
	})
	AutoCharge = ProjectileAimbot:CreateToggle({
		Name = "AutoCharge",
		Default = true,
		Function = function(v)
			if skidPAChargePercent and skidPAChargePercent.Object then skidPAChargePercent.Object.Visible = v end
		end
	})
	skidPAChargePercent = ProjectileAimbot:CreateSlider({
		Name = 'Charge Percent',
		Min = 1,
		Max = 100,
		Default = 100,
	})
end)

local Attacking
run(function()
	local Killaura
	local Targets
	local Sort
	local SwingRange
	local AttackRange
	local AngleSlider
	local Swing
	local ContinueSwinging
	local ContinueSwingTime
	local GUI
	local ChatCheck
	local Limit
	local LegitAura
	local FaceTarget
	local AttackCheck
	local MouseOnly
	local TargetFirst
	local tierSorts = {}
	local HitTiming, CustomHitReg, CustomHits
	local FastHits, LegitSwitch, Arrows, Gloops, Fireballs, AutoCharge, ChargeRate
	local AttackRemote
	local attackRemoteAt = 0
	local lastTargetTime = 0
	local AnimDelay = tick()
	local originalMobileVisible = true
	local FROZEN_THRESHOLD = 10
	local SERVER_REACH = 14.399
	local BALL_VEL = 0.6
	local HIT_PERIOD = 0.296
	local HIGH_SPACING = 0.2855
	local WeaponSpacing = {
		[0.21] = 0.229,
		[0.25] = 0.249,
		[0.35] = 0.345,
		[0.4] = 0.341,
		[0.6] = 0.63
	}
	local kaPeriod = HIT_PERIOD
	local kaLastSrv = 0
	local kaLastRealSend = 0
	local kaPrevSend = 0
	local kaFuryActive = false
	local kaLastSwing = 0
	local kaLastAutoSwing = 0
	local oldSwingBuffer
	local weaponCache = {}
	local gatherCache, gatherAt = nil, 0
	local _graceTarget = nil
	local _graceUntil = 0
	local _fastAcqTime = 0
	local _fastAcqRes = nil
	local _adCacheSword = nil
	local _adCacheMeta = nil
	local _adCacheTime = 0
	local fast = {
		gen = 0,
		at = 0,
		listAt = 0,
		list = {},
		ready = {},
		rej = {},
		skip = {},
		holdSince = nil,
		glue = setmetatable({}, {__mode = 'k'}),
		acc = 0.9,
		evGo = 0,
		evSkip = 0,
		busy = false,
		busyAt = 0,
		hold = 0.05,
		lead = 0,
		pinUntil = 0,
		pinMiss = 0,
		peek = nil,
		noPath = nil,
		sw = {},
		ray = RaycastParams.new()
	}
	local idChars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
	local kindRank = {gloop = 1, arrow = 2, ball = 3, kit = 4}

	local function dgc(key)
		local d = fast.dg
		if d then d[key] = (d[key] or 0) + 1 end
	end

	local hs = {
		on = false,
		wasDown = false,
		deadFrom = math.huge,
		deadTo = -math.huge,
		plan = 0,
		char = nil,
		fr = 1 / 60,
		frames = 17,
		beta = 0.006,
		betaP = 0,
		dBase = nil,
		dBaseAt = 0,
		miss = 0.3,
		backupAt = 0,
		pairNext = false,
		pairWas = false,
		pairN = 0,
		backN = 0,
		rescued = 0,
		baseFrames = 0,
		owd = {},
		S = 0,
		lastMatchAt = -1e9,
		sends = {},
		gaps = {},
		rejN = 0,
		rejRun = 0,
		hitN = 0,
		lateN = 0,
		dMax = 0.16,
		expireAfter = 0.55,
		rtt = 0,
		mode = 'F',
		shots = {},
		holdUntil = 0,
		resid = {arrow = 0.013, ball = -0.04},
		residDef = {arrow = 0.013, ball = -0.04},
		dLast = 0.02,
		jit = 0,
		betaMax = 0.035,
		tr = nil
	}

	function hs.resume(frames, now)
		if hs.baseFrames ~= frames then
			hs.baseFrames = frames
			hs.frames = frames
			table.clear(hs.gaps)
		end
		local last = hs.sends[#hs.sends]
		if not last or now - last.t > 1.5 then
			hs.S = 0
			hs.rejRun = 0
			hs.lastMatchAt = -1e9
			hs.holdUntil = 0
			hs.backupAt = 0
			table.clear(hs.sends)
			table.clear(hs.shots)
		end
	end

	function hs.owdAdd(v, now)
		local o = hs.owd
		o[#o + 1] = {t = now, v = v}
		if #o > 9 then table.remove(o, 1) end
	end

	function hs.dEst(now, rtt)
		local o = hs.owd
		while #o > 0 and now - o[1].t > 30 do table.remove(o, 1) end
		local half = rtt / 2
		local fallback = math.clamp(half - 0.002, 0.004, 0.25)
		local gapT = math.clamp(now - hs.dBaseAt, 0, 1)
		hs.dBaseAt = now
		if hs.dBase == nil or gapT >= 1 then
			hs.dBase = fallback
		else
			hs.dBase += (fallback - hs.dBase) * (1 - math.exp(-gapT / 6))
		end
		if #o < 5 then return hs.dBase end
		local vals = {}
		for i, e in o do vals[i] = e.v end
		table.sort(vals)
		if #vals >= 5 then
			local mean = 0
			for _, v in vals do mean += v end
			mean /= #vals
			local var = 0
			for _, v in vals do var += (v - mean) ^ 2 end
			hs.jit = math.sqrt(var / #vals)
		end
		return hs.dBase
	end

	function hs.onShot(t, kind, flight, rec)
		local d = hs.dLast
		local shots = hs.shots
		for i = #shots, 1, -1 do
			if t - shots[i].t > 4 then table.remove(shots, i) end
		end
		local fl = math.max(flight or 0, 0)
		local exp = t + d + fl + hs.resid[kind]
		shots[#shots + 1] = {t = t, kind = kind, exp = exp, flight = fl, done = false, rec = rec}
		local hold = exp + 0.15 - d
		if hold > hs.holdUntil then hs.holdUntil = hold end
		local tr = hs.tr
		if tr and #tr < 9000 then
			tr[#tr + 1] = {k = 'f', t = t, kind = kind, exp = exp}
		end
	end

	function hs.shadowed(t)
		for _, sh in hs.shots do
			if t >= sh.t - 0.06 and t <= sh.exp + 0.25 then return true end
		end
		return false
	end

	function hs.onSend(t, aim, far)
		hs.sends[#hs.sends + 1] = {t = t, aim = aim, done = false, hit = false, mode = hs.mode, pair = hs.pairNext, far = far}
		if #hs.sends > 8 then table.remove(hs.sends, 1) end
		if hs.pairNext then hs.pairN += 1 end
		local tr = hs.tr
		if tr and #tr < 9000 then
			tr[#tr + 1] = {k = 's', t = t, aim = aim, mode = hs.mode, beta = hs.pairNext and hs.betaP or hs.beta, fr = hs.frames, rtt = hs.rtt, pair = hs.pairNext}
		end
	end

	function hs.onBackup(t)
		local last = hs.sends[#hs.sends]
		if not last or last.bt then return end
		last.bt = t
		hs.backN += 1
		local tr = hs.tr
		if tr and #tr < 9000 then tr[#tr + 1] = {k = 'b', t = t} end
	end

	function hs.onStamp(stamp, now, blocked)
		local tr = hs.tr
		local d = hs.dLast
		local pm, pdev
		for _, sh in hs.shots do
			if not sh.done then
				local dev = math.abs(stamp - sh.exp)
				if dev < 0.07 and (not pdev or dev < pdev) then pm, pdev = sh, dev end
			end
		end
		if pm then
			local cand
			for i = #hs.sends, 1, -1 do
				local s = hs.sends[i]
				local dt = stamp - s.t
				if dt > hs.dMax then break end
				if not s.done and dt >= 0.006 then
					cand = s
					break
				end
			end
			local mdev = cand and math.abs(stamp - cand.t - d) or 1
			if pdev <= mdev then
				pm.done = true
				if pm.rec then
					pm.rec.hit = true
					pm.rec.hitErr = stamp - pm.exp
				end
				local def = hs.residDef[pm.kind]
				local r = stamp - pm.t - d - pm.flight
				hs.resid[pm.kind] = math.clamp(hs.resid[pm.kind] * 0.7 + r * 0.3, def - 0.06, def + 0.06)
				local hold = stamp + 0.15 - d
				for _, sh in hs.shots do
					if not sh.done then hold = math.max(hold, sh.exp + 0.15 - d) end
				end
				hs.holdUntil = hold
				if tr and #tr < 9000 then tr[#tr + 1] = {k = 'p', t = stamp, kind = pm.kind, sent = pm.t} end
				return
			end
		end
		if stamp <= hs.S + 0.001 then
			if tr and #tr < 9000 then tr[#tr + 1] = {k = 'x', t = stamp, why = 'old'} end
			return
		end
		if hs.S > 0 and stamp - hs.S < 0.27 then
			if tr and #tr < 9000 then tr[#tr + 1] = {k = 'x', t = stamp, why = 'gap'} end
			return
		end
		local match
		for i = #hs.sends, 1, -1 do
			local s = hs.sends[i]
			local dt = stamp - s.t
			if dt > hs.dMax then break end
			if not s.done and dt >= 0.006 then
				match = s
				break
			end
		end
		if not match then
			if tr and #tr < 9000 then tr[#tr + 1] = {k = 'x', t = stamp, why = blocked and 'shot' or 'nomatch'} end
			return
		end
		match.done = true
		match.hit = true
		hs.rejRun = 0
		local sentAt = match.t
		if match.bt and stamp - match.bt >= 0.006 and math.abs(stamp - match.bt - d) < math.abs(stamp - sentAt - d) then
			sentAt = match.bt
			hs.rescued += 1
		end
		hs.owdAdd(stamp - sentAt, now)
		local kLog
		if hs.S > 0 and match.aim and match.t - match.aim < 0.006 then
			local k = math.floor((stamp - hs.S) / hs.fr + 0.5)
			if k >= 12 and k <= 40 then
				kLog = k
				hs.gaps[#hs.gaps + 1] = k
				if #hs.gaps > 24 then table.remove(hs.gaps, 1) end
				if k > hs.frames then hs.lateN += 1 end
				hs.miss = hs.miss * 0.9 + (k == hs.frames and 0 or 0.1)
				if match.mode == 'S' and k == hs.frames + 1 then
					local n17 = 0
					for _, g in hs.gaps do
						if g == hs.frames then n17 += 1 end
					end
					local clean = #hs.gaps >= 10 and math.clamp((n17 / #hs.gaps - 0.7) / 0.3, 0, 1) or 0
					local step = 0.0002 + 0.0006 * math.max(0, 1 - hs.hitN / 40) + 0.0018 * clean
					if match.pair then
						hs.betaP = math.max(hs.betaP - step, -0.012)
					else
						hs.beta = math.max(hs.beta - step, hs.betaLo or 0.004)
					end
				end
				if #hs.gaps >= 12 then
					local low, lowN = 99, 0
					for _, g in hs.gaps do
						if g < low then
							low, lowN = g, 1
						elseif g == low then
							lowN += 1
						end
					end
					if low < hs.frames and low >= 14 and lowN >= 2 then hs.frames = low end
				end
			end
		end
		if tr and #tr < 9000 then tr[#tr + 1] = {k = 'm', t = stamp, sent = sentAt, gap = kLog, seen = now} end
		hs.S = stamp
		hs.lastMatchAt = now
		hs.hitN += 1
	end

	function hs.expire(now)
		for _, sh in hs.shots do
			if not sh.done and now > sh.exp + 0.3 + hs.rtt then sh.done = true end
		end
		for _, s in hs.sends do
			if not s.done and now - s.t > hs.expireAfter then
				s.done = true
				hs.rejN += 1
				hs.rejRun += 1
				local tr = hs.tr
				if tr and #tr < 9000 then tr[#tr + 1] = {k = 'r', t = s.t} end
				local dying = s.t >= hs.deadFrom - 0.3 - hs.rtt * 0.5 and s.t <= hs.deadTo + 0.3
				if s.mode == 'S' and s.aim and s.t - s.aim < 0.006 and now - hs.lastMatchAt < 1.5 and not hs.shadowed(s.t) and not dying and not s.far then
					hs.miss = hs.miss * 0.9 + 0.1
					if s.pair then
						hs.betaP = math.min(hs.betaP + 0.0032 * math.clamp(hs.rtt / 0.09, 1, 3), hs.betaMax)
					else
						hs.beta = math.min(hs.beta + 0.0032 * math.clamp(hs.rtt / 0.09, 1, 3), hs.betaMax)
					end
				end
			end
		end
	end

	function hs.aim(now, d)
		local last = hs.sends[#hs.sends]
		if not last then
			hs.mode = 'F'
			return now
		end
		local fr = hs.fr
		local b = hs.pairNext and hs.betaP or hs.beta
		local aim
		if last.hit and hs.S >= last.t then
			hs.mode = 'S'
			aim = hs.S + hs.frames * fr - fr * 0.5 - d + b
		else
			hs.mode = 'B'
			aim = last.t + (hs.frames + 0.5) * fr + b
		end
		if aim < last.t + 0.25 then aim = last.t + 0.25 end
		if hs.holdUntil > aim and hs.holdUntil < aim + 0.6 then aim = hs.holdUntil end
		return aim
	end

	local function quantize240(value)
		return math.ceil(value / (1 / 240)) * (1 / 240)
	end

	local function setAttacking(on)
		Attacking = on
		getgenv().Attacking = on
	end

	local furyUtil = {}
	task.spawn(function()
		pcall(function()
			local ts = replicatedStorage.TS
			furyUtil.status = require(ts['status-effect']['status-effect-util']).StatusEffectUtil
			furyUtil.kind = require(ts['status-effect']['status-effect-type']).StatusEffectType
			furyUtil.mult = require(ts.balance['black-marketeer-balance']).BlackMarketeerBalance.FURY_POTION_ATTACK_SPEED_MULTIPLIER
		end)
	end)

	local function furyMultiplier()
		local character = lplr.Character
		if not character then return 1 end
		local active
		if furyUtil.status and furyUtil.kind then
			local ok, result = pcall(function()
				return furyUtil.status:isActive(character, furyUtil.kind.FURY_POTION)
			end)
			if ok then active = result == true end
		end
		if active == nil then
			local expiry = character:GetAttribute('StatusEffect_fury_potion')
			if type(expiry) == 'number' then
				active = expiry > workspace:GetServerTimeNow()
			else
				active = expiry == true
			end
		end
		if not active then return 1 end
		if type(furyUtil.mult) == 'number' and furyUtil.mult > 1 and furyUtil.mult < 2 then
			return 2 - furyUtil.mult
		end
		return 0.8
	end

	local liveSpeed
	do
		local steps = {[0] = 0.35, 0.32, 0.28, 0.25}
		local util
		liveSpeed = function(sword, speed)
			local name = sword and sword.tool and sword.tool.Name
			if name == 'hero_scissor_sword' or name == 'villain_scissor_sword' then
				local ok, res = pcall(function()
					return bedwars.ScissorSwordController.comboHandler:getAttackSpeedFromComboCount()
				end)
				if ok and type(res) == 'number' and res > 0 then return res end
				return speed
			end
			if name ~= 'frosty_hammer' then return speed end
			if lplr:GetAttribute('HammerHitCount') == 0 then return 1 end
			local level = lplr:GetAttribute('speed')
			if type(level) ~= 'number' then level = 0 end
			if util == nil then
				local ok, res = pcall(function()
					return require(replicatedStorage.TS.games.bedwars.items['frosty-hammer']['frosty-hammer-util']).FrostyHammerUtil
				end)
				util = ok and type(res) == 'table' and res or false
			end
			if util then
				local ok, res = pcall(util.getAttackSpeed, level)
				if ok and type(res) == 'number' then return res end
			end
			return steps[level] or steps[0]
		end
	end

	local function getAttackDelay(meta, sword)
		local speed = liveSpeed(sword, meta.sword and meta.sword.attackSpeed or 0.3)
		local fury = furyMultiplier()
		if CustomHitReg and CustomHits and CustomHitReg.Enabled and fury >= 1 and CustomHits.Value < 36 then
			local interval = 10 / math.max(CustomHits.Value, 1)
			return quantize240(CustomHits.Value >= 33 and interval / 2 or interval)
		end
		if fury < 1 and math.abs(speed - 0.3) < 0.0001 then
			return 13.5 / 60
		end
		local base = speed == 0.3 and HIGH_SPACING or WeaponSpacing[speed] or speed + 0.03
		local spacing = base * ((HitTiming and tonumber(HitTiming.Value) or 49.55) / 100)
		if spacing > 0.1834 then
			spacing = base
		end
		if fury < 1 then
			return math.max(0.2, quantize240(spacing * fury))
		end
		return quantize240(spacing)
	end

	local function playSwingEffect(info)
		if LegitAura and LegitAura.Enabled then return end
		local fury = furyMultiplier()
		local swordMeta = type(info) == 'table' and type(info.sword) == 'table' and info.sword or nil
		local effectSpeed = (swordMeta and swordMeta.respectAttackSpeedForEffects and swordMeta.attackSpeed or 0.11) * fury
		local minDelay = fury < 1 and 0.25 or 0.1111111111111111
		AnimDelay = tick() + math.max(effectSpeed, minDelay)
		pcall(function()
			bedwars.SwordController:playSwordEffect(info, false)
			if type(info) == 'table' and info.displayName and info.displayName:find(' Scythe') then
				bedwars.ScytheController:playLocalAnimation()
			end
		end)
	end

	local function playFirstPersonSwing(info)
		if LegitAura and LegitAura.Enabled then return end
		AnimDelay = tick() + 0.1111111111111111
		pcall(function()
			local view = bedwars.ViewmodelController
			if not view:isVisible() then return end
			local meta = type(info) == 'table' and type(info.sword) == 'table' and info.sword or nil
			local list = meta and meta.firstPersonSwingAnimations
			local anim = bedwars.AnimationType.FP_SWING_SWORD
			if type(list) == 'table' and #list > 0 then
				fast.fpSwing = ((fast.fpSwing or 0) % #list) + 1
				anim = list[fast.fpSwing]
			end
			view:playAnimation(anim)
		end)
	end

	local function swingVisual(info, held)
		if Swing.Enabled or (fast.busy and LegitSwitch.Enabled) or AnimDelay >= tick() then return end
		if held and not (store.hand and store.hand.tool == held) then return end
		if fast.busy or os.clock() < (fast.hideUntil or 0) then
			playFirstPersonSwing(info)
			return
		end
		playSwingEffect(info)
		if vape.ThreadFix then
			setthreadidentity(8)
		end
	end

	local function shouldContinueSwinging()
		if not ContinueSwinging or not ContinueSwinging.Enabled then return false end
		if not ContinueSwingTime or lastTargetTime <= 0 then return false end
		return tick() - lastTargetTime <= ContinueSwingTime.Value
	end

	local function getAttackRemote()
		if AttackRemote then return AttackRemote end
		local now = os.clock()
		if now - attackRemoteAt < 1 then return nil end
		attackRemoteAt = now
		pcall(function()
			local names = getgenv().remotes or remotes
			AttackRemote = bedwars.Client:Get(names.AttackEntity).instance
		end)
		return AttackRemote
	end

	local kaTokens, kaTokenAt, kaThrottled, kaNoSwing = 1, 0, 0, 0

	local kaSendLog, kaSendHead, kaSendCount = {}, 1, 0
	local function budgetUsed(now)
		while kaSendCount > 0 and now - kaSendLog[kaSendHead] > 60 do
			kaSendLog[kaSendHead] = nil
			kaSendHead += 1
			kaSendCount -= 1
		end
		return kaSendCount
	end

	local function budgetPush(now)
		kaSendLog[kaSendHead + kaSendCount] = now
		kaSendCount += 1
	end

	local function takeToken()
		local now = os.clock()
		kaTokens = math.min(kaTokens + (now - kaTokenAt) * 5, 1)
		kaTokenAt = now
		if kaTokens < 1 or budgetUsed(now) >= 285 then
			kaThrottled += 1
			return false
		end
		kaTokens -= 1
		budgetPush(now)
		return true
	end

	local kaBackLog, kaBackHead, kaBackCount = {}, 1, 0
	local function takeBackup()
		local now = os.clock()
		if budgetUsed(now) >= 240 then return false end
		if kaPeriod < 0.1375 then
			while kaBackCount > 0 and now - kaBackLog[kaBackHead] > 60 do
				kaBackLog[kaBackHead] = nil
				kaBackHead += 1
				kaBackCount -= 1
			end
			if kaBackCount >= 275 - 30 / kaPeriod then return false end
			kaBackLog[kaBackHead + kaBackCount] = now
			kaBackCount += 1
		end
		budgetPush(now)
		return true
	end

	local function pairAllowed()
		return budgetUsed(os.clock()) < 210
	end

	local function FireAttackRemote(weapon, entityInstance, selfPos, targetPos, reach)
		local remote = getAttackRemote()
		if not remote then return false end
		local delta = (targetPos - selfPos).Magnitude
		if delta < 0.01 then return false end
		local dir = CFrame.lookAt(selfPos, targetPos).LookVector
		local pos = selfPos + dir * math.max(delta - ((reach or SERVER_REACH + 0.001) - 1), 0)
		remote:FireServer({
			weapon = weapon,
			chargedAttack = {chargeRatio = 0},
			entityInstance = entityInstance,
			validate = {
				raycast = {
					cameraPosition = {value = pos},
					cursorDirection = {value = dir}
				},
				targetPosition = {value = targetPos},
				selfPosition = {value = pos}
			}
		})
		return true
	end

	local function weaponInstance(tool)
		local cached = weaponCache[tool.Name]
		if cached and cached.Parent then return cached end
		local found
		pcall(function()
			local inv = replicatedStorage:FindFirstChild('Inventories')
			local mine = inv and inv:FindFirstChild(lplr.Name)
			found = mine and mine:FindFirstChild(tool.Name)
		end)
		if found then
			weaponCache[tool.Name] = found
			return found
		end
		return tool
	end

	local function isMeleeWeapon(toolName)
		if not toolName then return false end
		local lower = toolName:lower()
		if lower:find('hammer') or lower:find('tinker') or lower:find('chainsaw') or lower:find('sword') or lower:find('blade') or lower:find('scythe') or lower:find('dagger') then
			return true
		end
		local meta = bedwars.ItemMeta and bedwars.ItemMeta[toolName]
		return meta and meta.sword ~= nil
	end

	local kitChecks = {
		['Sophia'] = function()
			return isFrozen(nil, FROZEN_THRESHOLD)
		end,
		['Sigrid'] = function()
			return entitylib.isAlive
				and lplr.Character
				and lplr.Character:FindFirstChild('elk') ~= nil
		end
	}

	local function kitBlocked()
		for _, check in kitChecks do
			local ok, res = pcall(check)
			if ok and res then return true end
		end
		return false
	end

	local function computeAttackData()
		if not entitylib.isAlive then return false end
		if MouseOnly and MouseOnly.Enabled and not inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then return false end
		local casting = lplr:GetAttribute('IsCasting')
		if casting ~= nil and casting ~= false and casting ~= 0 and casting ~= '' then
			if casting == true then return false end
			if type(casting) == 'number' and casting > workspace:GetServerTimeNow() then return false end
		end
		if bedwars.SwordController and bedwars.SwordController.disableSwingState then return false end
		local stunned = lplr.Character and lplr.Character:GetAttribute('StunnedUntilTime')
		if stunned and stunned > workspace:GetServerTimeNow() then return false end
		if AttackCheck and AttackCheck.Enabled then
			if kitBlocked() then return false end
			if tick() - (store.silasAbilityTime or 0) < 2.2 then return false end
			if tick() - (store.terraStompTime or 0) < 0.7 then return false end
			if tick() - (store.terraKickTime or 0) < 0.5 then return false end
		end
		if ChatCheck and ChatCheck.Enabled and inputService:GetFocusedTextBox() then return false end
		if GUI and GUI.Enabled then
			if bedwars.AppController:isLayerOpen(bedwars.UILayers.MAIN) then return false end
			if vape.IsGuiOpen and vape:IsGuiOpen() then return false end
		end
		local sword = store.hand
		if not sword or not sword.tool or not isMeleeWeapon(sword.tool.Name) then
			if fast.busy or not (Limit and Limit.Enabled) then
				sword = store.tools.sword
			else
				sword = nil
			end
		end
		if not sword or not sword.tool then return false end
		local meta = bedwars.ItemMeta[sword.tool.Name]
		if not meta then return false end
		if Limit and Limit.Enabled then
			if not isMeleeWeapon(sword.tool.Name) or (bedwars.DaoController and bedwars.DaoController.chargingMaid) then
				return false
			end
		end
		if LegitAura and LegitAura.Enabled then
			local now = tick()
			local lastSwing = bedwars.SwordController and bedwars.SwordController.lastSwing
			local recentManual = type(lastSwing) == 'number' and now - lastSwing <= 0.25
			local recentAuto = (store.kaAutoSwingSerial or 0) > kaLastAutoSwing
				and now - (store.kaAutoSwingAt or 0) <= 0.25
			if not recentManual and not recentAuto then return false end
		end
		return sword, meta
	end

	local function getAttackData()
		local now = os.clock()
		if now - _adCacheTime < 0.02 and _adCacheSword then
			return _adCacheSword, _adCacheMeta
		end
		_adCacheTime = now
		local sword, meta = computeAttackData()
		_adCacheSword = sword
		_adCacheMeta = meta
		return sword, meta
	end

	local function resetSwordCooldown()
		if bedwars.SwordController then
			bedwars.SwordController.lastAttack = 0
			bedwars.SwordController.lastSwing = 0
			if bedwars.SwordController.lastChargedAttackTimeMap then
				for weaponName in pairs(bedwars.SwordController.lastChargedAttackTimeMap) do
					bedwars.SwordController.lastChargedAttackTimeMap[weaponName] = 0
				end
			end
		end
	end

	local function setSwingBuffer(on)
		pcall(function()
			local consts = require(replicatedStorage.TS.combat['combat-constant']).SwordsConstants
			if table.isfrozen(consts) and setreadonly then
				setreadonly(consts, false)
			end
			if on then
				if oldSwingBuffer == nil then
					oldSwingBuffer = consts.swordSwingBufferMultiplier
				end
				consts.swordSwingBufferMultiplier = 0
			elseif oldSwingBuffer ~= nil then
				consts.swordSwingBufferMultiplier = oldSwingBuffer
				oldSwingBuffer = nil
			end
		end)
	end

	local function withinAngle(v)
		if not AngleSlider or AngleSlider.Value >= 360 then return true end
		if not v or not v.RootPart then return false end
		local root = entitylib.character and entitylib.character.RootPart
		if not root then return true end
		local flatLV = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local facing = flatLV.Magnitude > 0.001 and flatLV.Unit or root.CFrame.RightVector
		local flat = (v.RootPart.Position - root.Position) * Vector3.new(1, 0, 1)
		if flat.Magnitude <= 1 then return true end
		return math.acos(math.clamp(facing:Dot(flat.Unit), -1, 1)) <= math.rad(AngleSlider.Value) / 2
	end

	local function preferAngle(list)
		if not AngleSlider or AngleSlider.Value >= 360 then return list end
		local inside = {}
		for _, v in list do
			if withinAngle(v) then
				inside[#inside + 1] = v
			end
		end
		return inside
	end

	local function inReach(v)
		local root = entitylib.character and entitylib.character.RootPart
		if not root or not v or not v.RootPart then return false end
		return (v.RootPart.Position - root.Position).Magnitude <= AttackRange.Value
	end

	local function aliveTarget(v)
		if not v or not v.RootPart then return false end
		local char = v.Character
		if not char or not char.Parent then return false end
		if v.Health ~= nil and v.Health <= 0 then return false end
		return true
	end

	local droneSorts = {}
	local function droneLast(base)
		local cached = droneSorts[base]
		if not cached then
			cached = function(a, b)
				local aDrone = a.Entity ~= nil and a.Entity.Character ~= nil and collectionService:HasTag(a.Entity.Character, 'Drone')
				local bDrone = b.Entity ~= nil and b.Entity.Character ~= nil and collectionService:HasTag(b.Entity.Character, 'Drone')
				if aDrone ~= bDrone then
					return bDrone
				end
				return base(a, b)
			end
			droneSorts[base] = cached
		end
		return cached
	end

	local function targetSort()
		local base = droneLast(sortmethods[Sort.Value] or sortmethods['Distance'])
		local first = TargetFirst and TargetFirst.Value or 'sort method'
		if first == 'sort method' then
			return base
		end
		local key = first..'|'..tostring(Sort.Value)
		local cached = tierSorts[key]
		if not cached then
			local playersFirst = first == 'players first'
			cached = function(a, b)
				local aPlayer = a.Entity ~= nil and a.Entity.Player ~= nil
				local bPlayer = b.Entity ~= nil and b.Entity.Player ~= nil
				if aPlayer ~= bPlayer then
					return aPlayer == playersFirst
				end
				return base(a, b)
			end
			tierSorts[key] = cached
		end
		return cached
	end

	local function queryTargets(range)
		return entitylib.AllPosition({
			Range = range,
			Wallcheck = Targets.Walls.Enabled or nil,
			Part = 'RootPart',
			Players = Targets.Players.Enabled,
			NPCs = Targets.NPCs.Enabled,
			Limit = 5,
			Sort = targetSort()
		})
	end

	local function gatherTargets()
		if gatherCache and (tick() - gatherAt) < 0.05 then
			return gatherCache[1], gatherCache[2]
		end
		local attackPlrs = queryTargets(AttackRange.Value)
		local swingPlrs = AttackRange.Value == SwingRange.Value and attackPlrs or queryTargets(SwingRange.Value)
		gatherCache = {swingPlrs, attackPlrs}
		gatherAt = tick()
		return swingPlrs, attackPlrs
	end

	local function resolveTarget()
		local v = store.KillauraTarget
		if aliveTarget(v) and inReach(v) then
			_graceTarget = v
			_graceUntil = tick() + 0.4
			return v
		end
		if _graceTarget and tick() < _graceUntil then
			local g = _graceTarget
			if aliveTarget(g) and inReach(g) then
				return g
			end
		end
		local now = tick()
		if (now - _fastAcqTime) < 0.03 and _fastAcqRes then
			if not (aliveTarget(_fastAcqRes) and inReach(_fastAcqRes)) then return nil end
			return _fastAcqRes
		end
		_fastAcqTime = now
		_fastAcqRes = nil
		_fastAcqRes = preferAngle(queryTargets(AttackRange.Value))[1]
		return _fastAcqRes
	end

	local function hasNewSwing()
		if not LegitAura or not LegitAura.Enabled then return true end
		local controller = bedwars.SwordController
		local swing = controller and controller.lastSwing or 0
		local serial = store.kaAutoSwingSerial or 0
		local manual = type(swing) == 'number' and swing > kaLastSwing and tick() - swing < 0.25
		local automatic = serial > kaLastAutoSwing and tick() - (store.kaAutoSwingAt or 0) < 0.25
		return manual or automatic
	end

	local ping = {at = 0, rtt = 0.1}

	local function serverNow()
		return workspace:GetServerTimeNow()
	end

	local function rttNow()
		local now = os.clock()
		if now - ping.at > 0.25 then
			ping.at = now
			ping.rtt = math.clamp(lplr:GetNetworkPing() * 2, 0.01, 1)
		end
		return ping.rtt
	end

	local function fastId()
		local out = table.create(8)
		for i = 1, 8 do
			local n = math.random(1, #idChars)
			out[i] = idChars:sub(n, n)
		end
		return table.concat(out)
	end

	local function kindOn(kind)
		if kind == 'gloop' then return Gloops.Enabled end
		if kind == 'ball' then return Fireballs.Enabled end
		if kind == 'arrow' then return Arrows.Enabled end
		return false
	end

	local function gameCooldown(src)
		local cd = tonumber(src.fireDelaySec) or 0.7
		pcall(function()
			local ev = bedwars.ClientSyncEvents.ProjectileCooldownModifierCheck:fire(cd)
			if ev and type(ev.cooldown) == 'number' then
				cd = ev.cooldown
			end
		end)
		return cd
	end

	local function lastHitAt(ent, lat)
		local sv = serverNow()
		local stamp = ent.Character and ent.Character:GetAttribute('LastDamageTakenTime')
		if type(stamp) ~= 'number' or stamp > sv + 0.1 or stamp < sv - 2 then
			stamp = 0
		end
		local sent = kaLastRealSend > 0 and kaLastRealSend + lat or 0
		return math.max(stamp, sent)
	end

	local function fastList()
		local now = os.clock()
		if now - fast.listAt < 1 then return fast.list end
		fast.listAt = now
		table.clear(fast.list)
		local inv = store.inventory and store.inventory.inventory
		if not inv then return fast.list end
		for _, item in inv.items do
			local itype = item.itemType
			local meta = bedwars.ItemMeta[itype]
			local src = meta and meta.projectileSource
			if src and src.projectileType then
				local kind
				if itype == 'glue_projectile' then
					kind = 'gloop'
				elseif itype:find('fireball') then
					kind = 'ball'
				elseif src.ammoItemTypes and table.find(src.ammoItemTypes, 'arrow') then
					kind = 'arrow'
				else
					kind = 'kit'
				end
				if kindOn(kind) then
					local ammo
					if src.ammoItemTypes then
						for _, want in src.ammoItemTypes do
							for _, have in inv.items do
								if have.itemType == want then
									ammo = want
									break
								end
							end
							if ammo then break end
						end
					end
					if ammo or not src.ammoItemTypes then
						local ok, ptype = pcall(src.projectileType, ammo)
						local pm = ok and ptype and bedwars.ProjectileMeta[ptype]
						if pm and pm.launchVelocity and ((kind ~= 'arrow' and kind ~= 'kit') or pm.combat) then
							table.insert(fast.list, {
								item = item,
								id = itype,
								ammo = ammo,
								ptype = ptype,
								pm = pm,
								src = src,
								kind = kind,
								dmg = pm.combat and tonumber(pm.combat.damage) or 0
							})
						end
					end
				end
			end
		end
		table.sort(fast.list, function(a, b)
			if a.kind ~= b.kind then return kindRank[a.kind] < kindRank[b.kind] end
			if a.dmg ~= b.dmg then return a.dmg > b.dmg end
			return a.id < b.id
		end)
		return fast.list
	end

	local peekSpots = function(up, side)
		return {
			up * 0.8, up * -0.8, side * 0.9, side * -0.9,
			up * 1.6, up * -1.6, side * 0.9 + up * 1.2, side * -0.9 + up * 1.2,
			up * 2.1, up * -2.4, side * 0.9 - up * 1.2, side * -0.9 - up * 1.2
		}
	end

	local function fastAim(e, ent, root)
		local pm, src = e.pm, e.src
		local gravity = tonumber(pm.gravitationalAcceleration)
		if gravity == nil then gravity = 196.2 end
		if gravity < 1 then gravity = 0 end
		local maxCharge = tonumber(src.maxStrengthChargeSec) or 0
		local pct = AutoCharge.Enabled and math.clamp(ChargeRate.Value / 100, 0, 1) or 0
		local draw = maxCharge * pct
		local multi = tonumber(src.multiShotChargeTime)
		if multi and maxCharge > 0 and pct >= 1 then
			draw = math.max(draw, multi)
		end
		local minScalar = tonumber(src.minStrengthScalar) or 1
		local ratio = maxCharge > 0 and math.clamp(draw / maxCharge, 0, 1) or 1
		local over
		if pm.getProjectileOverridesFunction then
			local okOver, gotOver = pcall(pm.getProjectileOverridesFunction, lplr)
			over = okOver and type(gotOver) == 'table' and gotOver or nil
		end
		local baseSpeed = over and tonumber(over.launchVelocityOverride) or tonumber(pm.launchVelocity) or 100
		local speed = baseSpeed * (minScalar + (1 - minScalar) * ratio)
		local eroot = ent.RootPart
		local hip = ent.HipHeight or 2
		local origin = root.Position + Vector3.new(0, 1.5, 0)
		local now = os.clock()
		if fast.noPath and fast.noPath.ent == ent and fast.noPath.id == e.id and now < fast.noPath.till then
			return nil
		end
		local map = workspace:FindFirstChild('Map')
		if map then
			fast.ray.FilterType = Enum.RaycastFilterType.Include
			fast.ray.FilterDescendantsInstances = {map}
		else
			fast.ray.FilterType = Enum.RaycastFilterType.Exclude
			fast.ray.FilterDescendantsInstances = {lplr.Character, gameCamera, ent.Character}
		end
		local base = eroot.Position + Vector3.new(0, hip * 0.15, 0)
		if e.kind == 'gloop' then
			base = eroot.Position + Vector3.new(0, -hip * 0.6, 0)
		elseif e.kind == 'ball' then
			base = splashAimPoint(eroot, hip) or (eroot.Position + Vector3.new(0, -hip * 0.8, 0))
		elseif e.id:find('headhunter') then
			local head = ent.Character and ent.Character:FindFirstChild('Head')
			if head then
				base = head.Position
			end
		end
		local bow = bedwars.BowConstantsTable or {}
		local rx, ry, rz = bow.RelX or 0.8, bow.RelY or -0.6, bow.RelZ or 0
		local rel = src.relativeOverride
		if type(rel) == 'table' then
			rx, ry, rz = rel.relX or 0, rel.relY or 0, rel.relZ or 0
		end
		local tvel = getTargetVelocity(ent, e.ptype)
		local usedVel = tvel
		if e.kind == 'ball' and typeof(tvel) == 'Vector3' then
			usedVel = Vector3.new(tvel.X * BALL_VEL, tvel.Y, tvel.Z * BALL_VEL)
		end
		local shot = {
			plr = ent,
			origin = origin,
			speed = speed,
			gravity = gravity,
			velocity = usedVel,
			playerGravity = getTargetGravity(ent),
			rayCheck = fast.ray,
			rx = rx,
			ry = ry,
			rz = rz
		}
		local life = tonumber(pm.predictionLifetimeSec) or tonumber(pm.lifetimeSec) or 3
		local calc, flight, spawn = solveShot(shot, base)
		if not (calc and flight) or flight > life then return nil end
		local pointUsed = base
		local function clear(c, f, s)
			return prediction.IsTrajectoryClear(s, (c - origin).Unit * speed, gravity, f * 0.97, fast.ray)
		end
		if (e.kind == 'arrow' or e.kind == 'kit') and not clear(calc, flight, spawn) then
			local los = (base - origin) * Vector3.new(1, 0, 1)
			local side = los.Magnitude > 0.01 and Vector3.new(-los.Z, 0, los.X).Unit or Vector3.new(1, 0, 0)
			local spots = peekSpots(Vector3.new(0, 1, 0), side)
			local cached = fast.peek
			if cached and cached.ent == ent and now - cached.at < 0.4 then
				table.insert(spots, 1, cached.off)
			end
			local found
			for _, off in spots do
				local c3, f3, s3 = solveShot(shot, base + off)
				if c3 and f3 and f3 <= life and clear(c3, f3, s3) then
					calc, flight, found = c3, f3, off
					pointUsed = base + off
					break
				end
			end
			if not found then
				fast.noPath = {ent = ent, id = e.id, till = now + 0.15}
				return nil
			end
			fast.peek = {ent = ent, off = found, at = now}
		end
		return {
			dir = (calc - origin).Unit,
			speed = speed,
			flight = flight,
			drawSec = draw,
			origin = origin,
			selfPos = root.Position,
			point = pointUsed,
			peeked = pointUsed ~= base,
			calc = calc,
			grav = gravity,
			life = life,
			pgrav = shot.playerGravity,
			rawVel = tvel,
			velScale = usedVel ~= tvel and BALL_VEL or 1,
			off = pointUsed - eroot.Position
		}
	end

	local function remoteName(key, fallback)
		local name = remotes[key]
		return type(name) == 'string' and name ~= '' and name or fallback
	end

	function fast.leadNow()
		return math.max(fast.lead - (os.clock() - (fast.leadAt or 0)) * 0.02, 0)
	end

	local function shotLead()
		return math.clamp(math.max(rttNow() / 2 + 0.055, fast.leadNow()), 0.075, 0.25)
	end

	local function fastDone(e, res, localProj, ent, rec)
		local dg = fast.dg
		if dg then
			local good = type(res) == 'table' and res.accepted == true
			local key = good and 'accepted' or 'refused'
			dg[key] = (dg[key] or 0) + 1
			if not good then
				local parts = {}
				if type(res) == 'table' then
					for k, v in res do
						if #parts < 6 and typeof(v) ~= 'Instance' and type(v) ~= 'table' then
							parts[#parts + 1] = tostring(k) .. '=' .. tostring(v)
						end
					end
				else
					parts[1] = 'no reply'
				end
				dg.why = table.concat(parts, ' ')
				if rec then rec.refuse = dg.why end
			end
			if rec then rec.accepted = good end
		end
		fast.acc = fast.acc * 0.9 + (type(res) == 'table' and res.accepted == true and 0.1 or 0)
		fast.lastAns = type(res) == 'table' and res.accepted == true
		fast.refRun = fast.lastAns and 0 or (fast.refRun or 0) + 1
		if fast.lastAns then fast.lastGood = os.clock() end
		if type(res) == 'table' and res.accepted == true then
			if e.kind == 'gloop' and ent and ent.Character then
				fast.glue[ent.Character] = os.clock()
			end
			fast.rej[e.id] = nil
			fast.lead = math.max(fast.leadNow() - 0.01, 0)
			fast.leadAt = os.clock()
			if typeof(res.model) == 'Instance' then
				pcall(function() res.model.Parent = replicatedStorage end)
			end
			local sound = e.src.launchSound
			sound = sound and sound[math.random(1, #sound)] or nil
			if sound and bedwars.SoundManager then
				pcall(function() bedwars.SoundManager:playSound(sound) end)
			end
			return
		end
		if localProj and localProj.Parent then
			pcall(function() localProj:Destroy() end)
		end
		local strikes = (fast.rej[e.id] or 0) + 1
		fast.rej[e.id] = strikes
		fast.lead = math.min(shotLead() + 0.015, 0.25)
		fast.leadAt = os.clock()
		fast.ready[e.id] = os.clock() + math.min(0.25 * 2 ^ (strikes - 1), 2)
	end

	local function sendEquip(item)
		fast.sw[#fast.sw + 1] = os.clock()
		fast.eqSent, fast.eqItem, fast.eqAck, fast.eqRes = os.clock(), item, nil, 'no answer yet'
		task.spawn(function()
			local ok, got, value = pcall(function()
				return bedwars.Client:Get(remoteName('EquipItem', 'SetInvItem')):CallServerAsync({hand = item}):timeout(0.4):await()
			end)
			if fast.eqItem == item then
				fast.eqAck = os.clock()
				fast.eqRes = string.format('%s %s %s', tostring(ok), tostring(got), fast.brief(value))
			end
		end)
	end

	local function equip(hand, tool, waitSec)
		if LegitSwitch.Enabled and hand then
			if store.hand and store.hand.tool == tool then return os.clock(), true end
			local slot = getHotbar(tool)
			if slot ~= nil then
				fast.sw[#fast.sw + 1] = os.clock()
				local began = os.clock()
				bedwars.Store:dispatch({type = 'InventorySelectHotbarSlot', slot = slot})
				local limit = os.clock() + (waitSec or 0.25)
				while hand.Value ~= tool and os.clock() < limit do
					runService.Heartbeat:Wait()
				end
				if hand.Value == tool then
					fast.ack = (fast.ack or 0.1) * 0.7 + math.min(os.clock() - began, 0.25) * 0.3
					return os.clock(), true
				end
			end
		end
		sendEquip(tool)
		return os.clock(), false
	end

	local function alignDelay(ent, lat, landIn)
		local ref = lastHitAt(ent, lat)
		if ref <= 0 then return 0 end
		local gap = serverNow() + landIn - ref
		if gap >= 0.12 then return 0 end
		return math.min(0.12 - gap + 0.01, 0.2)
	end

	local function playFireAnimation(src)
		local first = src.firstPerson and src.firstPerson.fireAnimation
		local third = src.thirdPerson and src.thirdPerson.fireAnimation
		if first and first ~= 0 then
			pcall(function() bedwars.ViewmodelController:playAnimation(first, {fadeTime = 0.12}) end)
		end
		if third and third ~= 0 then
			pcall(function() bedwars.GameAnimationUtil:playAnimation(lplr, third) end)
		end
	end

	function fast.brief(v)
		if type(v) ~= 'table' then return tostring(v) end
		local parts = {}
		for k, x in v do
			if #parts < 5 and typeof(x) ~= 'Instance' and type(x) ~= 'table' then
				parts[#parts + 1] = tostring(k) .. '=' .. tostring(x)
			end
		end
		table.sort(parts)
		return #parts > 0 and table.concat(parts, ' ') or 'empty table'
	end

	function fast.ammoCount(e)
		local inv = store.inventory and store.inventory.inventory
		local n = 0
		if inv and e.ammo then
			for _, item in inv.items do
				if item.itemType == e.ammo then n += tonumber(item.amount) or 0 end
			end
		end
		return n
	end

	function fast.handState(tool)
		local char = lplr.Character
		local hand = char and char:FindFirstChild('HandInvItem')
		local pub = char and char:FindFirstChild('PublicHandInvItem')
		return hand and hand.Value == tool and 1 or 0, pub and pub.Value == tool and 1 or 0
	end

	function fast.snap(rec, e, tool, aim, callAt)
		local f, fs = {}, {}
		rec.f, rec.fs = f, fs
		local char = lplr.Character
		local hum = char and char:FindFirstChildOfClass('Humanoid')
		local vel = rec.myVel or Vector3.zero
		local rtt = rttNow()
		local srv = serverNow()
		f['my flat speed'] = Vector3.new(vel.X, 0, vel.Z).Magnitude
		f['my vertical speed'] = vel.Y
		f['my vertical speed abs'] = math.abs(vel.Y)
		f['studs the server is behind me'] = vel.Magnitude * rtt / 2
		f['target distance'] = rec.dist or 0
		f['target height above me'] = (typeof(rec.tgt) == 'Vector3' and typeof(rec.me) == 'Vector3') and rec.tgt.Y - rec.me.Y or 0
		f['shot pitch degrees'] = math.deg(math.asin(math.clamp(aim.dir.Y, -1, 1)))
		f['shot speed over item speed'] = (e.pm and e.pm.launchVelocity and e.pm.launchVelocity > 0) and aim.speed / e.pm.launchVelocity or 0
		f['origin height above my root'] = aim.origin.Y - aim.selfPos.Y
		local handle = typeof(tool) == 'Instance' and tool:FindFirstChild('Handle')
		local bo = handle and handle:FindFirstChild('BulletOrigin')
		f['origin distance from the real bullet origin'] = (bo and bo:IsA('Attachment')) and (bo.WorldPosition - aim.origin).Magnitude or -1
		f['ping ms'] = rtt * 1000
		f['switch lead ms'] = fast.leadNow() * 1000
		local acked = fast.eqAck ~= nil and fast.eqItem == tool
		f['ms since the equip was sent'] = fast.eqSent and (callAt - fast.eqSent) * 1000 or -1
		f['equip acked before the shot'] = acked and 1 or 0
		f['ms the equip ack came before the shot'] = acked and (callAt - fast.eqAck) * 1000 or -1
		f['seconds since last accepted shot'] = rec.sinceGood or 0
		f['seconds since last shot'] = rec.sinceShot or 0
		f['last shot was refused'] = rec.prevAns == false and 1 or 0
		f['refusals in a row'] = fast.refRun or 0
		f['seconds into the fight'] = fast.engageAt and srv - fast.engageAt or -1
		f['ms since last sword send'] = kaLastRealSend > 0 and (srv - kaLastRealSend) * 1000 or -1
		f['arrows in bag'] = fast.ammoCount(e)
		local h1, p1 = fast.handState(tool)
		f['client hand is the bow'] = h1
		f['public hand is the bow'] = p1
		f['bow is in my character'] = (typeof(tool) == 'Instance' and tool.Parent == char) and 1 or 0
		f['my health'] = hum and hum.Health or -1
		f['on the ground'] = (hum and hum.FloorMaterial ~= Enum.Material.Air) and 1 or 0
		local state = hum and hum:GetState()
		fs.state = state and tostring(state) or '?'
		f['jumping or falling'] = (state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall) and 1 or 0
		local dmgAt = char and char:GetAttribute('LastDamageTakenTime')
		f['seconds since I took damage'] = type(dmgAt) == 'number' and srv - dmgAt or -1
		local spawnAt = char and char:GetAttribute('SpawnTime')
		f['seconds since I spawned'] = type(spawnAt) == 'number' and srv - spawnAt or -1
		fs.tool = typeof(tool) == 'Instance' and table.concat(fast.attrs(tool), ',') or '?'
		fs.equip = fast.eqRes or 'none'
	end

	function fast.attrs(c)
		local list = {}
		if typeof(c) ~= 'Instance' then return list end
		for name, val in c:GetAttributes() do
			if name ~= 'LastDamageTakenTime' and name ~= 'LastDamagedByUser' and val ~= false and val ~= 0 and val ~= '' and #list < 14 then
				list[#list + 1] = name .. '=' .. tostring(val)
			end
		end
		table.sort(list)
		return list
	end

	function fast.histVel(dg, char)
		local h = dg and dg.hist
		if not h or h.char ~= char or #h < 4 then return nil end
		local last = h[#h]
		if os.clock() - last.t > 0.1 then return nil end
		local out = {}
		for i, back in {0.1, 0.2, 0.4} do
			local ref
			for k = #h - 1, 1, -1 do
				if last.t - h[k].t >= back then
					ref = h[k]
					break
				end
			end
			if ref then out[i] = (last.p - ref.p) / (last.t - ref.t) end
		end
		return out
	end

	local function launchShot(e, tool, aim, real, ent)
		local shotId = fastId()
		local launch = {shotId = fastId(), drawDurationSec = aim.drawSec}
		local vel = aim.dir * aim.speed
		local localProj
		if real then playFireAnimation(e.src) end
		pcall(function()
			localProj = bedwars.ProjectileController:createLocalProjectile(e.src, e.ammo, e.ptype, aim.origin, shotId, vel, launch, nil, nil, tool)
		end)
		fast.ready[e.id] = os.clock() + gameCooldown(e.src) + 0.03
		local sinceShot = os.clock() - (fast.lastShot or 0)
		local sinceEquip = os.clock() - (fast.sw[#fast.sw] or 0)
		fast.lastShot = os.clock()
		local timeArg = serverNow() - 0.045
		local rec
		local dg = fast.dg
		if dg and dg.shots and #dg.shots < 300 then
			local eroot = ent.RootPart
			rec = {
				srv = serverNow(), kind = e.kind, item = e.id, char = ent.Character,
				me = aim.selfPos, tgt = eroot and eroot.Position or aim.point, tvel = aim.rawVel, calc = aim.calc, point = aim.point,
				dist = eroot and (eroot.Position - aim.selfPos).Magnitude or 0,
				flight = aim.flight, speed = aim.speed, draw = aim.drawSec, peeked = aim.peeked, lead = fast.leadNow(), rtt = rttNow(), stamps = {},
				origin = aim.origin, dir = aim.dir, grav = aim.grav, sinceShot = sinceShot, sinceEquip = sinceEquip, tool = tostring(tool),
				velScale = aim.velScale, off = aim.off, pid = dg.pid or 1
			}
			rec.hv = fast.histVel(dg, ent.Character)
			rec.tattr = fast.attrs(ent.Character)
			do
				local scn = bedwars.SwordController
				local lsw = scn and scn.lastSwing
				rec.swingAge = type(lsw) == 'number' and tick() - lsw or nil
			end
			do
				local hc = lplr.Character
				local hv = hc and hc:FindFirstChild('HandInvItem')
				local hp = hc and hc:FindFirstChild('PublicHandInvItem')
				rec.held = hv and typeof(hv.Value) == 'Instance' and hv.Value.Name or 'none'
				rec.pubHeld = hp and typeof(hp.Value) == 'Instance' and hp.Value.Name or 'none'
			end
			do
				local myRoot = entitylib.character and entitylib.character.RootPart
				rec.myVel = myRoot and myRoot.AssemblyLinearVelocity or Vector3.zero
				rec.prevAns = fast.lastAns
				rec.sinceGood = os.clock() - (fast.lastGood or 0)
			end
			if hs.on then rec.hit = false end
			dg.shots[#dg.shots + 1] = rec
			task.spawn(function()
				local conn
				pcall(function()
					local char = rec.char
					if not char then return end
					conn = char:GetAttributeChangedSignal('LastDamageTakenTime'):Connect(function()
						local v = char:GetAttribute('LastDamageTakenTime')
						if type(v) == 'number' and #rec.stamps < 6 then
							rec.stamps[#rec.stamps + 1] = {v = v, by = char:GetAttribute('LastDamagedByUser')}
						end
					end)
					local began = os.clock()
					local fl = math.max(aim.flight, 0.05)
					local stopAt = math.min(fl + 0.12, 1.2)
					local sm = {}
					rec.sm = sm
					while true do
						local el = os.clock() - began
						local r = ent.RootPart
						if r and r.Parent then
							local p = r.Position
							if rec.act == nil and el >= fl then
								rec.act = p
								rec.avel = r.AssemblyLinearVelocity
							end
							if #sm < 280 and (#sm == 0 or el - sm[#sm - 3] >= 0.01) then
								sm[#sm + 1] = el
								sm[#sm + 1] = p.X
								sm[#sm + 1] = p.Y
								sm[#sm + 1] = p.Z
							end
						end
						if el >= stopAt then break end
						runService.Heartbeat:Wait()
					end
					task.wait(rttNow() + 0.7)
				end)
				if conn then conn:Disconnect() end
			end)
		end
		if hs.on and (e.kind == 'arrow' or e.kind == 'ball') then
			pcall(hs.onShot, timeArg + 0.045, e.kind, aim.flight, rec)
		end
		if rec then pcall(fast.snap, rec, e, tool, aim, os.clock()) end
		task.spawn(function()
			local sentAt = os.clock()
			local ok, res = pcall(function()
				return bedwars.Client:Get(remoteName('FireProjectile', 'ProjectileFire')):CallServer(tool, e.ammo, e.ptype, aim.origin, aim.selfPos, vel, shotId, launch, timeArg)
			end)
			if rec and rec.f then
				local h2, p2 = fast.handState(tool)
				rec.f['after: reply ms'] = (os.clock() - sentAt) * 1000
				rec.f['client hand is the bow at the reply'] = h2
				rec.f['public hand is the bow at the reply'] = p2
				rec.f['equip acked by the reply'] = (fast.eqAck ~= nil and fast.eqItem == tool) and 1 or 0
				rec.fs.reply = ok and fast.brief(res) or 'error'
			end
			fastDone(e, ok and res or nil, localProj, ent, rec)
		end)
	end

	local function tripAlive(gen, ent)
		return fast.gen == gen and Killaura.Enabled and FastHits.Enabled and entitylib.isAlive and not hs.wasDown and aliveTarget(ent)
	end

	local function pinHand()
		if fast.busy and LegitSwitch.Enabled then return end
		local held = store.hand and store.hand.tool
		local char = lplr.Character
		local hand = char and char:FindFirstChild('HandInvItem')
		if not (held and hand) or hand.Value == held then
			fast.pinMiss = 0
			return
		end
		fast.pinMiss += 1
		if fast.pinMiss >= (LegitSwitch.Enabled and 6 or 2) then
			fast.pinMiss = 0
			hand.Value = held
		end
	end

	local function fastSend(trip, ent)
		local gen = fast.gen
		local slotRef = fast.slotRef
		fast.slotRef = nil
		fast.busy = true
		fast.busyAt = os.clock()
		fast.pinUntil = math.huge
		task.spawn(function()
			local char = lplr.Character
			local hand = char and char:FindFirstChild('HandInvItem')
			local back = store.hand and store.hand.tool
			local usedTools = {}
			for _, e in trip do
				usedTools[e.item.tool] = true
				if e.item.tool == back then back = nil end
			end
			if not (back and back.Parent) then
				back = store.tools and store.tools.sword and store.tools.sword.tool
			end
			local switched = false
			pcall(function()
				for _, e in trip do
					if not tripAlive(gen, ent) then
						dgc('trip stopped')
						break
					end
					local tool = e.item.tool
					if tool and tool.Parent and kindOn(e.kind) then
						local sentAt, real = equip(hand, tool)
						switched = true
						local left = (real and 0.02 or shotLead()) - (os.clock() - sentAt)
						if left > 0 then task.wait(left) end
						local toReady = (fast.ready[e.id] or 0) - os.clock()
						if toReady > 0 then task.wait(toReady) end
						local root = entitylib.character and entitylib.character.RootPart
						local aim = root and tripAlive(gen, ent) and fastAim(e, ent, root)
						if aim and slotRef and (e.kind == 'arrow' or e.kind == 'ball') then
							local slot = slotRef + 0.185 - math.max(aim.flight or 0, 0) - hs.resid[e.kind]
							local limit = os.clock() + 0.15
							local hb = 1 / 60
							while serverNow() + hb * 0.5 < slot and os.clock() < limit and tripAlive(gen, ent) do
								hb = math.clamp(runService.Heartbeat:Wait(), 0.004, 0.04)
							end
							aim = fastAim(e, ent, root) or aim
						elseif aim and (e.kind == 'arrow' or e.kind == 'kit') then
							local lat = rttNow() / 2
							local extra = alignDelay(ent, lat, lat + aim.flight)
							if extra > 0.005 then
								task.wait(extra)
								aim = fastAim(e, ent, root) or aim
							end
						end
						if aim then
							dgc('shot ' .. e.kind)
							launchShot(e, tool, aim, real, ent)
							task.wait(fast.hold)
						else
							dgc('no aim at launch')
							fast.skip[e.id] = os.clock() + 0.15
						end
					end
				end
			end)
			if switched then
				local want = back
				local held = store.hand and store.hand.tool
				if not LegitSwitch.Enabled and held and held.Parent and held ~= want then
					want = held
				end
				if want and want.Parent then
					pcall(equip, hand, want, 0.1)
				end
				task.delay(rttNow() + 0.3, function()
					if fast.gen ~= gen or fast.busy then return end
					local cur = store.hand and store.hand.tool
					if want and want.Parent and cur and cur ~= want and usedTools[cur] then
						pcall(equip, hand, want)
						return
					end
					local pub = lplr.Character and lplr.Character:FindFirstChild('PublicHandInvItem')
					local now = store.hand and store.hand.tool
					if pub and now and pub.Value ~= now then sendEquip(now) end
				end)
			end
			fast.pinUntil = os.clock() + rttNow() + 0.25
			fast.hideUntil = os.clock() + 0.06
			local dg = fast.dg
			if dg then dg.busyS = (dg.busyS or 0) + os.clock() - fast.busyAt end
			if fast.gen == gen then
				fast.busy = false
				fast.at = os.clock() + 0.1
			end
		end)
	end

	local function probeAim(e, ent, root)
		local cache = fast.probe
		if not cache then
			cache = {}
			fast.probe = cache
		end
		local now = os.clock()
		local old = cache[e.id]
		if old and old.ent == ent and now - old.at < 0.05 then
			return old.ok
		end
		local found = fastAim(e, ent, root)
		local ok = found ~= nil
		cache[e.id] = {ent = ent, at = now, ok = ok, flight = found and found.flight or nil}
		return ok
	end

	local function probeFlight(e)
		local c = fast.probe and fast.probe[e.id]
		return c and c.flight or nil
	end

	local function swordDamage()
		local sw = store.tools and store.tools.sword
		local meta = sw and bedwars.ItemMeta[sw.itemType]
		return meta and meta.sword and tonumber(meta.sword.damage) or 0
	end

	local function tripWorth(e)
		if e.kind ~= 'arrow' or (e.dmg or 0) <= 0 then return true end
		local sd = swordDamage()
		if sd <= 0 then return true end
		if kaLastRealSend <= 0 or serverNow() - kaLastRealSend > 0.5 then return true end
		local lead = LegitSwitch.Enabled and ((fast.ack or 0.1) + 0.03) or shotLead()
		local cost = math.clamp((lead + 0.1) / 0.283 - 0.35, 0.18, 1)
		local acc = fast.acc
		if acc < 0.9 then
			acc += (0.9 - acc) * math.min((os.clock() - (fast.lastShot or 0)) / 8, 1)
		end
		local worth = e.dmg * acc >= cost * sd * 0.85
		local dg = fast.dg
		if dg then
			dg.worth = string.format('arrow damage %.1f, sword damage %.1f, accept rate %.2f, cost %.2f, needs %.1f has %.1f, switch lead used %.3f, learned lead %.3f, ping %.0fms', e.dmg, sd, acc, cost, cost * sd * 0.85, e.dmg * acc, lead, fast.leadNow(), rttNow() * 1000)
		end
		return worth
	end

	local function fireFast(ent)
		local callNow = os.clock()
		if callNow - (fast.lastCall or 0) > 1 then fast.engageAt = serverNow() end
		fast.lastCall = callNow
		dgc('calls')
		if hs.wasDown then
			dgc('you are dead')
			return
		end
		if kaLastRealSend <= 0 then
			local firstAt = os.clock()
			fast.noSendSince = fast.noSendSince or firstAt
			if firstAt - fast.noSendSince < 1.5 then
				dgc('waiting for first hit')
				return
			end
		else
			fast.noSendSince = nil
		end
		if kaLastRealSend ~= fast.seenSend then
			if kaLastRealSend - (fast.seenSend or 0) > 3 then fast.engageAt = kaLastRealSend end
			fast.seenSend = kaLastRealSend
		end
		local now = os.clock()
		if fast.busy and now - fast.busyAt > 2.5 then fast.busy = false end
		if fast.busy or now < fast.at then
			dgc(fast.busy and 'busy with a trip' or 'waiting before looking for a shot again')
			return
		end
		if fast.engageAt and serverNow() - fast.engageAt < 0.35 then
			dgc('fight just started')
			return
		end
		local root = entitylib.character and entitylib.character.RootPart
		local eroot = ent.RootPart
		if not (root and eroot and ent.Character) then return end
		local list = fastList()
		if #list == 0 then
			dgc('no projectile items found')
			fast.at = now + 0.5
			return
		end
		local cutoff = now - 60
		while fast.sw[1] and fast.sw[1] < cutoff do
			table.remove(fast.sw, 1)
		end
		if #fast.sw >= 480 then
			dgc('switch cap')
			return
		end
		local dist = (eroot.Position - root.Position).Magnitude
		local groundedUntil = ent.Character:GetAttribute('StatusEffect_grounded')
		local glued = type(groundedUntil) == 'number' and groundedUntil > serverNow() + 0.15
		if not glued then
			local slow = ent.Character:GetAttribute('GlueSlow')
			glued = slow ~= nil and slow ~= 0 and slow ~= false
		end
		if not glued then
			local at = fast.glue[ent.Character]
			if at and os.clock() - at < 1 then glued = true end
		end
		local trip, picked = {}, {}
		local soonest = math.huge
		for _, e in list do
			if not picked[e.kind] and kindOn(e.kind) and now >= (fast.skip[e.id] or 0) then
				local usable = true
				if e.kind == 'gloop' then
					usable = not glued and dist <= 45
				elseif e.kind == 'ball' then
					usable = dist <= 60 and (ent.Player ~= nil or Targets.NPCs.Enabled)
				end
				if usable then
					local left = (fast.ready[e.id] or 0) - now
					if left > shotLead() then
						soonest = math.min(soonest, left)
						dgc('game cooldown ' .. e.kind)
					elseif probeAim(e, ent, root) then
						picked[e.kind] = true
						table.insert(trip, e)
					else
						dgc('no clear shot ' .. e.kind)
						fast.skip[e.id] = now + 0.15
					end
				end
			end
		end
		if #trip == 0 then
			fast.holdSince = nil
			return
		end
		fast.holdSince = nil
		local hitE
		for _, e in trip do
			if e.kind == 'arrow' then
				hitE = e
				break
			end
		end
		if not hitE then
			for _, e in trip do
				if e.kind == 'ball' then
					hitE = e
					break
				end
			end
		end
		if hitE then trip = {hitE} end
		for i = #trip, 1, -1 do
			if not tripWorth(trip[i]) then
				table.remove(trip, i)
				fast.evSkip += 1
				dgc('not worth the lost hits')
			end
		end
		if #trip == 0 then
			fast.at = now + 0.25
			return
		end
		local swordNow = serverNow()
		fast.slotRef = nil
		if hitE and trip[1] == hitE then
			local ref = kaLastRealSend
			if hs.on and ref > 0 and swordNow - ref < 0.6 then
				local flight = probeFlight(hitE)
				if flight == nil then
					dgc('no flight time')
					return
				end
				local slot = ref + 0.185 - math.max(flight, 0) - hs.resid[hitE.kind]
				local lead0 = LegitSwitch.Enabled and ((fast.ack or 0.1) + 0.03) or shotLead()
				local ideal = math.max(slot - lead0 - 0.01, ref + 0.012)
				if swordNow < ideal - 0.004 or swordNow > ideal + 0.07 then
					dgc('waiting for the right beat')
					return
				end
				fast.slotRef = ref
			end
		elseif kaLastRealSend > 0 and swordNow - kaLastRealSend < 1 then
			local length = #trip * (shotLead() + fast.hold) + 0.01
			local late = length - (kaLastSrv + kaPeriod - swordNow)
			if late > math.max(0.06, length - kaPeriod + 0.03) then return end
		end
		fast.evGo += 1
		dgc('trips started')
		fast.at = now + 0.1
		targetinfo.Targets[ent] = tick() + 1
		fastSend(trip, ent)
	end

	local function healHand()
		if hs.rejRun < 3 or hs.wasDown or fast.busy then return end
		local now = os.clock()
		if now < (fast.healAt or 0) or now - (fast.lastShot or 0) > 4 then return end
		local sword = store.tools and store.tools.sword
		local tool = sword and sword.tool
		if not (tool and tool.Parent) then return end
		fast.healAt = now + 1.5
		fast.at = math.max(fast.at or 0, now + 0.6)
		dgc('re-equipped the sword after 3 rejected hits in a row')
		sendEquip(tool)
		local tr = hs.tr
		if tr and #tr < 9000 then tr[#tr + 1] = {k = 'h', t = serverNow()} end
	end

	local function handWatchdog()
		if fast.busy then
			fast.wdAt = nil
			return
		end
		local now = os.clock()
		if now < (fast.wdNext or 0) then return end
		fast.wdNext = now + 0.1
		local char = lplr.Character
		local pub = char and char:FindFirstChild('PublicHandInvItem')
		local held = store.hand and store.hand.tool
		if not (pub and held and held.Parent) or pub.Value == held then
			fast.wdAt = nil
			return
		end
		fast.wdAt = fast.wdAt or now
		if now - fast.wdAt >= rttNow() + 0.25 and now - (fast.wdSent or 0) >= 0.6 then
			fast.wdSent = now
			sendEquip(held)
		end
	end

	local function resetFast()
		fast.gen = fast.gen + 1
		fast.busy = false
		fast.at, fast.listAt, fast.holdSince = 0, 0, nil
		fast.noSendSince = nil
		fast.wdAt = nil
		fast.pinUntil, fast.pinMiss = 0, 0
		fast.peek, fast.noPath = nil, nil
		table.clear(fast.ready)
		table.clear(fast.rej)
		table.clear(fast.skip)
		table.clear(fast.sw)
	end

	local hsSeen = setmetatable({}, {__mode = 'k'})
	local function hsPoll(nowSrv)
		local char = hs.char
		if not (char and char.Parent) then return end
		local stamp = char:GetAttribute('LastDamageTakenTime')
		if type(stamp) ~= 'number' then return end
		local prev = hsSeen[char]
		hsSeen[char] = stamp
		if prev == nil or stamp == prev then return end
		local by = char:GetAttribute('LastDamagedByUser')
		if by ~= nil and by ~= lplr.UserId then return end
		hs.onStamp(stamp, nowSrv, os.clock() - (fast.lastShot or 0) < 0.8)
	end

	local function hsStep(nowSrv, dt, fury)
		if fury or kaPeriod > 0.1834 then
			hs.on = false
			return nil
		end
		if CustomHitReg and CustomHitReg.Enabled and CustomHits and CustomHits.Value < 36 then
			hs.on = false
			return nil
		end
		if not hs.on then
			hs.on = true
			hs.resume(math.clamp(math.floor(kaPeriod * 120 + 0.5), 12, 22), nowSrv)
		end
		hs.rtt = rttNow()
		hs.rttS = hs.rttS and hs.rttS + (hs.rtt - hs.rttS) * (1 - math.exp(-math.clamp(dt, 0, 0.1) / 8)) or hs.rtt
		hs.betaLo = math.clamp(hs.rttS * 0.12, 0.003, 0.05)
		hs.betaWarm = math.clamp(hs.rttS * 0.19, 0.005, 0.08)
		if not hs.warmed then
			hs.warmed = true
			hs.beta = math.max(hs.beta, hs.betaWarm)
			hs.betaP = math.max(hs.betaP, hs.betaWarm - 0.017 * math.clamp((0.25 - hs.rttS) / 0.15, 0, 1))
		end
		hs.dMax = 0.16 + math.max(hs.rtt / 2 - 0.03, 0)
		hs.expireAfter = 0.55 + hs.rtt * 0.5
		hsPoll(nowSrv)
		hs.expire(nowSrv)
		local d = hs.dEst(nowSrv, hs.rtt)
		hs.dLast = d
		hs.betaMax = math.max(math.clamp(hs.jit * 2.5, 0.035, 0.12), (hs.betaWarm or 0) * 1.5)
		local wantPair = hs.miss >= (hs.pairWas and 0.06 or 0.15) and pairAllowed()
		if hs.pairWas and not wantPair then
			hs.beta = math.max(hs.beta, hs.betaWarm)
		end
		hs.pairWas = wantPair
		hs.pairNext = wantPair
		hs.plan = hs.aim(nowSrv, d)
		kaLastSrv = hs.plan - kaPeriod
		return nowSrv >= hs.plan - math.clamp(dt, 0.002, 0.006)
	end

	local function selfDown()
		local c = lplr.Character
		if not c then return false end
		local d, y = c:GetAttribute('Dead'), c:GetAttribute('Dying')
		return (d ~= nil and d ~= false and d ~= 0 and d ~= '') or (y ~= nil and y ~= false and y ~= 0 and y ~= '')
	end

	local function attemptFire()
		if fast.busy or hs.wasDown then return false end
		if not hasNewSwing() then
			kaNoSwing += 1
			return false
		end
		local v = resolveTarget()
		if not v then return false end
		local sword, meta = getAttackData()
		if not sword or not meta then return false end
		local char = lplr.Character
		if not char or not char.PrimaryPart then return false end
		local tchar = v.Character
		if not tchar or not tchar.PrimaryPart then return false end
		hs.char = tchar
		local selfPos = entitylib.character.RootPart.Position
		local targetPos = tchar.PrimaryPart.Position
		local dist = (targetPos - selfPos).Magnitude
		if dist > AttackRange.Value then return false end
		if sword.tool.Name:find('summoner_claw') then
			local clawNow = tick()
			if dist > 0.01 and clawNow - (store.kaClawAt or 0) >= 0.6 then
				store.kaClawAt = clawNow
				pcall(function()
					bedwars.Client:Get('SummonerClawAttackRequest'):SendToServer({
						position = char.PrimaryPart.Position,
						direction = (targetPos - char.PrimaryPart.Position).Unit,
						clientTime = workspace:GetServerTimeNow()
					})
				end)
			end
			return false
		end
		local weaponReach = meta.sword and tonumber(meta.sword.attackRange) or nil
		if not takeToken() then return false end
		if not FireAttackRemote(weaponInstance(sword.tool), tchar, selfPos, targetPos, weaponReach) then
			return false
		end
		local srvNow = workspace:GetServerTimeNow()
		store.attackReach = (dist * 100) // 1 / 100
		store.attackReachUpdate = tick() + 1
		kaPrevSend = kaLastRealSend
		kaLastRealSend = srvNow
		if hs.tr then
			local mroot = entitylib.character.RootPart
			local troot = tchar.PrimaryPart
			local hv = char:FindFirstChild('HandInvItem')
			local pv = char:FindFirstChild('PublicHandInvItem')
			store.kaSend = {
				srv = srvNow, me = selfPos, tgt = targetPos, dist = dist, char = tchar,
				mvel = mroot.AssemblyLinearVelocity, tvel = troot.AssemblyLinearVelocity,
				hand = hv and typeof(hv.Value) == 'Instance' and hv.Value.Name or 'none',
				pub = pv and typeof(pv.Value) == 'Instance' and pv.Value.Name or 'none',
				tattr = fast.attrs(tchar), mattr = fast.attrs(char)
			}
		end
		if hs.on then
			hs.onSend(srvNow, hs.plan, dist > (weaponReach or SERVER_REACH) + 3.5)
			hs.backupAt = hs.pairNext and srvNow + hs.fr or 0
		elseif hs.tr and #hs.tr < 9000 then
			hs.tr[#hs.tr + 1] = {k = 'g', t = srvNow}
		end
		store.kaTargetAt = tick()
		if kaFuryActive then
			kaLastSrv = srvNow
		elseif kaLastSrv > 0 then
			kaLastSrv = math.max(kaLastSrv + kaPeriod, srvNow)
		else
			kaLastSrv = srvNow
		end
		if LegitAura and LegitAura.Enabled then
			kaLastSwing = bedwars.SwordController and bedwars.SwordController.lastSwing or kaLastSwing
			kaLastAutoSwing = store.kaAutoSwingSerial or kaLastAutoSwing
		elseif bedwars.SwordController then
			bedwars.SwordController.lastAttack = srvNow
		end
		return true
	end

	local function fireBackup()
		local at = hs.backupAt
		hs.backupAt = 0
		local tchar = hs.char
		if not (hs.on and at > 0 and tchar and tchar.Parent and tchar.PrimaryPart) or fast.busy or hs.wasDown then return end
		local srvNow = workspace:GetServerTimeNow()
		if srvNow - at > 0.05 then return end
		local sword, meta = getAttackData()
		if not sword or not meta or not entitylib.isAlive then return end
		if sword.tool.Name:find('summoner_claw') then return end
		local hum = tchar:FindFirstChildOfClass('Humanoid')
		if hum and hum.Health <= 0 then return end
		local selfPos = entitylib.character.RootPart.Position
		local targetPos = tchar.PrimaryPart.Position
		local weaponReach = meta.sword and tonumber(meta.sword.attackRange) or nil
		if hs.shadowed(srvNow) then return end
		if not takeBackup() then return end
		if FireAttackRemote(weaponInstance(sword.tool), tchar, selfPos, targetPos, weaponReach) then
			hs.onBackup(srvNow)
		end
	end

	local killauraFireLoop
	local function startKillauraFireLoop()
		if killauraFireLoop then return end
		kaPeriod = HIT_PERIOD
		kaLastSrv = workspace:GetServerTimeNow() - kaPeriod
		kaLastRealSend = 0
		kaPrevSend = 0
		hs.on = false
		kaFuryActive = false
		kaLastSwing = bedwars.SwordController and bedwars.SwordController.lastSwing or 0
		kaLastAutoSwing = store.kaAutoSwingSerial or 0
		killauraFireLoop = task.spawn(function()
			while Killaura and Killaura.Enabled do
				local dtHB = runService.Heartbeat:Wait()
				if fast.pinUntil > os.clock() then pinHand() end
				if FastHits.Enabled then
					pcall(handWatchdog)
					pcall(healHand)
				end
				local sword, meta = getAttackData()
				local fury = furyMultiplier() < 1
				if sword and meta then
					kaPeriod = getAttackDelay(meta, sword)
				else
					kaPeriod = fury and (13.5 / 60) or HIT_PERIOD
				end
				if fury ~= kaFuryActive then
					kaFuryActive = fury
					if kaLastRealSend > 0 then kaLastSrv = kaLastRealSend end
				end
				local target = fury and kaPeriod or kaPeriod - math.min(1 / 120, kaPeriod * 0.06)
				local nowSrv = workspace:GetServerTimeNow()
				local okDown, down = pcall(selfDown)
				down = okDown and down
				if down then
					if not hs.wasDown then hs.deadFrom = nowSrv end
					hs.deadTo = nowSrv
					hs.backupAt = 0
				end
				hs.wasDown = down
				if hs.backupAt > 0 and nowSrv >= hs.backupAt - 0.006 then
					local gap = hs.backupAt - nowSrv
					if gap > 0 then
						local stop = os.clock() + gap
						repeat until os.clock() >= stop
					end
					pcall(fireBackup)
				end
				local okSync, syncDue = pcall(hsStep, nowSrv, dtHB, fury)
				if okSync and syncDue ~= nil then
					if syncDue then
						local gap = hs.plan - workspace:GetServerTimeNow()
						if gap > 0 and gap < 0.006 then
							local stop = os.clock() + gap
							repeat until os.clock() >= stop
						end
						pcall(attemptFire)
					end
				else
					hs.on = false
					if (nowSrv - kaLastSrv) >= target and (fury or kaPeriod > 0.16 or nowSrv - kaPrevSend >= kaPeriod * 2) then
						pcall(attemptFire)
					end
				end
			end
		end)
	end

	local function stopKillauraFireLoop()
		if killauraFireLoop then
			pcall(task.cancel, killauraFireLoop)
			killauraFireLoop = nil
		end
		_graceTarget = nil
		_graceUntil = 0
		_fastAcqTime = 0
		_fastAcqRes = nil
		gatherCache = nil
		table.clear(weaponCache)
	end

	Killaura = vape.Categories.Blatant:CreateModule({
		Name = 'Killaura',
		Function = function(callback)
			if callback then
				if inputService.TouchEnabled then
					pcall(function()
						originalMobileVisible = lplr.PlayerGui.MobileUI['2'].Visible
					end)
				end
				if not (LegitAura and LegitAura.Enabled) then resetSwordCooldown() end
				lastTargetTime = 0
				gatherCache = nil
				startKillauraFireLoop()
				resetFast()
				local myGen = fast.gen
				if inputService.TouchEnabled then
					pcall(function()
						lplr.PlayerGui.MobileUI['2'].Visible = Limit.Enabled
					end)
				end
				setSwingBuffer(not (LegitAura and LegitAura.Enabled))
				store.kaSwingOnly = LegitAura and LegitAura.Enabled or false
				local cachedSwordType
				repeat
					if AttackCheck and AttackCheck.Enabled then
						local stunTime = lplr.Character and lplr.Character:GetAttribute('StunnedUntilTime')
						if (stunTime and stunTime > workspace:GetServerTimeNow()) or kitBlocked() then
							setAttacking(false)
							store.KillauraTarget = nil
							_graceUntil = 0
							task.wait(0.3)
							continue
						end
					end
					local blade, info = getAttackData()
					if not blade then
						if Attacking then
							setAttacking(false)
							store.KillauraTarget = nil
						end
						task.wait(0.05)
						continue
					end
					local marked = {}
					if entitylib.isAlive then
						local swordName = blade.tool.Name
						if swordName ~= cachedSwordType then
							cachedSwordType = swordName
							if not (LegitAura and LegitAura.Enabled) then resetSwordCooldown() end
							AnimDelay = 0
						end
						local swingPlrs, attackPlrs = gatherTargets()
						local hasTargets = false
						local chosen = nil
						for _, v in preferAngle(swingPlrs) do
							hasTargets = true
							table.insert(marked, v)
						end
						for _, v in preferAngle(attackPlrs) do
							hasTargets = true
							chosen = chosen or v
							if not table.find(marked, v) then
								table.insert(marked, v)
							end
						end
						if hasTargets then
							lastTargetTime = tick()
						elseif Attacking then
							setAttacking(false)
							store.KillauraTarget = nil
						end
						if hasTargets then
							if chosen then
								if not Attacking then setAttacking(true) end
								store.KillauraTarget = chosen
								store.kaTargetAt = tick()
								targetinfo.Targets[chosen] = tick() + 1
								if FastHits.Enabled then
									pcall(fireFast, chosen)
								end
							end
							swingVisual(info, blade.tool)
						end
					end
					if not Attacking and shouldContinueSwinging() then
						setAttacking(true)
						swingVisual(info)
					end
					if FaceTarget.Enabled and marked[1] then
						local look = marked[1].RootPart.Position * Vector3.new(1, 0, 1)
						local myRoot = entitylib.character.RootPart
						myRoot.CFrame = CFrame.lookAt(myRoot.Position, Vector3.new(look.X, myRoot.Position.Y + 0.001, look.Z))
					end
					runService.Heartbeat:Wait()
				until not Killaura.Enabled or fast.gen ~= myGen
			else
				stopKillauraFireLoop()
				resetFast()
				setSwingBuffer(false)
				store.kaSwingOnly = false
				lastTargetTime = 0
				store.KillauraTarget = nil
				if inputService.TouchEnabled then
					pcall(function()
						lplr.PlayerGui.MobileUI['2'].Visible = originalMobileVisible
					end)
				end
				setAttacking(false)
			end
		end,
		Tooltip = 'hits ppl around u without aimin at em'
	})
	Targets = Killaura:CreateTargets({
		Players = true,
		NPCs = true,
		Walls = true
	})
	local modes = {'Cursor', 'Damage', 'Distance'}
	for name in sortmethods do
		if not table.find(modes, name) then
			table.insert(modes, name)
		end
	end
	SwingRange = Killaura:CreateSlider({
		Name = 'swing range',
		Min = 1,
		Max = 24,
		Default = 24,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	Killaura.ExtraText = function()
		local range = AttackRange and AttackRange.Value or 0
		local target = store.KillauraTarget
		local root = entitylib.isAlive and entitylib.character and entitylib.character.RootPart
		if root and target and target.RootPart then
			local distance = (target.RootPart.Position - root.Position).Magnitude
			return string.format('%d  %d studs', math.floor(range + 0.5), math.floor(distance + 0.5))
		end
		return tostring(range)
	end
	AttackRange = Killaura:CreateSlider({
		Name = 'attack range',
		Min = 1,
		Max = 22,
		Default = 14,
		Function = function()
			pcall(function() vape:UpdateTextGUI() end)
		end,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	AngleSlider = Killaura:CreateSlider({
		Name = 'max angle',
		Min = 1,
		Max = 360,
		Default = 125,
		Tooltip = 'only hits ppl inside this angle, 360 hits everyone around u'
	})
	Sort = Killaura:CreateDropdown({
		Name = 'target mode',
		List = modes
	})
	TargetFirst = Killaura:CreateDropdown({
		Name = 'target first',
		List = {'sort method', 'players first', 'npcs first'},
		Tooltip = 'players first hits players before npcs even if a guard is closer\nnpcs first does the opposite\nsort method just uses target mode'
	})
	HitTiming = Killaura:CreateDropdown({
		Name = 'hit timing',
		List = {'49.55', '50'}
	})
	CustomHitReg = Killaura:CreateToggle({
		Name = 'custom hitreg',
		Tooltip = 'pick how many hits u get every 10s. the server caps it around 33 so 34 and 35 act like max. off or 36 = normal hitreg',
		Function = function(callback)
			if CustomHits then
				CustomHits.Object.Visible = callback
			end
		end
	})
	CustomHits = Killaura:CreateSlider({
		Name = 'hits per 10s',
		Min = 1,
		Max = 36,
		Default = 36,
		Darker = true,
		Visible = false
	})
	MouseOnly = Killaura:CreateToggle({
		Name = 'need mouse down',
		Tooltip = 'only hits while u holdin click'
	})
	Swing = Killaura:CreateToggle({
		Name = 'no swing',
		Tooltip = 'hides ur sword swing'
	})
	GUI = Killaura:CreateToggle({
		Name = 'gui check',
		Default = true,
		Tooltip = 'wont hit while a menu is open'
	})
	FaceTarget = Killaura:CreateToggle({
		Name = 'face target',
		Tooltip = 'turns ur body to who ur hittin'
	})
	Limit = Killaura:CreateToggle({
		Name = 'limit to items',
		Default = true,
		Function = function(callback)
			if inputService.TouchEnabled and Killaura.Enabled then
				pcall(function()
					lplr.PlayerGui.MobileUI['2'].Visible = callback
				end)
			end
		end,
		Tooltip = 'only hits when ur holdin ur sword'
	})
	LegitAura = Killaura:CreateToggle({
		Name = 'swing only',
		Default = true,
		Tooltip = 'only hits when u swing it urself',
		Function = function(enabled)
			kaLastSwing = bedwars.SwordController and bedwars.SwordController.lastSwing or 0
			kaLastAutoSwing = store.kaAutoSwingSerial or 0
			store.kaSwingOnly = Killaura.Enabled and enabled or false
			if Killaura.Enabled then setSwingBuffer(not enabled) end
		end
	})
	ContinueSwinging = Killaura:CreateToggle({
		Name = 'continue swinging',
		Default = true,
		Tooltip = 'keeps swingin for a lil after they leave ur range',
		Function = function(callback)
			if ContinueSwingTime then
				ContinueSwingTime.Object.Visible = callback
			end
		end
	})
	ContinueSwingTime = Killaura:CreateSlider({
		Name = 'swing duration',
		Min = 1,
		Max = 3,
		Default = 1,
		Suffix = 's',
		Darker = true,
		Visible = true
	})
	local abilityWatch = {
		{name = 'rebellion_shield', key = 'silasAbilityTime'},
		{name = 'BLOCK_STOMP', key = 'terraStompTime'},
		{name = 'BLOCK_KICK', key = 'terraKickTime'}
	}
	task.spawn(function()
		while vape.Loaded do
			task.wait(0.05)
			local watching = Killaura.Enabled and AttackCheck and AttackCheck.Enabled
			for _, w in abilityWatch do
				if not watching then
					w.was, w.since = false, 0
				elseif bedwars.AbilityController then
					local ok, avail = pcall(bedwars.AbilityController.canUseAbility, bedwars.AbilityController, w.name)
					if ok then
						avail = avail == true
						if avail and not w.was then
							w.since = tick()
						end
						if w.was and not avail and w.since > 0 and tick() - w.since > 1 then
							store[w.key] = tick()
						end
						w.was = avail
					end
				end
			end
		end
	end)
	AttackCheck = Killaura:CreateToggle({
		Name = 'attack check',
		Tooltip = 'stops ka when ur kit shouldnt be attacking',
		Default = true
	})
	ChatCheck = Killaura:CreateToggle({
		Name = 'chat check',
		Tooltip = 'wont hit while ur typin in chat'
	})
	local fastOptions = {}
	local function showFast()
		local on = FastHits.Enabled
		for _, option in fastOptions do
			option.Object.Visible = on
		end
		ChargeRate.Object.Visible = on and AutoCharge.Enabled
	end
	FastHits = Killaura:CreateToggle({
		Name = 'fast hits',
		Tooltip = 'shoots ur projectiles at who ur hittin',
		Function = function()
			fast.listAt = 0
			if #fastOptions > 0 then showFast() end
		end
	})
	LegitSwitch = Killaura:CreateToggle({
		Name = 'legit switch',
		Darker = true,
		Visible = false
	})
	Arrows = Killaura:CreateToggle({
		Name = 'arrows',
		Default = true,
		Darker = true,
		Visible = false,
		Tooltip = 'bows and crossbows, uses the strongest one ready',
		Function = function() fast.listAt = 0 end
	})
	Gloops = Killaura:CreateToggle({
		Name = 'gloops',
		Darker = true,
		Visible = false,
		Tooltip = 'throws gloop first till they are glooped, ur gloop or a teammates, then leaves them alone',
		Function = function() fast.listAt = 0 end
	})
	Fireballs = Killaura:CreateToggle({
		Name = 'fireballs',
		Darker = true,
		Visible = false,
		Tooltip = 'throws a fireball last in the trip, goes again when the game cooldown is done',
		Function = function() fast.listAt = 0 end
	})
	AutoCharge = Killaura:CreateToggle({
		Name = 'auto charge',
		Default = true,
		Darker = true,
		Visible = false,
		Tooltip = 'charges the shot like a real draw',
		Function = function()
			if #fastOptions > 0 then showFast() end
		end
	})
	ChargeRate = Killaura:CreateSlider({
		Name = 'charge rate',
		Suffix = '%',
		Min = 0,
		Max = 100,
		Default = 100,
		Darker = true,
		Visible = false
	})
	fastOptions = {LegitSwitch, Arrows, Gloops, Fireballs, AutoCharge}
	task.defer(showFast)
end)

run(function()
	local Speed
	local Mode
	local Value
	local WallCheck
	local AutoJump
	local AlwaysJump
	local savedImpulseTime
	local rayCheck = cloneRaycast()
	rayCheck.RespectCanCollide = true
	rayCheck.FilterDescendantsInstances = {lplr.Character, gameCamera}
	
	Speed = vape.Categories.Blatant:CreateModule({
		Name = 'Speed',
		Function = function(callback)
			frictionTable.Speed = callback or nil
			updateVelocity()
			pcall(function()
				debug.setconstant(bedwars.WindWalkerController.updateSpeed, 7, callback and 'constantSpeedMultiplier' or 'moveSpeedMultiplier')
			end)
	
			if callback then
				if savedImpulseTime == nil then
					savedImpulseTime = bedwars.StatefulEntityKnockbackController.lastImpulseTime
				end
				Speed:Clean(function()
					pcall(function()
						bedwars.StatefulEntityKnockbackController.lastImpulseTime = (savedImpulseTime ~= nil and savedImpulseTime ~= math.huge) and savedImpulseTime or time()
					end)
					savedImpulseTime = nil
					pcall(function()
						if entitylib.isAlive then
							local root = entitylib.character.RootPart
							root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
						end
					end)
					pcall(function()
						bedwars.SprintController:setSpeed(bedwars.SprintController:isSprinting() and 20 or 14)
					end)
				end)
				Speed:Clean(runService.PreSimulation:Connect(function(dt)
					if not Speed.Enabled then return end
					bedwars.StatefulEntityKnockbackController.lastImpulseTime = math.huge
					if entitylib.isAlive then
						if not (vape.Modules.Fly and vape.Modules.Fly.Enabled) and not (vape.Modules.LongJump and vape.Modules.LongJump.Enabled) then
							bedwars.SprintController:setSpeed(Mode.Value == 'CFrame' and 20 or Value.Value)
							if Mode.Value == 'CFrame' then
								local state = entitylib.character.Humanoid:GetState()
								if state == Enum.HumanoidStateType.Climbing then return end
			
								local root, velo = entitylib.character.RootPart, getSpeed()
								local moveDirection = entitylib.character.Humanoid.MoveDirection
								local destination = (moveDirection * math.max(Value.Value - velo, 0) * dt)
			
								if WallCheck.Enabled then
									rayCheck.CollisionGroup = root.CollisionGroup
									local ray = workspace:Raycast(root.Position, destination, rayCheck)
									if ray then
										destination = ((ray.Position + ray.Normal) - root.Position)
									end
								end
			
								root.CFrame += destination
								root.AssemblyLinearVelocity = (moveDirection * velo) + Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
								if AutoJump.Enabled and (state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.Landed) and moveDirection ~= Vector3.zero and (Attacking or AlwaysJump.Enabled) then
									entitylib.character.Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
								end
							end
						end
					end
				end))
			else
				pcall(function()
					bedwars.StatefulEntityKnockbackController.lastImpulseTime = (savedImpulseTime ~= nil and savedImpulseTime ~= math.huge) and savedImpulseTime or time()
				end)
				savedImpulseTime = nil
				pcall(function()
					if entitylib.isAlive then
						local root = entitylib.character.RootPart
						root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
					end
				end)
				pcall(function()
					bedwars.SprintController:setSpeed(bedwars.SprintController:isSprinting() and 20 or 14)
				end)
			end
		end,
		ExtraText = function()
			return 'Heatseeker'
		end,
		Tooltip = 'increases your movement with various methods.'
	})
	Mode = Speed:CreateDropdown({
		Name = 'Method',
		List = {'Bedwars', 'CFrame'},
		Default = 'CFrame'
	})
	Value = Speed:CreateSlider({
		Name = 'Speed',
		Min = 1,
		Max = 23,
		Default = 23,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	WallCheck = Speed:CreateToggle({
		Name = 'Wall Check',
		Default = true
	})
	AutoJump = Speed:CreateToggle({
		Name = 'AutoJump',
		Function = function(callback)
			AlwaysJump.Object.Visible = callback
		end
	})
	AlwaysJump = Speed:CreateToggle({
		Name = 'Always Jump',
		Visible = false,
		Darker = true
	})
end)

run(function()
	local FastPlace
	local CPS
	local constants = bedwars.SharedConstants
	local defaultCPS = tonumber(constants and constants.BLOCK_PLACE_CPS) or 12
	bedwars.DefaultPlaceCPS = defaultCPS

	FastPlace = vape.Categories.Blatant:CreateModule({
		Name = 'FastPlace',
		Function = function(enabled)
			if constants then
				constants.BLOCK_PLACE_CPS = enabled and CPS.Value or defaultCPS
			end
		end,
		Tooltip = 'changes block placement speed'
	})

	CPS = FastPlace:CreateSlider({
		Name = 'Cps',
		Min = 1,
		Max = 25,
		Default = 13,
		Function = function(value)
			if FastPlace.Enabled and constants then
				constants.BLOCK_PLACE_CPS = value
			end
		end
	})

	FastPlace:CreateButton({
		Name = 'Reset to bedwars cps',
		Function = function()
			CPS:SetValue(math.clamp(defaultCPS, 1, 100))
		end
	})

	vape:Clean(function()
		if constants then
			constants.BLOCK_PLACE_CPS = defaultCPS
		end
	end)
end)

run(function()
	local BedESP
	local Reference = {}
	local Folder = Instance.new('Folder')
	Folder.Parent = vape.gui
	
	local function Added(bed)
		if not BedESP.Enabled then return end
		local BedFolder = Instance.new('Folder')
		BedFolder.Parent = Folder
		Reference[bed] = BedFolder
		local parts = bed:GetChildren()
		table.sort(parts, function(a, b)
			return a.Name > b.Name
		end)
	
		for _, part in parts do
			if part:IsA('BasePart') and part.Name ~= 'Blanket' then
				local handle = Instance.new('BoxHandleAdornment')
				handle.Size = part.Size + Vector3.new(.01, .01, .01)
				handle.AlwaysOnTop = true
				handle.ZIndex = 2
				handle.Visible = true
				handle.Adornee = part
				handle.Color3 = part.Color
				if part.Name == 'Legs' then
					handle.Color3 = Color3.fromRGB(167, 112, 64)
					handle.Size = part.Size + Vector3.new(.01, -1, .01)
					handle.CFrame = CFrame.new(0, -0.4, 0)
					handle.ZIndex = 0
				end
				handle.Parent = BedFolder
			end
		end
	
		table.clear(parts)
	end
	
	BedESP = vape.Categories.Render:CreateModule({
		Name = 'BedESP',
		Function = function(callback)
			if callback then
				BedESP:Clean(collectionService:GetInstanceAddedSignal('bed'):Connect(function(bed)
					task.delay(0.2, Added, bed)
				end))
				BedESP:Clean(collectionService:GetInstanceRemovedSignal('bed'):Connect(function(bed)
					if Reference[bed] then
						Reference[bed]:Destroy()
						Reference[bed] = nil
					end
				end))
				for _, bed in collectionService:GetTagged('bed') do
					Added(bed)
				end
			else
				Folder:ClearAllChildren()
				table.clear(Reference)
			end
		end,
		Tooltip = 'render beds through walls'
	})
end)

run(function()
	local LootESP
	local IronToggle
	local DiamondToggle
	local EmeraldToggle
	local GeneratorToggle
	local ScaleToggle
	local ScaleSlider
	local Reference = {}
	local Folder = Instance.new('Folder')
	Folder.Parent = vape.gui	
	local CollectionService = collectionService
	
	local lootTypes = {
		iron = {
			keywords = {'iron'},
			color = Color3.fromRGB(200, 200, 200),
			icon = 'iron',
			displayName = 'IRON'
		},
		diamond = {
			keywords = {'diamond'},
			color = Color3.fromRGB(85, 200, 255),
			icon = 'diamond',
			displayName = 'DIAMOND'
		},
		emerald = {
			keywords = {'emerald'},
			color = Color3.fromRGB(0, 255, 100),
			icon = 'emerald',
			displayName = 'EMERALD'
		}
	}
	
	local function getLootType(itemName)
		local nameLower = itemName:lower()
		for lootType, config in pairs(lootTypes) do
			for _, keyword in ipairs(config.keywords) do
				if nameLower:find(keyword, 1, true) then 
					return lootType, config
				end
			end
		end
		return nil
	end
	
	local function isLootEnabled(lootType)
		if lootType == 'iron' then
			return IronToggle.Enabled
		elseif lootType == 'diamond' then
			return DiamondToggle.Enabled
		elseif lootType == 'emerald' then
			return EmeraldToggle.Enabled
		end
		return false
	end
	
	local function readDropAttr(handle, attr)
		if not handle then return nil end
		local val = handle:GetAttribute(attr)
		if val == nil and handle.Parent then
			val = handle.Parent:GetAttribute(attr)
		end
		return val
	end
	
	local function isGeneratorDrop(handle)
		return readDropAttr(handle, 'OreGenDrop') == true
	end
	
	local function getDropAmount(handle)
		local amt = readDropAttr(handle, 'Amount')
		if type(amt) ~= 'number' then return 1 end
		return amt
	end
	
	local function getProperIcon(lootType)
		local icon = bedwars.getIcon({itemType = lootType}, true)
		
		if not icon or icon == "" then
			return nil
		end
		
		return icon
	end
	
	local function Added(lootHandle, lootType, config)
		if not isLootEnabled(lootType) then return end
		if Reference[lootHandle] then return end 
		local dropRoot = lootHandle.Parent
		if dropRoot and dropRoot:GetAttribute('AeroBanked') then return end
		if dropRoot then
			local bankedConn
			bankedConn = dropRoot:GetAttributeChangedSignal('AeroBanked'):Connect(function()
				if dropRoot:GetAttribute('AeroBanked') and Reference[lootHandle] then
					Reference[lootHandle]:Destroy()
					Reference[lootHandle] = nil
				end
				bankedConn:Disconnect()
			end)
		end 
		if isGeneratorDrop(lootHandle) and not (GeneratorToggle and GeneratorToggle.Enabled) then return end 
		
		local billboard = Instance.new('BillboardGui')
		billboard.Parent = Folder
		billboard.Name = lootType
		billboard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
		local ls = (ScaleToggle and ScaleToggle.Enabled and ScaleSlider) and ScaleSlider.Value or 1
		billboard.Size = UDim2.fromOffset(40 * ls, 40 * ls)
		billboard.AlwaysOnTop = true
		billboard.ClipsDescendants = false
		billboard.Adornee = lootHandle
		
		local blur = addBlur(billboard)
		blur.Visible = true 
		
		local iconImage = getProperIcon(config.icon)
		
		if iconImage then
			local image = Instance.new('ImageLabel')
			image.Size = UDim2.fromOffset(40, 40)
			image.Position = UDim2.fromScale(0.5, 0.5)
			image.AnchorPoint = Vector2.new(0.5, 0.5)
			image.BackgroundColor3 = Color3.new(0, 0, 0) 
			image.BackgroundTransparency = 0.3 
			image.BorderSizePixel = 0
			image.Image = iconImage
			image.Parent = billboard
			
			local uicorner = Instance.new('UICorner')
			uicorner.CornerRadius = UDim.new(0, 4)
			uicorner.Parent = image
			
			local amt = Instance.new('TextLabel')
			amt.Name = 'Amt'
			amt.AnchorPoint = Vector2.new(1, 1)
			amt.Position = UDim2.new(1, -1, 1, -1)
			amt.Size = UDim2.fromOffset(40, 14)
			amt.BackgroundTransparency = 1
			amt.Text = tostring(getDropAmount(lootHandle))
			amt.TextColor3 = Color3.fromRGB(255, 255, 255)
			amt.TextStrokeTransparency = 0.4
			amt.TextSize = 13
			amt.Font = Enum.Font.GothamBold
			amt.TextXAlignment = Enum.TextXAlignment.Right
			amt.TextYAlignment = Enum.TextYAlignment.Bottom
			amt.Parent = image
		else
			local frame = Instance.new('Frame')
			frame.Size = UDim2.fromOffset(40, 40)
			frame.Position = UDim2.fromScale(0.5, 0.5)
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			frame.BackgroundColor3 = Color3.new(0, 0, 0) 
			frame.BackgroundTransparency = 0.3 
			frame.BorderSizePixel = 0
			frame.Parent = billboard
			
			local uicorner = Instance.new('UICorner')
			uicorner.CornerRadius = UDim.new(0, 4)
			uicorner.Parent = frame
			
			local textLabel = Instance.new('TextLabel')
			textLabel.Size = UDim2.fromScale(1, 1)
			textLabel.Position = UDim2.fromScale(0.5, 0.5)
			textLabel.AnchorPoint = Vector2.new(0.5, 0.5)
			textLabel.BackgroundTransparency = 1
			textLabel.Text = config.displayName
			textLabel.TextColor3 = config.color
			textLabel.TextScaled = true
			textLabel.Font = Enum.Font.GothamBold
			textLabel.TextStrokeTransparency = 0.5
			textLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
			textLabel.Parent = frame
			
			local amt = Instance.new('TextLabel')
			amt.Name = 'Amt'
			amt.AnchorPoint = Vector2.new(1, 1)
			amt.Position = UDim2.new(1, -1, 1, -1)
			amt.Size = UDim2.fromOffset(40, 14)
			amt.BackgroundTransparency = 1
			amt.Text = tostring(getDropAmount(lootHandle))
			amt.TextColor3 = Color3.fromRGB(255, 255, 255)
			amt.TextStrokeTransparency = 0.4
			amt.TextSize = 13
			amt.Font = Enum.Font.GothamBold
			amt.TextXAlignment = Enum.TextXAlignment.Right
			amt.TextYAlignment = Enum.TextYAlignment.Bottom
			amt.Parent = frame
		end
		
		local content = billboard:FindFirstChild('ImageLabel') or billboard:FindFirstChild('Frame')
		if content then
			local sc = Instance.new('UIScale')
			sc.Name = 'LootScale'
			sc.Scale = ls
			sc.Parent = content
		end

		local amtLabel = billboard:FindFirstChild('Amt', true)
		if amtLabel then
			local src = lootHandle:GetAttribute('Amount') ~= nil and lootHandle or lootHandle.Parent
			if src then
				local conn = src:GetAttributeChangedSignal('Amount'):Connect(function()
					if amtLabel.Parent then
						amtLabel.Text = tostring(getDropAmount(lootHandle))
					end
				end)
				billboard.AncestryChanged:Connect(function()
					if not billboard.Parent then conn:Disconnect() end
				end)
			end
		end
		
		Reference[lootHandle] = billboard
	end
	
	local function Removed(lootHandle)
		if Reference[lootHandle] then
			Reference[lootHandle]:Destroy()
			Reference[lootHandle] = nil
		end
	end
	
	local function findExistingLoot()
		local tagged = CollectionService:GetTagged('ItemDrop')
		for _, drop in ipairs(tagged) do
			local handle = drop:FindFirstChild('Handle')
			if handle then
				local lootType, config = getLootType(drop.Name)
				if lootType and isLootEnabled(lootType) then
					if not Reference[handle] then
						Added(handle, lootType, config)
					end
				end
			end
		end
	end
	
	local function refreshLootType(lootType)
		if not LootESP.Enabled then return end
		
		local enabled = isLootEnabled(lootType)
		
		if not (GeneratorToggle and GeneratorToggle.Enabled) then
			for handle, billboard in pairs(Reference) do
				if isGeneratorDrop(handle) then
					billboard:Destroy()
					Reference[handle] = nil
				end
			end
		end
		
		if not enabled then
			for handle, billboard in pairs(Reference) do
				if billboard.Name == lootType then
					billboard:Destroy()
					Reference[handle] = nil
				end
			end
		else
			local tagged = CollectionService:GetTagged('ItemDrop')
			for _, drop in ipairs(tagged) do
				local handle = drop:FindFirstChild('Handle')
				if handle then
					local dropLootType, config = getLootType(drop.Name)
					if dropLootType == lootType and not Reference[handle] then
						Added(handle, lootType, config)
					end
				end
			end
		end
	end
	
	LootESP = vape.Categories.Render:CreateModule({
		Name = 'LootESP',
		Function = function(callback)
			if callback then
				findExistingLoot()
				
				LootESP:Clean(CollectionService:GetInstanceAddedSignal('ItemDrop'):Connect(function(drop)
					if not LootESP.Enabled then return end
					
					task.defer(function()
						local handle = drop:FindFirstChild('Handle')
						if not handle then return end
						
						local lootType, config = getLootType(drop.Name)
						if lootType and isLootEnabled(lootType) then
							Added(handle, lootType, config)
						end
					end)
				end))
				
				LootESP:Clean(CollectionService:GetInstanceRemovedSignal('ItemDrop'):Connect(function(drop)
					local handle = drop:FindFirstChild('Handle')
					if handle then
						Removed(handle)
					end
				end))
				
			else
				for handle, billboard in pairs(Reference) do
					billboard:Destroy()
				end
				table.clear(Reference)
			end
		end,
		Tooltip = 'esp for loot (iron, emerald, diamonds)'
	})
	
	IronToggle = LootESP:CreateToggle({
		Name = 'Iron',
		Function = function(callback)
			refreshLootType('iron')
		end,
		Default = true
	})
	
	DiamondToggle = LootESP:CreateToggle({
		Name = 'Diamond',
		Function = function(callback)
			refreshLootType('diamond')
		end,
		Default = true
	})
	
	EmeraldToggle = LootESP:CreateToggle({
		Name = 'Emerald',
		Function = function(callback)
			refreshLootType('emerald')
		end,
		Default = true
	})
	
	GeneratorToggle = LootESP:CreateToggle({
		Name = 'Generators',
		Function = function(callback)
			if not LootESP.Enabled then return end
			refreshLootType('iron')
			refreshLootType('diamond')
			refreshLootType('emerald')
		end,
		Tooltip = 'off = loot sittin on a gen gets hidden, only shows stuff ppl dropped. flip it on if u wanna see gen loot too gng'
	})

	local function applyLootScale()
		local val = (ScaleToggle and ScaleToggle.Enabled and ScaleSlider) and ScaleSlider.Value or 1
		for _, billboard in pairs(Reference) do
			billboard.Size = UDim2.fromOffset(40 * val, 40 * val)
			local sc = billboard:FindFirstChild('LootScale', true)
			if sc then sc.Scale = val end
		end
	end

	ScaleToggle = LootESP:CreateToggle({
		Name = 'Custom Scale',
		Function = function(callback)
			if ScaleSlider then ScaleSlider.Object.Visible = callback end
			applyLootScale()
		end,
		Tooltip = 'turn on to pick ur own size for the loot icons'
	})

	ScaleSlider = LootESP:CreateSlider({
		Name = 'Scale',
		Min = 0.5,
		Max = 3,
		Default = 1,
		Decimal = 10,
		Darker = true,
		Visible = false,
		Function = function()
			applyLootScale()
		end,
		Tooltip = 'makes the loot icons bigger or smaller gng'
	})
end)

run(function()
	local StorageESP
	local List
	local Background
	local Color = {}
	local Reference = {}
	local ChestContents = {} 
	local Folder = Instance.new('Folder')
	Folder.Parent = vape.gui
	
	local function getEnabledItemsSet()
		local set = {}
		for _, v in ipairs(List.ListEnabled) do
			set[v] = true
		end
		return set
	end
	
	local function nearStorageItem(item, enabledSet)
		for itemName in pairs(enabledSet) do
			if item:find(itemName, 1, true) then return itemName end
		end
		return nil
	end
	
	local function refreshAdornee(billboard)
		local chestPart = billboard.Adornee
		local folderValue = chestPart and chestPart:FindFirstChild('ChestFolderValue')
		local chest = folderValue and folderValue.Value or nil

		if not chest then
			ChestContents[chestPart] = nil
			billboard.Enabled = false
			return
		end

		local chestitems = chest:GetChildren()
		local enabledSet = getEnabledItemsSet()
		local listIsEmpty = next(enabledSet) == nil

		local matchedItems = {}
		local amounts = {}
		for _, item in ipairs(chestitems) do
			if item:IsA('Accessory') then
				if listIsEmpty or enabledSet[item.Name] or nearStorageItem(item.Name, enabledSet) then
					if amounts[item.Name] == nil then
						amounts[item.Name] = 0
						table.insert(matchedItems, item.Name)
					end
					amounts[item.Name] = amounts[item.Name] + (item:GetAttribute('Amount') or 1)
				end
			end
		end

		local count = #matchedItems
		if count == 0 then
			billboard.Enabled = false
			return
		end

		local signatureParts = {}
		for _, itemName in ipairs(matchedItems) do
			table.insert(signatureParts, itemName .. '=' .. tostring(amounts[itemName]))
		end
		local signature = table.concat(signatureParts, '\0')
		local previous = ChestContents[chestPart]
		billboard.Enabled = true
		if previous and previous.chest == chest and previous.signature == signature then return end
		ChestContents[chestPart] = {chest = chest, signature = signature}
		for _, obj in ipairs(billboard:GetChildren()) do
			if obj:IsA('ImageLabel') and obj.Name == 'Icon' then
				obj:Destroy()
			end
		end
		local iconSize = 36
		local padding = 2
		local totalWidth = count * iconSize + (count - 1) * padding
		billboard.Size = UDim2.fromOffset(totalWidth, iconSize)

		for i, itemName in ipairs(matchedItems) do
			local icon = Instance.new('ImageLabel')
			icon.Name = 'Icon'
			icon.Size = UDim2.fromOffset(iconSize, iconSize)
			icon.Position = UDim2.fromOffset((i - 1) * (iconSize + padding), 0)
			icon.AnchorPoint = Vector2.new(0, 0)
			icon.BackgroundColor3 = Color3.new(0, 0, 0)
			icon.BackgroundTransparency = 0.3
			icon.BorderSizePixel = 0
			icon.Image = bedwars.getIcon({itemType = itemName}, true)
			icon.Parent = billboard

			local uicorner = Instance.new('UICorner')
			uicorner.CornerRadius = UDim.new(0, 4)
			uicorner.Parent = icon

			local amt = Instance.new('TextLabel')
			amt.Name = 'Amt'
			amt.AnchorPoint = Vector2.new(1, 1)
			amt.Position = UDim2.new(1, -1, 1, -1)
			amt.Size = UDim2.fromOffset(iconSize, 14)
			amt.BackgroundTransparency = 1
			amt.Text = tostring(amounts[itemName] or 0)
			amt.TextColor3 = Color3.fromRGB(255, 255, 255)
			amt.TextStrokeTransparency = 0.4
			amt.TextSize = 13
			amt.Font = Enum.Font.GothamBold
			amt.TextXAlignment = Enum.TextXAlignment.Right
			amt.TextYAlignment = Enum.TextYAlignment.Bottom
			amt.Parent = icon
		end
	end
	
	local function Added(v)
		if Reference[v] then return end

		local billboard = Instance.new('BillboardGui')
		billboard.Parent = Folder
		billboard.Name = 'chest'
		billboard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
		billboard.Size = UDim2.fromOffset(36, 36)
		billboard.AlwaysOnTop = true
		billboard.ClipsDescendants = false
		billboard.Adornee = v
		billboard.Enabled = false

		local blur = addBlur(billboard)

		Reference[v] = billboard

		refreshAdornee(billboard)

		task.defer(function()
			local folderValue = v:FindFirstChild('ChestFolderValue')
			local chest = folderValue and folderValue.Value or nil
			if chest and Reference[v] then
				local conn1 = chest.ChildAdded:Connect(function()
					if Reference[v] then refreshAdornee(Reference[v]) end
				end)
				local conn2 = chest.ChildRemoved:Connect(function()
					if Reference[v] then refreshAdornee(Reference[v]) end
				end)
				billboard.AncestryChanged:Connect(function()
					conn1:Disconnect()
					conn2:Disconnect()
				end)
			end
		end)
	end
	
	local function Removed(v)
		if Reference[v] then
			Reference[v]:Destroy()
			Reference[v] = nil
			ChestContents[v] = nil
		end
	end
	
	StorageESP = vape.Categories.Render:CreateModule({
		Name = 'StorageESP',
		Function = function(callback)
			local aeroAlive = newRun(StorageESP)
			if callback then
				local tagged = collectionService:GetTagged('chest')
				for _, v in ipairs(tagged) do
					Added(v)
				end
				
				StorageESP:Clean(collectionService:GetInstanceAddedSignal('chest'):Connect(Added))
				StorageESP:Clean(collectionService:GetInstanceRemovedSignal('chest'):Connect(Removed))
				cleanThread(StorageESP, task.spawn(function()
					while aeroAlive() do
						task.wait(0.5)
						if not StorageESP.Enabled then break end
						for chest, billboard in pairs(Reference) do
							if not chest or not chest.Parent then
								Removed(chest)
							else
								refreshAdornee(billboard)
							end
						end
					end
				end))
			else
				for chest in pairs(Reference) do
					Removed(chest)
				end
			end
		end,
		Tooltip = 'shows what items are in a chest'
	})
	
	List = StorageESP:CreateTextList({
		Name = 'Item',
		Function = function()
			table.clear(ChestContents)
			for _, v in pairs(Reference) do
				refreshAdornee(v)
			end
		end
	})
	
	Background = StorageESP:CreateToggle({
		Name = 'Background',
		Function = function(callback)
			if Color.Object then Color.Object.Visible = callback end
			for _, v in pairs(Reference) do
				local icon = v:FindFirstChild('Icon')
				if icon then
					icon.BackgroundTransparency = callback and 0.3 or 1
				end
			end
		end,
		Default = true
	})
	
    Color = StorageESP:CreateColorSlider({
        Name = 'Background Color',
        DefaultValue = 0,
        DefaultOpacity = 0.5,
        Function = function(hue, sat, val, opacity)
            for _, v in pairs(Reference) do
                v.Frame.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
                v.Frame.BackgroundTransparency = 1 - opacity
            end
        end,
        Darker = true
    })

    task.defer(function()
        if Color and Color.Object then
            Color.Object.Visible = Background.Enabled  
        end
    end)
end)

run(function()
	local TrapESP
	local Background = {}
	local Color = {}
	local Snap, Venom, Explosive, Landmine, Tesla, Gloop
	local Reference = {}
	local Watch = {}
	local Folder = Instance.new('Folder')
	Folder.Parent = vape.gui

	local Tags = {
		'snap_trap',
		'trapper_trap',
		'invisible-landmine',
		'invisible_landmine',
		'tesla-trap',
		'tesla_trap',
		'glue_trap',
		'GlueTrap'
	}

	local function getToggle(kind)
		return kind == 'snap' and Snap
			or kind == 'venom' and Venom
			or kind == 'explosive' and Explosive
			or kind == 'landmine' and Landmine
			or kind == 'tesla' and Tesla
			or kind == 'gloop' and Gloop
	end

	local function getTrap(v, tag)
		if tag == 'trapper_trap' then
			local trapType = tostring(
				v:GetAttribute('trapType')
				or v:GetAttribute('TrapType')
				or v:GetAttribute('Type')
				or ''
			):lower()

			if trapType:find('venom', 1, true)
				or v.Name:lower():find('venom', 1, true)
				or v:FindFirstChild('venom_trap', true) then
				return 'venom', 'venom_trap'
			end

			if trapType:find('explosive', 1, true)
				or v.Name:lower():find('explosive', 1, true)
				or v:FindFirstChild('explosive_trap', true) then
				return 'explosive', 'explosive_trap'
			end

			if trapType:find('snap', 1, true)
				or v.Name:lower():find('snap', 1, true)
				or v:FindFirstChild('snap_trap', true) then
				return 'snap', 'snap_trap'
			end

			return
		elseif tag == 'snap_trap' then
			return 'snap', 'snap_trap'
		elseif tag == 'invisible-landmine' or tag == 'invisible_landmine' then
			return 'landmine', 'invisible_landmine'
		elseif tag == 'tesla-trap' or tag == 'tesla_trap' then
			return 'tesla', 'tesla_trap'
		elseif tag == 'glue_trap' or tag == 'GlueTrap' or v.Name == 'GlueTrap' then
			return 'gloop', 'glue_projectile'
		end
	end

	local function isFriendly(v)
		local owner = tonumber(v:GetAttribute('PlacedByUserId') or v:GetAttribute('ownerId'))
		if owner and owner == lplr.UserId then
			return true
		end

		local teamName = lplr.Team and lplr.Team.Name
		local teamId = lplr:GetAttribute('Team')

		for _, attribute in {'SnapTrapTeamId', 'TrapperTeamId', 'LandmineTeam', 'TeamId'} do
			local value = v:GetAttribute(attribute)
			if value ~= nil then
				if typeof(value) == 'Instance' then
					value = value.Name
				end
				value = tostring(value)

				if (teamName and value == tostring(teamName))
					or (teamId ~= nil and value == tostring(teamId)) then
					return true
				end
			end
		end

		return false
	end

	local function remove(v)
		if Reference[v] then
			Reference[v]:Destroy()
			Reference[v] = nil
		end
		if Watch[v] then
			for _, conn in Watch[v] do
				conn:Disconnect()
			end
			Watch[v] = nil
		end
	end

	local function clearAll()
		for v in Watch do
			remove(v)
		end
		for v in Reference do
			remove(v)
		end
		Folder:ClearAllChildren()
	end

	local function pickAdornee(v)
		if v:IsA('BasePart') then return v end
		if v:IsA('Model') and v.PrimaryPart then return v.PrimaryPart end
		local best, size = nil, -1
		for _, part in v:GetDescendants() do
			if part:IsA('BasePart') and part.Transparency < 1 then
				local vol = part.Size.X * part.Size.Y * part.Size.Z
				if vol > size then
					best, size = part, vol
				end
			end
		end
		return best or v:FindFirstChildWhichIsA('BasePart', true)
	end

	local function added(v, icon, kind)
		if Reference[v] or isFriendly(v) then return end

		local toggle = getToggle(kind)
		if not toggle or not toggle.Enabled then return end

		local adornee = pickAdornee(v)

		if not adornee then return end

		Watch[v] = {
			v.AncestryChanged:Connect(function(_, parent)
				if not parent then
					remove(v)
				end
			end),
			v.AttributeChanged:Connect(function()
				if isFriendly(v) then
					remove(v)
				end
			end)
		}

		local billboard = Instance.new('BillboardGui')
		billboard.Parent = Folder
		billboard.Name = icon
		billboard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
		billboard.Size = UDim2.fromOffset(36, 36)
		billboard.AlwaysOnTop = true
		billboard.ClipsDescendants = false
		billboard.Adornee = adornee

		local blur = addBlur(billboard)
		blur.Visible = Background.Enabled

		local image = Instance.new('ImageLabel')
		image.Name = 'ImageLabel'
		image.Size = UDim2.fromOffset(36, 36)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.BackgroundColor3 = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
		image.BackgroundTransparency = 1 - (Background.Enabled and Color.Opacity or 0)
		image.BorderSizePixel = 0
		image.Image = bedwars.getIcon({itemType = icon}, true)
		image.Parent = billboard

		local corner = Instance.new('UICorner')
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = image

		Reference[v] = billboard
	end

	local function isHeld(v)
		if v:IsDescendantOf(gameCamera) then return true end
		local inv = replicatedStorage:FindFirstChild('Inventories')
		if inv and v:IsDescendantOf(inv) then return true end
		if v:FindFirstAncestorWhichIsA('Tool') or v:FindFirstAncestorWhichIsA('Accessory') then return true end
		local model = v:FindFirstAncestorOfClass('Model')
		while model do
			if model:FindFirstChildOfClass('Humanoid') then return true end
			model = model:FindFirstAncestorOfClass('Model')
		end
		return false
	end

	local function addByTag(v, tag)
		if isHeld(v) then return end
		local kind, icon = getTrap(v, tag)
		if kind then
			added(v, icon, kind)
		end
	end

	local function addGloop(v)
		if v.Name ~= 'GlueTrap' then return end

		task.spawn(function()
			for _ = 1, 12 do
				if not TrapESP.Enabled or not v.Parent then return end

				addByTag(v, 'GlueTrap')

				if Reference[v] then
					return
				end

				task.wait(0.05)
			end
		end)
	end

	local function refresh()
		clearAll()

		if not TrapESP.Enabled then return end

		for _, tag in Tags do
			for _, v in collectionService:GetTagged(tag) do
				addByTag(v, tag)
			end
		end
	end

	TrapESP = vape.Categories.Render:CreateModule({
		Name = 'TrapESP',
		Function = function(callback)
			if callback then
				TrapESP:Clean(workspace.DescendantAdded:Connect(function(v)
					if v.Name == 'GlueTrap' then
						addGloop(v)
					end
				end))

				for _, v in workspace:GetDescendants() do
					if v.Name == 'GlueTrap' then
						addGloop(v)
					end
				end
				for _, tag in Tags do
					TrapESP:Clean(collectionService:GetInstanceAddedSignal(tag):Connect(function(v)
						addByTag(v, tag)
					end))

					TrapESP:Clean(collectionService:GetInstanceRemovedSignal(tag):Connect(remove))
				end

				refresh()
				local heldCheck = 0
				TrapESP:Clean(runService.Heartbeat:Connect(function()
					local checkHeld = tick() - heldCheck > 0.25
					if checkHeld then heldCheck = tick() end
					for v, bb in Reference do
						if not v.Parent or not bb.Adornee or not bb.Adornee.Parent or (checkHeld and isHeld(v)) then
							remove(v)
						end
					end
				end))
			else
				clearAll()
			end
		end,
		Tooltip = 'shows the traps u choose through walls'
	})

	local function trapToggle(name)
		return TrapESP:CreateToggle({
			Name = name,
			Default = true,
			Function = refresh
		})
	end

	Snap = trapToggle('Snap traps')
	Venom = trapToggle('Venom traps')
	Explosive = trapToggle('Explosive traps')
	Landmine = trapToggle('Landmines')
	Tesla = trapToggle('Tesla traps')
	Gloop = trapToggle('Gloops')

	Background = TrapESP:CreateToggle({
		Name = 'Background',
		Function = function(callback)
			if Color.Object then Color.Object.Visible = callback end

			for _, v in Reference do
				v.ImageLabel.BackgroundTransparency = 1 - (callback and Color.Opacity or 0)
				v.Blur.Visible = callback
			end
		end,
		Default = true,
		Visible = true
	})

	Color = TrapESP:CreateColorSlider({
		Name = 'Background Color',
		DefaultValue = 0,
		DefaultOpacity = 0.5,
		Function = function(hue, sat, val, opacity)
			for _, v in Reference do
				v.ImageLabel.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
				v.ImageLabel.BackgroundTransparency = 1 - opacity
			end
		end,
		Darker = true
	})
end)

run(function()
	local StreamerMode
	local NameBox
	local HideMine
	local CustomName
	local Reveal
	local old, oldUsernames, levelMap = {}, {}, {}
	local updaterThread
	local revealed = false
	local restored = setmetatable({}, {__mode = 'k'})
	local hooked = setmetatable({}, {__mode = 'k'})
	local textClasses = {TextLabel = true, TextButton = true, TextBox = true}
	local needles = {}
	local minLength = math.huge
	local alias = 'hidden'
	local writing
	local playerClass
	local savedUsername, savedDisplay, savedTag, savedLevel
	local queued = false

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
		for _, name in {lplr.Name, lplr.DisplayName} do
			if type(name) == 'string' and name ~= '' and not seen[name] then
				seen[name] = true
				minLength = math.min(minLength, #name)
				table.insert(needles, {
					plain = name:lower(),
					forms = {name, name:lower(), name:upper()}
				})
			end
		end
	end

	local function maskText(text)
		local out = text
		for _, needle in needles do
			for _, form in needle.forms do
				if form ~= '' and out:find(form, 1, true) then
					out = out:gsub((form:gsub('%W', '%%%0')), alias)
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
		if hooked[object] then return end
		hooked[object] = object:GetPropertyChangedSignal('Text'):Connect(apply)
	end

	local function nearbyName(object)
		local parent = object.Parent
		for _ = 1, 3 do
			if not parent then return nil end
			local label = parent:FindFirstChild('PlayerName', true)
			if label then return label end
			parent = parent.Parent
		end
		return nil
	end

	local function blankLevel(object)
		if writing == object or not textClasses[object.ClassName] then return end
		if not object.Name:lower():find('level', 1, true) then return end
		local owner = nearbyName(object)
		if not owner or not owner.Text:find(alias, 1, true) then return end

		local function apply()
			if writing == object or not object.Parent then return end
			local text = object.Text
			if type(text) ~= 'string' or text == '' then return end
			if restored[object] == nil then
				restored[object] = text
			end
			keepText(object, '')
		end

		apply()
		watchText(object, apply)
	end

	local function sweepLevels(object)
		if not object then return end
		for _, child in object:GetDescendants() do
			blankLevel(child)
		end
	end

	local function maskObject(object)
		if not textClasses[object.ClassName] then return end

		local function apply()
			if writing == object or not object.Parent then return end
			local text = object.Text
			if type(text) ~= 'string' or #text < minLength then return end

			local lower = text:lower()
			local found = false
			for _, needle in needles do
				if lower:find(needle.plain, 1, true) then
					found = true
					break
				end
			end
			if not found then return end

			local masked = maskText(text)
			if masked == text then return end

			if restored[object] == nil then
				restored[object] = text
			end
			keepText(object, masked)
			watchText(object, apply)
			sweepLevels(object.Parent)
		end

		apply()
	end

	local function sweep(root)
		if not root then return end
		if vape.ThreadFix and setthreadidentity then
			pcall(setthreadidentity, 8)
		end

		StreamerMode:Clean(root.DescendantAdded:Connect(function(object)
			if not StreamerMode.Enabled then return end
			maskObject(object)
			blankLevel(object)
		end))

		local clock = os.clock()
		for _, object in root:GetDescendants() do
			maskObject(object)
			blankLevel(object)
			if os.clock() - clock > 0.002 then
				task.wait()
				if not StreamerMode.Enabled then return end
				clock = os.clock()
				if vape.ThreadFix and setthreadidentity then
					pcall(setthreadidentity, 8)
				end
			end
		end
	end

	local function findPlayerClass()
		if playerClass then return playerClass end
		pcall(function()
			local util = bedwars.GamePlayerUtil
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
		if not class or savedUsername then return end

		savedUsername, savedDisplay = class.getUsername, class.getDisplayName
		savedTag, savedLevel = class.getClanTag, class.getLevel

		class.getUsername = function(self, ...)
			return isMe(self) and alias or savedUsername(self, ...)
		end
		class.getDisplayName = function(self, ...)
			return isMe(self) and alias or savedDisplay(self, ...)
		end
		class.getClanTag = function(self, ...)
			return isMe(self) and '' or savedTag(self, ...)
		end
		class.getLevel = function(self, ...)
			return isMe(self) and -1 or savedLevel(self, ...)
		end
	end

	local function unhookClass()
		local class = playerClass
		if not class or not savedUsername then return end
		class.getUsername, class.getDisplayName = savedUsername, savedDisplay
		class.getClanTag, class.getLevel = savedTag, savedLevel
		savedUsername, savedDisplay, savedTag, savedLevel = nil, nil, nil, nil
	end

	local function reload()
		if queued or not StreamerMode or not StreamerMode.Enabled then return end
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
			if plr == lplr then continue end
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
			bedwars.StreamerModeController:updateNametags(true)
		end)

		updaterThread = task.spawn(function()
			while true do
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
											desc.Text = '<font color="rgb(255,255,255)">['..tostring(realLevel)..']</font>'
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
		end)
	end

	local function stopReveal()
		if updaterThread then
			task.cancel(updaterThread)
			updaterThread = nil
		end
		if not revealed then return end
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
			bedwars.StreamerModeController:updateNametags(true)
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

				for _, root in {lplr:FindFirstChildOfClass('PlayerGui'), coreGui, gethui and gethui() or nil, lplr.Character} do
					sweep(root)
				end

				StreamerMode:Clean(lplr.CharacterAdded:Connect(function(char)
					if StreamerMode.Enabled then
						sweep(char)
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
		end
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
		end
	})
	CustomName = StreamerMode:CreateToggle({
		Name = 'custom name',
		Darker = true,
		Function = function(callback)
			if NameBox then
				NameBox.Object.Visible = callback and HideMine.Enabled
			end
			reload()
		end
	})
	NameBox = StreamerMode:CreateTextBox({
		Name = 'name',
		Default = 'aerov4 is so tuff',
		Placeholder = 'type a name...',
		Darker = true,
		Visible = false,
		Function = reload
	})
	Reveal = StreamerMode:CreateToggle({
		Name = 'show hidden players',
		Tooltip = 'shows the real name and level of people using streamer mode',
		Function = reload
	})
end)

local function resolvePlayerKitImage(player)
	local kit = player:GetAttribute('PlayingAsKits')
	if type(kit) ~= 'string' then
		return kitImageIds.none
	end

	kit = kit:lower()
	local meta = bedwars.BedwarsKitMeta and bedwars.BedwarsKitMeta[kit]
	return (meta and meta.renderImage) or kitImageIds[kit] or kitImageIds.none
end

run(function()
	local NameTags
	local Loop
	local nameTagRun = 0
	local Targets
	local Color
	local Background
	local DisplayName
	local Health
	local HealthColorToggle
	local HealthColorFull
	local HealthColorMid
	local HealthColorLow
	local Distance
	local Equipment
	local Boss
	local ShowKits
	local KitTracker
	local Rank
	local DeviceIcon
	local StatusEffects
	local Enchant
	local Scale
	local FontOption
	local Teammates
	local DistanceCheck
	local DistanceLimit
	local Strings, Sizes, Reference = {}, {}, {}
	local bossNametags = {}
	local Folder = Instance.new('Folder')
	Folder.Parent = vape.gui
	local methodused
	local Removed
	local lastUpdate = {}
	local kitCache = {}
	local equipmentCache = {}
	local enchantCache = {}
	local healthCache = {}
	local charCache = {}
	local enchantConnections = {}
	local statusConnections = {}
	local statusRows = {}
	local statusMeta
	local statusLoading = false
	local statusExtras = {
		JumpBoost = {item = 'jump_potion', dup = 'jump'},
		SpeedPieBuff = {item = 'speed_pie', dup = 'speed_pie'}
	}
	local statusKeep = {enchant_static_self_stack = true, execute_3 = true}
	local statusCountMin = {enchant_static_self_stack = 1, execute_3 = 1}
	local function statusBase(tag)
		local edge = 6
		local device = tag:FindFirstChild('DeviceIcon')
		if device and device.Visible then
			local scale = device:FindFirstChildOfClass('UIScale')
			edge = math.max(edge, device.Position.X.Offset + device.Size.X.Offset * (scale and scale.Scale or 1))
		end
		local rank = tag:FindFirstChild('RankIcon')
		if rank and rank.Visible and rank.Image ~= '' and rank.ImageTransparency < 1 then
			edge = math.max(edge, rank.Position.X.Offset + rank.Size.X.Offset)
		end
		return edge + 4
	end
	local function statusKey(attr)
		if attr:sub(1, 13) == 'StatusEffect_' and #attr > 13 then
			return attr:sub(14)
		end
		if statusExtras[attr] then return attr end
		return nil
	end
	local function loadStatusMeta()
		if statusMeta ~= nil or statusLoading then return end
		statusLoading = true
		task.spawn(function()
			if vape.ThreadFix then setthreadidentity(8) end
			local ok, meta = pcall(function()
				return require(replicatedStorage.TS['status-effect']['status-effect-meta']).StatusEffectMeta
			end)
			statusMeta = (ok and type(meta) == 'table') and meta or false
			statusLoading = false
		end)
	end
	local function statusImage(attr, key)
		local extra = statusExtras[attr]
		if extra then
			local ok, img = pcall(bedwars.getIcon, {itemType = extra.item}, true)
			if ok and type(img) == 'string' and img ~= '' then return img end
			return nil
		end
		local meta = statusMeta and statusMeta[key]
		if type(meta) ~= 'table' or meta.noDisplay then return nil end
		if not statusKeep[key] and (meta.category == 'enchant' or key:sub(1, 8) == 'enchant_') then
			return nil
		end
		if type(meta.image) == 'string' and meta.image ~= '' then return meta.image end
		if meta.item then
			local ok, img = pcall(bedwars.getIcon, {itemType = meta.item}, true)
			if ok and type(img) == 'string' and img ~= '' then return img end
		end
		return nil
	end
	local function statusLive(char, attr)
		local val = char:GetAttribute(attr)
		if val == nil or val == false then return false end
		local extra = statusExtras[attr]
		if extra then
			if val == 0 then return false end
			return not statusLive(char, 'StatusEffect_' .. extra.dup)
		end
		if type(val) == 'number' then
			if val < 0 then return true end
			return val > workspace:GetServerTimeNow()
		end
		return true
	end
	local function makeStatusIcon(row, attr)
		local icon = Instance.new('ImageLabel')
		icon.Name = 'Status_' .. attr
		icon.Size = UDim2.fromOffset(24, 24)
		icon.BackgroundTransparency = 1
		icon.Image = ''
		icon.Visible = false
		icon.Parent = row.tag
		local count = Instance.new('TextLabel')
		count.Name = 'Count'
		count.AnchorPoint = Vector2.new(1, 1)
		count.Position = UDim2.new(1, 2, 1, 2)
		count.Size = UDim2.fromOffset(14, 12)
		count.BackgroundTransparency = 1
		count.Text = ''
		count.TextColor3 = Color3.new(1, 1, 1)
		count.TextStrokeTransparency = 0.3
		count.TextSize = 12
		count.Font = Enum.Font.GothamBold
		count.TextXAlignment = Enum.TextXAlignment.Right
		count.Parent = icon
		row.icons[attr] = icon
		return icon
	end
	local function trackStatus(ent, attr)
		local row = statusRows[ent]
		if not row or not statusKey(attr) then return end
		local at = table.find(row.order, attr)
		if row.char:GetAttribute(attr) == nil then
			if at then table.remove(row.order, at) end
		elseif not at then
			table.insert(row.order, attr)
		end
	end
	local function refreshStatus(ent)
		local row = statusRows[ent]
		if not row then return end
		if not row.tag.Parent then
			statusRows[ent] = nil
			return
		end
		local char = row.char
		local alive = char ~= nil and char.Parent ~= nil
		local shown = {}
		local slot = 0
		local base = statusBase(row.tag)
		if alive then
			for _, attr in row.order do
				if statusLive(char, attr) then
					local image = row.images[attr]
					if image == nil then
						image = statusImage(attr, statusKey(attr)) or false
						if statusMeta ~= nil then row.images[attr] = image end
					end
					if image then
						local icon = row.icons[attr] or makeStatusIcon(row, attr)
						if icon.Image ~= image then icon.Image = image end
						local text = ''
						local zap = attr:match('^StatusEffect_zapped_(%d+)$')
						if zap then
							text = zap
						elseif not statusExtras[attr] then
							local stacks = char:GetAttribute(attr .. '_stacks')
							if type(stacks) == 'number' and stacks >= (statusCountMin[statusKey(attr)] or 2) then
								text = tostring(math.floor(stacks))
							end
						end
						if icon.Count.Text ~= text then icon.Count.Text = text end
						icon.Position = UDim2.new(1, base + slot * 26, 0, -2)
						slot += 1
						shown[attr] = true
						if not icon.Visible then icon.Visible = true end
					end
				end
			end
		end
		for attr, icon in row.icons do
			if not shown[attr] and icon.Visible then
				icon.Visible = false
			end
		end
	end
	local kitTrackerConnections = {}
	local billboardCache = {}
	local tick = tick
	local math_floor = math.floor
	local math_round = math.round
	local math_clamp = math.clamp
	local math_huge = math.huge
	local string_format = string.format
	local vector2new = Vector2.new
	local vector3new = Vector3.new
	local color3fromHSV = Color3.fromHSV
	local color3new = Color3.new
	
	local function getTeamColor(ent)
		local plr = ent and ent.Player
		if not plr then return nil end
		local theirTeam = tonumber(plr:GetAttribute('Team'))
		if not theirTeam then return nil end
		local entry = getgenv().aeroTeamColors[theirTeam]
		return entry and entry.color
	end
	local udim2fromOffset = UDim2.fromOffset

	local function getChainsawImage(level)
		if not level or level < 1 or level > 5 then return '' end
		local success, img = pcall(function()
			local imageModule = require(game:GetService("ReplicatedStorage"):WaitForChild("TS"):WaitForChild("image"):WaitForChild("image-id"))
			local ids = {
				[1] = imageModule.BedwarsImageId.WOOD_TINKER_MECH,
				[2] = imageModule.BedwarsImageId.IRON_TINKER_MECH,
				[3] = imageModule.BedwarsImageId.DIAMOND_TINKER_MECH,
				[4] = imageModule.BedwarsImageId.EMERALD_TINKER_MECH,
				[5] = imageModule.BedwarsImageId.VOID_TINKER_MECH,
			}
			return ids[level]
		end)
		if success and img then
			return img
		end
		local fallback = {
			[1] = "rbxassetid://1234567890", 
			[2] = "rbxassetid://1234567891", 
			[3] = "rbxassetid://1234567892", 
			[4] = "rbxassetid://1234567893", 
			[5] = "rbxassetid://1234567894", 
		}
		return fallback[level] or ''
	end

	local function splitHealth(ent)
		local shield = ent.Character and getShieldAttribute(ent.Character) or 0
		return math.round((ent.Health or 0) - shield), math.round(shield)
	end

	local function getHealthColor(ent)
		local hp = splitHealth(ent)
		local ratio = math.clamp(hp / (ent.MaxHealth and ent.MaxHealth > 0 and ent.MaxHealth or 1), 0, 1)
		if HealthColorToggle and HealthColorToggle.Enabled then
			local fullC = Color3.fromHSV(HealthColorFull.Hue, HealthColorFull.Sat, HealthColorFull.Value)
			local midC  = Color3.fromHSV(HealthColorMid.Hue,  HealthColorMid.Sat,  HealthColorMid.Value)
			local lowC  = Color3.fromHSV(HealthColorLow.Hue,  HealthColorLow.Sat,  HealthColorLow.Value)
			if ratio >= 0.5 then
				return fullC:Lerp(midC, (1 - ratio) / 0.5)
			else
				return midC:Lerp(lowC, (0.5 - ratio) / 0.5)
			end
		else
			if ratio >= 0.7 then
				return Color3.fromRGB(0, 255, 0)
			elseif ratio >= 0.3 then
				return Color3.fromRGB(255, 255, 0)
			elseif ratio >= 0.1 then
				return Color3.fromRGB(255, 165, 0)
			else
				return Color3.fromRGB(255, 0, 0)
			end
		end
	end

	local function getHealthColorStr(ent)
		local c = getHealthColor(ent)
		return 'rgb('..math.floor(c.R*255)..','..math.floor(c.G*255)..','..math.floor(c.B*255)..')'
	end

	local function healthRich(ent)
		local hp, shield = splitHealth(ent)
		local text = '<font color="'..getHealthColorStr(ent)..'">'..hp..'</font>'
		if shield > 0 then
			text = text..' <font color="rgb(255,255,255)">'..shield..'</font>'
		end
		return text
	end

	local function healthPlain(ent)
		local hp, shield = splitHealth(ent)
		return shield > 0 and (hp..' +'..shield) or tostring(hp)
	end

	local enchantImageMap = nil
	local function buildEnchantMap()
		if enchantImageMap then return enchantImageMap end
		enchantImageMap = {}
		task.spawn(function()
			if vape.ThreadFix then setthreadidentity(8) end
			local ok, meta = pcall(function()
				return require(game:GetService('ReplicatedStorage').TS.enchant['enchant-meta'])
			end)
			if not ok or not meta then return end
			for _, subMeta in pairs({meta.EnchantMeta, meta.ToolEnchantMeta, meta.ArmorEnchantMeta}) do
				if type(subMeta) == 'table' then
					for _, v in pairs(subMeta) do
						if type(v) == 'table' and v.statusEffect and v.image then
							enchantImageMap[v.statusEffect] = v.image
						end
					end
				end
			end
		end)
		return enchantImageMap
	end

	local function getActiveEnchantImage(char)
		if not char then return '' end
		local map = buildEnchantMap()
		for attr, val in pairs(char:GetAttributes()) do
			if attr:sub(1, 13) == 'StatusEffect_' and type(val) == 'number' and val < 0 then
				local effectName = attr:sub(14)
				if not effectName:find('stacks') and not (effectName == 'execute_3' and StatusEffects and StatusEffects.Enabled) then
					local img = map[effectName]
					if img and img ~= '' then return img end
				end
			end
		end
		return ''
	end

	local function getBossDisplayName(ent)
		if not ent.NPC or not ent.Character then return nil end
		local char = ent.Character
		if char:GetAttribute("BossType") == "Bhaa" then
			return "Bhaa"
		end
		if char.Name:lower() == "bhaa" then
			return "Bhaa"
		end
		if char:FindFirstChild("BhaaModel") or char:FindFirstChild("BhaaHead") then
			return "Bhaa"
		end
		if char.Name == "Titan" then
			return "Titan"
		end
		return nil
	end

	local function shouldShow(ent)
		if not Targets.Players.Enabled and ent.Player then return false end
		local isBoss = ent.NPC and ent.Character and getBossDisplayName(ent) ~= nil
		if isBoss then
			if not Boss.Enabled then return false end
		else
			if not Targets.NPCs.Enabled and ent.NPC then return false end
			if Teammates.Enabled and (ent.Player and lplr:GetAttribute('Team') and ent.Player:GetAttribute('Team') == lplr:GetAttribute('Team')) and (not ent.Friend) then return false end
		end
		return true
	end

	local Added = {
		Normal = function(ent)
			if Reference[ent] then Removed.Normal(ent) end
			for oldEnt in Reference do
				if oldEnt ~= ent and (not oldEnt.Character or not oldEnt.Character.Parent or (oldEnt.Player and ent.Player and oldEnt.Player == ent.Player)) then
					Removed.Normal(oldEnt)
				end
			end
			if not Targets.Players.Enabled and ent.Player then return end
			local bossDisplayName = ent.NPC and ent.Character and getBossDisplayName(ent) or nil
			local isBoss = bossDisplayName ~= nil
			if isBoss then
				if not Boss.Enabled then return end
			else
				if not Targets.NPCs.Enabled and ent.NPC then return end
				if Teammates.Enabled and (ent.Player and lplr:GetAttribute('Team') and ent.Player:GetAttribute('Team') == lplr:GetAttribute('Team')) and (not ent.Friend) then return end
			end

			local entityName = bossDisplayName or (ent.Player and nil) or ent.Character.Name
			Strings[ent] = ent.Player and (DisplayName.Enabled and ent.Player.DisplayName or ent.Player.Name) or entityName

			if Health.Enabled then
				Strings[ent] = Strings[ent]..' '..healthRich(ent)
			end

			if Distance.Enabled then
				Strings[ent] = '[%s] ' .. Strings[ent]
			end
			local textSize = 14 * Scale.Value
			local fontFace = FontOption.Value
			local size = getfontsize(removeTags(Strings[ent]), textSize, fontFace, vector2new(100000, 100000))
			local nametag = Instance.new('TextLabel')
			nametag.Name = ent.Player and ent.Player.Name or ent.Character.Name
			nametag.Size = udim2fromOffset(size.X + 8, size.Y + 7)
			nametag.AnchorPoint = vector2new(0.5, 1)
			nametag.BackgroundColor3 = color3new()
			nametag.BackgroundTransparency = Background.Value
			nametag.BorderSizePixel = 0
			nametag.Visible = false
			nametag.Text = Strings[ent]
			nametag.TextColor3 = getTeamColor(ent) or color3fromHSV(Color.Hue, Color.Sat, Color.Value)
			nametag.RichText = true
			nametag.TextSize = textSize
			nametag.FontFace = fontFace
			nametag.Parent = Folder

			if KitTracker and KitTracker.Enabled and ent.Player then
			  pcall(function()
				local vkRoman = {'I','II','III','IV','V'}
				local ktLabel = Instance.new('TextLabel')
				ktLabel.Name = 'KitTrackerLabel'
				ktLabel.BackgroundTransparency = 1
				ktLabel.TextScaled = false
				ktLabel.TextSize = 13
				ktLabel.FontFace = FontOption.Value
				ktLabel.RichText = true
				ktLabel.AnchorPoint = Vector2.new(1, 0.5)
				ktLabel.Position = UDim2.new(0, -2, 0.5, 0)
				ktLabel.Size = UDim2.new(0, 40, 1, 0)
				ktLabel.ZIndex = 2
				ktLabel.Parent = nametag

				local stroke = Instance.new('UIStroke')
				stroke.Color = Color3.new(0, 0, 0)
				stroke.Thickness = 1.5
				stroke.Parent = ktLabel

				local ktEventsBound = false
				local function updateKtLabel()
					if not KitTracker.Enabled then ktLabel.Text = '' return end
					local playerKit = ent.Player:GetAttribute('PlayingAsKits') or 'none'
					if playerKit == 'void_knight' then
						local tier = ent.Player:GetAttribute('VoidKnightTier') or 0
						if tier > 0 then
							ktLabel.Text = '【' .. (vkRoman[tier] or tostring(tier)) .. '】'
							ktLabel.TextColor3 = Color3.fromRGB(180, 80, 255)
						else
							ktLabel.Text = ''
						end
					elseif playerKit == 'block_kicker' then
						local char = ent.Character
						local count = (char and char:GetAttribute('BlockKickerKit_BlockCount')) or ent.Player:GetAttribute('BlockKickerKit_BlockCount') or 0
						ktLabel.Text = count > 0 and '【' .. tostring(count) .. '】' or ''
						ktLabel.TextColor3 = Color3.fromRGB(100, 210, 100)
					elseif playerKit == 'elk_master' then
						local char = ent.Character
						local isMounted = char and char:FindFirstChild('elk') ~= nil
						if isMounted then
							ktLabel.Text = '【🦌】'
							ktLabel.TextColor3 = Color3.fromRGB(160, 220, 80)
						else
							ktLabel.Text = ''
						end
					elseif playerKit == 'summoner' then
						local tier = ent.Player:GetAttribute("Summoner_ClawLevel") or 0
						if not tier or tier == 0 then ktLabel.Text = '' return end
						ktLabel.Text = '【 ' .. (vkRoman[tier] or tostring(tier)) .. ' 】'
						ktLabel.TextColor3 = Color3.fromRGB(191, 0, 255)
					elseif playerKit == 'paladin' then
						ktLabel.Text = '【 🪽 】'
						ktLabel.TextColor3 = Color3.fromRGB(255, 242, 150)
					elseif playerKit == 'davey' then
						local tier = ent.Character and ent.Character:GetAttribute('StatusEffect_powdered_stacks') or 0
						if tier > 0 then
							ktLabel.Text = '【 ' .. tostring(tier) .. ' 】'
						else
							ktLabel.Text = ''
						end
						ktLabel.TextColor3 = Color3.fromRGB(255, 105, 130)
					elseif playerKit == 'airbender' then
						ktLabel.Text = ''
						ktLabel.TextColor3 = Color3.fromRGB(255, 200, 80)
						if not ktEventsBound then
							ktEventsBound = true
							if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
							task.spawn(function()
								table.insert(kitTrackerConnections[ent], bedwars.Client:Get("Airbender_UseTornadoFromServer"):Connect(function(p12)
									if not KitTracker.Enabled then ktLabel.Text = '' return end
									if p12.tornadoData.owner == ent.Player then
										ktLabel.Text = '【 🌪️ 】'
									end
								end))
								table.insert(kitTrackerConnections[ent], bedwars.Client:Get("Airbender_EndTornadoFromServer"):Connect(function(p13)
									if not KitTracker.Enabled then ktLabel.Text = '' return end
									if p13.tornadoData.owner == ent.Player then
										ktLabel.Text = ''
									end
								end))
							end)
						end
					elseif playerKit == 'hatter' then
						ktLabel.Text = ''
						ktLabel.TextColor3 = Color3.fromRGB(45, 15, 80)
						if not ktEventsBound then
							ktEventsBound = true
							if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
							task.spawn(function()
								if vape.ThreadFix then setthreadidentity(8) end
								table.insert(kitTrackerConnections[ent], bedwars.Client:OnEvent("HatterUseTeleport", function(p14)
									if vape.ThreadFix then setthreadidentity(8) end
									if not KitTracker.Enabled then ktLabel.Text = '' return end
									local dtc = p14.arriveTime - workspace:GetServerTimeNow() + 0.05
									if p14.hatterPlayer == ent.Player then
										ktLabel.Text = '【 🎩 】'
										task.wait(dtc)
										if vape.ThreadFix then setthreadidentity(8) end
										ktLabel.Text = ''
									else
										ktLabel.Text = ''
									end
								end))
							end)
						end
					elseif playerKit == 'black_market_trader' then
						ktLabel.Text = ''
						ktLabel.TextColor3 = Color3.fromRGB(30, 10, 60)
						if not ktEventsBound then
							ktEventsBound = true
							if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
							task.spawn(function()
								table.insert(kitTrackerConnections[ent], bedwars.Client:Get("BlackMarketPlaceShop"):Connect(function(p15)
									if not KitTracker.Enabled then ktLabel.Text = '' return end
									if p15.shopOwnerUserId == ent.Player.UserId then
										ktLabel.Text = '【 🏪 】'
									end
								end))
								local worldFolder = getWorldFolder()
								local blocks = worldFolder:WaitForChild("Blocks", math.huge)
								table.insert(kitTrackerConnections[ent], blocks.ChildAdded:Connect(function(obj)
									if obj.Name == 'black_market_shop' and obj:GetAttribute('PlacedByUserId') == ent.Player.UserId then
									local billboard = Instance.new('BillboardGui')
									billboard.Parent = obj
									billboard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
									billboard.Size = UDim2.fromOffset(36, 36)
									billboard.AlwaysOnTop = true
									billboard.ClipsDescendants = false
									local blur = addBlur(billboard)
									blur.Visible = Background.Enabled
									local image = Instance.new('ImageLabel')
									image.Size = UDim2.fromOffset(36, 36)
									image.Position = UDim2.fromScale(0.5, 0.5)
									image.AnchorPoint = Vector2.new(0.5, 0.5)
									image.BackgroundColor3 = Color3.fromHSV(0, 0, 0)
									image.BackgroundTransparency = 0.85
									image.BorderSizePixel = 0
									image.Image = bedwars.getIcon({itemType = 'shadow_coin'}, true)
									image.Parent = billboard
									local uicorner = Instance.new('UICorner')
									uicorner.CornerRadius = UDim.new(0, 4)
									uicorner.Parent = image
									if not billboardCache[ent] then billboardCache[ent] = {} end
									table.insert(billboardCache[ent], billboard)
									end
								end))
							end)
						end
					elseif playerKit == 'wizard' then
						ktLabel.TextColor3 = Color3.fromRGB(100, 70, 220)
						local function getStaffTier(v)
							local inv = store.inventories[v] and store.inventories[v].items or {}
							for _, item in inv do
								local nowstr = string.lower(item.itemType or '')
								if string.find(nowstr, 'wizard_staff') then
									return tonumber(item.itemType:sub(#item.itemType, #item.itemType)) or 1
								end
							end
						end
						local tier = getStaffTier(ent.Player)
						if not tier or tier < 0 then ktLabel.Text = '' return end
						ktLabel.Text = '【' .. (vkRoman[tier] or tostring(tier)) .. '】'
					elseif playerKit == 'aery' then
						ktLabel.TextColor3 = Color3.fromRGB(130, 210, 255)
						local stacks = ent.Player:GetAttribute('AeryStacks') or 0
						ktLabel.Text = '【' .. tostring(stacks) .. '】'
					elseif playerKit == 'mimic' then
						ktLabel.TextColor3 = Color3.fromRGB(180, 210, 60)
						ktLabel.Text = ''
						if not ktEventsBound then
							ktEventsBound = true
							if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
							task.spawn(function()
								if vape.ThreadFix then setthreadidentity(8) end
								table.insert(kitTrackerConnections[ent], bedwars.Client:OnEvent("ValidatedMimicBlock", function(p14)
									if not KitTracker.Enabled then ktLabel.Text = '' return end
									if vape.ThreadFix then setthreadidentity(8) end
									if p14.player == ent.Player then
										ktLabel.Text = '【 👔 】'
									else
										ktLabel.Text = ''
									end
								end))
								local val = workspace:FindFirstChild('DisguisedPlayerBlock_' .. ent.Player.UserId) ~= nil
								if val then ktLabel.Text = '【 👔 】' end
							end)
						end
					elseif playerKit == 'disruptor' then
						ktLabel.TextColor3 = Color3.fromRGB(40, 180, 140)
						if not ktEventsBound then
							ktEventsBound = true
							if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
							task.spawn(function()
								local worldFolder = getWorldFolder()
								local blocks = worldFolder:WaitForChild("Blocks", math.huge)
								table.insert(kitTrackerConnections[ent], blocks.ChildAdded:Connect(function(obj)
									if obj.Name == 'satellite_dish' and obj:GetAttribute('PlacedByUserId') == ent.Player.UserId then
									local billboard = Instance.new('BillboardGui')
									billboard.Parent = obj
									billboard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
									billboard.Size = UDim2.fromOffset(36, 36)
									billboard.AlwaysOnTop = true
									billboard.ClipsDescendants = false
									local blur = addBlur(billboard)
									blur.Visible = Background.Enabled
									local image = Instance.new('ImageLabel')
									image.Size = UDim2.fromOffset(36, 36)
									image.Position = UDim2.fromScale(0.5, 0.5)
									image.AnchorPoint = Vector2.new(0.5, 0.5)
									image.BackgroundColor3 = Color3.fromHSV(0, 0, 0)
									image.BackgroundTransparency = 0.85
									image.BorderSizePixel = 0
									image.Image = bedwars.getIcon({itemType = 'satellite_dish'}, true)
									image.Parent = billboard
									local uicorner = Instance.new('UICorner')
									uicorner.CornerRadius = UDim.new(0, 4)
									uicorner.Parent = image
									if not billboardCache[ent] then billboardCache[ent] = {} end
									table.insert(billboardCache[ent], billboard)
									end
								end))
							end)
						end
						ktLabel.Text = '【 ' .. (ent.Player:GetAttribute('DisruptorTarget') and ent.Player:GetAttribute('DisruptorTarget') .. ' Team' or 'Unknown Team') .. ' 】'
					elseif playerKit == 'winter_lady' then
						ktLabel.TextColor3 = Color3.fromRGB(200, 225, 255)
						local function getWandTier(v)
							local inv = store.inventories[v] and store.inventories[v].items or {}
							for _, item in inv do
								local nowstr = string.lower(item.itemType or '')
								if string.find(nowstr, 'frost_staff') then
									return tonumber(item.itemType:sub(#item.itemType, #item.itemType)) or 1
								end
							end
						end
						local tier = getWandTier(ent.Player)
						if not tier or tier < 0 then ktLabel.Text = '' return end
						ktLabel.Text = '【' .. (vkRoman[tier] or tostring(tier)) .. '】'
					elseif playerKit == 'warrior' then
						ktLabel.TextColor3 = Color3.fromRGB(220, 60, 60)
						local grit = ent.Player:GetAttribute('Grit') or 0
						ktLabel.Text = '【 ' .. tostring(grit) .. '/100】'
					else
						ktLabel.Text = ''
					end
				end

				updateKtLabel()

				if ent.Character then
					if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
					table.insert(kitTrackerConnections[ent], ent.Character.AttributeChanged:Connect(function(attr)
						if attr == 'BlockKickerKit_BlockCount' or attr == 'StatusEffect_powdered_stacks' then
							updateKtLabel()
						end
					end))
					table.insert(kitTrackerConnections[ent], ent.Player.AttributeChanged:Connect(function(attr)
						if attr == 'DisruptorTarget' or attr == 'DisruptorActivation'
						or attr == 'AeryStacks' or attr == 'VoidKnightTier'
						or attr == 'PaladinStartTime' or attr == 'Summoner_ClawLevel'
						or attr == 'Grit' then
							updateKtLabel()
						end
					end))
					table.insert(kitTrackerConnections[ent], ent.Character.ChildAdded:Connect(function(child)
						if child.Name == 'elk' or string.find(child.Name, "wizard_staff") or string.find(child.Name, "frost_staff") then
							updateKtLabel()
						end
					end))
					table.insert(kitTrackerConnections[ent], ent.Character.ChildRemoved:Connect(function(child)
						if child and (child.Name == 'elk' or string.find(child.Name, "wizard_staff") or string.find(child.Name, "frost_staff")) then
							updateKtLabel()
						end
					end))
					table.insert(kitTrackerConnections[ent], workspace.ChildAdded:Connect(function(child)
						if child and child.Name:sub(1, 20) == 'DisguisedPlayerBlock' then
							updateKtLabel()
						end
					end))
					table.insert(kitTrackerConnections[ent], workspace.ChildRemoved:Connect(function(child)
						if child and child.Name:sub(1, 20) == 'DisguisedPlayerBlock' then
							updateKtLabel()
						end
					end))
				end
				if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
				table.insert(kitTrackerConnections[ent], ent.Player:GetAttributeChangedSignal('PlayingAsKits'):Connect(updateKtLabel))
			  end)
			end

			if Equipment.Enabled then
				for i, v in { 'Hand', 'Helmet', 'Chestplate', 'Boots' } do
					local Icon = Instance.new('ImageLabel')
					Icon.Name = v
					local iconSc = Scale.Value
					Icon.Size = udim2fromOffset(30 * iconSc, 30 * iconSc)
					Icon.Position = udim2fromOffset((-60 + (i * 30)) * iconSc, -30 * iconSc)
					Icon.BackgroundTransparency = 1
					Icon.Image = ''
					Icon.Parent = nametag
					if v == 'Hand' then
						local amt = Instance.new('TextLabel')
						amt.Name = 'Amt'
						amt.AnchorPoint = Vector2.new(0, 1)
						amt.Position = UDim2.new(0, 0, 1, 0)
						amt.Size = UDim2.new(0, 14 * iconSc, 0, 10 * iconSc)
						amt.Visible = false
						amt.BackgroundTransparency = 1
						amt.Text = ''
						amt.TextColor3 = Color3.fromRGB(255, 255, 255)
						amt.TextStrokeTransparency = 0.4
						amt.TextSize = 10 * iconSc
						amt.Font = Enum.Font.GothamBold
						amt.TextXAlignment = Enum.TextXAlignment.Left
						amt.TextYAlignment = Enum.TextYAlignment.Bottom
						amt.Parent = Icon
					end
				end

				local equipRetry = nil
				local function applyEquipmentIcons(attempt)
					if not ent.Player then return end
					if not (NameTags.Enabled and Equipment.Enabled and nametag and nametag.Parent) then return end
					local inventory = store.inventories[ent.Player]
					if not inventory and bedwars.getInventory then
						inventory = bedwars.getInventory(ent.Player)
						if inventory then store.inventories[ent.Player] = inventory end
					end
					if not inventory then
						if equipRetry then task.cancel(equipRetry) end
						local wait = math.min(0.1 * (attempt or 1), 1)
						equipRetry = task.delay(wait, function()
							equipRetry = nil
							applyEquipmentIcons((attempt or 1) + 1)
						end)
						return
					end
					local handItem = inventory.hand
					local kit = ent.Player:GetAttribute('PlayingAsKits')
					local handImage = bedwars.getIcon(handItem or { itemType = '' }, true)
					if nametag.Hand then
						nametag.Hand.Image = handImage
						if nametag.Hand.Amt then
							local a = handItem and handItem.amount
							nametag.Hand.Amt.Text = (a and a > 1) and tostring(a) or ''
						end
					end
					if nametag.Helmet then nametag.Helmet.Image = bedwars.getIcon(inventory.armor and inventory.armor[4] or { itemType = '' }, true) end
					local chestImage = bedwars.getIcon(inventory.armor and inventory.armor[5] or { itemType = '' }, true)
					if kit == 'tinker' then
						local level = ent.Player:GetAttribute('TinkerMachineLevel')
						if level and level >= 1 and level <= 5 then
							local mechImg = getChainsawImage(level)
							if mechImg and mechImg ~= '' then
								chestImage = mechImg
							end
						end
					end
					if nametag.Chestplate then nametag.Chestplate.Image = chestImage end
					if nametag.Boots then nametag.Boots.Image = bedwars.getIcon(inventory.armor and inventory.armor[6] or { itemType = '' }, true) end
				end
				applyEquipmentIcons()
				if not kitTrackerConnections[ent] then kitTrackerConnections[ent] = {} end
				table.insert(kitTrackerConnections[ent], vapeEvents.InventoryChanged.Event:Connect(function()
					if nametag and nametag.Parent then
						applyEquipmentIcons()
					end
				end))

				if ent.Player then
					local attrConn = ent.Player:GetAttributeChangedSignal('TinkerMachineLevel'):Connect(function()
						if Equipment.Enabled and nametag and nametag.Parent then
							applyEquipmentIcons()
						end
					end)
					if not kitTrackerConnections[ent] then
						kitTrackerConnections[ent] = {}
					end
					table.insert(kitTrackerConnections[ent], attrConn)
				end
			end

			if ShowKits.Enabled and ent.Player then
				local kitIcon = Instance.new('ImageLabel')
				kitIcon.Name = 'KitIcon'
				kitIcon.Size = udim2fromOffset(30, 30)
				kitIcon.AnchorPoint = vector2new(0.5, 0)
				kitIcon.BackgroundTransparency = 1
				kitIcon.Image = ''

				if Equipment.Enabled then
					kitIcon.Position = udim2fromOffset(110, -30)
				else
					kitIcon.Position = UDim2.new(0.5, 0, 0, -35)
				end

				kitIcon.Parent = nametag

				local kit = ent.Player:GetAttribute('PlayingAsKits')
				if kit then
					local kitImage = kitImageIds[kit:lower()]
					kitIcon.Image = kitImage or kitImageIds["none"]
					kitCache[ent] = kitImage or kitImageIds["none"]
				else
					kitIcon.Image = kitImageIds["none"]
					kitCache[ent] = kitImageIds["none"]
				end
			end

			if DeviceIcon and DeviceIcon.Enabled and ent.Player then
				local deviceIcon = Instance.new('Frame')
				deviceIcon.Name = 'DeviceIcon'
				deviceIcon.Size = UDim2.fromOffset(24, 24)
				deviceIcon.Position = UDim2.new(1, 10, 0, 4)
				deviceIcon.BackgroundTransparency = 1
				deviceIcon.BorderSizePixel = 0
				deviceIcon.Parent = nametag

				local iconScale = Instance.new('UIScale')
				iconScale.Scale = 0.6
				iconScale.Parent = deviceIcon

				local function getPlayerDevice()
					local value = tostring(ent.Player:GetAttribute('UserInputType') or ''):lower()

					if value:find('mobile') or value:find('touch') then
						return 'Mobile'
					elseif value:find('gamepad') or value:find('controller') or value:find('console') then
						return 'Controller'
					elseif value:find('pc') or value:find('keyboard') or value:find('mouse') then
						return 'PC'
					end

					return 'Unknown'
				end

				local function drawPart(x, y, width, height, color, radius)
					local part = Instance.new('Frame')
					part.Size = UDim2.fromOffset(width, height)
					part.Position = UDim2.fromOffset(x, y)
					part.BackgroundColor3 = color
					part.BackgroundTransparency = 0
					part.BorderSizePixel = 0
					part.ZIndex = 2
					part.Parent = deviceIcon

					if radius and radius > 0 then
						local corner = Instance.new('UICorner')
						corner.CornerRadius = UDim.new(0, radius)
						corner.Parent = part
					end

					return part
				end

				local function updateDeviceIcon()
					for _, child in deviceIcon:GetChildren() do
						if child:IsA('GuiObject') then
							child:Destroy()
						end
					end

					local deviceType = getPlayerDevice()
					local white = Color3.fromRGB(240, 245, 255)

					if deviceType == 'Mobile' then
						drawPart(6, 1, 12, 21, white, 3)
						drawPart(8, 4, 8, 13, Color3.fromRGB(40, 160, 240), 1)
						drawPart(10, 2, 4, 1, Color3.fromRGB(70, 80, 100), 1)
						drawPart(11, 19, 2, 2, Color3.fromRGB(70, 80, 100), 1)

					elseif deviceType == 'PC' then
						drawPart(2, 2, 20, 14, white, 2)
						drawPart(4, 4, 16, 10, Color3.fromRGB(55, 160, 240), 1)
						drawPart(10, 16, 4, 3, white, 0)
						drawPart(6, 19, 12, 2, white, 1)

					elseif deviceType == 'Controller' then
						drawPart(1, 6, 22, 13, Color3.fromRGB(155, 100, 245), 6)
						drawPart(5, 11, 7, 2, white, 1)
						drawPart(7, 9, 2, 6, white, 1)
						drawPart(16, 10, 3, 3, Color3.fromRGB(80, 220, 255), 2)
						drawPart(19, 13, 3, 3, Color3.fromRGB(255, 190, 90), 2)

					else
						local unknown = Instance.new('TextLabel')
						unknown.Size = UDim2.fromScale(1, 1)
						unknown.BackgroundTransparency = 1
						unknown.Text = '?'
						unknown.TextColor3 = white
						unknown.TextSize = 18
						unknown.Font = Enum.Font.GothamBold
						unknown.ZIndex = 2
						unknown.Parent = deviceIcon
					end
				end

				updateDeviceIcon()

				if not kitTrackerConnections[ent] then
					kitTrackerConnections[ent] = {}
				end

				table.insert(kitTrackerConnections[ent],
					ent.Player:GetAttributeChangedSignal('UserInputType'):Connect(function()
						if deviceIcon.Parent then
							updateDeviceIcon()
						end
					end)
				)
			end

			if Rank.Enabled and ent.Player then
				local rankIcon = Instance.new('ImageLabel')
				rankIcon.Name = 'RankIcon'
				rankIcon.Size = udim2fromOffset(30, 30)
				rankIcon.Position = UDim2.new(1, (DeviceIcon and DeviceIcon.Enabled and 42 or 10), 0, -4)
				rankIcon.BackgroundTransparency = 1
				rankIcon.Image = ''
				rankIcon.Parent = nametag

				task.spawn(function()
					task.wait(math.random() * 0.5)
					if not NameTags.Enabled then return end
					if vape.ThreadFix then setthreadidentity(8) end
					local plr = playersService:GetPlayerFromCharacter(ent.Character)
					if not plr then return end
					if not rankIcon or not rankIcon.Parent then return end

					local ok, success, data = pcall(function()
						return bedwars.Client:Get(remotes.Ranks):CallServerAsync({ plr.UserId }):await()
					end)

					if vape.ThreadFix then setthreadidentity(8) end

					if ok and success and type(data) == "table" then
						local division = data[1] and data[1].rankDivision
						if division and bedwars.RankMeta and bedwars.RankMeta[division] then
							if rankIcon and rankIcon.Parent then
								rankIcon.Image = bedwars.RankMeta[division].image
							end
						end
					end
				end)
			end

			if StatusEffects and StatusEffects.Enabled and ent.Character then
				loadStatusMeta()
				local row = {tag = nametag, char = ent.Character, icons = {}, images = {}, order = {}}
				for attr in ent.Character:GetAttributes() do
					if statusKey(attr) then
						table.insert(row.order, attr)
					end
				end
				table.sort(row.order)
				statusRows[ent] = row
				if statusConnections[ent] then statusConnections[ent]:Disconnect() end
				statusConnections[ent] = ent.Character.AttributeChanged:Connect(function(attr)
					if statusKey(attr) then
						trackStatus(ent, attr)
						refreshStatus(ent)
					end
				end)
			end

			if Enchant.Enabled and ent.Player and ent.Character then
				local Icon = Instance.new('ImageLabel')
				Icon.Name = 'EnchantIcon'
				Icon.Size = udim2fromOffset(30, 30)
				Icon.Position = udim2fromOffset(-30, -4)
				Icon.BackgroundTransparency = 1
				Icon.Image = getActiveEnchantImage(ent.Character)
				Icon.Parent = nametag
				enchantCache[ent] = Icon.Image
				if enchantConnections[ent] then enchantConnections[ent]:Disconnect() end
				enchantConnections[ent] = ent.Character.AttributeChanged:Connect(function(attr)
					if attr:sub(1, 13) ~= 'StatusEffect_' then return end
					local val = ent.Character:GetAttribute(attr)
					if type(val) ~= 'number' then return end
					local newImage = getActiveEnchantImage(ent.Character)
					if enchantCache[ent] ~= newImage then
						Icon.Image = newImage
						enchantCache[ent] = newImage
					end
				end)
			end

			Reference[ent] = nametag
			charCache[ent] = ent.Character
			lastUpdate[ent] = 0
		end,

		Drawing = function(ent)
			if not shouldShow(ent) then return end
			if Reference[ent] then return end

			local bg = Drawing.new('Square')
			bg.Filled = true
			bg.Thickness = 0
			bg.Color = color3new(0, 0, 0)
			bg.Transparency = 1 - Background.Value
			bg.ZIndex = 1
			bg.Visible = false

			local text = Drawing.new('Text')
			text.Center = false
			text.Outline = true
			text.OutlineColor = color3new(0, 0, 0)
			text.Size = math_round(14 * Scale.Value)
			text.Font = 2
			text.Color = getTeamColor(ent) or color3fromHSV(Color.Hue, Color.Sat, Color.Value)
			text.ZIndex = 2
			text.Visible = false

			local baseName = ent.Player and (DisplayName.Enabled and ent.Player.DisplayName or ent.Player.Name) or (getBossDisplayName(ent) or (ent.Character and ent.Character.Name)) or ''
			local built = baseName
			if Health.Enabled then built = built .. ' ' .. healthPlain(ent) end
			if ShowKits.Enabled and ent.Player then
				local kit = ent.Player:GetAttribute('PlayingAsKits')
				if kit then
					built = built .. ' (' .. (kit:gsub('_', ' '):gsub('^%l', string.upper)) .. ')'
				end
			end
			if Distance.Enabled then
				Strings[ent] = '[%s] ' .. built
			else
				Strings[ent] = built
				text.Text = built
				bg.Size = vector2new(text.TextBounds.X + 8, text.TextBounds.Y + 7)
			end

			Reference[ent] = {Text = text, BG = bg}
			charCache[ent] = ent.Character
		end
	}

	Removed = {
		Normal = function(ent)
			local v = Reference[ent]
			if v then
				Reference[ent] = nil
				Strings[ent] = nil
				Sizes[ent] = nil
				lastUpdate[ent] = nil
				kitCache = {}
				equipmentCache = {}
				enchantCache = {}
				healthCache[ent] = nil
				charCache[ent] = nil
				if enchantConnections[ent] then
					enchantConnections[ent]:Disconnect()
					enchantConnections[ent] = nil
				end
				if statusConnections[ent] then
					statusConnections[ent]:Disconnect()
					statusConnections[ent] = nil
				end
				if kitTrackerConnections[ent] then
					for _, c in ipairs(kitTrackerConnections[ent]) do
						pcall(function() c:Disconnect() end)
					end
					kitTrackerConnections[ent] = nil
				end
				if billboardCache[ent] then
					for _, b in ipairs(billboardCache[ent]) do
						pcall(function() b:Destroy() end)
					end
					billboardCache[ent] = nil
				end
				v:Destroy()
			end
		end,
		Drawing = function(ent)
			local v = Reference[ent]
			if v then
				Reference[ent] = nil
				Strings[ent] = nil
				Sizes[ent] = nil
				lastUpdate[ent] = nil
				kitCache[ent] = nil
				healthCache[ent] = nil
				if enchantConnections[ent] then
					enchantConnections[ent]:Disconnect()
					enchantConnections[ent] = nil
				end
				if statusConnections[ent] then
					statusConnections[ent]:Disconnect()
					statusConnections[ent] = nil
				end
				if billboardCache[ent] then
					for _, b in ipairs(billboardCache[ent]) do
						pcall(function() b:Destroy() end)
					end
					billboardCache[ent] = nil
				end
				for _, obj in v do
					pcall(function()
						obj.Visible = false
						obj:Remove()
					end)
				end
			end
		end
	}

	local Updated = {
		Normal = function(ent)
			local nametag = Reference[ent]
			if not nametag then return end

			local now = tick()
			if lastUpdate[ent] and (now - lastUpdate[ent]) < 0.2 then return end
			lastUpdate[ent] = now

			Sizes[ent] = nil
			local bossDisplayName = ent.NPC and ent.Character and getBossDisplayName(ent) or nil
			local entityName = bossDisplayName or (ent.Player and nil) or ent.Character.Name
			Strings[ent] = ent.Player and (DisplayName.Enabled and ent.Player.DisplayName or ent.Player.Name) or entityName

			if Health.Enabled then
				Strings[ent] = Strings[ent]..' '..healthRich(ent)
			end

			if Distance.Enabled then
				Strings[ent] = '[%s] ' .. Strings[ent]
			end

			if Equipment.Enabled and ent.Player then
				if not store.inventories[ent.Player] and bedwars.getInventory then
					local fetched = bedwars.getInventory(ent.Player)
					if fetched then store.inventories[ent.Player] = fetched end
				end
				local inventory = store.inventories[ent.Player] or {hand = nil, armor = {}}
				local handItem = inventory.hand
				local kit = ent.Player:GetAttribute('PlayingAsKits')
				local handImage = bedwars.getIcon(handItem or { itemType = '' }, true)
				local chestImage = bedwars.getIcon(inventory.armor and inventory.armor[5] or { itemType = '' }, true)
				if kit == 'tinker' then
					local level = ent.Player:GetAttribute('TinkerMachineLevel')
					if level and level >= 1 and level <= 5 then
						local mechImg = getChainsawImage(level)
						if mechImg and mechImg ~= '' then
							chestImage = mechImg
						end
					end
				end
				local currentEquip = {
					tostring(handItem and handItem.itemType or ''),
					tostring((inventory.armor and inventory.armor[4] and inventory.armor[4].itemType) or ''),
					tostring((inventory.armor and inventory.armor[5] and inventory.armor[5].itemType) or ''),
					tostring((inventory.armor and inventory.armor[6] and inventory.armor[6].itemType) or '')
				}
				local equipKey = table.concat(currentEquip, "|")
				if equipmentCache[ent] ~= equipKey then
					equipmentCache[ent] = equipKey
					if nametag.Hand then
						nametag.Hand.Image = handImage
						if nametag.Hand.Amt then
							local a = handItem and handItem.amount
							nametag.Hand.Amt.Text = (a and a > 1) and tostring(a) or ''
						end
					end
					if nametag.Helmet then
						nametag.Helmet.Image = bedwars.getIcon(inventory.armor and inventory.armor[4] or { itemType = '' }, true)
					end
					if nametag.Chestplate then
						nametag.Chestplate.Image = chestImage
					end
					if nametag.Boots then
						nametag.Boots.Image = bedwars.getIcon(inventory.armor and inventory.armor[6] or { itemType = '' }, true)
					end
				end
			end

			local size = getfontsize(removeTags(Strings[ent]), nametag.TextSize, nametag.FontFace, vector2new(100000, 100000))
			nametag.Size = udim2fromOffset(size.X + 8, size.Y + 7)
			nametag.Text = Strings[ent]
			nametag.TextColor3 = getTeamColor(ent) or color3fromHSV(Color.Hue, Color.Sat, Color.Value)
		end,

		Drawing = function(ent)
			local nametag = Reference[ent]
			if nametag then
				if vape.ThreadFix then setthreadidentity(8) end
				Sizes[ent] = nil
				local bossDisplayName = ent.NPC and ent.Character and getBossDisplayName(ent) or nil
				local entityName = bossDisplayName or (ent.Player and nil) or ent.Character.Name
				Strings[ent] = ent.Player and (DisplayName.Enabled and ent.Player.DisplayName or ent.Player.Name) or entityName

				if Health.Enabled then
					Strings[ent] = Strings[ent]..' '..healthPlain(ent)
					nametag.Text.Color = getHealthColor(ent)
				end

				if Distance.Enabled then
					Strings[ent] = '[%s] ' .. Strings[ent]
					nametag.Text.Text = entitylib.isAlive and string_format(Strings[ent], math_floor((entitylib.character.RootPart.Position - ent.RootPart.Position).Magnitude)) or Strings[ent]
				else
					nametag.Text.Text = Strings[ent]
				end

				if ShowKits.Enabled and ent.Player then
					local kit = ent.Player:GetAttribute('PlayingAsKits')
					if kit then
						local kitName = kit:gsub("_", " "):gsub("^%l", string.upper)
						nametag.Text.Text = nametag.Text.Text .. ' (' .. kitName .. ')'
					end
				end

				nametag.BG.Size = vector2new(nametag.Text.TextBounds.X + 8, nametag.Text.TextBounds.Y + 7)
				if not Health.Enabled then
					nametag.Text.Color = getTeamColor(ent) or color3fromHSV(Color.Hue, Color.Sat, Color.Value)
				end
			end
		end
	}

	local ColorFunc = {
		Normal = function(hue, sat, val)
			local color = color3fromHSV(hue, sat, val)
			for i, v in Reference do
				v.TextColor3 = getTeamColor(i) or color
			end
		end,
		Drawing = function(hue, sat, val)
			local color = color3fromHSV(hue, sat, val)
			for i, v in Reference do
				if not Health.Enabled then
					v.Text.Color = getTeamColor(i) or color
				end
			end
		end
	}

	local frameCounter = 0
	Loop = {
		Normal = function()
			frameCounter = frameCounter + 1
			local skipVisCheck = frameCounter % 2 ~= 0
			local updateDistText = frameCounter % 3 == 0
			local updateEquipment = frameCounter % 30 == 0
			local forceEquip = frameCounter % 150 == 0
			local updateKit = frameCounter % 30 == 0
			local updateDistanceText = frameCounter % 6 == 0
			local myPos = entitylib.isAlive and entitylib.character.RootPart and entitylib.character.RootPart.Position

			for ent, nametag in Reference do
				if not ent.RootPart or not ent.Character or not ent.Character.Parent or (ent.Health ~= nil and ent.Health <= 0) then
					nametag.Visible = false
					continue
				end
				if DistanceCheck.Enabled then
					local distance = myPos and (myPos - ent.RootPart.Position).Magnitude or math_huge
					if distance < DistanceLimit.ValueMin or distance > DistanceLimit.ValueMax then
						nametag.Visible = false
						continue
					end
				end

				local headPos, headVis = gameCamera:WorldToViewportPoint(ent.RootPart.Position + vector3new(0, ent.HipHeight + 1, 0))
				if not skipVisCheck then
					nametag.Visible = headVis
				end
				if not nametag.Visible or not headVis then continue end
				nametag.Position = udim2fromOffset(headPos.X, headPos.Y)

				if Health.Enabled and (frameCounter % 2 == 0) then
					local hp = healthRich(ent)
					if healthCache[ent] ~= hp then
						healthCache[ent] = hp
						local baseName = ent.Player and (DisplayName.Enabled and ent.Player.DisplayName or ent.Player.Name) or (getBossDisplayName(ent) or (ent.Character and ent.Character.Name)) or ''
						Strings[ent] = baseName..' '..hp
						if Distance.Enabled then
							Strings[ent] = '[%s] ' .. Strings[ent]
						else
							nametag.Text = Strings[ent]
							local size = getfontsize(removeTags(nametag.Text), nametag.TextSize, nametag.FontFace, vector2new(100000, 100000))
							nametag.Size = udim2fromOffset(size.X + 8, size.Y + 7)
						end
						Sizes[ent] = nil
					end
				end

				if Distance.Enabled and updateDistText then
					local mag = myPos and math_floor((myPos - ent.RootPart.Position).Magnitude) or 0
					if Sizes[ent] ~= mag then
						nametag.Text = string_format(Strings[ent], mag)
						if updateDistanceText then
							local size = getfontsize(removeTags(nametag.Text), nametag.TextSize, nametag.FontFace, vector2new(100000, 100000))
							nametag.Size = udim2fromOffset(size.X + 8, size.Y + 7)
						end
						Sizes[ent] = mag
					end
				end

				if Equipment.Enabled and (updateEquipment or forceEquip) then
					if ent.Player and not store.inventories[ent.Player] and bedwars.getInventory then
						local fetched = bedwars.getInventory(ent.Player)
						if fetched then store.inventories[ent.Player] = fetched end
					end
					if ent.Player and store.inventories[ent.Player] then
						local inventory = store.inventories[ent.Player]
						local handItem = inventory.hand
						local currentEquip = {
							(handItem and handItem.itemType) or '',
							(inventory.armor and inventory.armor[4] and inventory.armor[4].itemType) or '',
							(inventory.armor and inventory.armor[5] and inventory.armor[5].itemType) or '',
							(inventory.armor and inventory.armor[6] and inventory.armor[6].itemType) or ''
						}
						local equipKey = table.concat(currentEquip, "|")
						local iconsBlank = nametag.Hand and (nametag.Hand.Image == '' or nametag.Hand.Image == nil)
						if equipmentCache[ent] ~= equipKey or forceEquip or (iconsBlank and equipKey ~= "|||") then
							local kit = ent.Player:GetAttribute('PlayingAsKits')
							local handImage = bedwars.getIcon(handItem or { itemType = '' }, true)
							local chestImage = bedwars.getIcon(inventory.armor and inventory.armor[5] or { itemType = '' }, true)
							if kit == 'tinker' then
								local level = ent.Player:GetAttribute('TinkerMachineLevel')
								if level and level >= 1 and level <= 5 then
									local mechImg = getChainsawImage(level)
									if mechImg and mechImg ~= '' then
										chestImage = mechImg
									end
								end
							end
							equipmentCache[ent] = equipKey
							if nametag.Hand then
								nametag.Hand.Image = handImage
								if nametag.Hand.Amt then
									local a = handItem and handItem.amount
									nametag.Hand.Amt.Text = (a and a > 1) and tostring(a) or ''
								end
							end
							if nametag.Helmet then
								nametag.Helmet.Image = bedwars.getIcon(inventory.armor and inventory.armor[4] or { itemType = '' }, true)
							end
							if nametag.Chestplate then
								nametag.Chestplate.Image = chestImage
							end
							if nametag.Boots then
								nametag.Boots.Image = bedwars.getIcon(inventory.armor and inventory.armor[6] or { itemType = '' }, true)
							end
						end
					elseif ent.Player then
						equipmentCache[ent] = nil
					end
				end

				if ShowKits.Enabled and updateKit then
					local kitIcon = nametag:FindFirstChild('KitIcon')
					if kitIcon and ent.Player then
						local kit = ent.Player:GetAttribute('PlayingAsKits')
						local meta = bedwars.BedwarsKitMeta and kit and bedwars.BedwarsKitMeta[kit]
						local newKitImage = (meta and meta.renderImage) or kitImageIds[kit] or kitImageIds['none']
						if kitCache[ent] ~= newKitImage then
							kitIcon.Image = newKitImage
							kitCache[ent] = newKitImage
						end
					end
				end
			end
		end,

		Drawing = function()
			frameCounter = frameCounter + 1
			local skipFrame = frameCounter % 2 ~= 0

			for ent, nametag in Reference do
				if not ent.RootPart or (ent.Health ~= nil and ent.Health <= 0) then
					if not nametag:GetAttribute('DeadHidden') then
						nametag:SetAttribute('DeadHidden', true)
						for _, child in nametag:GetChildren() do
							if child:IsA('GuiObject') then child.Visible = false end
						end
					end
					continue
				end
				if nametag:GetAttribute('DeadHidden') then
					nametag:SetAttribute('DeadHidden', nil)
					for _, child in nametag:GetChildren() do
						if child:IsA('GuiObject') then child.Visible = true end
					end
				end
				if DistanceCheck.Enabled then
					local distance = entitylib.isAlive and (entitylib.character.RootPart.Position - ent.RootPart.Position).Magnitude or math_huge
					if distance < DistanceLimit.ValueMin or distance > DistanceLimit.ValueMax then
						nametag.Text.Visible = false
						nametag.BG.Visible = false
						continue
					end
				end

				local headPos, headVis = gameCamera:WorldToViewportPoint(ent.RootPart.Position + vector3new(0, ent.HipHeight + 1, 0))
				nametag.Text.Visible = headVis
				nametag.BG.Visible = headVis
				if not headVis then continue end
				if skipFrame then continue end

				if Health.Enabled then
					nametag.Text.Color = getHealthColor(ent)
					local hp = healthPlain(ent)
					if healthCache[ent] ~= hp then
						healthCache[ent] = hp
						local baseName = ent.Player and (DisplayName.Enabled and ent.Player.DisplayName or ent.Player.Name) or (getBossDisplayName(ent) or (ent.Character and ent.Character.Name)) or ''
						local built = baseName..' '..hp
						if ShowKits.Enabled and ent.Player then
							local kit = ent.Player:GetAttribute('PlayingAsKits')
							if kit then
								built = built..' ('..(kit:gsub('_', ' '):gsub('^%l', string.upper))..')'
							end
						end
						if Distance.Enabled then
							Strings[ent] = '[%s] '..built
						else
							Strings[ent] = built
							nametag.Text.Text = built
							nametag.BG.Size = vector2new(nametag.Text.TextBounds.X + 8, nametag.Text.TextBounds.Y + 7)
						end
						Sizes[ent] = nil
					end
				end

				if Distance.Enabled then
					local mag = entitylib.isAlive and math_floor((entitylib.character.RootPart.Position - ent.RootPart.Position).Magnitude) or 0
					if Sizes[ent] ~= mag then
						nametag.Text.Text = string_format(Strings[ent], mag)
						nametag.BG.Size = vector2new(nametag.Text.TextBounds.X + 8, nametag.Text.TextBounds.Y + 7)
						Sizes[ent] = mag
					end
				end

				nametag.BG.Position = vector2new(headPos.X - (nametag.BG.Size.X / 2), headPos.Y - nametag.BG.Size.Y)
				nametag.Text.Position = nametag.BG.Position + vector2new(4, 3)
			end
		end
	}

	NameTags = vape.Categories.Render:CreateModule({
		Name = 'NameTags',
		Function = function(callback)
			nameTagRun += 1
			local myRun = nameTagRun
			if callback then
				methodused = 'Normal'
				frameCounter = 0

				if Removed[methodused] then
					NameTags:Clean(entitylib.Events.EntityRemoved:Connect(Removed[methodused]))
				end

				if Added[methodused] then
					for _, v in entitylib.List do
						if Reference[v] then Removed[methodused](v) end
						pcall(Added[methodused], v)
					end
					task.spawn(function()
						task.wait(1)
						if not NameTags.Enabled or myRun ~= nameTagRun then return end
						for _, v in entitylib.List do
							if Reference[v] then Removed[methodused](v) end
							pcall(Added[methodused], v)
						end
					end)
					NameTags:Clean(entitylib.Events.EntityAdded:Connect(function(ent)
						task.spawn(function()
							task.wait(0.5)
							if not NameTags.Enabled or myRun ~= nameTagRun then return end
							if not ent.Character or not ent.Character.Parent then
								if Reference[ent] then Removed[methodused](ent) end
								return
							end
							if Reference[ent] then Removed[methodused](ent) end
							pcall(Added[methodused], ent)
						end)
					end))
					NameTags:Clean(playersService.PlayerAdded:Connect(function(p)
						NameTags:Clean(p.CharacterAdded:Connect(function()
							task.delay(0.3, function()
								if not NameTags.Enabled or myRun ~= nameTagRun then return end
								for _, v in entitylib.List do
									if v.Player == p and not Reference[v] then
										pcall(Added[methodused], v)
									end
								end
							end)
						end))
					end))
				end

				if Updated[methodused] then
					NameTags:Clean(entitylib.Events.EntityUpdated:Connect(function(ent)
						local show = shouldShow(ent)
						if show and not Reference[ent] then
							pcall(Added[methodused], ent)
							return
						elseif not show and Reference[ent] then
							Removed[methodused](ent)
							return
						end
						if Reference[ent] and charCache[ent] ~= ent.Character then
							Removed[methodused](ent)
							pcall(Added[methodused], ent)
							return
						end
						Updated[methodused](ent)
					end))
					for _, v in entitylib.List do
						pcall(Updated[methodused], v)
					end
				end

				if ColorFunc[methodused] then
					NameTags:Clean(vape.Categories.Friends.ColorUpdate.Event:Connect(function()
						ColorFunc[methodused](Color.Hue, Color.Sat, Color.Value)
					end))
				end

				if Loop[methodused] then
					NameTags:Clean(runService.RenderStepped:Connect(Loop[methodused]))
				end

				loadStatusMeta()
				task.spawn(function()
					while NameTags.Enabled and myRun == nameTagRun do
						task.wait(0.2)
						if StatusEffects.Enabled then
							for ent in statusRows do
								refreshStatus(ent)
							end
						end
					end
				end)

				if Added[methodused] then
					task.spawn(function()
						while NameTags.Enabled and myRun == nameTagRun do
							task.wait(0.5)
							if not NameTags.Enabled or myRun ~= nameTagRun then break end
							local tracked = {}
							for _, v in entitylib.List do
								tracked[v] = true
							end
							for v in Reference do
								if not tracked[v] or not v.Character or not v.Character.Parent then
									pcall(Removed[methodused], v)
								end
							end
							for _, v in entitylib.List do
								if v.Character and v.Character.Parent and shouldShow(v) then
									if not Reference[v] then
										pcall(Added[methodused], v)
									elseif charCache[v] ~= v.Character then
										Removed[methodused](v)
										pcall(Added[methodused], v)
									end
								end
							end
						end
					end)
				end
			else
				if Removed[methodused] then
					for i in Reference do
						Removed[methodused](i)
					end
				end
				lastUpdate = {}
				kitCache = {}
				equipmentCache = {}
				enchantCache = {}
				healthCache = {}
				enchantConnections = {}
				statusConnections = {}
				kitTrackerConnections = {}
				for _, list in pairs(billboardCache) do
					for _, b in ipairs(list) do
						pcall(function() b:Destroy() end)
					end
				end
				billboardCache = {}
			end
		end,
		Tooltip = 'renders nametags on entities through walls.'
	})

	Targets = NameTags:CreateTargets({
		Players = true,
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	FontOption = NameTags:CreateFont({
		Name = 'Font',
		Blacklist = 'Arial',
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	Color = NameTags:CreateColorSlider({
		Name = 'Player Color',
		Function = function(hue, sat, val)
			if NameTags.Enabled and ColorFunc[methodused] then
				ColorFunc[methodused](hue, sat, val)
			end
		end
	})

	Scale = NameTags:CreateSlider({
		Name = 'Scale',
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end,
		Default = 1,
		Min = 0.1,
		Max = 1.5,
		Decimal = 10
	})

	Background = NameTags:CreateSlider({
		Name = 'Transparency',
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end,
		Default = 0.5,
		Min = 0,
		Max = 1,
		Decimal = 10
	})

	Health = NameTags:CreateToggle({
		Name = 'Health',
		Function = function(callback)
			HealthColorToggle.Object.Visible = callback
			HealthColorFull.Object.Visible = callback and HealthColorToggle.Enabled
			HealthColorMid.Object.Visible = callback and HealthColorToggle.Enabled
			HealthColorLow.Object.Visible = callback and HealthColorToggle.Enabled
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	HealthColorToggle = NameTags:CreateToggle({
		Name = 'Custom Health Colors',
		Darker = true,
		Visible = false,
		Function = function(callback)
			HealthColorFull.Object.Visible = callback
			HealthColorMid.Object.Visible = callback
			HealthColorLow.Object.Visible = callback
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	HealthColorFull = NameTags:CreateColorSlider({
		Name = 'Full HP Color',
		Darker = true,
		Visible = false,
		DefaultHue = 0.4,
		DefaultSat = 0.89,
		DefaultValue = 0.75,
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	HealthColorMid = NameTags:CreateColorSlider({
		Name = 'Mid HP Color',
		Darker = true,
		Visible = false,
		DefaultHue = 0.15,
		DefaultSat = 0.89,
		DefaultValue = 0.75,
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	HealthColorLow = NameTags:CreateColorSlider({
		Name = 'Low HP Color',
		Darker = true,
		Visible = false,
		DefaultHue = 0,
		DefaultSat = 0.89,
		DefaultValue = 0.75,
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	Distance = NameTags:CreateToggle({
		Name = 'Distance',
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	Equipment = NameTags:CreateToggle({
		Name = 'Equipment',
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	ShowKits = NameTags:CreateToggle({
		Name = 'Show Kits',
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end,
	})

	KitTracker = NameTags:CreateToggle({
		Name = 'Kit Tracker',
		Tooltip = 'shows stats for certain kits on a player',
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	Rank = NameTags:CreateToggle({
		Name = 'Rank',
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	DeviceIcon = NameTags:CreateToggle({
		Name = 'Device Icon',
		Tooltip = 'shows what device the player is using',
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	StatusEffects = NameTags:CreateToggle({
		Name = 'Status Effects',
		Default = true,
		Tooltip = 'shows all status effects next to the name like gloop, frost, zapped with its level, static charge, execute and potions, other enchants are not included',
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	Enchant = NameTags:CreateToggle({
		Name = 'Enchant',
		Tooltip = 'shows the player current enchant',
		Default = true,
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	DisplayName = NameTags:CreateToggle({
		Name = 'Use Displayname',
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end,
		Default = true
	})

	Teammates = NameTags:CreateToggle({
		Name = 'Priority Only',
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end,
		Default = true
	})

	Boss = NameTags:CreateToggle({
		Name = 'Boss',
		Tooltip = 'nametags for titan and bhaa (really good if u use health too!!)',
		Function = function()
			if NameTags.Enabled then
				NameTags:Toggle()
				NameTags:Toggle()
			end
		end
	})

	DistanceCheck = NameTags:CreateToggle({
		Name = 'Distance Check',
		Function = function(callback)
			DistanceLimit.Object.Visible = callback
		end
	})

	DistanceLimit = NameTags:CreateTwoSlider({
		Name = 'Player Distance',
		Min = 0,
		Max = 256,
		DefaultMin = 0,
		DefaultMax = 64,
		Darker = true,
		Visible = false
	})

	task.defer(function()
		if DistanceLimit and DistanceLimit.Object then
			DistanceLimit.Object.Visible = false
		end
		if HealthColorToggle and HealthColorToggle.Object then
			HealthColorToggle.Object.Visible = false
		end
		if HealthColorFull and HealthColorFull.Object then
			HealthColorFull.Object.Visible = false
		end
		if HealthColorMid and HealthColorMid.Object then
			HealthColorMid.Object.Visible = false
		end
		if HealthColorLow and HealthColorLow.Object then
			HealthColorLow.Object.Visible = false
		end
	end)
end)

run(function()
	local GeneratorESP
	local DiamondToggle
	local EmeraldToggle
	local TeamGenToggle
	local ShowOwnTeamGen
	local ShowEnemyTeamGen
	local UIStyle
	local CompactDiamondToggle
	local CompactEmeraldToggle
	local CollectionService = collectionService
	local RunService = runService
	local Reference = {}
	local Folder = Instance.new('Folder')
	Folder.Parent = vape.gui
	local CompactFolder = Instance.new('Folder')
	CompactFolder.Parent = vape.gui
	local teamColors = getgenv().aeroTeamColors

	local generatorTypes = {
		diamond = {
			keywords = {'diamond'},
			color = Color3.fromRGB(85, 200, 255),
			icon = 'diamond',
			displayName = 'Diamond',
			isTeamGen = false
		},
		emerald = {
			keywords = {'emerald'},
			color = Color3.fromRGB(0, 255, 100),
			icon = 'emerald',
			displayName = 'Emerald',
			isTeamGen = false
		}
	}

	local compactUI = Instance.new('ScreenGui')
	compactUI.Name = 'GeneratorCompactUI'
	compactUI.Parent = vape.gui
	compactUI.Enabled = false
	compactUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	compactUI.DisplayOrder = 10
	compactUI.ResetOnSpawn = false

	local mainFrame = Instance.new('Frame')
	mainFrame.Name = 'MainFrame'
	mainFrame.Parent = compactUI
	mainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	mainFrame.BackgroundTransparency = 0.3
	mainFrame.BorderSizePixel = 0
	mainFrame.Position = UDim2.new(1, -8, 1, -8)
	mainFrame.Size = UDim2.new(0, 120, 0, 100)
	mainFrame.AnchorPoint = Vector2.new(1, 1)

	local uicorner = Instance.new('UICorner')
	uicorner.CornerRadius = UDim.new(0, 8)
	uicorner.Parent = mainFrame

	local title = Instance.new('TextLabel')
	title.Name = 'Title'
	title.Parent = mainFrame
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 25)
	title.Position = UDim2.new(0, 0, 0, 5)
	title.Text = "GEN ESP"
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextSize = 14
	title.Font = Enum.Font.GothamBold
	title.TextStrokeTransparency = 0.5
	title.TextStrokeColor3 = Color3.new(0, 0, 0)

	local diamondFrame = Instance.new('Frame')
	diamondFrame.Name = 'DiamondFrame'
	diamondFrame.Parent = mainFrame
	diamondFrame.BackgroundTransparency = 1
	diamondFrame.Size = UDim2.new(1, -20, 0, 25)
	diamondFrame.Position = UDim2.new(0, 10, 0, 35)

	local diamondIcon = Instance.new('ImageLabel')
	diamondIcon.Name = 'DiamondIcon'
	diamondIcon.Parent = diamondFrame
	diamondIcon.BackgroundTransparency = 1
	diamondIcon.Size = UDim2.new(0, 18, 0, 18)
	diamondIcon.Position = UDim2.new(0, 0, 0.5, -9)
	diamondIcon.Image = bedwars.getIcon({itemType = 'diamond'}, true)

	local diamondTimer = Instance.new('TextLabel')
	diamondTimer.Name = 'DiamondTimer'
	diamondTimer.Parent = diamondFrame
	diamondTimer.BackgroundTransparency = 1
	diamondTimer.Size = UDim2.new(1, -25, 1, 0)
	diamondTimer.Position = UDim2.new(0, 25, 0, 0)
	diamondTimer.Text = "00"
	diamondTimer.TextColor3 = Color3.fromRGB(85, 200, 255)
	diamondTimer.TextSize = 18
	diamondTimer.Font = Enum.Font.GothamBold
	diamondTimer.TextXAlignment = Enum.TextXAlignment.Left

	local emeraldFrame = Instance.new('Frame')
	emeraldFrame.Name = 'EmeraldFrame'
	emeraldFrame.Parent = mainFrame
	emeraldFrame.BackgroundTransparency = 1
	emeraldFrame.Size = UDim2.new(1, -20, 0, 25)
	emeraldFrame.Position = UDim2.new(0, 10, 0, 65)

	local emeraldIcon = Instance.new('ImageLabel')
	emeraldIcon.Name = 'EmeraldIcon'
	emeraldIcon.Parent = emeraldFrame
	emeraldIcon.BackgroundTransparency = 1
	emeraldIcon.Size = UDim2.new(0, 18, 0, 18)
	emeraldIcon.Position = UDim2.new(0, 0, 0.5, -9)
	emeraldIcon.Image = bedwars.getIcon({itemType = 'emerald'}, true)

	local emeraldTimer = Instance.new('TextLabel')
	emeraldTimer.Name = 'EmeraldTimer'
	emeraldTimer.Parent = emeraldFrame
	emeraldTimer.BackgroundTransparency = 1
	emeraldTimer.Size = UDim2.new(1, -25, 1, 0)
	emeraldTimer.Position = UDim2.new(0, 25, 0, 0)
	emeraldTimer.Text = "00"
	emeraldTimer.TextColor3 = Color3.fromRGB(0, 255, 100)
	emeraldTimer.TextSize = 18
	emeraldTimer.Font = Enum.Font.GothamBold
	emeraldTimer.TextXAlignment = Enum.TextXAlignment.Left

	local diamondTimes = {}
	local emeraldTimes = {}

	local function getMyTeamId()
		local myTeam = lplr:GetAttribute('Team')
		if myTeam == nil then return nil end
		return tonumber(myTeam)
	end

	local function getGeneratorTeamId(generatorId)
		local teamNum = string.match(generatorId, "^(%d+)_generator")
		if teamNum then
			return tonumber(teamNum)
		end
		return nil
	end

	local function isTeamGenerator(generatorId)
		return string.match(generatorId, "^%d+_generator") ~= nil
	end

	local function getGeneratorType(generatorId)
		local idLower = string.lower(generatorId)

		if isTeamGenerator(generatorId) then
			return 'teamgen', {
				color = Color3.fromRGB(200, 200, 200),
				icon = 'iron',
				displayName = 'Team Gen',
				isTeamGen = true
			}
		end

		for genType, config in pairs(generatorTypes) do
			for _, keyword in ipairs(config.keywords) do
				if idLower:find(keyword) then
					return genType, config
				end
			end
		end
		return nil, nil
	end

	local function isGeneratorEnabled(genType, teamId)
		if genType == 'diamond' then
			return DiamondToggle.Enabled
		elseif genType == 'emerald' then
			return EmeraldToggle.Enabled
		elseif genType == 'teamgen' then
			if not TeamGenToggle.Enabled then return false end
			local myTeamId = getMyTeamId()
			if not myTeamId or not teamId then return TeamGenToggle.Enabled end
			if teamId == myTeamId then
				return ShowOwnTeamGen.Enabled
			else
				return ShowEnemyTeamGen.Enabled
			end
		end
		return false
	end

	local function getProperIcon(iconType)
		local icon = bedwars.getIcon({itemType = iconType}, true)
		if not icon or icon == "" then return nil end
		return icon
	end

	local function getTierText(generatorAdornee)
		if not generatorAdornee then return nil end
		if generatorAdornee.Name ~= 'GeneratorAdornee' then return nil end
		local reactTree = generatorAdornee:FindFirstChild('RoactTree')
		if not reactTree then return nil end
		local teamApp = reactTree:FindFirstChild('TeamOreGeneratorApp')
		if not teamApp then return nil end
		local globalGen = teamApp:FindFirstChild('GlobalOreGenerator')
		if globalGen then
			for _, child in pairs(globalGen:GetDescendants()) do
				if child:IsA('TextLabel') then
					local text = child.Text
					if text:find("Tier") or text:match("^[IVX]+$") or text == "0" then
						return child
					end
				end
			end
		end
		local teamGenMain = teamApp:FindFirstChild('TeamGenMain')
		if teamGenMain then
			for _, child in pairs(teamGenMain:GetDescendants()) do
				if child:IsA('TextLabel') then
					local text = child.Text
					if text:find("Tier") or text:match("^[IVX]+$") or text == "0" then
						return child
					end
				end
			end
		end
		return nil
	end

	local function extractTierLevel(tierText)
		if not tierText or tierText == "" then return "0" end
		if tierText == "0" then return "0" end
		local tierMatch = tierText:match("Tier%s+([IVX]+)")
		if tierMatch then return tierMatch end
		if tierText:match("^[IVX]+$") then return tierText end
		local numTier = tierText:match("Tier%s+(%d+)")
		if numTier then
			local num = tonumber(numTier)
			if num == 0 then return "0"
			elseif num == 1 then return "I"
			elseif num == 2 then return "II"
			elseif num == 3 then return "III"
			end
		end
		return "0"
	end

	local function getCountdownText(generatorAdornee)
		if not generatorAdornee then return nil end
		if generatorAdornee.Name ~= 'GeneratorAdornee' then return nil end
		local reactTree = generatorAdornee:FindFirstChild('RoactTree')
		if not reactTree then return nil end
		local teamApp = reactTree:FindFirstChild('TeamOreGeneratorApp')
		if not teamApp then return nil end
		local globalGen = teamApp:FindFirstChild('GlobalOreGenerator')
		if not globalGen then return nil end
		local countdown = globalGen:FindFirstChild('Countdown')
		if not countdown then return nil end
		local textLabel = countdown:FindFirstChild('Text')
		if not textLabel then
			if countdown:IsA('TextLabel') then return countdown end
			return nil
		end
		return textLabel
	end

	local function extractSecondsFromText(text)
		if not text or text == "" then return 0 end
		local seconds = text:match("%[(%d+)%]")
		if seconds then return tonumber(seconds) or 0 end
		local justNumber = text:match("(%d+)")
		if justNumber then return tonumber(justNumber) or 0 end
		return 0
	end

	local resourceDrops = {}
	local function getResourceCount(position, resourceType)
		local count = 0
		for _, drop in pairs(resourceDrops) do
			if drop:FindFirstChild('Handle') then
				local dropName = drop.Name:lower()
				if dropName:find(resourceType) then
					local dist = (drop.Handle.Position - position).Magnitude
					if dist <= 10 then
						local amount = drop:GetAttribute('Amount') or 1
						count = count + amount
					end
				end
			end
		end
		return count
	end

	local CompactGenerators = {}

	local function rebuildCompactGenerators()
		table.clear(CompactGenerators)
		scanDescendants(workspace, function(obj)
			if obj.Name == 'GeneratorAdornee' then
				local ok, generatorId = pcall(function() return obj:GetAttribute('Id') end)
				if ok and generatorId and type(generatorId) == 'string' and generatorId ~= '' then
					local genType = getGeneratorType(generatorId)
					if genType == 'diamond' or genType == 'emerald' then
						table.insert(CompactGenerators, {obj = obj, genType = genType})
					end
				end
			end
		end, GeneratorESP)
	end

	local function updateCompactUI()
		if not GeneratorESP.Enabled or UIStyle.Value ~= 'Compact' then
			compactUI.Enabled = false
			return
		end
		compactUI.Enabled = true
		local bestDiamondTime = math.huge
		local bestEmeraldTime = math.huge
		for i = #CompactGenerators, 1, -1 do
			local entry = CompactGenerators[i]
			if not entry.obj or not entry.obj.Parent then
				table.remove(CompactGenerators, i)
				continue
			end
			local countdownText = getCountdownText(entry.obj)
			if countdownText and countdownText.Text then
				local timeLeft = extractSecondsFromText(countdownText.Text)
				if entry.genType == 'diamond' and timeLeft > 0 and timeLeft < bestDiamondTime then
					bestDiamondTime = timeLeft
				elseif entry.genType == 'emerald' and timeLeft > 0 and timeLeft < bestEmeraldTime then
					bestEmeraldTime = timeLeft
				end
			end
		end
		local showDiamond = CompactDiamondToggle and CompactDiamondToggle.Enabled
		local showEmerald = CompactEmeraldToggle and CompactEmeraldToggle.Enabled

		if not showDiamond and not showEmerald then
			compactUI.Enabled = false
			return
		end

		diamondFrame.Visible = showDiamond
		emeraldFrame.Visible = showEmerald

		if showDiamond then
			diamondFrame.Position = UDim2.new(0, 10, 0, 35)
		end
		if showEmerald then
			emeraldFrame.Position = UDim2.new(0, 10, 0, showDiamond and 65 or 35)
		end

		diamondTimes[1] = bestDiamondTime ~= math.huge and bestDiamondTime or 0
		emeraldTimes[1] = bestEmeraldTime ~= math.huge and bestEmeraldTime or 0
		if bestDiamondTime == math.huge then
			diamondTimer.Text = "00"
		else
			diamondTimer.Text = string.format("%02d", bestDiamondTime)
			if bestDiamondTime <= 5 then
				diamondTimer.TextColor3 = Color3.fromRGB(255, 50, 50)
			elseif bestDiamondTime <= 10 then
				diamondTimer.TextColor3 = Color3.fromRGB(255, 165, 0)
			else
				diamondTimer.TextColor3 = Color3.fromRGB(85, 200, 255)
			end
		end
		if bestEmeraldTime == math.huge then
			emeraldTimer.Text = "00"
		else
			emeraldTimer.Text = string.format("%02d", bestEmeraldTime)
			if bestEmeraldTime <= 5 then
				emeraldTimer.TextColor3 = Color3.fromRGB(255, 50, 50)
			elseif bestEmeraldTime <= 10 then
				emeraldTimer.TextColor3 = Color3.fromRGB(255, 165, 0)
			else
				emeraldTimer.TextColor3 = Color3.fromRGB(0, 255, 100)
			end
		end
	end

	local function clearAllESP()
		Folder:ClearAllChildren()
		table.clear(Reference)
		compactUI.Enabled = false
	end

	local function createESP(generatorAdornee, genType, config, position, teamId)
		if not isGeneratorEnabled(genType, teamId) then return end
		if Reference[generatorAdornee] then return end

		if UIStyle.Value == 'Compact' then
			Reference[generatorAdornee] = {
				genType = genType,
				position = position,
				teamId = teamId,
				isTeamGen = config.isTeamGen
			}
			return
		end
		if not generatorAdornee or not generatorAdornee.Parent then return end

		local displayColor = config.color
		local teamName = nil
		if config.isTeamGen and teamId and teamColors[teamId] then
			displayColor = teamColors[teamId].color
			teamName = teamColors[teamId].name
		end

		local billboard = Instance.new('BillboardGui')
		billboard.Parent = Folder
		billboard.Name = 'generator-esp-' .. genType
		billboard.AlwaysOnTop = true
		billboard.ClipsDescendants = false
		billboard.Adornee = generatorAdornee
		billboard.Enabled = true  

		if config.isTeamGen then
			billboard.Size = UDim2.fromOffset(180, 55)
			billboard.StudsOffsetWorldSpace = Vector3.new(0, 5, 0)
		else
			billboard.Size = UDim2.fromOffset(80, 30)
			billboard.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
		end

		local blurOk, blur = pcall(addBlur, billboard)
		if blurOk and blur then
			blur.Visible = true
		end

		if config.isTeamGen and teamName then
			local dot = Instance.new('Frame')
			dot.Name = 'TeamDot'
			dot.Parent = billboard
			dot.Size = UDim2.fromOffset(8, 8)
			dot.Position = UDim2.new(0, 10, 0, 5)
			dot.BackgroundColor3 = displayColor
			dot.BorderSizePixel = 0
			local dotCorner = Instance.new('UICorner')
			dotCorner.CornerRadius = UDim.new(1, 0)
			dotCorner.Parent = dot

			local teamLabel = Instance.new('TextLabel')
			teamLabel.Name = 'TeamLabel'
			teamLabel.Parent = billboard
			teamLabel.BackgroundTransparency = 1
			teamLabel.Size = UDim2.new(1, 0, 0, 18)
			teamLabel.Position = UDim2.new(0, 0, 0, 0)
			teamLabel.Text = teamName
			teamLabel.TextColor3 = displayColor
			teamLabel.TextSize = 13
			teamLabel.Font = Enum.Font.GothamBold
			teamLabel.TextStrokeTransparency = 0.4
			teamLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
			teamLabel.TextXAlignment = Enum.TextXAlignment.Center
		end

		local frame = Instance.new('Frame')
		frame.Size = config.isTeamGen and UDim2.new(1, 0, 0, 35) or UDim2.fromScale(1, 1)
		frame.Position = config.isTeamGen and UDim2.new(0, 0, 0, 20) or UDim2.new(0, 0, 0, 0)
		frame.BackgroundColor3 = Color3.new(0, 0, 0)
		frame.BackgroundTransparency = 0.3
		frame.BorderSizePixel = 0
		frame.Parent = billboard

		if config.isTeamGen and teamId and teamColors[teamId] then
			local stripe = Instance.new('Frame')
			stripe.Name = 'TeamStripe'
			stripe.Parent = frame
			stripe.Size = UDim2.new(0, 3, 1, 0)
			stripe.Position = UDim2.new(0, 0, 0, 0)
			stripe.BackgroundColor3 = displayColor
			stripe.BorderSizePixel = 0
			local stripeCorner = Instance.new('UICorner')
			stripeCorner.CornerRadius = UDim.new(0, 3)
			stripeCorner.Parent = stripe
		end

		local uicorner2 = Instance.new('UICorner')
		uicorner2.CornerRadius = UDim.new(0, 6)
		uicorner2.Parent = frame

		if config.isTeamGen then
			local tierLabel = Instance.new('TextLabel')
			tierLabel.Name = 'Tier'
			tierLabel.Size = UDim2.new(0, 25, 1, 0)
			tierLabel.Position = UDim2.new(0, 8, 0, 0)
			tierLabel.BackgroundTransparency = 1
			tierLabel.Text = "0"
			tierLabel.TextColor3 = Color3.fromRGB(255, 255, 100)
			tierLabel.TextSize = 16
			tierLabel.Font = Enum.Font.GothamBold
			tierLabel.TextStrokeTransparency = 0.5
			tierLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
			tierLabel.Parent = frame

			local resources = {
				{name = 'iron',    color = Color3.fromRGB(200, 200, 200), icon = 'iron',    xOffset = 35},
				{name = 'diamond', color = Color3.fromRGB(85, 200, 255),  icon = 'diamond', xOffset = 85},
				{name = 'emerald', color = Color3.fromRGB(0, 255, 100),   icon = 'emerald', xOffset = 135}
			}

			local resourceLabels = {}
			for _, resource in ipairs(resources) do
				local iconImage = getProperIcon(resource.icon)
				if iconImage then
					local image = Instance.new('ImageLabel')
					image.Size = UDim2.fromOffset(18, 18)
					image.Position = UDim2.new(0, resource.xOffset, 0.5, 0)
					image.AnchorPoint = Vector2.new(0, 0.5)
					image.BackgroundTransparency = 1
					image.Image = iconImage
					image.Parent = frame
				end
				local countLabel = Instance.new('TextLabel')
				countLabel.Name = resource.name .. '_count'
				countLabel.Size = UDim2.new(0, 25, 1, 0)
				countLabel.Position = UDim2.new(0, resource.xOffset + 20, 0, 0)
				countLabel.BackgroundTransparency = 1
				countLabel.Text = "0"
				countLabel.TextColor3 = resource.color
				countLabel.TextSize = 16
				countLabel.Font = Enum.Font.GothamBold
				countLabel.TextStrokeTransparency = 0.5
				countLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
				countLabel.TextXAlignment = Enum.TextXAlignment.Left
				countLabel.Parent = frame
				resourceLabels[resource.name] = countLabel
			end

			Reference[generatorAdornee] = {
				billboard = billboard,
				tierLabel = tierLabel,
				ironLabel = resourceLabels.iron,
				diamondLabel = resourceLabels.diamond,
				emeraldLabel = resourceLabels.emerald,
				genType = genType,
				position = position,
				teamId = teamId,
				isTeamGen = true
			}
		else
			local iconImage = getProperIcon(config.icon)
			if iconImage then
				local image = Instance.new('ImageLabel')
				image.Size = UDim2.fromOffset(20, 20)
				image.Position = UDim2.new(0, 5, 0.5, 0)
				image.AnchorPoint = Vector2.new(0, 0.5)
				image.BackgroundTransparency = 1
				image.Image = iconImage
				image.Parent = frame
			end
			local timerLabel = Instance.new('TextLabel')
			timerLabel.Name = 'Timer'
			timerLabel.Size = UDim2.new(0, 30, 1, 0)
			timerLabel.Position = UDim2.new(0.5, 0, 0, 0)
			timerLabel.AnchorPoint = Vector2.new(0.5, 0)
			timerLabel.BackgroundTransparency = 1
			timerLabel.Text = "00"
			timerLabel.TextColor3 = displayColor
			timerLabel.TextSize = 18
			timerLabel.Font = Enum.Font.GothamBold
			timerLabel.TextStrokeTransparency = 0.5
			timerLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
			timerLabel.Parent = frame
			local amountLabel = Instance.new('TextLabel')
			amountLabel.Name = 'Amount'
			amountLabel.Size = UDim2.new(0, 20, 1, 0)
			amountLabel.Position = UDim2.new(1, -20, 0, 0)
			amountLabel.BackgroundTransparency = 1
			amountLabel.Text = "0"
			amountLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
			amountLabel.TextSize = 16
			amountLabel.Font = Enum.Font.GothamBold
			amountLabel.TextStrokeTransparency = 0.5
			amountLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
			amountLabel.Parent = frame
			Reference[generatorAdornee] = {
				billboard = billboard,
				timerLabel = timerLabel,
				amountLabel = amountLabel,
				genType = genType,
				position = position,
				teamId = teamId,
				isTeamGen = false
			}
		end
		billboard.Enabled = true
	end

	local function updateESP(generatorAdornee)
		local ref = Reference[generatorAdornee]
		if not ref then return end
		if UIStyle.Value == 'Compact' then return end

		if ref.isTeamGen then
			if ref.tierLabel then
				local tierTextLabel = getTierText(generatorAdornee)
				if tierTextLabel and tierTextLabel.Text then
					ref.tierLabel.Text = extractTierLevel(tierTextLabel.Text)
				else
					ref.tierLabel.Text = "0"
				end
			end
			if ref.ironLabel then
				ref.ironLabel.Text = tostring(getResourceCount(ref.position, 'iron'))
			end
			if ref.diamondLabel then
				ref.diamondLabel.Text = tostring(getResourceCount(ref.position, 'diamond'))
			end
			if ref.emeraldLabel then
				ref.emeraldLabel.Text = tostring(getResourceCount(ref.position, 'emerald'))
			end
		else
			local countdownText = getCountdownText(generatorAdornee)
			if countdownText and countdownText.Text then
				local timeLeft = extractSecondsFromText(countdownText.Text)
				if ref.timerLabel then
					ref.timerLabel.Text = string.format("%02d", timeLeft)
					if timeLeft <= 5 then
						ref.timerLabel.TextColor3 = Color3.fromRGB(255, 50, 50)
					elseif timeLeft <= 10 then
						ref.timerLabel.TextColor3 = Color3.fromRGB(255, 165, 0)
					else
						ref.timerLabel.TextColor3 = generatorTypes[ref.genType].color
					end
				end
			else
				if ref.timerLabel then
					ref.timerLabel.Text = "00"
					ref.timerLabel.TextColor3 = Color3.fromRGB(150, 150, 150)
				end
			end
			if ref.amountLabel then
				ref.amountLabel.Text = tostring(getResourceCount(ref.position, ref.genType))
			end
		end
	end

	local function processGeneratorAdornee(obj)
		if obj.Name ~= 'GeneratorAdornee' then return end
		local ok, generatorId = pcall(function() return obj:GetAttribute('Id') end)
		if not ok then return end
		if generatorId == nil then return end
		if type(generatorId) ~= 'string' then return end
		if generatorId == '' then return end

		local position = obj:GetPivot().Position
		local genType, config = getGeneratorType(generatorId)
		if not genType or not config then return end

		local teamId = getGeneratorTeamId(generatorId)
		if isGeneratorEnabled(genType, teamId) then
			createESP(obj, genType, config, position, teamId)
		end
	end

	local function findAllGenerators()
		scanDescendants(workspace, function(obj)
			pcall(processGeneratorAdornee, obj)
		end, GeneratorESP)
	end

	local function refreshESP()
		clearAllESP()
		if GeneratorESP.Enabled then
			findAllGenerators()
		end
	end

	local updateTimer = 0

	GeneratorESP = vape.Categories.Render:CreateModule({
		Name = 'GeneratorESP',
		Function = function(callback)
			if callback then
				findAllGenerators()
				rebuildCompactGenerators()

				GeneratorESP:Clean(workspace.DescendantAdded:Connect(function(obj)
					if not GeneratorESP.Enabled or obj.Name ~= 'GeneratorAdornee' then return end
					task.wait(0.2)
					if not GeneratorESP.Enabled or not obj.Parent then return end
					pcall(processGeneratorAdornee, obj)
					rebuildCompactGenerators()
				end))

				GeneratorESP:Clean(runService.Heartbeat:Connect(function(dt)
					if not GeneratorESP.Enabled then return end
					updateTimer = updateTimer + dt
					if updateTimer < 0.2 then return end
					updateTimer = 0
					if UIStyle.Value ~= 'Compact' then
						resourceDrops = CollectionService:GetTagged('ItemDrop')
					end
					for generatorAdornee, ref in pairs(Reference) do
						if generatorAdornee and generatorAdornee.Parent then
							updateESP(generatorAdornee)
						else
							if ref.billboard then ref.billboard:Destroy() end
							Reference[generatorAdornee] = nil
						end
					end
					updateCompactUI()
				end))

				GeneratorESP:Clean(workspace.DescendantRemoving:Connect(function(obj)
					if not GeneratorESP.Enabled then return end
					if Reference[obj] then
						if Reference[obj].billboard then Reference[obj].billboard:Destroy() end
						Reference[obj] = nil
					end
				end))
			else
				clearAllESP()
			end
		end,
		Tooltip = 'esp for generators showing timer and items count'
	})

	UIStyle = GeneratorESP:CreateDropdown({
		Name = 'UI Style',
		List = {'Original', 'Compact'},
		Default = 'Original',
		Function = function(val)
			local isOriginal = val == 'Original'
			if DiamondToggle then DiamondToggle.Object.Visible = isOriginal end
			if EmeraldToggle then EmeraldToggle.Object.Visible = isOriginal end
			if TeamGenToggle then TeamGenToggle.Object.Visible = isOriginal end
			if ShowOwnTeamGen then ShowOwnTeamGen.Object.Visible = isOriginal and TeamGenToggle.Enabled end
			if ShowEnemyTeamGen then ShowEnemyTeamGen.Object.Visible = isOriginal and TeamGenToggle.Enabled end
			if CompactDiamondToggle then CompactDiamondToggle.Object.Visible = not isOriginal end
			if CompactEmeraldToggle then CompactEmeraldToggle.Object.Visible = not isOriginal end
			refreshESP()
		end,
		Tooltip = 'pick between the norm billboard esp on generators or a ui with timers for generators '
	})

	DiamondToggle = GeneratorESP:CreateToggle({
		Name = 'Diamond',
		Function = function() refreshESP() end,
		Default = false,
		Visible = true
	})

	EmeraldToggle = GeneratorESP:CreateToggle({
		Name = 'Emerald',
		Function = function() refreshESP() end,
		Default = false,
		Visible = true
	})

	CompactDiamondToggle = GeneratorESP:CreateToggle({
		Name = 'Compact Diamond',
		Default = false,
		Visible = false,
		Function = function()
			refreshESP()
		end
	})

	CompactEmeraldToggle = GeneratorESP:CreateToggle({
		Name = 'Compact Emerald',
		Default = false,
		Visible = false,
		Function = function()
			refreshESP()
		end
	})

	TeamGenToggle = GeneratorESP:CreateToggle({
		Name = 'Team Generators',
		Function = function(callback)
			if ShowOwnTeamGen then ShowOwnTeamGen.Object.Visible = callback end
			if ShowEnemyTeamGen then ShowEnemyTeamGen.Object.Visible = callback end
			refreshESP()
		end,
		Default = true
	})

	ShowOwnTeamGen = GeneratorESP:CreateToggle({
		Name = 'Show Own Team',
		Function = function() refreshESP() end,
		Default = false,
		Visible = true
	})

	ShowEnemyTeamGen = GeneratorESP:CreateToggle({
		Name = 'Show Enemy Teams',
		Function = function() refreshESP() end,
		Default = true,
		Visible = true
	})
end)

run(function()
	local SkinChanger
	local KitDropdown
	local TypeDropdown
	local Options = {}
	local skins, families, groups, order = {}, {}, {}, {}
	local names, familyCategory = {}, {}
	local sounds = {}
	local added = setmetatable({}, {__mode = 'k'})
	local watching, lasthand, queued
	local tiers = {leather = true, chainmail = true, wood = true, stone = true, gold = true, iron = true, diamond = true, emerald = true}
	local categories = {'swords', 'projectiles', 'tools', 'misc'}

	local ItemSkinType = {}
	pcall(function()
		ItemSkinType = require(replicatedStorage.TS.games.bedwars['item-skin']['item-skin-types']).ItemSkinType
	end)

	local viewmodelCtrl
	local KitSkinCtrl
	pcall(function()
		local knit = require(replicatedStorage.rbxts_include.node_modules['@easy-games'].knit.src).KnitClient
		viewmodelCtrl = knit.Controllers.InventoryViewmodelController
		KitSkinCtrl = knit.Controllers.KitSkinController
	end)

	local RESKIN_NAME = 'LOCAL_ITEM_RESKIN'
	local state = {
		itemSkin = 'none',
		skinType = 'nightmare'
	}
	local TIER_LIST = {'gold', 'platinum', 'diamond', 'emerald', 'nightmare'}

	local ARCHER_BOW_ROT = CFrame.new(0, 0, 0) * CFrame.Angles(0, -52, math.rad(90))
	local ARCHER_CROSSBOW_ROT = CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(0), math.rad(80), math.rad(0))
	local ARCHER_HEADHUNTER_ROT = CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(0), 0)
	local STAFF_ROT = CFrame.Angles(0, math.rad(90), 0)
	local VIC_ROT = CFrame.new(0, -1.9, 0) * CFrame.Angles(0, math.rad(360), 0)
	local TRIDENT_ROT = CFrame.new(0, 0.5, 0.05) * CFrame.Angles(0, math.rad(180), 0)
	local LYLA_BOW_ROT = CFrame.new(0, 0, 0) * CFrame.Angles(30, -30, 183.56)
	local LYLA_CROSSBOW_ROT = CFrame.Angles(math.rad(0), math.rad(180), math.rad(0))
	local LYLA_HEADHUNTER_ROT = CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(0), 0)
	local CANNON_HAND_SCALE = 0.34
	local CANNON_PLACED_OFFSET = CFrame.new(0, -1.0, 0)
	local CANNON_TOOL_NAME = 'cannon'

	local CANNON_SKIN_NAMES = {
		['victorious cannon'] = {
			gold = 'cannon_gold_victorious',
			platinum = 'cannon_platinum_victorious',
			diamond = 'cannon_diamond_victorious',
			emerald = 'cannon_emerald_victorious',
			nightmare = 'cannon_nightmare_victorious'
		}
	}
	local CANNON_SOUND_NAMES = {
		gold = 'CANNON_FIRE_VICTORIOUS_NIGHTMARE',
		platinum = 'CANNON_FIRE_VICTORIOUS_NIGHTMARE',
		diamond = 'CANNON_FIRE_VICTORIOUS_DIAMOND',
		emerald = 'CANNON_FIRE_VICTORIOUS_EMERALD',
		nightmare = 'CANNON_FIRE_VICTORIOUS_NIGHTMARE'
	}

	local SKIN_OFFSETS = {}
	for _, t in TIER_LIST do
		SKIN_OFFSETS[t .. '_victorious_flower_bow'] = LYLA_BOW_ROT
		SKIN_OFFSETS[t .. '_victorious_flower_crossbow'] = LYLA_CROSSBOW_ROT
		SKIN_OFFSETS[t .. '_victorious_flower_headhunter'] = LYLA_HEADHUNTER_ROT
		SKIN_OFFSETS['tactical_headhunter_victorious_' .. t] = ARCHER_HEADHUNTER_ROT
		SKIN_OFFSETS['wood_bow_victorious_' .. t] = ARCHER_BOW_ROT
		SKIN_OFFSETS['tactical_crossbow_victorious_' .. t] = ARCHER_CROSSBOW_ROT
		SKIN_OFFSETS['victorious_' .. t .. '_triton'] = TRIDENT_ROT
		for _, s in {'', '_2', '_3'} do
			SKIN_OFFSETS[t .. '_victorious_wizard_staff' .. s] = STAFF_ROT
		end
	end
	for _, d in {'wood', 'stone', 'iron', 'diamond', 'emerald'} do
		SKIN_OFFSETS[d .. '_dao_victorious'] = VIC_ROT
	end

	local KIT_SKIN_MAP = {
		['victorious lyla'] = {gold = 'gold_victorious_lyla', platinum = 'platinum_victorious_lyla', diamond = 'diamond_victorious_lyla', emerald = 'emerald_victorious_lyla', nightmare = 'nightmare_victorious_lyla'},
		['victorious archer'] = {gold = 'archer_victorious_gold', platinum = 'archer_victorious_platinum', diamond = 'archer_victorious_diamond', emerald = 'archer_victorious_emerald', nightmare = 'archer_victorious_nightmare'},
		['victorious yuzi'] = {default = 'yuzi_victorious'},
		['victorious zeno'] = {gold = 'gold_victorious_wizard', platinum = 'platinum_victorious_wizard', diamond = 'diamond_victorious_wizard', emerald = 'emerald_victorious_wizard', nightmare = 'nightmare_victorious_wizard'},
		['victorious triton'] = {gold = 'victorious_gold_triton', platinum = 'victorious_platinum_triton', diamond = 'victorious_diamond_triton', emerald = 'victorious_emerald_triton', nightmare = 'victorious_nightmare_triton'},
		['victorious cannon'] = {gold = 'gold_victorious_davey', platinum = 'platinum_victorious_davey', diamond = 'diamond_victorious_davey', emerald = 'emerald_victorious_davey', nightmare = 'nightmare_victorious_davey'}
	}

	local SKIN_DATA = {
		['victorious lyla'] = function(t)
			return {
				flower_bow = t .. '_victorious_flower_bow',
				flower_crossbow = t .. '_victorious_flower_crossbow',
				flower_headhunter = t .. '_victorious_flower_headhunter'
			}
		end,
		['victorious archer'] = function(t)
			return {
				wood_bow = 'wood_bow_victorious_' .. t,
				tactical_crossbow = 'tactical_crossbow_victorious_' .. t,
				tactical_headhunter = 'tactical_headhunter_victorious_' .. t
			}
		end,
		['victorious triton'] = function(t)
			return {harpoon = 'victorious_' .. t .. '_triton'}
		end,
		['victorious yuzi'] = function()
			return {
				wood_dao = 'wood_dao_victorious',
				stone_dao = 'stone_dao_victorious',
				iron_dao = 'iron_dao_victorious',
				diamond_dao = 'diamond_dao_victorious',
				emerald_dao = 'emerald_dao_victorious'
			}
		end,
		['victorious zeno'] = function(t)
			return {
				wizard_staff = t .. '_victorious_wizard_staff',
				wizard_staff_2 = t .. '_victorious_wizard_staff_2',
				wizard_staff_3 = t .. '_victorious_wizard_staff_3'
			}
		end
	}
	local TIERED_SKINS = {
		['victorious lyla'] = true,
		['victorious archer'] = true,
		['victorious zeno'] = true,
		['victorious triton'] = true,
		['victorious cannon'] = true
	}

	local active = {}
	local hideList = {}
	local hookConns = {}
	local renderConn
	local oldGetKitSkin
	local oldFireCannon
	local oldLaunchSelf
	local soundsHooked = false
	local refreshVersion = 0

	local function vicOn()
		return SkinChanger and SkinChanger.Enabled and state.itemSkin ~= 'none'
	end

	local function isBlockItem(itemType)
		if not itemType then return false end
		local meta = bedwars.ItemMeta[itemType]
		return meta ~= nil and meta.block ~= nil
	end

	local function normalizeName(s)
		return s:lower():gsub('[_%s%-]', '')
	end

	local function isCannonSkin()
		return CANNON_SKIN_NAMES[state.itemSkin] ~= nil
	end

	local function getCannonSkinName()
		local tbl = CANNON_SKIN_NAMES[state.itemSkin]
		if not tbl then return nil end
		return tbl[state.skinType] or tbl.default
	end

	local function getCurrentMappings()
		local fn = SKIN_DATA[state.itemSkin]
		if not fn then return {} end
		local ok, res = pcall(fn, state.skinType)
		if ok and type(res) == 'table' then return res end
		return {}
	end

	local function getKitSkinValue()
		local m = KIT_SKIN_MAP[state.itemSkin]
		if not m then return nil end
		return m[state.skinType] or m.default
	end

	local function itemsFolder()
		return replicatedStorage:FindFirstChild('Items')
	end

	local function blocksFolder()
		local assets = replicatedStorage:FindFirstChild('Assets')
		return assets and assets:FindFirstChild('Blocks')
	end

	local function firstBasePart(root)
		if root:IsA('BasePart') then return root end
		for _, d in root:GetDescendants() do
			if d:IsA('BasePart') then return d end
		end
		return nil
	end

	local function setNoCollide(model)
		local function strip(p)
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.Massless = true
			p.Anchored = false
		end
		if model:IsA('BasePart') then strip(model) end
		for _, d in model:GetDescendants() do
			if d:IsA('BasePart') then strip(d) end
		end
	end

	local function weldAllTo(anchor, container)
		for _, d in container:GetDescendants() do
			if d:IsA('BasePart') and d ~= anchor then
				local wc = Instance.new('WeldConstraint')
				wc.Part0 = anchor
				wc.Part1 = d
				wc.Parent = anchor
			end
		end
	end

	local function getRigScale(root)
		local node = root
		local hum
		for _ = 1, 6 do
			if not node or node == workspace then break end
			hum = node:FindFirstChildOfClass('Humanoid')
			if hum then break end
			node = node.Parent
		end
		if not hum then return 1 end
		local total, count = 0, 0
		for _, name in {'BodyHeightScale', 'BodyWidthScale', 'BodyDepthScale'} do
			local v = hum:FindFirstChild(name)
			if v and v:IsA('NumberValue') and v.Value > 0 then
				total = total + v.Value
				count = count + 1
			end
		end
		if count == 0 then return 1 end
		return math.clamp(total / count, 0.3, 3)
	end

	local function startRenderLoop()
		if renderConn then return end
		renderConn = runService.RenderStepped:Connect(function()
			for i = #hideList, 1, -1 do
				local p = hideList[i]
				if p and p.Parent then
					p.LocalTransparencyModifier = 1
				else
					table.remove(hideList, i)
				end
			end
		end)
	end

	local function stopRenderLoop()
		if renderConn then
			pcall(function() renderConn:Disconnect() end)
			renderConn = nil
		end
	end

	local function hideDescendant(entry, d)
		if d:IsA('BasePart') then
			entry.parts[#entry.parts + 1] = {d, d.Transparency}
			d.Transparency = 1
			d.LocalTransparencyModifier = 1
			hideList[#hideList + 1] = d
		elseif d:IsA('Decal') or d:IsA('Texture') then
			entry.decals[#entry.decals + 1] = {d, d.Transparency}
			d.Transparency = 1
		end
	end

	local function hideOriginal(entry, root)
		for _, d in root:GetDescendants() do
			if not d:IsDescendantOf(entry.clone) then
				hideDescendant(entry, d)
			end
		end
	end

	local function detach(root)
		local entry = active[root]
		if not entry then return end
		active[root] = nil
		for _, c in entry.conns do
			pcall(function() c:Disconnect() end)
		end
		if entry.clone then
			pcall(function() entry.clone:Destroy() end)
		end
		for _, rec in entry.parts do
			local p = rec[1]
			local idx = table.find(hideList, p)
			if idx then table.remove(hideList, idx) end
			pcall(function()
				if p.Parent then
					p.Transparency = rec[2]
					p.LocalTransparencyModifier = 0
				end
			end)
		end
		for _, rec in entry.decals do
			local d = rec[1]
			pcall(function()
				if d.Parent then d.Transparency = rec[2] end
			end)
		end
	end

	local function detachAll()
		for root in active do
			detach(root)
		end
		table.clear(active)
		table.clear(hideList)
	end

	local function attachReskin(root, skinName, source, opts)
		if not root or not root.Parent then return end
		if active[root] or not source then return end
		opts = opts or {}

		local origHandle = root:FindFirstChild('Handle')
		if not (origHandle and origHandle:IsA('BasePart')) then
			origHandle = firstBasePart(root)
		end
		if not origHandle then return end

		local clone = source:Clone()
		clone.Name = RESKIN_NAME
		for _, d in clone:GetDescendants() do
			if d:IsA('LuaSourceContainer') then
				pcall(function() d:Destroy() end)
			end
		end
		setNoCollide(clone)

		local anchor
		local alignByPivot = false
		if clone:IsA('BasePart') then
			anchor = clone
		else
			local handle = clone:FindFirstChild('Handle')
			if handle and handle:IsA('BasePart') then
				anchor = handle
			else
				alignByPivot = true
				anchor = clone:IsA('Model') and clone.PrimaryPart or nil
				anchor = anchor or firstBasePart(clone)
			end
		end
		if not anchor then
			pcall(function() clone:Destroy() end)
			return
		end
		if clone:IsA('Model') and not clone.PrimaryPart then
			pcall(function() clone.PrimaryPart = anchor end)
		end

		local scale = (opts.scale or 1) * getRigScale(root)
		if clone:IsA('Model') and math.abs(scale - 1) > 0.001 then
			pcall(function() clone:ScaleTo(scale) end)
		end

		local entry = {clone = clone, parts = {}, decals = {}, conns = {}}
		active[root] = entry
		clone.Parent = root

		local offset = (SKIN_OFFSETS[skinName] or CFrame.identity) * (opts.offset or CFrame.identity)
		local target = origHandle.CFrame * offset
		pcall(function()
			if not clone:IsA('Model') then
				anchor.CFrame = target
			elseif alignByPivot then
				clone:PivotTo(target)
			else
				clone:PivotTo(target * anchor.CFrame:ToObjectSpace(clone:GetPivot()))
			end
		end)

		weldAllTo(anchor, clone)

		local weld = Instance.new('WeldConstraint')
		weld.Part0 = origHandle
		weld.Part1 = anchor
		weld.Parent = anchor

		hideOriginal(entry, root)
		startRenderLoop()

		entry.conns[#entry.conns + 1] = root.DescendantAdded:Connect(function(d)
			if entry.clone and entry.clone.Parent and d:IsDescendantOf(entry.clone) then return end
			hideDescendant(entry, d)
		end)
		entry.conns[#entry.conns + 1] = root.AncestryChanged:Connect(function(_, parent)
			if not parent then detach(root) end
		end)
	end

	local function track(conn)
		hookConns[#hookConns + 1] = conn
		return conn
	end

	local function clearHooks()
		for _, c in hookConns do
			pcall(function() c:Disconnect() end)
		end
		table.clear(hookConns)
	end

	local function deferCall(fn, ...)
		local args = table.pack(...)
		task.spawn(function()
			task.wait()
			fn(table.unpack(args, 1, args.n))
		end)
	end

	local function skinNameForChild(childName)
		local mappings = getCurrentMappings()
		local skinName = mappings[childName:lower()]
		if not skinName then
			local norm = normalizeName(childName)
			for k, v in mappings do
				if normalizeName(k) == norm then
					skinName = v
					break
				end
			end
		end
		return skinName
	end

	local function applyItem(child)
		if not vicOn() then return end
		if isCannonSkin() or not child or not child.Parent then return end
		if isBlockItem(child.Name) then return end
		local skinName = skinNameForChild(child.Name)
		if not skinName then return end
		local folder = itemsFolder()
		if not folder then return end
		attachReskin(child, skinName, folder:FindFirstChild(skinName))
	end

	local function applyCannon(child, placed)
		if not vicOn() then return end
		if not isCannonSkin() or not child or not child.Parent then return end
		if child.Name ~= CANNON_TOOL_NAME then return end
		local skinName = getCannonSkinName()
		if not skinName then return end
		local folder = blocksFolder()
		if not folder then return end
		attachReskin(child, skinName, folder:FindFirstChild(skinName), {
			offset = placed and CANNON_PLACED_OFFSET or CFrame.identity,
			scale = placed and 1 or CANNON_HAND_SCALE
		})
	end

	local function applyProjectile(inst)
		if not vicOn() then return end
		if isCannonSkin() or not inst or not inst.Parent then return end
		if not inst:IsA('Model') or inst.Name ~= 'harpoon_projectile' then return end
		local shooter = inst:GetAttribute('ProjectileShooter')
		if not shooter or tostring(shooter) ~= tostring(lplr.UserId) then return end
		local skinName = getCurrentMappings().harpoon
		if not skinName then return end
		local folder = itemsFolder()
		if not folder then return end
		attachReskin(inst, skinName, folder:FindFirstChild(skinName))
	end

	local function hookItemContainer(container)
		if not container then return end
		for _, child in container:GetChildren() do
			deferCall(applyItem, child)
		end
		track(container.ChildAdded:Connect(function(child)
			deferCall(applyItem, child)
		end))
	end

	local function hookCannonContainer(container, placed)
		if not container then return end
		for _, child in container:GetChildren() do
			deferCall(applyCannon, child, placed)
		end
		track(container.ChildAdded:Connect(function(child)
			deferCall(applyCannon, child, placed)
		end))
	end

	local function hookViewmodel(vm)
		if not vm then return end
		if isCannonSkin() then
			hookCannonContainer(vm, false)
		else
			hookItemContainer(vm)
		end
	end

	local function hookCamera(cam)
		if not cam then return end
		local vm = cam:FindFirstChild('Viewmodel')
		if vm then hookViewmodel(vm) end
		track(cam.ChildAdded:Connect(function(child)
			if child.Name == 'Viewmodel' then
				deferCall(hookViewmodel, child)
			end
		end))
	end

	local function hookWorldCannons()
		local map = workspace:FindFirstChild('Map')
		if not map then return end
		local worlds = map:FindFirstChild('Worlds')
		if not worlds then return end
		local function hookWorld(world)
			local blocks = world:FindFirstChild('Blocks')
			if blocks then hookCannonContainer(blocks, true) end
		end
		for _, world in worlds:GetChildren() do
			hookWorld(world)
		end
		track(worlds.ChildAdded:Connect(function(world)
			deferCall(hookWorld, world)
		end))
	end

	local function hookProjectiles()
		track(workspace.DescendantAdded:Connect(function(inst)
			if inst.Name == 'harpoon_projectile' then
				deferCall(applyProjectile, inst)
			end
		end))
	end

	local function applyKitSkinHook()
		if not KitSkinCtrl then return end
		local val = getKitSkinValue()
		if not val then return end
		if not oldGetKitSkin then oldGetKitSkin = KitSkinCtrl.getKitSkin end
		local base = oldGetKitSkin
		KitSkinCtrl.getKitSkin = function(self, char)
			if char == lplr.Character then return val end
			return base(self, char)
		end
	end

	local function removeKitSkinHook()
		if KitSkinCtrl and oldGetKitSkin then
			KitSkinCtrl.getKitSkin = oldGetKitSkin
			oldGetKitSkin = nil
		end
	end

	local function hookCannonSounds()
		if soundsHooked then return end
		if not (bedwars and bedwars.CannonHandController) then return end
		soundsHooked = true
		oldFireCannon = bedwars.CannonHandController.fireCannon
		oldLaunchSelf = bedwars.CannonHandController.launchSelf

		local function replaceSound()
			pcall(function()
				local pool = workspace:FindFirstChild('SoundPool')
				if pool then
					for _, v in pool:GetChildren() do
						if v:IsA('Sound') and v.SoundId == 'rbxassetid://7121064180' then
							v:Destroy()
						end
					end
				end
				local key = CANNON_SOUND_NAMES[state.skinType] or CANNON_SOUND_NAMES.nightmare
				if bedwars.SoundManager and bedwars.SoundList and bedwars.SoundList[key] then
					bedwars.SoundManager:playSound(bedwars.SoundList[key])
				end
			end)
		end

		if oldFireCannon then
			bedwars.CannonHandController.fireCannon = function(...)
				replaceSound()
				return oldFireCannon(...)
			end
		end
		if oldLaunchSelf then
			bedwars.CannonHandController.launchSelf = function(...)
				replaceSound()
				return oldLaunchSelf(...)
			end
		end
	end

	local function unhookCannonSounds()
		if soundsHooked and bedwars and bedwars.CannonHandController then
			if oldFireCannon then bedwars.CannonHandController.fireCannon = oldFireCannon end
			if oldLaunchSelf then bedwars.CannonHandController.launchSelf = oldLaunchSelf end
		end
		oldFireCannon = nil
		oldLaunchSelf = nil
		soundsHooked = false
	end

	local function hookCharacter(char)
		if not char then return end
		local backpack = lplr:FindFirstChildOfClass('Backpack')
		if isCannonSkin() then
			hookCannonContainer(char, false)
			hookCannonContainer(backpack, false)
		else
			hookItemContainer(char)
			hookItemContainer(backpack)
		end
	end

	local soundItems = {}

	local function applyKitSounds()
		for base, skin in getCurrentMappings() do
			applySkinSounds(base, skin)
			soundItems[base] = true
		end
	end

	local function clearKitSounds()
		for base in soundItems do
			applySkinSounds(base, nil)
		end
		table.clear(soundItems)
	end

	local function setup()
		if not vicOn() then return end
		applyKitSkinHook()
		applyKitSounds()
		hookCamera(workspace.CurrentCamera)
		track(workspace:GetPropertyChangedSignal('CurrentCamera'):Connect(function()
			if vicOn() then hookCamera(workspace.CurrentCamera) end
		end))
		if isCannonSkin() then
			hookCannonSounds()
			hookWorldCannons()
		else
			hookProjectiles()
		end
		hookCharacter(lplr.Character)
		track(lplr.CharacterAdded:Connect(function(char)
			task.spawn(function()
				task.wait(0.25)
				if not vicOn() then return end
				applyKitSkinHook()
				hookCharacter(char)
			end)
		end))
	end

	local function teardown()
		clearHooks()
		detachAll()
		stopRenderLoop()
		removeKitSkinHook()
		clearKitSounds()
		unhookCannonSounds()
	end

	local function refresh()
		if not (SkinChanger and SkinChanger.Enabled) then return end
		refreshVersion = refreshVersion + 1
		local version = refreshVersion
		teardown()
		task.defer(function()
			if version ~= refreshVersion then return end
			setup()
		end)
	end

	local function prettyName(text)
		return (tostring(text):gsub('_', ' '):lower())
	end

	local function itemCategory(itemType)
		local meta = bedwars.ItemMeta[itemType]
		if not meta then return 'misc' end
		if meta.sword then return 'swords' end
		if meta.projectileSource then return 'projectiles' end
		if meta.breakBlock then return 'tools' end
		return 'misc'
	end

	for _, v in ItemSkinType do
		local meta = getItemSkinMeta(v)
		local item = meta and meta.itemType and bedwars.ItemMeta[meta.itemType]
		if item and not item.block then
			local label = `_{v}_`
			for i in meta.itemType:gmatch('[^_]+') do
				label = label:gsub(`_{i}_`, '_')
			end
			label = label:gsub('^_+', ''):gsub('_+$', '')
			label = prettyName(label ~= '' and label or v)
			skins[meta.itemType] = skins[meta.itemType] or {}
			skins[meta.itemType][label] = v
		end
	end

	for i in skins do
		local family = i:gsub('_%d+$', '')
		local tier, base = family:match('^([^_]+)_(.+)$')
		family = tier and tiers[tier] and base or family
		if not groups[family] then
			groups[family] = {}
			table.insert(order, family)
			familyCategory[family] = itemCategory(i)
		end
		families[i] = family
		table.insert(groups[family], i)
	end

	for i, v in groups do
		names[i] = prettyName(#v > 1 and i or v[1])
	end
	table.sort(order, function(a, b)
		return names[a] < names[b]
	end)

	local familyKits = {}
	pcall(function()
		local itemKits = {}
		for kit, meta in bedwars.BedwarsKitMeta do
			if type(meta) == 'table' and type(meta.kitItems) == 'table' then
				for _, entry in meta.kitItems do
					local itemType = type(entry) == 'table' and entry.itemType
					if type(itemType) == 'string' then
						itemKits[itemType] = itemKits[itemType] or {}
						itemKits[itemType][tostring(kit):lower()] = true
					end
				end
			end
		end
		for family, members in groups do
			local gated, allowed = true, {}
			for _, itemType in members do
				local owners = itemKits[itemType]
				local inShop = false
				if store.shopLoaded then
					local ok, found = pcall(bedwars.Shop.getShopItem, itemType, lplr)
					inShop = ok and found ~= nil
				end
				if not owners or inShop then
					gated = false
					break
				end
				for kit in owners do
					allowed[kit] = true
				end
			end
			if gated then
				familyKits[family] = allowed
			end
		end
	end)

	local function pickedSkin(itemType)
		if isBlockItem(itemType) then return nil end
		local family = SkinChanger.Enabled and families[itemType]
		if vicOn() and getCurrentMappings()[itemType] then return nil end
		local option = family and Options[family]
		local label = option and option.Value
		return label and skins[itemType] and skins[itemType][label] or nil
	end

	local function clearModel(accessory)
		local record = added[accessory]
		if not record then return end
		local handle = accessory:FindFirstChild('Handle')
		local template = replicatedStorage.Items:FindFirstChild(accessory.Name)
		for _, v in record.Parts do
			v:Destroy()
		end
		for _, v in handle and handle:GetChildren() or {} do
			local transparency = v:GetAttribute('SkinHidden')
			if transparency then
				v.Transparency = transparency
				v:SetAttribute('SkinHidden', nil)
			end
		end
		added[accessory] = nil
		if handle then
			if template and handle:IsA('MeshPart') and template.Handle:IsA('MeshPart') then
				handle:ApplyMesh(template.Handle)
			end
			handle.Size = record.Size
			local grip = handle:FindFirstChild('RightGripAttachment')
			if grip and record.Grip then
				grip.CFrame = record.Grip
			end
		end
	end

	local function applyModel(accessory)
		local model = pickedSkin(accessory.Name)
		local handle = accessory:FindFirstChild('Handle')
		local template = replicatedStorage.Items:FindFirstChild(model or '')
		if not handle or not template or added[accessory] then return end

		local grip = handle:FindFirstChild('RightGripAttachment')
		local templategrip = template.Handle:FindFirstChild('RightGripAttachment')
		local record = {Parts = {}, Size = handle.Size, Grip = grip and grip.CFrame or nil}
		added[accessory] = record

		for _, v in handle:GetChildren() do
			if v:IsA('BasePart') and v:GetAttribute('SkinHidden') == nil then
				v:SetAttribute('SkinHidden', v.Transparency)
				v.Transparency = 1
			end
		end

		if handle:IsA('MeshPart') and template.Handle:IsA('MeshPart') then
			handle:ApplyMesh(template.Handle)
		end
		handle.Size = template.Handle.Size
		if grip and templategrip then
			grip.CFrame = templategrip.CFrame
		end

		for _, v in template.Handle:GetChildren() do
			if v:IsA('BasePart') then
				local part = v:Clone()
				part.CanCollide = false
				part.CanTouch = false
				part.CanQuery = false
				part.Massless = true
				part.CFrame = handle.CFrame * (template.Handle.CFrame:Inverse() * v.CFrame)
				part.Parent = handle
				local weld = Instance.new('WeldConstraint')
				weld.Part0 = handle
				weld.Part1 = part
				weld.Parent = part
				table.insert(record.Parts, part)
			end
		end
	end

	local function applySounds()
		for i in skins do
			local skin = pickedSkin(i) or false
			if sounds[i] ~= skin then
				sounds[i] = skin
				applySkinSounds(i, skin or nil)
			end
		end
	end

	local function applySkins()
		applySounds()

		local inventory = store.inventory.inventory
		local changed = false
		for _, v in inventory.items do
			if not isBlockItem(v.itemType) then
				local skin = pickedSkin(v.itemType)
				if v.itemSkin ~= skin then
					v.itemSkin = skin
					changed = true
				end
			end
		end

		local hand = inventory.hand and inventory.hand.itemType
		if isBlockItem(hand) then
			lasthand = hand
			return
		end

		if inventory.hand then
			local skin = pickedSkin(inventory.hand.itemType)
			if inventory.hand.itemSkin ~= skin then
				inventory.hand.itemSkin = skin
				changed = true
			end
		end

		if not changed and hand == lasthand then return end
		lasthand = hand

		if viewmodelCtrl then
			pcall(function()
				viewmodelCtrl:handleStore(bedwars.Store:getState())
			end)
		end
		if not lplr.Character then return end

		for _, v in lplr.Character:GetChildren() do
			if v:IsA('Accessory') and not isBlockItem(v.Name) then
				clearModel(v)
				applyModel(v)
			end
		end
	end

	local function queueSkins()
		if queued then return end
		queued = true
		task.defer(function()
			queued = false
			applySkins()
		end)
	end

	local function watchCharacter(char)
		if watching then
			watching:Disconnect()
		end
		watching = char.ChildAdded:Connect(function(v)
			if v:IsA('Accessory') and not isBlockItem(v.Name) and v:WaitForChild('Handle', 3) and SkinChanger.Enabled then
				applyModel(v)
			end
		end)
	end

	SkinChanger = vape.Categories.Render:CreateModule({
		Name = 'SkinChanger',
		Function = function(callback)
			if callback then
				SkinChanger:Clean(vapeEvents.InventoryChanged.Event:Connect(queueSkins))
				SkinChanger:Clean(vapeEvents.InventoryAmountChanged.Event:Connect(queueSkins))
				SkinChanger:Clean(lplr.CharacterAdded:Connect(function(char)
					lasthand = nil
					watchCharacter(char)
					task.spawn(function()
						for _ = 1, 10 do
							task.wait(0.4)
							if not SkinChanger.Enabled then return end
							applySkins()
						end
					end)
				end))
				if lplr.Character then
					watchCharacter(lplr.Character)
				end
				setup()
			else
				if watching then
					watching:Disconnect()
					watching = nil
				end
				teardown()
			end
			lasthand = nil
			applySkins()
		end,
		Tooltip = 'pick a skin for every item u got, victorious kit skins too, sounds too, only u can see it tho'
	})

	vape:Clean(function() teardown() end)

	local kitList = {'none'}
	local kitNames = {}
	for name in SKIN_DATA do
		table.insert(kitNames, name)
	end
	for name in CANNON_SKIN_NAMES do
		if not SKIN_DATA[name] then
			table.insert(kitNames, name)
		end
	end
	table.sort(kitNames)
	for _, name in kitNames do
		table.insert(kitList, name)
	end

	local VICTORIOUS_KIT = {
		['victorious lyla'] = 'flower_bee',
		['victorious archer'] = 'archer',
		['victorious triton'] = 'harpoon',
		['victorious yuzi'] = 'dasher',
		['victorious zeno'] = 'wizard',
		['victorious cannon'] = 'davey'
	}

	local function victoriousOn()
		return true
	end

	local function syncTypeVisibility()
		if TypeDropdown and TypeDropdown.Object then
			TypeDropdown.Object.Visible = victoriousOn() and TIERED_SKINS[state.itemSkin] == true
		end
	end

	local function victoriousList()
		local mine = {}
		for _, kit in getLocalKits() do
			mine[kit:lower()] = true
		end
		local equipped = tostring(store.equippedKit or ''):lower()
		if equipped ~= '' then
			mine[equipped] = true
		end
		local list = {'none'}
		for _, name in kitList do
			local kit = VICTORIOUS_KIT[name]
			if kit and mine[kit] then
				table.insert(list, name)
			end
		end
		return list
	end

	local lastVicList
	local function syncVictorious()
		if not KitDropdown or not KitDropdown.Object then return end
		local list = victoriousList()
		local key = table.concat(list, ',')
		if key ~= lastVicList then
			lastVicList = key
			KitDropdown:Change(list)
		end
		KitDropdown.Object.Visible = victoriousOn() and #list > 1
		syncTypeVisibility()
	end

	local function kitMatch(family)
		local allowed = familyKits[family]
		if not allowed then return true end
		for _, kit in getLocalKits() do
			if allowed[kit:lower()] then
				return true
			end
		end
		return false
	end

	local function ownedItems()
		local owned = {}
		local inv = store.inventory
		inv = type(inv) == 'table' and inv.inventory
		if type(inv) ~= 'table' then return owned end
		for _, list in {inv.items, inv.armor} do
			if type(list) == 'table' then
				for _, v in list do
					if type(v) == 'table' and type(v.itemType) == 'string' then
						owned[v.itemType] = true
					end
				end
			end
		end
		if type(inv.hand) == 'table' and type(inv.hand.itemType) == 'string' then
			owned[inv.hand.itemType] = true
		end
		return owned
	end

	local function familyOwned(family, owned)
		for _, itemType in groups[family] do
			if owned[itemType] then
				return true
			end
		end
		return false
	end

	local function syncFamilies()
		local owned = ownedItems()
		for family, option in Options do
			local show = familyOwned(family, owned) or (familyKits[family] ~= nil and kitMatch(family))
			if option.Object.Visible ~= show then
				option.Object.Visible = show
			end
		end
	end

	KitDropdown = SkinChanger:CreateDropdown({
		Name = 'victorious kit',
		List = {'none'},
		Default = 'none',
		Visible = false,
		Tooltip = 'which victorious kit u want the skins from, none turns it off',
		Function = function(val)
			state.itemSkin = victoriousOn() and val or 'none'
			if TIERED_SKINS[state.itemSkin] then
				state.skinType = TypeDropdown and TypeDropdown.Value or state.skinType
			else
				state.skinType = 'default'
			end
			syncTypeVisibility()
			lasthand = nil
			refresh()
			if SkinChanger.Enabled then
				applySkins()
			end
		end
	})

	TypeDropdown = SkinChanger:CreateDropdown({
		Name = 'skin type',
		List = {'gold', 'platinum', 'diamond', 'emerald', 'nightmare'},
		Default = 'nightmare',
		Visible = false,
		Tooltip = 'which tier of the skin u want, nightmare is the hardest one',
		Function = function(val)
			if not TIERED_SKINS[state.itemSkin] then return end
			state.skinType = val
			refresh()
		end
	})

	for _, category in categories do
		for _, family in order do
			if familyCategory[family] == category then
				local list, seen = {}, {}
				for _, itemType in groups[family] do
					for label in skins[itemType] do
						if not seen[label] then
							seen[label] = true
							table.insert(list, label)
						end
					end
				end
				table.sort(list)
				table.insert(list, 1, 'none')
				Options[family] = SkinChanger:CreateDropdown({
					Name = names[family],
					List = list,
					Darker = true,
					Visible = false,
					Function = function()
						if SkinChanger.Enabled then
							lasthand = nil
							applySkins()
						end
					end
				})
			end
		end
	end

	task.defer(syncFamilies)
	task.defer(syncVictorious)
	pcall(function()
		vape:Clean(lplr:GetAttributeChangedSignal('PlayingAsKits'):Connect(syncFamilies))
	end)
	pcall(function()
		vape:Clean(lplr:GetAttributeChangedSignal('PlayingAsKits'):Connect(syncVictorious))
	end)
	pcall(function()
		vape:Clean(vapeEvents.InventoryChanged.Event:Connect(syncFamilies))
	end)

	task.spawn(function()
		for _ = 1, 24 do
			syncTypeVisibility()
			syncFamilies()
			syncVictorious()
			task.wait(0.25)
		end
	end)
end)

run(function()
	local PotESP
	local Folder = Instance.new('Folder')
	Folder.Parent = vape.gui
	local tracked = {}
	local function getSandIcon()
		local ok, icon = pcall(function() return bedwars.getIcon({itemType = 'sand'}, true) end)
		return ok and icon or 'rbxassetid://0'
	end
	local function createESP(obj)
		if tracked[obj] then return end
		if obj.Name:lower() ~= 'desert_pot' then return end
		local bill = Instance.new('BillboardGui')
		bill.Size = UDim2.fromOffset(40, 40)
		bill.Adornee = obj
		bill.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
		bill.AlwaysOnTop = true
		bill.Parent = Folder
		local frame = Instance.new('Frame')
		frame.Size = UDim2.new(1, 0, 1, 0)
		frame.BackgroundTransparency = 0.4
		frame.BackgroundColor3 = Color3.new(0, 0, 0)
		frame.BorderSizePixel = 0
		frame.Parent = bill
		local uic = Instance.new('UICorner')
		uic.CornerRadius = UDim.new(0, 4)
		uic.Parent = frame
		local image = Instance.new('ImageLabel')
		image.Size = UDim2.new(1, -6, 1, -6)
		image.Position = UDim2.new(0.5, 0, 0.5, 0)
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.BackgroundTransparency = 1
		image.Image = getSandIcon()
		image.Parent = frame
		tracked[obj] = bill
	end
	local function removeESP(obj)
		if tracked[obj] then
			tracked[obj]:Destroy()
			tracked[obj] = nil
		end
	end
	local function scanAll()
		scanDescendants(workspace, function(obj)
			createESP(obj)
		end, PotESP)
	end
	local function cleanup()
		for _, bill in pairs(tracked) do
			bill:Destroy()
		end
		table.clear(tracked)
	end
	PotESP = vape.Categories.Render:CreateModule({
		Name = 'PotESP',
		Function = function(callback)
			if callback then
				scanAll()
				PotESP:Clean(workspace.DescendantAdded:Connect(function(obj)
					if obj.Name:lower() ~= 'desert_pot' then return end
					task.wait(0.1)
					if PotESP.Enabled and obj.Parent then
						createESP(obj)
					end
				end))
				PotESP:Clean(workspace.DescendantRemoving:Connect(function(obj)
					if tracked[obj] then
						removeESP(obj)
					end
				end))
			else
				cleanup()
			end
		end,
		Tooltip = 'shows a sand block icon above each desert pot'
	})
end)

run(function()
	local AutoPlay
	local Random
	
	local function isEveryoneDead()
		return #bedwars.Store:getState().Party.members <= 0
	end
	
	local function joinQueue()
		if not bedwars.Store:getState().Game.customMatch and bedwars.Store:getState().Party.leader.userId == lplr.UserId and bedwars.Store:getState().Party.queueState == 0 then
			if Random.Enabled then
				local listofmodes = {}
				for i, v in bedwars.QueueMeta do
					if not v.disabled and not v.voiceChatOnly and not v.rankCategory then 
						table.insert(listofmodes, i) 
					end
				end
				bedwars.QueueController:joinQueue(listofmodes[math.random(1, #listofmodes)])
			else
				bedwars.QueueController:joinQueue(store.queueType)
			end
		end
	end
	
	AutoPlay = vape.Categories.Utility:CreateModule({
		Name = 'AutoPlay',
		Function = function(callback)
			if callback then
				AutoPlay:Clean(vapeEvents.EntityDeathEvent.Event:Connect(function(deathTable)
					if deathTable.finalKill and deathTable.entityInstance == lplr.Character and isEveryoneDead() and store.matchState ~= 2 then
						joinQueue()
					end
				end))
				AutoPlay:Clean(vapeEvents.MatchEndEvent.Event:Connect(function()
					task.wait(1)
					joinQueue()
				end))
			end
		end,
		Tooltip = 'auto queues after the match ends.'
	})
	Random = AutoPlay:CreateToggle({
		Name = 'Random',
	})
end)

run(function()
	local AutoVoidDrop
	local OwlCheck
	local PearlCheck
	local AutoReset
	local pearlLastInHandTickVoid = 0
	local DropToggles = {
		iron = nil,
		diamond = nil,
		emerald = nil
	}
	local cachedLowestPoint
	
	AutoVoidDrop = vape.Categories.Utility:CreateModule({
		Name = 'AutoVoidDrop',
		Function = function(callback)
			local aeroAlive = newRun(AutoVoidDrop)
			if callback then
				repeat task.wait() until store.matchState ~= 0 or (not AutoVoidDrop.Enabled)
				if not AutoVoidDrop.Enabled then return end

				cachedLowestPoint = nil
				local worldFolder = getWorldFolder()
				local blocksFolder = worldFolder and worldFolder:FindFirstChild('Blocks')
				for _, v in (blocksFolder and blocksFolder:GetChildren() or store.blocks or {}) do
					if v:IsA('BasePart') then
						local point = v.Position.Y - (v.Size.Y / 2)
						if not cachedLowestPoint or point < cachedLowestPoint then
							cachedLowestPoint = point
						end
					end
				end

				local droppedThisLife = false
				local learnedDeathY, lastVoidY
				repeat
					if entitylib.isAlive then
						local root = entitylib.character.RootPart

						local handItem = store.inventory and store.inventory.inventory and store.inventory.inventory.hand
						if handItem and handItem.itemType == 'telepearl' then
							pearlLastInHandTickVoid = tick()
						end

						local vy = root.AssemblyLinearVelocity.Y
						if vy < -50 and isAboveVoid(root.Position) then
							lastVoidY = root.Position.Y
						else
							lastVoidY = nil
						end

						if droppedThisLife then
							if not isAboveVoid(root.Position) and root.AssemblyLinearVelocity.Y > -5 then
								droppedThisLife = false
							end
						else
							local deathLine = learnedDeathY or (cachedLowestPoint and cachedLowestPoint - 25) or (workspace.FallenPartsDestroyHeight + 20)
							if lastVoidY and (root.Position.Y + vy * 0.3) < deathLine + 5 and (lplr.Character:GetAttribute('InflatedBalloons') or 0) <= 0 and not getItem('balloon') then
								local pearlBlock = PearlCheck.Enabled and (tick() - pearlLastInHandTickVoid) < 4
								if (not OwlCheck.Enabled or not root:FindFirstChild('OwlLiftForce')) and not pearlBlock then
									droppedThisLife = true
									for _, item in pairs(store.inventory.inventory.items) do
										local toggle = item and DropToggles[item.itemType]
										if toggle and toggle.Enabled and item.tool then
											task.spawn(function()
												local dropped = bedwars.Client:Get(remotes.DropItem):CallServer({
													item = item.tool,
													amount = item.amount
												})
												if dropped then
													dropped:SetAttribute('ClientDropTime', tick() + 100)
												end
											end)
										end
									end
									if AutoReset.Enabled then
										task.spawn(function()
											local resetLine = deathLine - 10
											local timeout = tick() + 5
											while tick() < timeout and root.Parent do
												if root.Position.Y < resetLine then
													local hum = root.Parent and root.Parent:FindFirstChildOfClass('Humanoid')
													if hum then
														hum.Health = 0
													end
													return
												end
												if root.AssemblyLinearVelocity.Y > -5 then
													return
												end
												task.wait(0.05)
											end
										end)
									end
								end
							end
						end
					else
						if lastVoidY and (not cachedLowestPoint or lastVoidY < cachedLowestPoint) then
							learnedDeathY = lastVoidY
						end
						lastVoidY = nil
						droppedThisLife = false
					end

					task.wait(0.05)
				until not aeroAlive()
			end
		end,
		Tooltip = 'drops ur loot right before u die to the void'
	})
	
	OwlCheck = AutoVoidDrop:CreateToggle({
		Name = 'Owl check',
		Default = true,
		Tooltip = 'doesnt drop items if being picked up by an owl'
	})
	PearlCheck = AutoVoidDrop:CreateToggle({
		Name = 'Pearl check',
		Default = false,
		Tooltip = 'does not drop if holding a pearl or recently threw one (4 sec cooldown)'
	})
	AutoReset = AutoVoidDrop:CreateToggle({
		Name = 'Auto Reset',
		Default = false,
		Tooltip = 'resets ur character right after dropping all the loot gng'
	})
	DropToggles.iron = AutoVoidDrop:CreateToggle({
		Name = 'Drop Iron',
		Default = true
	})
	DropToggles.diamond = AutoVoidDrop:CreateToggle({
		Name = 'Drop Diamond',
		Default = true
	})
	DropToggles.emerald = AutoVoidDrop:CreateToggle({
		Name = 'Drop Emerald',
		Default = true
	})
end)

run(function()
	local Scaffold
	local LimitItem
	local Mouse
	local adjacent, lastpos = {}, Vector3.zero
	
	for x = -3, 3, 3 do
		for y = -3, 3, 3 do
			for z = -3, 3, 3 do
				local vec = Vector3.new(x, y, z)
				if vec ~= Vector3.zero then
					table.insert(adjacent, vec)
				end
			end
		end
	end
	
	local function checkAdjacent(pos)
		for _, v in adjacent do
			if getPlacedBlock(pos + v) then
				return true
			end
		end
		return false
	end
	
	local function getScaffoldBlock()
		if store.hand.toolType == 'block' then
			return store.hand.tool.Name, store.hand.amount
		elseif (not LimitItem.Enabled) then
			local isHoldingSwordOrTool = store.hand.toolType == 'sword' or (store.hand.tool and bedwars.ItemMeta[store.hand.tool.Name].sword)
			if not isHoldingSwordOrTool then
				local wool, amount = getWool()
				if wool then
					return wool, amount
				else
					for _, item in invItems() do
						if bedwars.ItemMeta[item.itemType].block then
							return item.itemType, item.amount
						end
					end
				end
			end
		end
	
		return nil, 0
	end
	
	Scaffold = vape.Categories.Utility:CreateModule({
		Name = 'Scaffold',
		Function = function(callback)
			local aeroAlive = newRun(Scaffold)
			if callback then
				repeat
					if entitylib.isAlive then
						local wool, amount = getScaffoldBlock()

						if Mouse.Enabled then
							if not inputService:IsMouseButtonPressed(0) then
								wool = nil
							end
						end

						if wool then
							local root = entitylib.character.RootPart
							if inputService:IsKeyDown(Enum.KeyCode.Space) and (not inputService:GetFocusedTextBox()) then
								root.Velocity = Vector3.new(root.Velocity.X, 38, root.Velocity.Z)
							end

							for i = 1, 1, -1 do
								local currentpos = roundPos(root.Position - Vector3.new(0, entitylib.character.HipHeight + (inputService:IsKeyDown(Enum.KeyCode.LeftShift) and 4.5 or 1.5), 0) + entitylib.character.Humanoid.MoveDirection * (i * 3))
								if math.abs(math.round(math.deg(math.atan2(-entitylib.character.Humanoid.MoveDirection.X, -entitylib.character.Humanoid.MoveDirection.Z)) / 45) * 45) % 90 == 45 then
									local dt = (lastpos - currentpos)
									if ((dt.X == 0 and dt.Z ~= 0) or (dt.X ~= 0 and dt.Z == 0)) and ((lastpos - root.Position) * Vector3.new(1, 0, 1)).Magnitude < 2.5 then
										currentpos = lastpos
									end
								end

								local block, blockpos = getPlacedBlock(currentpos)
								if not block then
									blockpos = checkAdjacent(blockpos * 3) and blockpos * 3 or blockProximity(currentpos)
									if blockpos then
										task.spawn(bedwars.placeBlock, blockpos, wool, false)
									end
								end
								lastpos = currentpos
							end
						end
					end

					task.wait(0.03)
				until not aeroAlive()
			end
		end,
		Tooltip = 'helps u make bridges/scaffold walk'
	})
	LimitItem = Scaffold:CreateToggle({Name = 'Limit to items'})
	Mouse = Scaffold:CreateToggle({Name = 'Require mouse down'})
end)

run(function()
	local ViewMatchHistory

	ViewMatchHistory = vape.Categories.Utility:CreateModule({
		Name = "MatchHistory",
		Function = function(callback)
			if callback then
				ViewMatchHistory:Toggle(false)
				local d = nil
				bedwars.MatchHistoryController:requestMatchHistory(lplr.Name):andThen(function(Data)
					if Data then
						bedwars.AppController:openApp({app = bedwars.MatchHistoryApp,appId = "MatchHistoryApp",},Data)
					end
				end)
			else
				return
			end
		end,
	})																								
end)

run(function()
	local KitRender
	local Players = playersService
	local player = Players.LocalPlayer
	local PlayerGui = player:WaitForChild("PlayerGui")
	local teamColors = getgenv().aeroTeamColors
	local PAST_KITS = 4
	local lastKitCache = {}
	local lastKitPending = {}
	local lastKitRetry = {}
	local pendingCount = 0
	local savedPos
	local gui, panel, scroll, listLayout
	local sections = {}
	local rows = {}
	local loop

	local function resolveKitImage(kit)
		kit = kit or "none"
		local meta = bedwars.BedwarsKitMeta and (bedwars.BedwarsKitMeta[kit] or bedwars.BedwarsKitMeta.none)
		return (meta and meta.renderImage) or kitImageIds[kit] or kitImageIds["none"] or ""
	end

	local function extractHistory(payload)
		if type(payload) ~= "table" then return nil end
		if type(payload.matchHistory) == "table" then
			return payload.matchHistory
		end
		if type(payload.data) == "table" then
			if type(payload.data.matchHistory) == "table" then
				return payload.data.matchHistory
			end
			if type(payload.data.history) == "table" then
				return payload.data.history
			end
			if next(payload.data) ~= nil then
				return payload.data
			end
		end
		if type(payload.history) == "table" then
			return payload.history
		end
		return payload
	end

	local function getMatchEntry(match, uid)
		if type(match) ~= "table" or type(match.players) ~= "table" then return nil end
		for _, entry in match.players do
			local info = entry and entry.playerInfo
			if info and tostring(info.userId) == tostring(uid) then
				return entry
			end
		end
		return nil
	end

	local function readLastKits(history, uid)
		if type(history) ~= "table" then return nil end
		local matches = {}
		local order = 0
		for index, match in pairs(history) do
			if type(match) == "table" then
				order += 1
				table.insert(matches, {
					match = match,
					time = tonumber(match.matchStartTime) or tonumber(match.startTime) or 0,
					order = order,
					index = tonumber(index) or order
				})
			end
		end
		table.sort(matches, function(a, b)
			if a.time ~= b.time then
				return a.time > b.time
			end
			if a.index ~= b.index then
				return a.index < b.index
			end
			return a.order < b.order
		end)
		local kits, loose = {}, {}
		for _, record in matches do
			local entry = getMatchEntry(record.match, uid)
			local kit = entry and entry.bedwars and entry.bedwars.kit
			if type(kit) == "string" and kit ~= "" then
				local outcome = entry.generic and string.lower(tostring(entry.generic.matchOutcome or "")) or ""
				if outcome == "win" or outcome == "loss" or outcome == "lose" or outcome == "lost" or outcome == "defeat" or outcome == "victory" then
					table.insert(kits, kit)
					if #kits >= PAST_KITS then break end
				elseif #loose < PAST_KITS then
					table.insert(loose, kit)
				end
			end
		end
		if #kits == 0 then
			kits = loose
		end
		return #kits > 0 and kits or nil
	end

	local function finishFetch(uid, payload)
		lastKitCache[uid] = readLastKits(extractHistory(payload), uid) or false
		lastKitPending[uid] = nil
		lastKitRetry[uid] = nil
		pendingCount = math.max(pendingCount - 1, 0)
	end

	local function failFetch(uid)
		lastKitPending[uid] = nil
		lastKitRetry[uid] = tick() + 2
		pendingCount = math.max(pendingCount - 1, 0)
	end

	local function consumeRequest(uid, request)
		if type(request) == "table" and type(request.andThen) == "function" then
			local chained = pcall(function()
				request:andThen(function(data)
					finishFetch(uid, data)
				end):catch(function()
					failFetch(uid)
				end)
			end)
			if not chained then
				failFetch(uid)
			end
		elseif type(request) == "table" then
			finishFetch(uid, request)
		else
			failFetch(uid)
		end
	end

	local function fetchLastKits(plr)
		local uid = plr.UserId
		if lastKitCache[uid] ~= nil or lastKitPending[uid] or pendingCount >= 3 then return end
		if lastKitRetry[uid] and tick() < lastKitRetry[uid] then return end
		lastKitPending[uid] = true
		pendingCount += 1
		task.spawn(function()
			local controllers = (bedwars.KnitClient and bedwars.KnitClient.Controllers)
				or (bedwars.Knit and bedwars.Knit.Controllers)
			local controller = bedwars.MatchHistoryController
				or (controllers and controllers.MatchHistoryController)
			local request
			if controller and type(controller.requestMatchHistory) == "function" then
				local ok, result = pcall(function()
					return controller:requestMatchHistory(plr.Name)
				end)
				if ok then
					request = result
				end
			end
			if not request then
				pcall(function()
					request = bedwars.Client:Get("RequestMatchHistory"):CallServerAsync(plr.Name)
				end)
			end
			if not request then
				failFetch(uid)
				return
			end
			consumeRequest(uid, request)
		end)
	end

	local function currentKit(plr)
		local raw = plr:GetAttribute("PlayingAsKits")
		if type(raw) ~= "string" then return nil end
		for kit in raw:gmatch("[%w_]+") do
			if kit ~= "none" then
				return kit
			end
		end
		return nil
	end

	local function collectTeams()
		local out = {}
		local myId
		local ok, state = pcall(function()
			return bedwars.Store:getState()
		end)
		local gameState = ok and state and state.Game
		local list = gameState and gameState.teams
		myId = gameState and gameState.myTeam and gameState.myTeam.id
		if type(list) == "table" then
			for index, team in list do
				if type(team) == "table" and type(team.members) == "table" then
					local members = {}
					for _, member in team.members do
						local uid = type(member) == "table" and tonumber(member.userId) or tonumber(member)
						if uid then
							table.insert(members, uid)
						end
					end
					if #members > 0 then
						local palette = teamColors[tonumber(team.id)]
						table.insert(out, {
							key = tostring(team.id or index),
							name = string.lower(tostring(team.name or (palette and palette.name) or "team")),
							color = typeof(team.color) == "Color3" and team.color or (palette and palette.color) or Color3.new(1, 1, 1),
							members = members,
							mine = myId ~= nil and team.id == myId
						})
					end
				end
			end
		end
		if #out == 0 then
			local byTeam, order = {}, {}
			for _, plr in Players:GetPlayers() do
				local id = tonumber(plr:GetAttribute("Team"))
				if id then
					local entry = byTeam[id]
					if not entry then
						local palette = teamColors[id]
						entry = {
							key = tostring(id),
							name = palette and palette.name or ("team " .. id),
							color = palette and palette.color or Color3.new(1, 1, 1),
							members = {},
							mine = tonumber(player:GetAttribute("Team")) == id
						}
						byTeam[id] = entry
						table.insert(order, id)
					end
					table.insert(entry.members, plr.UserId)
				end
			end
			table.sort(order)
			for _, id in order do
				table.insert(out, byTeam[id])
			end
		end
		table.sort(out, function(a, b)
			if a.mine ~= b.mine then
				return a.mine
			end
			return false
		end)
		return out
	end

	local NAME_W = 80
	local FACE = 18
	local ROW_H = 24
	local NOW_X = 104
	local NOW_SIZE = 22
	local PAST_X = 136
	local PAST_STEP = 22
	local PAST_SIZE = 18
	local PANEL_WIDTH = PAST_X + PAST_KITS * PAST_STEP + 8
	local C_BG = Color3.fromRGB(22, 22, 24)
	local C_LINE = Color3.fromRGB(50, 50, 54)
	local C_TEXT = Color3.fromRGB(210, 210, 210)
	local C_DIM = Color3.fromRGB(125, 125, 130)

	local function draftActive()
		local ok, state = pcall(function()
			return bedwars.Store:getState()
		end)
		local draft = ok and state and state.Draft
		if draft and draft.draftMode ~= nil then
			return true
		end
		local meta = bedwars.QueueMeta and bedwars.QueueMeta[store.queueType]
		return (meta and meta.drafting and meta.drafting.enabled and player:GetAttribute("CustomMatchRole") == nil) == true
	end

	local function text(parent, str, font, size, color, x, y, w, h, align)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromOffset(x, y)
		l.Size = UDim2.fromOffset(w, h)
		l.Font = font
		l.TextSize = size
		l.TextColor3 = color
		l.Text = str
		l.TextXAlignment = align or Enum.TextXAlignment.Left
		l.Parent = parent
		return l
	end

	local function makeSection(team)
		local frame = Instance.new("Frame")
		frame.Name = team.key
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.new(1, 0, 0, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		frame.Parent = scroll

		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 1)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = frame

		local header = Instance.new("TextLabel")
		header.Name = "Header"
		header.LayoutOrder = 0
		header.BackgroundTransparency = 1
		header.Size = UDim2.new(1, 0, 0, 20)
		header.Font = Enum.Font.RobotoMono
		header.TextSize = 11
		header.RichText = true
		header.TextXAlignment = Enum.TextXAlignment.Left
		header.TextYAlignment = Enum.TextYAlignment.Bottom
		header.Parent = frame

		sections[team.key] = {frame = frame, header = header}
		return sections[team.key]
	end

	local function makeRow(plr)
		local frame = Instance.new("Frame")
		frame.Name = tostring(plr.UserId)
		frame.Size = UDim2.new(1, 0, 0, ROW_H)
		frame.BackgroundTransparency = 1

		local face = Instance.new("ImageLabel")
		face.Name = "Face"
		face.Position = UDim2.fromOffset(0, (ROW_H - FACE) / 2)
		face.Size = UDim2.fromOffset(FACE, FACE)
		face.BackgroundColor3 = C_LINE
		face.BorderSizePixel = 0
		face.Image = "rbxthumb://type=AvatarHeadShot&id=" .. plr.UserId .. "&w=150&h=150"
		face.Parent = frame
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, 2)
		round.Parent = face

		local name = text(frame, "", Enum.Font.SourceSansSemibold, 14, C_TEXT, FACE + 6, 0, NAME_W - FACE - 6, ROW_H)
		name.Name = "PName"
		name.TextTruncate = Enum.TextTruncate.AtEnd

		local slots = {}
		for i = 1, PAST_KITS + 1 do
			local size = i == 1 and NOW_SIZE or PAST_SIZE
			local x = i == 1 and NOW_X or PAST_X + (i - 2) * PAST_STEP
			local img = Instance.new("ImageLabel")
			img.Name = "Kit" .. i
			img.BackgroundTransparency = 1
			img.Position = UDim2.fromOffset(x + ((i == 1 and NOW_SIZE or PAST_STEP) - size) / 2, (ROW_H - size) / 2)
			img.Size = UDim2.fromOffset(size, size)
			img.ScaleType = Enum.ScaleType.Fit
			img.ImageTransparency = i == 1 and 0 or 0.35
			img.Visible = false
			img.Parent = frame
			slots[i] = img
		end

		local row = {frame = frame, name = name, slots = slots}
		rows[plr.UserId] = row
		return row
	end

	local function updateRow(row, plr)
		local shown = plr:GetAttribute("DisguiseDisplayName") or plr.DisplayName
		if row.name.Text ~= shown then
			row.name.Text = shown
		end
		row.name.TextColor3 = plr == player and Color3.new(1, 1, 1) or C_TEXT
		local now = currentKit(plr)
		local cur = row.slots[1]
		if now then
			local image = resolveKitImage(now)
			if cur.Image ~= image then
				cur.Image = image
			end
			cur.Visible = true
		else
			cur.Visible = false
		end
		local cached = lastKitCache[plr.UserId]
		if cached == nil then
			fetchLastKits(plr)
		end
		for i = 1, PAST_KITS do
			local slot = row.slots[i + 1]
			local kit = type(cached) == "table" and cached[i]
			if kit then
				local image = resolveKitImage(kit)
				if slot.Image ~= image then
					slot.Image = image
				end
				slot.Visible = true
			else
				slot.Visible = false
			end
		end
	end

	local function resize()
		local camera = workspace.CurrentCamera
		local maxHeight = (camera and camera.ViewportSize.Y or 800) * 0.75
		local want = math.min(listLayout.AbsoluteContentSize.Y, maxHeight)
		scroll.Size = UDim2.new(1, 0, 0, math.max(want, 0))
		panel.Visible = want > 0
	end

	local function refresh()
		local drafting = false
		pcall(function()
			drafting = bedwars.AppController:isAppOpen('MatchDraftApp') == true
		end)
		if not drafting or not draftActive() then
			if panel then
				panel.Visible = false
			end
			return
		end
		local teams = collectTeams()
		local seenTeams, seenRows = {}, {}
		for teamIndex, team in teams do
			local section = sections[team.key] or makeSection(team)
			seenTeams[team.key] = true
			section.frame.LayoutOrder = teamIndex
			local r, g, b = math.floor(team.color.R * 255), math.floor(team.color.G * 255), math.floor(team.color.B * 255)
			section.header.Text = string.format('<font color="rgb(%d,%d,%d)">%s</font>%s', r, g, b, team.name, team.mine and '  <font color="rgb(125,125,130)">you</font>' or "")
			for memberIndex, uid in team.members do
				local plr = Players:GetPlayerByUserId(uid)
				if plr then
					local row = rows[uid] or makeRow(plr)
					row.frame.Parent = section.frame
					row.frame.LayoutOrder = memberIndex
					updateRow(row, plr)
					seenRows[uid] = true
				end
			end
		end
		for uid, row in rows do
			if not seenRows[uid] then
				row.frame:Destroy()
				rows[uid] = nil
			end
		end
		for key, section in sections do
			if not seenTeams[key] then
				section.frame:Destroy()
				sections[key] = nil
			end
		end
		resize()
	end

	local function clampPosition(x, y)
		local camera = workspace.CurrentCamera
		local view = camera and camera.ViewportSize or Vector2.new(1280, 720)
		return math.clamp(x, 0, math.max(view.X - 60, 0)), math.clamp(y, 0, math.max(view.Y - 30, 0))
	end

	local function makeGui()
		gui = Instance.new("ScreenGui")
		gui.Name = "aerov4KitRender"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 2000
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		pcall(function()
			gui.Parent = gethui and gethui() or coreGui
		end)
		if not gui.Parent then
			gui.Parent = PlayerGui
		end

		local camera = workspace.CurrentCamera
		local view = camera and camera.ViewportSize or Vector2.new(1280, 720)
		local startX, startY = clampPosition(view.X - PANEL_WIDTH - 12, 70)
		panel = Instance.new("Frame")
		panel.Name = "Panel"
		panel.Position = savedPos or UDim2.fromOffset(startX, startY)
		panel.Size = UDim2.fromOffset(PANEL_WIDTH, 0)
		panel.AutomaticSize = Enum.AutomaticSize.Y
		panel.BackgroundColor3 = C_BG
		panel.BackgroundTransparency = 0.08
		panel.BorderSizePixel = 0
		panel.Visible = false
		panel.Parent = gui
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, 3)
		round.Parent = panel
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 1
		stroke.Color = C_LINE
		stroke.Parent = panel

		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = panel

		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.LayoutOrder = 0
		bar.Size = UDim2.new(1, 0, 0, 22)
		bar.BackgroundTransparency = 1
		bar.Active = true
		bar.Parent = panel
		text(bar, "kits", Enum.Font.RobotoMono, 12, C_TEXT, 8, 0, 60, 22)
		text(bar, "1 is last game", Enum.Font.RobotoMono, 10, C_DIM, 0, 1, PANEL_WIDTH - 8, 22, Enum.TextXAlignment.Right)

		local heads = Instance.new("Frame")
		heads.Name = "Columns"
		heads.LayoutOrder = 1
		heads.Size = UDim2.new(1, 0, 0, 14)
		heads.BackgroundTransparency = 1
		heads.Parent = panel
		local ruler = Instance.new("Frame")
		ruler.Position = UDim2.new(0, 6, 1, -1)
		ruler.Size = UDim2.new(1, -12, 0, 1)
		ruler.BackgroundColor3 = C_LINE
		ruler.BorderSizePixel = 0
		ruler.Parent = heads
		text(heads, "now", Enum.Font.RobotoMono, 10, C_TEXT, 6 + NOW_X - 3, 0, NOW_SIZE + 6, 13, Enum.TextXAlignment.Center)
		for i = 1, PAST_KITS do
			text(heads, tostring(i), Enum.Font.RobotoMono, 10, C_DIM, 6 + PAST_X + (i - 1) * PAST_STEP, 0, PAST_STEP, 13, Enum.TextXAlignment.Center)
		end

		scroll = Instance.new("ScrollingFrame")
		scroll.Name = "List"
		scroll.LayoutOrder = 2
		scroll.Size = UDim2.new(1, 0, 0, 0)
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.ScrollBarThickness = 2
		scroll.CanvasSize = UDim2.new()
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroll.ScrollingDirection = Enum.ScrollingDirection.Y
		scroll.Parent = panel

		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 6)
		pad.PaddingRight = UDim.new(0, 6)
		pad.PaddingBottom = UDim.new(0, 5)
		pad.Parent = scroll

		listLayout = Instance.new("UIListLayout")
		listLayout.Padding = UDim.new(0, 3)
		listLayout.SortOrder = Enum.SortOrder.LayoutOrder
		listLayout.Parent = scroll
		listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(resize)

		local dragging, dragStart, startPos = false, nil, nil
		KitRender:Clean(bar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				dragStart = input.Position
				startPos = panel.Position
			end
		end))
		KitRender:Clean(inputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local delta = input.Position - dragStart
				local x, y = clampPosition(startPos.X.Offset + delta.X, startPos.Y.Offset + delta.Y)
				panel.Position = UDim2.fromOffset(x, y)
			end
		end))
		KitRender:Clean(inputService.InputEnded:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
				dragging = false
				savedPos = panel.Position
			end
		end))
	end

	local function teardown()
		if loop then
			pcall(task.cancel, loop)
			loop = nil
		end
		if gui then
			gui:Destroy()
			gui = nil
		end
		panel, scroll, listLayout = nil, nil, nil
		table.clear(sections)
		table.clear(rows)
		table.clear(lastKitCache)
		table.clear(lastKitPending)
		table.clear(lastKitRetry)
		pendingCount = 0
	end

	KitRender = vape.Categories.Utility:CreateModule({
		Name = "KitRender",
		Tooltip = "shows every player's current kit and the last 4 kits they played in kit draft games, 1 is the last game",
		Function = function(callback)
			if callback then
				teardown()
				makeGui()
				loop = task.spawn(function()
					while KitRender.Enabled do
						pcall(refresh)
						task.wait(0.5)
					end
					loop = nil
				end)
			else
				teardown()
			end
		end
	})
end)

run(function()
	local StaffDetector
	local Mode
	local Clans
	local Party
	local Profile
	local Users
	local RankCheck
	local StaffList
	local Compact
	local ShowAll
	local FontOption
	local TextSize
	local BorderColor
	local Title
	local TitleOffset = {}
	local holder
	local label
	local stroke
	local blacklistedclans = {'gg', 'gg2', 'DV', 'DV2', 'nwr'}
	local blacklisteduserids = {1502104539, 3826146717, 4531785383, 1049767300, 4926350670, 653085195, 184655415, 2752307430, 5087196317, 5744061325, 1536265275}
	local apiModNames = {}
	local teamNameMap = { [1] = 'Blue', [2] = 'Orange', [3] = 'Pink', [4] = 'Yellow' }
	local joined = {}
	local detectedPlayers = {}
	local processing = {}
	for _, name in ipairs({'chasemaser','IllIlllIIIllllIIIll','7SlyR','DoordashRP','OrionYeets','lIllllllllllIllIIlll','AUW345678','the2ndtestaccount','IllIIIIlllIlllIIIIIl','IllIIIIlllIlllIlIIII','ProSurferGamer1','22willow_place','celisnix','G_TP56','celisnix_3','nwrkr','lIIlIlIllllllIIlI','IllIIIIIIlllllIIlIlI','GorillaWithASuit','liilliilliiiliill','IllIllIllllIIIIIIlIl','Typhoon_Kang','VictoryForLife2468','IlIIIlllllIIIIlIIIIl','Erin_Ireland22','IIIIllIIIIIIlllIlIII','IIIIIlllIlllllIlII','Ghostwxstaken','wvwvwvwwvwvvwvw','lllIIllIllIIllIllII','TheAwkwardSponge','TotallyKoaIa','YT_GoraPlays','LegendaryToragon','appleapplelllllll','Yo_johnny67','llIIllIIllllIlIl','PoopFarm_1','llIIIllIIIIIllllIII','Lemon01204','HugeMudOtter','AGameMasterHD','krustykrab204','kevinchuey','IllIIIIlIllIlIIIlI','YoZevStar','pzlican','Deevicus','Blackprincess1','yhpro1230','eple_147','whoisdv2_erin','whoisdv4_erin','whoisdv3_erin','VicForLife14','SleeplessSoulmate','Jsquire07','DVwastaken','pxIican','devzebu','FunFamilyKids177','Artan3333','3MEWMTS5LJCB','Zengoulen','GloriousConfigB2','heywasupsir','c6chisa'}) do
		apiModNames[name:lower()] = true
	end
	local listsLoaded = true

	local STAFF_GROUP = 5774246
	local STATES = {
		red = {hex = '#ff4d4d', name = 'staff', sev = 4},
		orange = {hex = '#ff9f43', name = 'sus', sev = 3},
		yellow = {hex = '#ffe14d', name = 'unchecked', sev = 2},
		green = {hex = '#5dff7a', name = 'spectator', sev = 1}
	}
	local CHECK_LABELS = {
		blacklisted_user = 'blacklisted user',
		known_mod = 'known mod',
		group_admin = 'group admin',
		group_artist = 'group artist',
		group_director = 'group director',
		group_ac_mod = 'group ac mod',
		group_mod = 'group mod',
		impossible_join = 'impossible join',
		unverified = 'cant check friends',
		spectator = 'spectator with friend'
	}

	local function stateOf(checktype)
		if checktype == 'spectator' then return 'green' end
		if checktype == 'unverified' then return 'yellow' end
		if checktype == 'impossible_join' then return 'orange' end
		return 'red'
	end

	local function labelOf(checktype, rank)
		local text = CHECK_LABELS[checktype]
		if not text and checktype:sub(1, 17) == 'blacklisted_clan_' then
			text = 'clan '..checktype:sub(18)
		end
		text = text or checktype
		if rank and checktype:sub(1, 6) == 'group_' then
			text = text..' '..tostring(rank)
		end
		return text
	end

	local function groupStaffType(plr)
		local rank
		for _ = 1, 2 do
			local done = false
			task.spawn(function()
				local ok, res = pcall(function() return plr:GetRankInGroup(STAFF_GROUP) end)
				if ok and type(res) == 'number' then rank = res end
				done = true
			end)
			local t = tick()
			repeat task.wait(0.1) until done or tick() - t > 8
			if rank or not plr.Parent then break end
			task.wait(3)
		end
		if not rank then return nil end
		if rank >= 230 then return 'group_admin', rank end
		if rank == 160 then return 'group_artist', rank end
		if rank == 159 then return 'group_director', rank end
		if rank == 121 then return 'group_ac_mod', rank end
		if rank >= 100 and rank <= 150 then return 'group_mod', rank end
		return nil, rank
	end

	getgenv()._onnation_staffCounts = {spec=0, mod=0, impossible=0}
	local function refreshStaffCounts()
		local c = {spec=0, mod=0, impossible=0}
		for _, data in pairs(detectedPlayers) do
			local ct = data.checktype
			if ct == 'spectator' then c.spec += 1
			elseif ct == 'impossible_join' then c.impossible += 1
			elseif ct == 'unverified' then c.impossible += 1
			else c.mod += 1 end
		end
		getgenv()._aerov4_staffCounts = c
		vapeEvents.StaffCountUpdate:Fire()
	end

	local function record(plr, checktype, rank)
		local state = stateOf(checktype)
		detectedPlayers[plr.UserId] = {
			name = plr.Name,
			checktype = checktype,
			state = state,
			sev = STATES[state].sev,
			label = labelOf(checktype, rank),
			detectedTime = tick()
		}
	end

	local function staffFunction(plr, checktype, rank)
		local state = stateOf(checktype)
		local existing = detectedPlayers[plr.UserId]
		if existing and existing.sev >= STATES[state].sev then return end
		if not vape.Loaded then repeat task.wait() until vape.Loaded end
		local duration = 30
		local playerName = plr.Name
		local playerId = plr.UserId
		record(plr, checktype, rank)
		notif('StaffDetector', 'staff detected ('..labelOf(checktype, rank)..'): '..playerName..' ('..playerId..')', duration, 'alert')
		if state == 'red' then
			whitelist.customtags[playerName] = {{text='GAME STAFF', color=Color3.new(1,0,0)}}
		else
			whitelist.customtags[playerName] = {{text='SUS', color=Color3.fromRGB(255, 159, 67)}}
		end
		local isClanCheck = checktype:find('clan')
		if Party.Enabled and not isClanCheck then pcall(bedwars.PartyController.leaveParty) end
		local modeValue = Mode.Value
		if modeValue == 'Uninject' then
			task.spawn(function() vape:Uninject() end)
			game:GetService('StarterGui'):SetCore('SendNotification', {Title='StaffDetector',Text='Staff Detected ('..labelOf(checktype, rank)..')\n'..playerName..' ('..playerId..')',Duration=duration})
		elseif modeValue == 'Requeue' then
			pcall(bedwars.QueueController.leaveQueue)
			bedwars.QueueController:joinQueue(store.queueType)
		elseif modeValue == 'Profile' then
			if state == 'red' then
				vape.Save = function() end
				if vape.Profile ~= Profile.Value then vape:Load(true, Profile.Value) end
			end
		elseif modeValue == 'AutoConfig' then
			local safe = {AutoClicker=true,Reach=true,Sprint=true,HitFix=true,StaffDetector=true}
			vape.Save = function() end
			for i, v in vape.Modules do
				if not (safe[i] or v.Category == 'Render') then
					if v.Enabled then v:Toggle() end
					v:SetBind('')
				end
			end
		end
		refreshStaffCounts()
	end

	local function playerAdded(plr)
		joined[plr.UserId] = plr.Name
		if plr == lplr then return end
		if processing[plr.UserId] then return end
		processing[plr.UserId] = true

		if not listsLoaded then
			local t = tick()
			repeat task.wait(0.1) until listsLoaded or (tick()-t > 3)
		end

		if table.find(blacklisteduserids, plr.UserId) or (Users and table.find(Users.ListEnabled, tostring(plr.UserId))) then
			staffFunction(plr, 'blacklisted_user')
			processing[plr.UserId] = nil
			return
		end

		if apiModNames[plr.Name:lower()] then
			staffFunction(plr, 'known_mod')
			processing[plr.UserId] = nil
			return
		end

		if RankCheck and RankCheck.Enabled then
			task.spawn(function()
				local checktype, rank = groupStaffType(plr)
				if checktype and plr.Parent and StaffDetector.Enabled then
					staffFunction(plr, checktype, rank)
				end
			end)
		end

		local function spectatorFunction(plr)
			local existing = detectedPlayers[plr.UserId]
			if existing and existing.sev >= STATES.green.sev then return end
			if not vape.Loaded then repeat task.wait() until vape.Loaded end
			record(plr, 'spectator')
			notif('StaffDetector', 'spectator: '..plr.Name..' ('..tostring(plr.UserId)..') [has friend(s) in server]', 15, 'info')
			refreshStaffCounts()
		end

		local function unverifiedFunction(plr, failed, checked)
			local existing = detectedPlayers[plr.UserId]
			if existing and existing.sev >= STATES.yellow.sev then return end
			if not vape.Loaded then repeat task.wait() until vape.Loaded end
			record(plr, 'unverified')
			notif('StaffDetector', 'cant check '..plr.Name..' ('..tostring(plr.UserId)..') friends list gng, could be staff. couldnt check '..tostring(failed)..'/'..tostring(checked)..' ppl', 30, 'warning')
			refreshStaffCounts()
		end

		local function checkJoin()
			if not plr:GetAttribute('Team') and plr:GetAttribute('Spectator') then
				local hasFriend = false
				local failed = 0
				local checked = 0
				for _, sp in ipairs(playersService:GetPlayers()) do
					if sp ~= plr then
						checked = checked + 1
						local ok, res = pcall(function() return plr:IsFriendsWith(sp.UserId) end)
						if not ok then failed = failed + 1 end
						if ok and res then hasFriend = true break end
					end
				end
				if hasFriend then
					spectatorFunction(plr)
				elseif failed > 0 or checked == 0 then
					unverifiedFunction(plr, failed, checked)
				else
					staffFunction(plr, 'impossible_join')
				end
				return true
			end
			return false
		end

		local spectatorConnection
		spectatorConnection = plr:GetAttributeChangedSignal('Spectator'):Connect(function()
			if checkJoin() then spectatorConnection:Disconnect() processing[plr.UserId] = nil end
		end)
		StaffDetector:Clean(spectatorConnection)

		if checkJoin() then processing[plr.UserId] = nil return end

		if Clans.Enabled then
			local function checkClanTag()
				local clanTag = plr:GetAttribute('ClanTag')
				if clanTag and table.find(blacklistedclans, clanTag) then
					staffFunction(plr, 'blacklisted_clan_' .. clanTag:lower())
				end
			end
			if plr:GetAttribute('ClanTag') then
				checkClanTag()
			else
				local clanConnection
				clanConnection = plr:GetAttributeChangedSignal('ClanTag'):Connect(function()
					clanConnection:Disconnect()
					checkClanTag()
				end)
				StaffDetector:Clean(clanConnection)
				task.delay(5, function() if clanConnection then clanConnection:Disconnect() end end)
			end
		end

		processing[plr.UserId] = nil
	end

	local function playerRemoving(plr)
		local userId = plr.UserId
		joined[userId] = nil
		processing[userId] = nil
		if detectedPlayers[userId] then
			local data = detectedPlayers[userId]
			notif('StaffDetector', data.name .. ' (' .. data.label .. ') has left the server', 30, 'warning')
			if whitelist.customtags[data.name] then whitelist.customtags[data.name] = nil end
			detectedPlayers[userId] = nil
			refreshStaffCounts()
		end
	end

	local function buildText()
		local rows = {}
		local counts = {red = 0, orange = 0, yellow = 0, green = 0}
		for _, data in pairs(detectedPlayers) do
			counts[data.state] += 1
			table.insert(rows, {name = data.name, state = data.state, sev = data.sev, label = data.label})
		end
		if ShowAll.Enabled then
			for _, plr in playersService:GetPlayers() do
				if plr ~= lplr and not detectedPlayers[plr.UserId] then
					table.insert(rows, {name = plr.Name, sev = 0, label = 'clear'})
				end
			end
		end
		table.sort(rows, function(a, b)
			if a.sev ~= b.sev then return a.sev > b.sev end
			return a.name:lower() < b.name:lower()
		end)
		local lines = {}
		if Title.Enabled then
			lines[1] = TitleOffset.Enabled and '<b>Staff List</b>\n<font size="4"> </font>' or '<b>Staff List</b>'
		end
		if Compact.Enabled then
			local parts = {}
			for _, key in {'red', 'orange', 'yellow', 'green'} do
				if counts[key] > 0 then
					table.insert(parts, '<font color="'..STATES[key].hex..'">'..counts[key]..' '..STATES[key].name..'</font>')
				end
			end
			table.insert(lines, #parts > 0 and table.concat(parts, '  ') or 'no staff')
		else
			for _, row in rows do
				if row.state then
					table.insert(lines, '<font color="'..STATES[row.state].hex..'">'..row.name..'</font>  ['..row.label..']')
				else
					table.insert(lines, '<font color="#9a9a9a">'..row.name..'  ['..row.label..']</font>')
				end
			end
			if #rows == 0 then
				table.insert(lines, 'no staff')
			end
		end
		return table.concat(lines, '\n')
	end

	StaffDetector = vape.Categories.Utility:CreateModule({
		Name = 'StaffDetector',
		Function = function(callback)
			if callback then
				StaffDetector:Clean(playersService.PlayerAdded:Connect(playerAdded))
				StaffDetector:Clean(playersService.PlayerRemoving:Connect(playerRemoving))
				for _, v in playersService:GetPlayers() do task.spawn(playerAdded, v) end
			else
				for _, data in detectedPlayers do
					if whitelist.customtags[data.name] then whitelist.customtags[data.name] = nil end
				end
				table.clear(joined) table.clear(processing) table.clear(detectedPlayers)
				refreshStaffCounts()
			end
		end,
		Tooltip = 'detects people with staff role and etc. red is staff, orange is sus, yellow is couldnt check, green is a spectator with a friend'
	})

	Mode = StaffDetector:CreateDropdown({Name='Mode',List={'Uninject','Profile','Requeue','AutoConfig','Notify'},Function=function(val) if Profile.Object then Profile.Object.Visible = val=='Profile' end end})
	Clans = StaffDetector:CreateToggle({Name='Blacklist clans',Default=true})
	RankCheck = StaffDetector:CreateToggle({
		Name = 'Group rank check',
		Default = true,
		Tooltip = 'checks the bedwars group rank of everyone, same ranks the game uses for mods, ac mods, directors and admins'
	})
	Party = StaffDetector:CreateToggle({Name='Leave party'})
	Profile = StaffDetector:CreateTextBox({Name='Profile',Default='default',Darker=true,Visible=false})
	Users = StaffDetector:CreateTextList({Name='Users',Placeholder='player (userid)',Function=function() end})
	task.defer(function() if Profile and Profile.Object then Profile.Object.Visible = (Mode.Value=='Profile') end end)

	StaffList = vape:CreateOverlay({
		Name = 'Staff List',
		Icon = getcustomasset('aerov4/assets/new/textguiicon.png'),
		Size = UDim2.fromOffset(16, 12),
		Position = UDim2.fromOffset(12, 14),
		Function = function(callback)
			if callback then
				local lastText, lastSize, lastFont
				repeat
					local text = buildText()
					local size = TextSize.Value
					local font = FontOption.Value
					if text ~= lastText or size ~= lastSize or font ~= lastFont then
						lastText, lastSize, lastFont = text, size, font
						label.Text = text
						label.FontFace = font
						label.TextSize = size
						local bounds = getfontsize(removeTags(text), size, font)
						holder.Size = UDim2.fromOffset(bounds.X + 16, bounds.Y + (Title.Enabled and TitleOffset.Enabled and 4 or 16))
					end
					task.wait(0.5)
				until not StaffList.Button or not StaffList.Button.Enabled
			end
		end
	})
	FontOption = StaffList:CreateFont({
		Name = 'font',
		Blacklist = 'Arial'
	})
	Compact = StaffList:CreateToggle({
		Name = 'compact',
		Tooltip = 'just shows how many of each color instead of every name'
	})
	ShowAll = StaffList:CreateToggle({
		Name = 'show all players',
		Tooltip = 'also lists everyone else in the server in gray'
	})
	StaffList:CreateColorSlider({
		Name = 'background color',
		DefaultValue = 0,
		DefaultOpacity = 0.5,
		Function = function(hue, sat, val, opacity)
			holder.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
			holder.BackgroundTransparency = 1 - opacity
		end
	})
	BorderColor = StaffList:CreateColorSlider({
		Name = 'border color',
		Function = function(hue, sat, val, opacity)
			stroke.Color = Color3.fromHSV(hue, sat, val)
			stroke.Transparency = 1 - opacity
		end,
		Darker = true,
		Visible = false
	})
	TextSize = StaffList:CreateSlider({
		Name = 'text size',
		Min = 1,
		Max = 30,
		Default = 16
	})
	Title = StaffList:CreateToggle({
		Name = 'title',
		Function = function(callback)
			if TitleOffset.Object then
				TitleOffset.Object.Visible = callback
			end
		end,
		Default = true
	})
	TitleOffset = StaffList:CreateToggle({
		Name = 'offset',
		Default = true,
		Darker = true
	})
	StaffList:CreateToggle({
		Name = 'border',
		Function = function(callback)
			stroke.Enabled = callback
			BorderColor.Object.Visible = callback
		end
	})
	holder = Instance.new('Frame')
	holder.BackgroundColor3 = Color3.new()
	holder.BackgroundTransparency = 0.5
	holder.Parent = StaffList.Children
	vape:Clean(StaffList.Children:GetPropertyChangedSignal('AbsolutePosition'):Connect(function()
		if vape.ThreadFix then
			setthreadidentity(8)
		end
		local newside = StaffList.Children.AbsolutePosition.X > (vape.gui.AbsoluteSize.X / 2)
		holder.Position = UDim2.fromScale(newside and 1 or 0, 0)
		holder.AnchorPoint = Vector2.new(newside and 1 or 0, 0)
	end))
	local corner = Instance.new('UICorner')
	corner.CornerRadius = UDim.new(0, 5)
	corner.Parent = holder
	label = Instance.new('TextLabel')
	label.Size = UDim2.new(1, -16, 1, -16)
	label.Position = UDim2.fromOffset(8, 8)
	label.BackgroundTransparency = 1
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.TextSize = 16
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeColor3 = Color3.new()
	label.TextStrokeTransparency = 0.8
	label.Font = Enum.Font.Arial
	label.RichText = true
	label.Parent = holder
	stroke = Instance.new('UIStroke')
	stroke.Enabled = false
	stroke.Color = Color3.fromHSV(0.44, 1, 1)
	stroke.Parent = holder
	addBlur(holder)
end)

run(function()
	TrapDisabler = vape.Categories.Utility:CreateModule({
		Name = 'AntiTrap',
		Tooltip = 'stops traps that rely on ur client reporting them'
	})

	TrapSnap = TrapDisabler:CreateToggle({
		Name = 'Snap traps',
		Default = true,
		Tooltip = 'stops snap traps from freezing u'
	})

	TrapMine = TrapDisabler:CreateToggle({
		Name = 'Landmines',
		Default = true,
		Tooltip = 'stops invisible landmines from going off on u'
	})

	TrapTeleport = TrapDisabler:CreateToggle({
		Name = 'Teleport blocks',
		Default = true,
		Tooltip = 'stops teleport blocks from moving u'
	})

	TrapPortal = TrapDisabler:CreateToggle({
		Name = 'Void portals',
		Default = true,
		Tooltip = 'stops void portals from moving u, also blocks ur own'
	})
end)

run(function()
	local AutoPatch
	local LimitBlocks
	local AutoSwitch
	local TeamCheck
	local previousSlot = nil
	local heldType = nil
	local lastActive = 0
	local lastPlaceTime = 0
	local lastSwing = 0
	local hotUntil = 0
	local nextScan = 0
	local cellsBed = nil
	local cellsGrid = nil
	local cells = {}
	local known = {}
	local pending = {}
	local friendly = {}
	local firstMissing = {}
	local attempts = {}
	local RANGE = 15
	local NEAR = 60
	local OFFSETS = {}
	for x = -4, 4 do
		for y = -1, 3 do
			for z = -4, 4 do
				table.insert(OFFSETS, Vector3.new(x, y, z))
			end
		end
	end

	local ALLOWED_BLOCKS = {
		obsidian = true,
		stone = true,
		stone_brick = true,
		ceramic = true,
		wood_plank_oak = true,
		wood_oak_plank = true,
		wood_plank_birch = true,
		wood_plank_spruce = true,
		wood_plank_hickory = true,
		wood_plank_maple = true,
		wood_plank_fir = true
	}

	local function isAllowedBlock(itemType)
		if ALLOWED_BLOCKS[itemType] then return true end
		return itemType:find('wool') ~= nil or itemType:find('^clay') ~= nil
	end

	local function cellKey(v)
		return math.floor(v.X + 0.5) .. ',' .. math.floor(v.Y + 0.5) .. ',' .. math.floor(v.Z + 0.5)
	end

	local function sameTeam(plr)
		if not plr then return false end
		if plr == lplr then return true end
		local myTeam = lplr:GetAttribute('Team')
		return myTeam ~= nil and plr:GetAttribute('Team') == myTeam
	end

	local function getMyBed()
		local myTeam = lplr:GetAttribute('Team')
		if not myTeam then return nil end
		local root = entitylib.character and entitylib.character.RootPart
		local best, bestPos, bestDist
		for _, bed in collectionService:GetTagged('bed') do
			if bed and bed.Parent and bed:GetAttribute('Team' .. myTeam .. 'NoBreak') then
				local bedPos = bed:IsA('BasePart') and bed.Position or (bed.PrimaryPart and bed.PrimaryPart.Position or bed:GetPivot().Position)
				local dist = root and (root.Position - bedPos).Magnitude or 0
				if not bestDist or dist < bestDist then
					best, bestPos, bestDist = bed, bedPos, dist
				end
			end
		end
		return best, bestPos
	end

	local function getStacks(hotbarOnly)
		local list = {}
		local source = hotbarOnly and store.inventory.hotbar or invItems()
		for i, v in source do
			local item = hotbarOnly and v.item or v
			if item and (item.amount or 0) > 0 then
				local meta = bedwars.ItemMeta[item.itemType]
				if meta and meta.block and not meta.block.seeThrough and isAllowedBlock(item.itemType) then
					table.insert(list, {
						itemType = item.itemType,
						slot = i - 1,
						left = item.amount,
						health = meta.block.health or 0
					})
				end
			end
		end
		table.sort(list, function(a, b)
			return a.health > b.health
		end)
		return list
	end

	local function pickStacks()
		if not LimitBlocks.Enabled then return getStacks(false), false end
		local list = getStacks(true)
		for _, stack in list do
			if stack.slot == store.inventory.hotbarSlot then
				return {stack}, false
			end
		end
		if AutoSwitch.Enabled then return list, true end
		return {}, false
	end

	local function chooseStack(stacks, key)
		local count = #stacks
		if count == 0 then return nil end
		local start = math.max((attempts[key] or 0) - 1, 0)
		for i = 0, count - 1 do
			local stack = stacks[(start + i) % count + 1]
			if stack.left > 0 then return stack end
		end
		return nil
	end

	local function restoreSlot()
		if previousSlot then
			hotbarSwitch(previousSlot)
		end
		previousSlot = nil
		heldType = nil
	end

	local function switchTo(itemType, slot)
		if heldType == itemType then return end
		previousSlot = previousSlot or store.inventory.hotbarSlot
		hotbarSwitch(slot)
		heldType = itemType
		local deadline = os.clock() + 0.3
		repeat
			local tool = store.hand and store.hand.tool
			if tool and tool.Name == itemType then break end
			task.wait()
		until os.clock() > deadline
	end

	local function placeOne(worldPos, itemType)
		local currentCPS = tonumber(bedwars.SharedConstants and bedwars.SharedConstants.BLOCK_PLACE_CPS) or 12
		local defaultCPS = tonumber(bedwars.DefaultPlaceCPS) or currentCPS
		local delayTime = 1 / math.max(math.min(currentCPS, defaultCPS), 1)
		local elapsed = tick() - lastPlaceTime
		if elapsed < delayTime then
			task.wait(delayTime - elapsed)
		end
		if not AutoPatch.Enabled then return end
		lastPlaceTime = tick()
		task.spawn(function()
			bedwars.placeBlock(worldPos, itemType, false)
			if store.hand and store.hand.toolType == 'block' and os.clock() - lastSwing > 0.12 then
				lastSwing = os.clock()
				pcall(function()
					bedwars.ViewmodelController:playAnimation(bedwars.AnimationType.FP_USE_ITEM)
				end)
			end
		end)
	end

	local function insideBed(cf, size, pos)
		local rel = cf:PointToObjectSpace(pos)
		return math.abs(rel.X) < size.X / 2 + 0.5 and math.abs(rel.Y) < size.Y / 2 + 0.5 and math.abs(rel.Z) < size.Z / 2 + 0.5
	end

	local function isEnemyBlock(block)
		local owner = block:GetAttribute('PlacedByUserId')
		if not owner or owner == 0 then return false end
		local plr = playersService:GetPlayerByUserId(owner)
		if not plr then return false end
		return plr:GetAttribute('Team') ~= lplr:GetAttribute('Team')
	end

	local function resetState()
		table.clear(known)
		table.clear(pending)
		table.clear(friendly)
		table.clear(firstMissing)
		table.clear(attempts)
		table.clear(cells)
		cellsBed = nil
		cellsGrid = nil
		nextScan = 0
	end

	local function buildCells(bed, bedGrid)
		table.clear(cells)
		local cf, size
		if bed:IsA('Model') then
			cf, size = bed:GetBoundingBox()
		else
			cf, size = bed.CFrame, bed.Size
		end
		for _, off in OFFSETS do
			local cell = bedGrid + off
			local worldPos = cell * 3
			if not insideBed(cf, size, worldPos) then
				table.insert(cells, {cell = cell, pos = worldPos, key = cellKey(cell)})
			end
		end
		cellsBed = bed
		cellsGrid = bedGrid
	end

	local function scan()
		local blockStore = bedwars.BlockController:getStore()
		local now = tick()
		local missing = {}
		for _, c in cells do
			local key = c.key
			local block = blockStore:getBlockAt(c.cell)
			if block then
				firstMissing[key] = nil
				attempts[key] = nil
				if not known[key] and block.Name ~= 'bed' and not isEnemyBlock(block) then
					known[key] = true
				end
			elseif known[key] then
				local spared = friendly[key]
				if spared and now < spared then
					known[key] = nil
					firstMissing[key] = nil
				else
					firstMissing[key] = firstMissing[key] or now
					if now - firstMissing[key] >= 0.06 and now >= (pending[key] or 0) then
						table.insert(missing, c)
					end
				end
			end
		end
		return missing
	end

	AutoPatch = vape.Categories.World:CreateModule({
		Name = 'AutoPatch',
		Function = function(callback)
			local aeroAlive = newRun(AutoPatch)
			if callback then
				resetState()
				previousSlot = nil
				heldType = nil
				lastActive = 0
				AutoPatch:Clean(vapeEvents.BreakBlockEvent.Event:Connect(function(data)
					local pos = type(data) == 'table' and data.blockRef and data.blockRef.blockPosition
					if pos then
						nextScan = 0
						hotUntil = tick() + 0.6
					end
					if pos and TeamCheck.Enabled and sameTeam(data.player) then
						local key = cellKey(pos)
						friendly[key] = tick() + 2
						known[key] = nil
					end
				end))
				repeat
					pcall(function()
						local bed, bedPos = getMyBed()
						if not bed then
							resetState()
							restoreSlot()
							return
						end
						local root = entitylib.character and entitylib.character.RootPart
						if not entitylib.isAlive or not root then return end
						local now = tick()
						if now < nextScan then return end
						local gap = (root.Position - bedPos).Magnitude <= NEAR and 0.1 or 0.5
						if now < hotUntil then gap = 0.03 end
						nextScan = now + gap
						local _, bedGrid = getPlacedBlock(bedPos)
						if not bedGrid then return end
						if bed ~= cellsBed or bedGrid ~= cellsGrid then
							table.clear(known)
							buildCells(bed, bedGrid)
						end
						local missing = scan()
						local todo = {}
						for _, spot in missing do
							if (root.Position - spot.pos).Magnitude <= RANGE then
								table.insert(todo, spot)
							end
						end
						local placedAny = false
						if #todo > 0 then
							local stacks, canSwitch = pickStacks()
							if #stacks > 0 then
								table.sort(todo, function(a, b)
									return (a.pos - bedPos).Magnitude < (b.pos - bedPos).Magnitude
								end)
								for _, spot in todo do
									if not AutoPatch.Enabled then break end
									local stack = chooseStack(stacks, spot.key)
									if not stack then break end
									if canSwitch and stack.slot ~= store.inventory.hotbarSlot then
										switchTo(stack.itemType, stack.slot)
									end
									stack.left -= 1
									attempts[spot.key] = (attempts[spot.key] or 0) + 1
									pending[spot.key] = tick() + 0.4
									placeOne(spot.pos, stack.itemType)
									placedAny = true
								end
							end
						end
						if placedAny then
							lastActive = tick()
						end
					end)
					if previousSlot and tick() - lastActive > 0.3 then
						pcall(restoreSlot)
					end
					task.wait()
				until not aeroAlive()
				restoreSlot()
				resetState()
			end
		end,
		Tooltip = 'puts blocks back around ur bed when they get broken gng'
	})
	LimitBlocks = AutoPatch:CreateToggle({
		Name = 'limit to blocks',
		Tooltip = 'only patches while ur holdin blocks, off = it grabs blocks from ur hotbar by itself',
		Function = function(callback)
			if AutoSwitch then
				AutoSwitch.Object.Visible = callback
			end
		end
	})
	AutoSwitch = AutoPatch:CreateToggle({
		Name = 'auto switch',
		Darker = true,
		Visible = false,
		Tooltip = 'switches to ur blocks when it needs to patch. only works if the blocks are in ur hotbar'
	})
	TeamCheck = AutoPatch:CreateToggle({
		Name = 'team check',
		Default = true,
		Tooltip = 'wont replace blocks that u or ur teammates broke, off = replaces everything'
	})
	task.defer(function()
		AutoSwitch.Object.Visible = LimitBlocks.Enabled
	end)
end)

run(function()
    local anim
    local asset
    local trackingConnection
    local lastPosition
    local NightmareEmote
    local cachedRootPart
    local cachedHumanoid
    local lastValidationCheck = 0
    
    NightmareEmote = vape.Categories.World:CreateModule({
        Name = "NightmareEmote",
        Function = function(call)
            if call then
                local l__GameQueryUtil__8
                if (not shared.CheatEngineMode) then 
                    l__GameQueryUtil__8 = require(game:GetService("ReplicatedStorage")['rbxts_include']['node_modules']['@easy-games']['game-core'].out).GameQueryUtil 
                else
                    local backup = {}; function backup:setQueryIgnored() end; l__GameQueryUtil__8 = backup;
                end
                local l__TweenService__9 = tweenService
                local player = playersService.LocalPlayer
                local character = player.Character
                
                if not character then 
                    NightmareEmote:Toggle() 
                    return 
                end
                
                local humanoid = character:WaitForChild("Humanoid")
                local rootPart = character.PrimaryPart or character:FindFirstChild("HumanoidRootPart")
                
                if not rootPart then 
                    NightmareEmote:Toggle() 
                    return 
                end
                
                cachedRootPart = rootPart
                cachedHumanoid = humanoid
                lastPosition = rootPart.Position
                lastValidationCheck = 0
                
                local v10 = game:GetService("ReplicatedStorage"):WaitForChild("Assets"):WaitForChild("Effects"):WaitForChild("NightmareEmote"):Clone()
                asset = v10
                v10.Parent = game.Workspace
                
                local descendants = v10:GetDescendants()
                for _, part in ipairs(descendants) do
                    if part:IsA("BasePart") then
                        l__GameQueryUtil__8:setQueryIgnored(part, true)
                        part.CanCollide = false
                        part.Anchored = true
                    end
                end
                
                local l__Outer__15 = v10:FindFirstChild("Outer")
                if l__Outer__15 then
                    l__TweenService__9:Create(l__Outer__15, TweenInfo.new(1.5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), {
                        Orientation = l__Outer__15.Orientation + Vector3.new(0, 360, 0)
                    }):Play()
                end
                
                local l__Middle__16 = v10:FindFirstChild("Middle")
                if l__Middle__16 then
                    l__TweenService__9:Create(l__Middle__16, TweenInfo.new(12.5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), {
                        Orientation = l__Middle__16.Orientation + Vector3.new(0, -360, 0)
                    }):Play()
                end
                
                anim = Instance.new("Animation")
                anim.AnimationId = "rbxassetid://9191822700"
                anim = humanoid:LoadAnimation(anim)
                anim:Play()
                
                local movementThresholdSq = 0.1 * 0.1
                
                trackingConnection = runService.RenderStepped:Connect(function()
                    if not asset or not asset.Parent then 
                        if trackingConnection then
                            trackingConnection:Disconnect()
                        end
                        return 
                    end
                    
                    local currentTime = tick()
                    
                    if (currentTime - lastValidationCheck) > 0.5 then
                        if not character or not character.Parent then
                            asset:Destroy()
                            asset = nil
                            if trackingConnection then
                                trackingConnection:Disconnect()
                            end
                            NightmareEmote:Toggle()
                            return
                        end
                        
                        if not cachedRootPart or not cachedRootPart.Parent then
                            cachedRootPart = character.PrimaryPart or character:FindFirstChild("HumanoidRootPart")
                        end
                        
                        if not cachedHumanoid or not cachedHumanoid.Parent then
                            cachedHumanoid = character:FindFirstChildOfClass("Humanoid")
                        end
                        
                        if not cachedRootPart or not cachedHumanoid or cachedHumanoid.Health <= 0 then
                            asset:Destroy()
                            asset = nil
                            if trackingConnection then
                                trackingConnection:Disconnect()
                            end
                            NightmareEmote:Toggle()
                            return
                        end
                        
                        lastValidationCheck = currentTime
                    end
                    
                    if lastPosition and cachedRootPart then
                        local currentPosition = cachedRootPart.Position
                        local dx = currentPosition.X - lastPosition.X
                        local dy = currentPosition.Y - lastPosition.Y
                        local dz = currentPosition.Z - lastPosition.Z
                        local distanceMovedSq = dx * dx + dy * dy + dz * dz
                        
                        if distanceMovedSq > movementThresholdSq then
                            asset:Destroy()
                            asset = nil
                            if trackingConnection then
                                trackingConnection:Disconnect()
                            end
                            NightmareEmote:Toggle()
                            return
                        end
                        
                        lastPosition = currentPosition
                    end
                    
                    if cachedRootPart then
                        v10:SetPrimaryPartCFrame(cachedRootPart.CFrame * CFrame.new(0, -3, 0))
                    end
                end)
                
                NightmareEmote:Clean(trackingConnection)
                
            else 
                if trackingConnection then
                    trackingConnection:Disconnect()
                    trackingConnection = nil
                end
                
                if anim then 
                    anim:Stop()
                    anim = nil
                end
                
                if asset then
                    asset:Destroy() 
                    asset = nil
                end
                
                lastPosition = nil
                cachedRootPart = nil
                cachedHumanoid = nil
                lastValidationCheck = 0
            end
        end
    })
end)

run(function()
    local AutoTool
    local old, event
    
    local function switchHotbarItem(block)
        if store.hand and store.hand.toolType == 'block' then return end
        if block and not block:GetAttribute('NoBreak') and not block:GetAttribute('Team'..(lplr:GetAttribute('Team') or 0)..'NoBreak') then
            local meta = bedwars.ItemMeta and bedwars.ItemMeta[block.Name]
			if not meta or not meta.block then return end
			local tool, slot = store.tools and store.tools[meta.block.breakType], nil
            if tool then
                for i, v in store.inventory.hotbar do
                    if v.item and v.item.itemType == tool.itemType then slot = i - 1 break end
                end
    
                if hotbarSwitch(slot) then
                    if inputService:IsMouseButtonPressed(0) then 
                        event:Fire() 
                    end
                    return true
                end
            end
        end
    end
    
    AutoTool = vape.Categories.World:CreateModule({
        Name = 'AutoTool',
        Function = function(callback)
            if callback then
                event = Instance.new('BindableEvent')
                AutoTool:Clean(event)
                AutoTool:Clean(event.Event:Connect(function()
                    contextActionService:CallFunction('block-break', Enum.UserInputState.Begin, newproxy(true))
                end))
                getgenv().registerHitBlockPatch('AutoTool', function(self, maid, raycastparams, ...)
                    local ok, block = pcall(function()
                        return self.clientManager:getBlockSelector():getMouseInfo(1, {ray = raycastparams})
                    end)
                    if not ok then return nil end
                    local inst = block and block.target and block.target.blockInstance or nil
                    local switched = false
                    pcall(function() switched = switchHotbarItem(inst) == true end)
                    if switched then return false end
                    return nil
                end)
            else
                getgenv().unregisterHitBlockPatch('AutoTool')
                old = nil
            end
        end,
        Tooltip = 'auto selects the correct tool'
    })
end)
	
store.chestTeamCache = setmetatable({}, {__mode = 'k'})
function store.getChestTeam(chest)
	if not chest then return nil end
	local cached = store.chestTeamCache[chest]
	if cached then return cached end
	local pos = chest:IsA('BasePart') and chest.Position or (chest:IsA('Model') and chest:GetPivot().Position)
	if not pos then return nil end
	local best, bestDist
	for _, tag in {'bed', 'BedwarsItemShop', 'TeamUpgradeShopkeeper'} do
		for _, thing in collectionService:GetTagged(tag) do
			local part = thing:IsA('BasePart') and thing or thing:FindFirstChildWhichIsA('BasePart', true)
			local team = thing:GetAttribute('TeamId') or thing:GetAttribute('Team')
			if part and team ~= nil and team ~= '' then
				local dist = (part.Position - pos).Magnitude
				if not bestDist or dist < bestDist then
					best, bestDist = tostring(team), dist
				end
			end
		end
	end
	if best and bestDist <= 150 then
		store.chestTeamCache[chest] = best
		return best
	end
	return nil
end
function store.isMyTeamChest(chest)
	local team = store.getChestTeam(chest)
	local mine = lplr:GetAttribute('Team')
	return team ~= nil and mine ~= nil and team == tostring(mine)
end

run(function()
	local ChestSteal
	local Range
	local Open
	local Skywars
	local TeamFilter
	local Delays = setmetatable({}, {__mode = 'k'})
	
	local function isTeamChest(chest)
		store.getChestTeam(chest)
		if not TeamFilter.Enabled then return false end
		return store.isMyTeamChest(chest)
	end
	
	local function lootChest(chest)
		chest = chest and chest.Value or nil
		if not chest then return end
		
		local chestitems = chest and chest:GetChildren() or {}
		if #chestitems > 1 and (Delays[chest] or 0) < tick() then
			Delays[chest] = tick() + 0.2
			bedwars.Client:GetNamespace('Inventory'):Get('SetObservedChest'):SendToServer(chest)
	
			for _, v in chestitems do
				if v:IsA('Accessory') then
					task.spawn(function()
						pcall(function()
							bedwars.Client:GetNamespace('Inventory'):Get('ChestGetItem'):CallServer(chest, v)
						end)
					end)
				end
			end
	
			bedwars.Client:GetNamespace('Inventory'):Get('SetObservedChest'):SendToServer(nil)
		end
	end
	
	local chestRun = 0
	ChestSteal = vape.Categories.World:CreateModule({
		Name = 'ChestSteal',
		Function = function(callback)
			chestRun += 1
			local myRun = chestRun
			if callback then
				local chests = collection('chest', ChestSteal)
				repeat task.wait() until store.queueType ~= 'bedwars_test' or not ChestSteal.Enabled or myRun ~= chestRun
				if not ChestSteal.Enabled or myRun ~= chestRun then return end
				if (not Skywars.Enabled) or store.queueType:find('skywars') then
					repeat
						if entitylib.isAlive and store.matchState ~= 2 then
							if Open.Enabled then
								if bedwars.AppController:isAppOpen('ChestApp') then
									lootChest(lplr.Character:FindFirstChild('ObservedChestFolder'))
								end
							else
								local localPosition = entitylib.character.RootPart.Position
								for _, v in chests do
									if (localPosition - v.Position).Magnitude <= Range.Value then
										if isTeamChest(v) then continue end
										lootChest(v:FindFirstChild('ChestFolderValue'))
									end
								end
							end
						end
						task.wait(0.1)
					until not ChestSteal.Enabled or myRun ~= chestRun
				end
			end
		end,
		Tooltip = 'takes items from near chests'
	})
	Range = ChestSteal:CreateSlider({
		Name = 'Range',
		Min = 0,
		Max = 18,
		Default = 18,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	Open = ChestSteal:CreateToggle({Name = 'GUI Check'})
	Skywars = ChestSteal:CreateToggle({
		Name = 'Only Skywars',
		Function = function()
			if ChestSteal.Enabled then
				ChestSteal:Toggle()
				ChestSteal:Toggle()
			end
		end
	})
	TeamFilter = ChestSteal:CreateToggle({
		Name = 'Team Check',
		Default = false
	})
end)

run(function()
	local FPSBoost
	local Kill
	local Visualizer
	local Shadows
	local Neon
	local Potato
	local Textures
	local Graphics
	local Light
	local Effects
	local StatusFx
	local savedEffects = {}
	local savedUtils = {}
	local savedParts = setmetatable({}, {__mode = 'k'})
	local savedTextures = {}
	local killActive = false
	local generation = 0
	local descendantConnection
	local unloading = false
	local rgb = Color3.fromRGB
	local lighting = cloneref(game:GetService('Lighting'))
	local effectClasses = {ParticleEmitter = true, Trail = true, Smoke = true, Fire = true, Sparkles = true}
	local textureClasses = {Decal = true, Texture = true, SpecialMesh = true, SurfaceAppearance = true}
	local savedEmitters = setmetatable({}, {__mode = 'k'})
	local savedFx = setmetatable({}, {__mode = 'k'})
	local templateActive = false
	local effectUtil
	local effectOriginal
	local effectGuard
	local hooks = {}
	local hooked = {}
	local hookWatching = false
	local boltLib
	local boltOriginal
	local boltWrapper
	local hookTargets = {
		{controller = 'LightningController', methods = {'playDefaultExplosion', 'playSpearExplosion'}},
		{controller = 'StaticController', methods = {'playHitSpark'}}
	}
	local visualNames = {visualizeHitEffect = true, visualizeWeaponEffect = true, visualizeProjectileEffect = true, visualizeToolEffect = true}
	local templateNames = {'StaticHit', 'StaticConnection', 'ForestEnchant', 'Seed', 'SoulReaverAura', 'Cloud', 'FrostEnchantIce', 'EnduranceEnchantRocks', 'AbsorptionEnchantBubble', 'BlockingEnchantShields'}
	local faceNames = {Top = true, Bottom = true, Left = true, Right = true, Front = true, Back = true}
	local fxHard = {FrostEnchantIce = true, EnduranceEnchantRocks = true, AbsorptionEnchantBubble = true, BlockingEnchantShields = true, AntiKnockbackBubble = true}
	local fxSoft = {ForestEnchant = true, Seed = true, SoulReaverAura = true, Cloud = true, VoidifyEffect = true, VoidShieldBreak = true, ShatterStrikeHit = true, SoundBarrierEnchantMusic = true, StaticHit = true}
	local fxTorso = {Fire = true, Flash = true, Main = true, Outline = true, Specs = true}
	local savedPost = setmetatable({}, {__mode = 'k'})
	local savedShadows
	local savedQuality
	local lightActive = false
	local qualityActive = false
	local lightConnection
	local targetCache = {}
	local blockColors = {
		wool_white = rgb(255, 255, 255),
		wool_red = rgb(255, 50, 50),
		wool_green = rgb(50, 255, 50),
		wool_blue = rgb(50, 100, 255),
		wool_yellow = rgb(255, 255, 50),
		wool_orange = rgb(255, 150, 50),
		wool_purple = rgb(180, 50, 255),
		wool_pink = rgb(255, 100, 200),
		wool_black = rgb(50, 50, 50),
		wool_cyan = rgb(50, 255, 255),
		wool_magenta = rgb(255, 50, 150),
		wool_lime = rgb(150, 255, 50),
		wool_brown = rgb(150, 75, 0),
		wool_light_blue = rgb(100, 200, 255),
		wool_gray = rgb(150, 150, 150),
		wool_builder = rgb(200, 200, 200),
		wool_shear = rgb(200, 200, 200),
		wool = rgb(200, 200, 200),
		clay_white = rgb(255, 255, 255),
		clay_black = rgb(50, 50, 50),
		clay_blue = rgb(50, 100, 255),
		clay_dark_brown = rgb(100, 60, 30),
		clay_dark_green = rgb(30, 100, 30),
		clay_gray = rgb(150, 150, 150),
		clay_green = rgb(50, 255, 50),
		clay_light_brown = rgb(200, 170, 120),
		clay_light_green = rgb(150, 255, 150),
		clay_orange = rgb(255, 150, 50),
		clay_pink = rgb(255, 100, 200),
		clay_purple = rgb(180, 50, 255),
		clay_red = rgb(255, 50, 50),
		clay_tan = rgb(210, 180, 140),
		clay_yellow = rgb(255, 255, 50),
		clay = rgb(220, 180, 140),
		wood_plank_spruce = rgb(222, 184, 135),
		wood_plank_birch = rgb(230, 220, 190),
		wood_plank_maple = rgb(200, 140, 90),
		wood_plank_oak = rgb(180, 140, 100),
		wood_plank_oak_builder = rgb(180, 140, 100),
		oak_log = rgb(120, 90, 60),
		birch_log = rgb(220, 210, 180),
		spruce_log = rgb(100, 75, 50),
		hickory_log = rgb(140, 100, 60),
		wood = rgb(180, 140, 100),
		stone = rgb(150, 150, 150),
		stone_brick = rgb(140, 140, 140),
		stone_brick_builder = rgb(140, 140, 140),
		stone_slab = rgb(160, 160, 160),
		stone_pillar = rgb(160, 160, 160),
		stone_tiles = rgb(160, 160, 160),
		stone_player_block = rgb(150, 150, 150),
		andesite = rgb(150, 150, 150),
		andesite_polished = rgb(160, 160, 160),
		diorite = rgb(220, 220, 220),
		diorite_polished = rgb(230, 230, 230),
		granite = rgb(180, 100, 80),
		granite_polished = rgb(190, 110, 90),
		cobblestone = rgb(150, 150, 150),
		limestone = rgb(210, 200, 180),
		marble = rgb(235, 235, 235),
		marble_pillar = rgb(235, 235, 235),
		slate_brick = rgb(90, 95, 100),
		slate_tiles = rgb(90, 95, 100),
		volatile_stone = rgb(150, 150, 150),
		obsidian = rgb(50, 30, 80),
		bedrock = rgb(80, 80, 80),
		tnt = rgb(255, 50, 50),
		sandstone = rgb(220, 200, 150),
		sandstone_polished = rgb(225, 205, 155),
		sandstone_smooth = rgb(225, 205, 155),
		red_sandstone = rgb(190, 110, 60),
		red_sandstone_polished = rgb(195, 115, 65),
		red_sandstone_smooth = rgb(195, 115, 65),
		sand = rgb(220, 200, 150),
		red_sand = rgb(190, 110, 60),
		glass = rgb(200, 230, 230),
		magic_glass = rgb(150, 200, 255),
		diamond = rgb(100, 220, 220),
		diamond_block = rgb(100, 220, 220),
		diamond_ore = rgb(100, 220, 220),
		emerald = rgb(50, 255, 50),
		emerald_block = rgb(50, 255, 50),
		emerald_ore = rgb(50, 255, 50),
		iron = rgb(220, 220, 220),
		iron_block = rgb(220, 220, 220),
		iron_ore = rgb(200, 200, 200),
		iron_ore_mesh_block = rgb(200, 200, 200),
		gold = rgb(255, 215, 0),
		gold_block = rgb(255, 215, 0),
		copper_block = rgb(184, 115, 51),
		steel_block = rgb(170, 170, 180),
		galactite = rgb(100, 80, 160),
		galactite_brick = rgb(100, 80, 160),
		crystal_ore = rgb(180, 150, 255),
		guilded_iron = rgb(230, 200, 100),
		ceramic = rgb(230, 140, 60),
		aquamarine_lantern = rgb(80, 220, 200),
		barrel = rgb(140, 95, 55),
		bookshelf = rgb(150, 100, 60),
		brick = rgb(160, 80, 60),
		grass = rgb(50, 255, 50),
		moss_block = rgb(50, 150, 50),
		dirt = rgb(120, 80, 50),
		void_dirt = rgb(60, 40, 25),
		void_grass = rgb(25, 80, 25),
		ice = rgb(180, 220, 255),
		snow = rgb(255, 255, 255),
		snow_pile = rgb(255, 255, 255),
		glowstone = rgb(255, 240, 150),
		magma_block = rgb(200, 80, 30),
		slime_block = rgb(120, 230, 120),
		gum_block = rgb(255, 150, 200),
		invisible_block = rgb(255, 255, 255),
		void_block = rgb(20, 20, 20),
		smoke_block = rgb(130, 130, 130),
		cotton_candy_block = rgb(255, 200, 230),
		cotton_candy_block_blue = rgb(150, 200, 255),
		cotton_candy_block_orange = rgb(255, 180, 120),
		cotton_candy_block_pink = rgb(255, 150, 200),
		cotton_candy_block_yellow = rgb(255, 240, 150),
		blue_tile = rgb(50, 100, 255),
		concrete_green = rgb(50, 180, 50),
		concrete = rgb(180, 180, 180),
		bed = rgb(200, 50, 50),
		og_bed = rgb(200, 50, 50),
		royale_bed = rgb(200, 50, 50),
		fake_bed = rgb(200, 50, 50),
		barrier = rgb(255, 0, 0),
		ladder = rgb(150, 100, 50),
		vine_ladder = rgb(60, 120, 60),
		scaffold = rgb(180, 140, 100),
		christmas_scaffold = rgb(180, 140, 100),
		drawbridge = rgb(150, 110, 70),
		christmas_drawbridge = rgb(150, 110, 70),
		haybale = rgb(230, 200, 100),
		purple_hay_bale = rgb(180, 50, 255)
	}
	local colorCache = {}
	local blockTerms = {
		'wool', 'clay', 'wood', 'log', 'stone', 'brick',
		'glass', 'plank', 'bed', 'obsidian', 'sand',
		'tnt', 'barrier', 'magic', 'concrete',
		'diamond', 'emerald', 'iron', 'gold',
		'copper', 'steel', 'ore', 'marble', 'slate',
		'granite', 'andesite', 'diorite',
		'grass', 'dirt', 'ice', 'snow', 'moss',
		'slime', 'scaffold', 'ladder', 'tile',
		'cotton_candy', '_block'
	}

	local function getBlockColor(name)
		local cached = colorCache[name]
		if cached then return cached end

		local lower = name:lower()
		local result = blockColors[lower]

		if not result then
			for key, value in blockColors do
				if lower:find(key, 1, true) then
					result = value
					break
				end
			end
		end

		result = result or rgb(150, 150, 150)
		colorCache[name] = result

		return result
	end

	local function blockName(part)
		local parent = part.Parent
		if faceNames[part.Name] and parent and parent:IsA('BasePart') then
			return parent.Name
		end
		return part.Name
	end

	local function isTargetBlock(part)
		if not part:IsA('BasePart') then return false end

		if part:IsA('Seat') then
			return true
		end

		local key = blockName(part)
		local cached = targetCache[key]
		if cached ~= nil then return cached end

		local name = key:lower()
		local result = false

		if blockColors[name] then
			result = true
		else
			for _, term in blockTerms do
				if name:find(term, 1, true) then
					result = true
					break
				end
			end
		end

		targetCache[key] = result
		return result
	end

	local function mapRoot()
		return store.map or workspace:FindFirstChild('Map')
	end

	local function inMap(object, parent)
		local map = mapRoot()
		if not map then return false end

		local target = parent or object
		return target ~= nil and (target == map or target:IsDescendantOf(map))
	end

	local function savePart(part)
		local saved = savedParts[part]
		if saved then return saved end

		saved = {
			Material = part.Material,
			MaterialVariant = part.MaterialVariant,
			Color = part.Color,
			Reflectance = part.Reflectance,
			CastShadow = part.CastShadow,
			TextureID = part:IsA('MeshPart') and part.TextureID or nil
		}

		savedParts[part] = saved
		return saved
	end

	local function put(part, prop, value)
		pcall(function()
			if part[prop] ~= value then
				part[prop] = value
			end
		end)
	end

	local function applyPart(part)
		if not part:IsA('BasePart') or not part.Parent then return end

		local enabled = FPSBoost.Enabled and not unloading
		local shadow = enabled and Shadows.Enabled
		local potato = enabled and Potato.Enabled and isTargetBlock(part)
		local textures = enabled and Textures.Enabled and inMap(part)
		local existing = savedParts[part]
		local variant = existing and existing.MaterialVariant or part.MaterialVariant
		local flat = textures and (variant ~= '' or isTargetBlock(part))
		local neon = enabled and Neon.Enabled and (
			existing and existing.Material == Enum.Material.Neon or part.Material == Enum.Material.Neon
		)

		local needed = shadow or potato or neon or flat or (textures and part:IsA('MeshPart'))

		if not needed and not existing then return end

		local saved = existing or savePart(part)

		put(part, 'Material', saved.Material)
		put(part, 'MaterialVariant', saved.MaterialVariant)
		put(part, 'Color', saved.Color)
		put(part, 'Reflectance', saved.Reflectance)
		put(part, 'CastShadow', saved.CastShadow)

		if part:IsA('MeshPart') and saved.TextureID ~= nil then
			put(part, 'TextureID', saved.TextureID)
		end

		if neon then
			put(part, 'Material', Enum.Material.Plastic)
			put(part, 'Reflectance', 0)
		end

		if potato or flat then
			put(part, 'MaterialVariant', '')
			put(part, 'Material', Enum.Material.SmoothPlastic)
			put(part, 'Color', getBlockColor(blockName(part)))
		end

		if shadow then
			put(part, 'CastShadow', false)
		end

		if part:IsA('MeshPart') and (textures or potato) then
			put(part, 'TextureID', '')
		end

		if not needed then
			savedParts[part] = nil
		end
	end

	local function isTextureObject(object)
		return object:IsA('Decal')
			or object:IsA('Texture')
			or object:IsA('SpecialMesh')
			or object:IsA('SurfaceAppearance')
	end

	local function applyTexture(object)
		if not isTextureObject(object) then return end

		local saved = savedTextures[object]
		local parent = saved and saved.Parent or object.Parent

		if not parent then return end

		local enabled = FPSBoost.Enabled and not unloading
		local hide = false

		if enabled then
			if Textures.Enabled and inMap(object, parent) then
				hide = true
			elseif Potato.Enabled and parent:IsA('BasePart') and isTargetBlock(parent) then
				hide = true
			end
		end

		if not hide and not saved then return end

		if not saved then
			saved = {Parent = parent}

			if object:IsA('Decal') or object:IsA('Texture') then
				saved.Transparency = object.Transparency
			elseif object:IsA('SpecialMesh') then
				saved.TextureId = object.TextureId
			end

			savedTextures[object] = saved
		end

		pcall(function()
			if hide then
				if object:IsA('Decal') or object:IsA('Texture') then
					object.Transparency = 1
				elseif object:IsA('SpecialMesh') then
					object.TextureId = ''
				elseif object:IsA('SurfaceAppearance') then
					object.Parent = nil
				end
			else
				if object:IsA('Decal') or object:IsA('Texture') then
					object.Transparency = saved.Transparency
				elseif object:IsA('SpecialMesh') then
					object.TextureId = saved.TextureId
				elseif object:IsA('SurfaceAppearance') then
					object.Parent = saved.Parent
				end
			end
		end)

		if not hide then
			savedTextures[object] = nil
		end
	end

	local function fxWanted(tag)
		if not FPSBoost.Enabled or unloading then return false end
		return StatusFx.Enabled
	end

	local function fxKind(object)
		local class = object.ClassName
		local name = object.Name
		local parent = object.Parent
		if not parent then return nil end
		if class == 'ParticleEmitter' then
			if name == 'Fire' and parent.Name ~= 'UpperTorso' and object.Texture == 'rbxassetid://8030839542' then
				local model = parent:FindFirstAncestorOfClass('Model')
				if not (model and model:FindFirstChildOfClass('Humanoid')) then
					return 'fire'
				end
			end
			if parent.Name == 'UpperTorso' and fxTorso[name] then return 'child' end
		elseif class == 'Beam' or class == 'PointLight' then
			if parent.Name == 'BodyFrontAttachment' then return 'child' end
		elseif class == 'Trail' then
			if parent.Name == 'LeftLowerLeg' or parent.Name == 'RightLowerLeg' then return 'child' end
		end
		if object:IsA('PVInstance') then
			if fxHard[name] then return 'hard' end
			if fxSoft[name] then return 'soft' end
		end
		return nil
	end

	local function killFx(object, tag, parts)
		if savedFx[object] then return end
		local class = object.ClassName
		local saved
		if class == 'ParticleEmitter' then
			local prior = savedEmitters[object]
			if prior then
				saved = {tag = tag, Enabled = prior.Enabled, Rate = prior.Rate, Lifetime = prior.Lifetime}
			else
				saved = {tag = tag, Enabled = object.Enabled, Rate = object.Rate, Lifetime = object.Lifetime}
			end
			pcall(function()
				object.Enabled = false
				object.Rate = 0
				object.Lifetime = NumberRange.new(0)
			end)
			pcall(object.Clear, object)
		elseif class == 'Beam' or class == 'Trail' then
			saved = {tag = tag, Enabled = object.Enabled, Transparency = object.Transparency}
			pcall(function()
				object.Enabled = false
				object.Transparency = NumberSequence.new(1)
			end)
		elseif object:IsA('Light') or class == 'Fire' or class == 'Smoke' or class == 'Sparkles' then
			saved = {tag = tag, Enabled = object.Enabled}
			pcall(function()
				object.Enabled = false
			end)
		elseif parts and object:IsA('BasePart') then
			saved = {tag = tag, PartTransparency = object.Transparency}
			pcall(function()
				object.Transparency = 1
			end)
		end
		if saved then
			savedFx[object] = saved
		end
	end

	local function applyFx(object, kind)
		local tag = kind == 'fire' and 'fire' or 'enchant'
		if not fxWanted(tag) then return end
		if kind == 'hard' then
			if savedFx[object] then return end
			savedFx[object] = {tag = tag, hardParent = object.Parent}
			task.defer(function()
				pcall(function()
					object.Parent = nil
				end)
			end)
		elseif kind == 'soft' then
			local hide = object.Name == 'StaticHit'
			killFx(object, tag, hide)
			for _, child in object:GetDescendants() do
				killFx(child, tag, hide)
			end
		else
			killFx(object, tag)
		end
	end

	local function restoreFx(object, saved)
		pcall(function()
			if saved.hardParent then
				if object.Parent == nil then
					object.Parent = saved.hardParent
				end
			elseif saved.PartTransparency ~= nil then
				object.Transparency = saved.PartTransparency
			elseif saved.Rate ~= nil then
				if not (savedEmitters[object] and Effects.Enabled and FPSBoost.Enabled and not unloading) then
					object.Enabled = saved.Enabled
					object.Rate = saved.Rate
					object.Lifetime = saved.Lifetime
				end
			elseif saved.Transparency ~= nil then
				object.Enabled = saved.Enabled
				object.Transparency = saved.Transparency
			else
				object.Enabled = saved.Enabled
			end
		end)
	end

	local function applyEffect(object)
		local enabled = FPSBoost.Enabled and Effects.Enabled and not unloading
		local saved = savedEmitters[object]

		if enabled then
			if not saved then
				saved = {Enabled = object.Enabled}
				if object.ClassName == 'ParticleEmitter' then
					saved.Rate = object.Rate
					saved.Lifetime = object.Lifetime
				end
				savedEmitters[object] = saved
			end

			pcall(function()
				object.Enabled = false
				if saved.Rate ~= nil then
					object.Rate = 0
					object.Lifetime = NumberRange.new(0)
				end
			end)
			if saved.Rate ~= nil then
				pcall(object.Clear, object)
			end
		elseif saved and not (savedFx[object] and fxWanted(savedFx[object].tag)) then
			pcall(function()
				object.Enabled = saved.Enabled
				if saved.Rate ~= nil then
					object.Rate = saved.Rate
					object.Lifetime = saved.Lifetime
				end
			end)
			savedEmitters[object] = nil
		end
	end

	local function enchantRootName(object)
		local node = object
		for _ = 1, 4 do
			if not node then return nil end
			if fxSoft[node.Name] or fxHard[node.Name] or node.Name == 'StaticConnection' then
				return node.Name
			end
			node = node.Parent
		end
		return nil
	end

	local function playGuard(list)
		if type(list) ~= 'table' or not FPSBoost.Enabled or unloading then return end
		for _, object in list do
			if typeof(object) == 'Instance' then
				local rootName = StatusFx.Enabled and enchantRootName(object) or nil
				if rootName then
					local hide = rootName == 'StaticHit'
					pcall(killFx, object, 'enchant', hide)
					for _, child in object:GetDescendants() do
						pcall(killFx, child, 'enchant', hide)
					end
				elseif Effects.Enabled then
					if object:IsA('ParticleEmitter') then
						pcall(applyEffect, object)
					end
					for _, child in object:GetDescendants() do
						if child:IsA('ParticleEmitter') then
							pcall(applyEffect, child)
						end
					end
				end
			end
		end
	end

	local function installGuard()
		if effectUtil then return end
		if vape.ThreadFix then setthreadidentity(8) end
		local ok, util = pcall(function()
			return require(replicatedStorage.TS.util.effect['effect-util']).EffectUtil
		end)
		if not ok or type(util) ~= 'table' or type(util.playEffects) ~= 'function' then return end
		local original = util.playEffects
		effectGuard = function(self, list, ...)
			playGuard(list)
			return original(self, list, ...)
		end
		effectUtil = util
		effectOriginal = original
		util.playEffects = effectGuard
	end

	local function removeGuard()
		if effectUtil and effectUtil.playEffects == effectGuard then
			effectUtil.playEffects = effectOriginal
		end
		effectUtil = nil
		effectOriginal = nil
		effectGuard = nil
	end

	local function installHooks()
		local missing = false
		for _, target in hookTargets do
			if not hooked[target.controller] then
				local ok, controller = pcall(function()
					return bedwars.KnitClient.Controllers[target.controller]
				end)
				if ok and type(controller) == 'table' then
					for _, name in target.methods do
						local original = controller[name]
						if type(original) == 'function' then
							local wrapper = function(self, ...)
								if FPSBoost.Enabled and StatusFx.Enabled and not unloading then return end
								return original(self, ...)
							end
							table.insert(hooks, {controller = controller, name = name, own = rawget(controller, name), wrapper = wrapper})
							controller[name] = wrapper
						end
					end
					hooked[target.controller] = true
				else
					missing = true
				end
			end
		end
		return not missing
	end

	local function removeHooks()
		for _, hook in hooks do
			if rawget(hook.controller, hook.name) == hook.wrapper then
				hook.controller[hook.name] = hook.own
			end
		end
		table.clear(hooks)
		table.clear(hooked)
	end

	local function watchHooks()
		if installHooks() or hookWatching then return end
		hookWatching = true
		task.spawn(function()
			for _ = 1, 60 do
				task.wait(1)
				if unloading then break end
				if installHooks() then break end
			end
			hookWatching = false
		end)
	end

	local function installBolt()
		if boltLib then return end
		if vape.ThreadFix then setthreadidentity(8) end
		local ok, lib = pcall(function()
			return require(replicatedStorage.rbxts_include.node_modules['@rbxts']['lightning-beams'].src)
		end)
		if not ok or type(lib) ~= 'table' or type(lib._UpdateGeometry) ~= 'function' then return end
		local original = lib._UpdateGeometry
		boltWrapper = function(self, part, ...)
			original(self, part, ...)
			if FPSBoost.Enabled and StatusFx.Enabled and not unloading then
				part.Transparency = 1
			end
		end
		boltLib = lib
		boltOriginal = original
		lib._UpdateGeometry = boltWrapper
	end

	local function removeBolt()
		if boltLib and rawget(boltLib, '_UpdateGeometry') == boltWrapper then
			boltLib._UpdateGeometry = boltOriginal
		end
		boltLib = nil
		boltOriginal = nil
		boltWrapper = nil
	end

	local function processObject(object)
		local class = object.ClassName

		if FPSBoost.Enabled and StatusFx.Enabled then
			local kind = fxKind(object)
			if kind then
				pcall(applyFx, object, kind)
			end
		end

		if effectClasses[class] then
			applyEffect(object)
		elseif textureClasses[class] then
			applyTexture(object)
		elseif object:IsA('BasePart') then
			applyPart(object)
		end
	end

	local function applyPost(object)
		if not object:IsA('PostEffect') then return end

		if savedPost[object] == nil then
			savedPost[object] = object.Enabled
		end

		pcall(function()
			object.Enabled = false
		end)
	end

	local function updateLighting()
		local enabled = FPSBoost.Enabled and Light.Enabled and not unloading

		if enabled == lightActive then return end
		lightActive = enabled

		if lightConnection then
			lightConnection:Disconnect()
			lightConnection = nil
		end

		if enabled then
			savedShadows = lighting.GlobalShadows

			pcall(function()
				lighting.GlobalShadows = false
			end)

			for _, child in lighting:GetChildren() do
				applyPost(child)
			end

			lightConnection = lighting.ChildAdded:Connect(function(child)
				if lightActive then
					applyPost(child)
				end
			end)
		else
			if savedShadows ~= nil then
				pcall(function()
					lighting.GlobalShadows = savedShadows
				end)
				savedShadows = nil
			end

			for object, was in savedPost do
				if object.Parent then
					pcall(function()
						object.Enabled = was
					end)
				end
			end

			table.clear(savedPost)
		end
	end

	local function updateQuality()
		local enabled = FPSBoost.Enabled and Graphics.Enabled and not unloading

		if enabled == qualityActive then return end
		qualityActive = enabled

		pcall(function()
			local rendering = settings().Rendering

			if enabled then
				if savedQuality == nil then
					savedQuality = rendering.QualityLevel
				end
				rendering.QualityLevel = Enum.QualityLevel.Level01
			elseif savedQuality ~= nil then
				rendering.QualityLevel = savedQuality
				savedQuality = nil
			end
		end)
	end

	local function silenceTemplates()
		local assets = replicatedStorage:FindFirstChild('Assets')
		local effects = assets and assets:FindFirstChild('Effects')
		if not effects then return false end

		for _, name in templateNames do
			local template = effects:FindFirstChild(name)
			if template then
				local hide = name == 'StaticHit'
				pcall(killFx, template, 'enchant', hide)
				for _, object in template:GetDescendants() do
					pcall(killFx, object, 'enchant', hide)
				end
			end
		end

		return true
	end

	local function updateTemplates()
		local enabled = FPSBoost.Enabled and StatusFx.Enabled and not unloading

		if enabled == templateActive then return end
		templateActive = enabled

		if not enabled then return end
		if silenceTemplates() then return end

		task.spawn(function()
			for _ = 1, 60 do
				task.wait(1)
				if not templateActive or unloading then return end
				if silenceTemplates() then return end
			end
		end)
	end

	local function updateKillEffects()
		local enabled = FPSBoost.Enabled and Kill.Enabled and not unloading

		if enabled == killActive then return end
		killActive = enabled

		local controller = bedwars.KillEffectController
		local registry = controller and controller.killEffects
		if not registry then return end

		if enabled then
			for name, effect in registry do
				if type(name) == 'string' and not name:find('Custom', 1, true) then
					savedEffects[name] = effect
					registry[name] = {
						new = function()
							return {
								onKill = function() end,
								isPlayDefaultKillEffect = function()
									return true
								end
							}
						end
					}
				end
			end
		else
			for name, effect in savedEffects do
				registry[name] = effect
			end
			table.clear(savedEffects)
		end
	end

	local function updateVisualizer()
		local registry = bedwars.VisualizerUtils
		if type(registry) ~= 'table' then return end

		local running = FPSBoost.Enabled and not unloading
		local allOn = running and Visualizer.Enabled
		local fxOn = running and StatusFx.Enabled
		local keep = {
			'beam', 'projectile', 'draw',
			'line', 'ray', 'arc'
		}
		local names = {}

		for name in registry do
			table.insert(names, name)
		end

		for _, name in names do
			local current = registry[name]
			local saved = savedUtils[name]

			if type(current) == 'function' or saved ~= nil then
				local want = false

				if fxOn and visualNames[name] then
					want = true
				elseif allOn then
					local lower = tostring(name):lower()
					want = true

					for _, word in keep do
						if lower:find(word, 1, true) then
							want = false
							break
						end
					end
				end

				if want and saved == nil then
					savedUtils[name] = current
					registry[name] = function() end
				elseif not want and saved ~= nil then
					registry[name] = saved
					savedUtils[name] = nil
				end
			end
		end
	end

	local function stopScan()
		generation += 1

		if descendantConnection then
			descendantConnection:Disconnect()
			descendantConnection = nil
		end

		return generation
	end

	local function refresh()
		if not FPSBoost or not Kill or not Visualizer or not Shadows or not Neon or not Potato or not Textures
			or not Graphics or not Light or not Effects or not StatusFx then
			return
		end

		updateKillEffects()
		updateVisualizer()
		updateLighting()
		updateQuality()
		updateTemplates()

		local current = stopScan()

		local active = FPSBoost.Enabled and (
			Shadows.Enabled
			or Neon.Enabled
			or Potato.Enabled
			or Textures.Enabled
			or Effects.Enabled
			or StatusFx.Enabled
		)

		if active then
			if StatusFx.Enabled or Effects.Enabled then
				installGuard()
			end
			if StatusFx.Enabled then
				watchHooks()
				installBolt()
			end
			descendantConnection = workspace.DescendantAdded:Connect(function(object)
				if generation == current and not unloading then
					processObject(object)
				end
			end)
		end

		task.spawn(function()
			local processed = 0

			for part in savedParts do
				if generation ~= current then return end
				if part.Parent then
					applyPart(part)
				else
					savedParts[part] = nil
				end

				processed += 1
				if processed % 250 == 0 then
					task.wait()
				end
			end

			for object in savedTextures do
				if generation ~= current then return end
				applyTexture(object)

				processed += 1
				if processed % 250 == 0 then
					task.wait()
				end
			end

			for object in savedEmitters do
				if generation ~= current then return end
				if object.Parent then
					applyEffect(object)
				else
					savedEmitters[object] = nil
				end

				processed += 1
				if processed % 250 == 0 then
					task.wait()
				end
			end

			for object, saved in savedFx do
				if generation ~= current then return end
				if not fxWanted(saved.tag) then
					restoreFx(object, saved)
					savedFx[object] = nil
				end

				processed += 1
				if processed % 250 == 0 then
					task.wait()
				end
			end

			if not active then return end

			local stack = {workspace}

			while #stack > 0 do
				if generation ~= current or unloading then return end

				local node = stack[#stack]
				stack[#stack] = nil

				local children = node:GetChildren()

				for _, child in children do
					if generation ~= current or unloading then return end

					processObject(child)
					stack[#stack + 1] = child

					processed += 1
					if processed % 300 == 0 then
						task.wait()
					end
				end
			end
		end)
	end

	local function cleanup()
		unloading = true
		stopScan()

		updateKillEffects()
		updateVisualizer()
		updateLighting()
		updateQuality()
		updateTemplates()
		removeGuard()
		removeHooks()
		removeBolt()

		for object, saved in savedEmitters do
			if object.Parent then
				pcall(function()
					object.Enabled = saved.Enabled
					if saved.Rate ~= nil then
						object.Rate = saved.Rate
						object.Lifetime = saved.Lifetime
					end
				end)
			end
		end

		for object, saved in savedFx do
			restoreFx(object, saved)
		end

		for part, saved in savedParts do
			if part.Parent then
				put(part, 'Material', saved.Material)
				put(part, 'MaterialVariant', saved.MaterialVariant)
				put(part, 'Color', saved.Color)
				put(part, 'Reflectance', saved.Reflectance)
				put(part, 'CastShadow', saved.CastShadow)

				if part:IsA('MeshPart') and saved.TextureID ~= nil then
					put(part, 'TextureID', saved.TextureID)
				end
			end
		end

		for object, saved in savedTextures do
			pcall(function()
				if object:IsA('Decal') or object:IsA('Texture') then
					object.Transparency = saved.Transparency
				elseif object:IsA('SpecialMesh') then
					object.TextureId = saved.TextureId
				elseif object:IsA('SurfaceAppearance') then
					object.Parent = saved.Parent
				end
			end)
		end

		table.clear(savedParts)
		table.clear(savedTextures)
		table.clear(savedEmitters)
		table.clear(savedFx)
		table.clear(colorCache)
		table.clear(targetCache)
	end

	FPSBoost = vape.Categories.World:CreateModule({
		Name = 'FPSBoost',
		Tooltip = 'cuts lag by turning off stuff u dont need, everything comes back when u turn it off',
		Function = refresh
	})

	Graphics = FPSBoost:CreateToggle({
		Name = 'Low Graphics',
		Default = true,
		Tooltip = 'drops the roblox graphics level to the lowest, goes back when u turn it off',
		Function = refresh
	})

	Light = FPSBoost:CreateToggle({
		Name = 'Lighting',
		Default = true,
		Tooltip = 'turns off sun shadows, bloom, blur and the other screen effects',
		Function = refresh
	})

	Effects = FPSBoost:CreateToggle({
		Name = 'Particles',
		Default = true,
		Tooltip = 'turns off smoke, fire, sparkles, trails and particle effects',
		Function = refresh
	})

	StatusFx = FPSBoost:CreateToggle({
		Name = 'Status Effects',
		Default = true,
		Tooltip = 'hides enchant and status effects like fire, static lightning, forest, frost, cloud, soul reaver and burning blocks',
		Function = refresh
	})

	Kill = FPSBoost:CreateToggle({
		Name = 'Kill Effects',
		Default = true,
		Tooltip = 'skips the fancy kill animations',
		Function = refresh
	})

	Visualizer = FPSBoost:CreateToggle({
		Name = 'Visualizer',
		Default = true,
		Tooltip = 'skips the extra stuff the game draws on screen',
		Function = refresh
	})

	Shadows = FPSBoost:CreateToggle({
		Name = 'Remove Shadows',
		Default = false,
		Tooltip = 'no shadows on any part, lighting already kills the sun shadows',
		Function = refresh
	})

	Neon = FPSBoost:CreateToggle({
		Name = 'Remove Neon',
		Default = false,
		Tooltip = 'neon stuff turns into normal plastic',
		Function = refresh
	})

	Potato = FPSBoost:CreateToggle({
		Name = 'Potato Mode',
		Default = false,
		Tooltip = 'blocks go flat and plain, big fps boost on slow laptops',
		Function = refresh
	})

	Textures = FPSBoost:CreateToggle({
		Name = 'Remove Textures',
		Default = false,
		Tooltip = 'strips block textures off the map so blocks go flat colors, comes back when u turn it off',
		Function = refresh
	})

	vape:Clean(cleanup)
end)

run(function()
	local PhaseMine
	local connections = {}
	local trackedParts = {}
	local lastWeaponState = nil
	local weaponCheckCounter = 0
	
	local function removeCollision(character)
		if not character then return end
		
		local charParts = trackedParts[character]
		if not charParts then
			charParts = {}
			trackedParts[character] = charParts
			
			for _, part in character:GetDescendants() do
				if part:IsA("BasePart") then
					table.insert(charParts, {part = part, origCollide = part.CanCollide, origQuery = part.CanQuery})
					part.CanCollide = false
					part.CanQuery = false
				end
			end
		else
			for _, entry in charParts do
				if entry.part and entry.part.Parent then
					entry.part.CanCollide = false
					entry.part.CanQuery = false
				end
			end
		end
	end
	
	local function restoreCollision(character)
		if not character then return end
		
		local charParts = trackedParts[character]
		if charParts then
			for _, entry in charParts do
				if entry.part and entry.part.Parent then
					entry.part.CanCollide = entry.origCollide
					entry.part.CanQuery = entry.origQuery
				end
			end
		end
	end

	local function updateAllCollisions(forceUpdate)
		weaponCheckCounter = weaponCheckCounter + 1
		local shouldCheck = forceUpdate or (weaponCheckCounter % 3 == 0)
		
		if not shouldCheck then return end
		
		local isWeaponEquipped = hasValidWeapon()
		
		if not forceUpdate and lastWeaponState == isWeaponEquipped then
			return
		end
		
		lastWeaponState = isWeaponEquipped
		
		for _, entity in entitylib.List do
			if entity.Character and entity.Character.Parent then
				if isWeaponEquipped then
					restoreCollision(entity.Character)
				else
					removeCollision(entity.Character)
				end
			end
		end
	end
	
	local motorParts = {}
	local function updateMotorParts()
		for _, entity in entitylib.List do
			if entity.Character then
				local charMotors = motorParts[entity.Character]
				
				if not charMotors then
					charMotors = {}
					motorParts[entity.Character] = charMotors
					
					for _, part in entity.Character:GetChildren() do
						if part:IsA("BasePart") and part.Name == "Part" and part:FindFirstChildOfClass("Motor6D") then
							table.insert(charMotors, part)
						end
					end
				end
				
				for _, part in charMotors do
					if part and part.Parent then
						part.CanCollide = false
					end
				end
			end
		end
	end
	
	local tracked = {}
	local descConnections = {}

	PhaseMine = vape.Categories.World:CreateModule({
		Name = 'PhaseMine',
		Function = function(callback)
			if callback then

				local function ignorePart(part)
					pcall(function()
						bedwars.QueryUtil:setQueryIgnored(part, true)
						part:SetAttribute('BlockEngine_Select_IgnorePlaceMode', true)
					end)
				end

				local function onPartAdded(char, part)
					if not PhaseMine.Enabled or not char or char == lplr.Character then return end
					if not part:IsA('BasePart') then return end
					local list = tracked[char]
					if not list then
						list = {}
						tracked[char] = list
					end
					if not list[part] then
						list[part] = true
						ignorePart(part)
					end
				end

				local function applyToChar(char)
					if not char or char == lplr.Character then return end
					for _, part in char:GetDescendants() do
						onPartAdded(char, part)
					end
				end

				local function setupCharacter(char)
					if not char then return end
					if char == lplr.Character then return end
					if descConnections[char] then
						descConnections[char]:Disconnect()
						descConnections[char] = nil
					end
					applyToChar(char)
					local conn = char.DescendantAdded:Connect(function(part)
						onPartAdded(char, part)
					end)
					descConnections[char] = conn
				end

				local function cleanupCharacter(char)
					if descConnections[char] then
						descConnections[char]:Disconnect()
						descConnections[char] = nil
					end
					tracked[char] = nil
				end

				local function applyToAll(remove)
					for _, entity in ipairs(entitylib.List) do
						if entity.Character then
							applyToChar(entity.Character, remove)
						end
					end
					for _, obj in ipairs(workspace:GetChildren()) do
						if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") then
							if obj ~= lplr.Character then
								applyToChar(obj, remove)
							end
						end
					end
				end

				local function updateCollision()
					if not PhaseMine.Enabled then return end
					applyToAll()
				end

				local function setupAllCharacters()
					for _, entity in ipairs(entitylib.List) do
						if entity.Character then
							setupCharacter(entity.Character)
						end
					end
					for _, obj in ipairs(workspace:GetChildren()) do
						if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") then
							if obj ~= lplr.Character then
								setupCharacter(obj)
							end
						end
					end
				end

				task.wait(0.2)
				if not PhaseMine.Enabled then return end

				setupAllCharacters()
				updateCollision()
				updateAllCollisions(true)

				table.insert(connections, runService.Heartbeat:Connect(function()
					if PhaseMine.Enabled then
						updateAllCollisions(false)
					end
				end))

				local entityAdded = entitylib.Events.EntityAdded:Connect(function(entity)
					if entity.Character then
						task.wait(0.1)
						if not PhaseMine.Enabled then return end
						setupCharacter(entity.Character)
						updateAllCollisions(true)
					end
				end)
				table.insert(connections, entityAdded)

				local workspaceChildAdded = workspace.ChildAdded:Connect(function(obj)
					if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") then
						if obj ~= lplr.Character then
							task.wait(0.1)
							setupCharacter(obj)
						end
					end
				end)
				table.insert(connections, workspaceChildAdded)

				local entityRemoved = entitylib.Events.EntityRemoved:Connect(function(entity)
					if entity.Character then
						cleanupCharacter(entity.Character)
					end
				end)
				table.insert(connections, entityRemoved)

				local workspaceChildRemoved = workspace.ChildRemoved:Connect(function(obj)
					if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") then
						if obj ~= lplr.Character then
							cleanupCharacter(obj)
						end
					end
				end)
				table.insert(connections, workspaceChildRemoved)

				local localAdded = lplr.CharacterAdded:Connect(function(char)
					if PhaseMine.Enabled then
						if lplr.Character and lplr.Character ~= char then
							cleanupCharacter(lplr.Character)
						end
						task.wait(0.2)
						updateCollision()
						setupAllCharacters()
					end
				end)
				table.insert(connections, localAdded)

			else
				for _, conn in ipairs(connections) do
					conn:Disconnect()
				end
				table.clear(connections)

				for char, conn in pairs(descConnections) do
					conn:Disconnect()
				end
				table.clear(descConnections)

				for char, list in pairs(tracked) do
					for part in pairs(list) do
						if part.Parent then
							pcall(function()
								bedwars.QueryUtil:setQueryIgnored(part, false)
								part:SetAttribute('BlockEngine_Select_IgnorePlaceMode', nil)
							end)
						end
					end
				end
				table.clear(tracked)

				for character in trackedParts do
					restoreCollision(character)
				end

				table.clear(trackedParts)
				table.clear(motorParts)
				lastWeaponState = nil
				weaponCheckCounter = 0
			end
		end,
		Tooltip = 'mine or build through players and npcs'
	})
end)


run(function()
	local AntiEffects
	local AntiDizzy
	local AntiSleep
	local AntiTrap
	local AntiFear
	local AntiMagna
	local originalPickup
	local originalAdd
	local sleepModifier
	local heartbeat
	local magmaConnection
	local magmaScan
	local magmaParts = {}
	local dizzyActive = false
	local fearActive = false
	local magmaActive = false
	local elapsed = 0

	local function setDizzy(enabled)
		if dizzyActive == enabled then return end
		dizzyActive = enabled

		local controller = bedwars.ForestEnvironmentCollectibleEntityController
		if not controller then return end

		if enabled then
			if not originalPickup then
				originalPickup = controller.canPickupEntity
			end

			if not originalPickup then return end

			controller.canPickupEntity = function(...)
				local count = select('#', ...)
				local mushroom = select(count, ...)

				if typeof(mushroom) == 'Instance' then
					local kind = mushroom:GetAttribute('MushroomType')

					if kind == 'Dizzy' then
						return false
					end

					if kind then
						return true
					end
				end

				return originalPickup(...)
			end

			runService:BindToRenderStep('antieffects_dizzy', Enum.RenderPriority.Character.Value + 2, function()
				runService:UnbindFromRenderStep('dizzy-status')
			end)
		else
			if originalPickup then
				controller.canPickupEntity = originalPickup
				originalPickup = nil
			end

			runService:UnbindFromRenderStep('antieffects_dizzy')
		end
	end

	local function restoreSleep()
		if sleepModifier and originalAdd then
			sleepModifier.addModifier = originalAdd
		end

		sleepModifier = nil
		originalAdd = nil
	end

	local function updateSleep()
		if not AntiEffects.Enabled or not AntiSleep.Enabled then
			restoreSleep()
			return
		end

		local controller = bedwars.SprintController
		if not controller then return end

		local modifier = controller:getMovementStatusModifier()
		if not modifier then return end

		if modifier ~= sleepModifier then
			restoreSleep()

			sleepModifier = modifier
			originalAdd = modifier.addModifier

			if type(originalAdd) == 'function' then
				local savedAdd = originalAdd
				modifier.addModifier = function(self, data)
					if data and type(data.moveSpeedMultiplier) == 'number' and data.moveSpeedMultiplier <= 0 then
						local updated = table.clone(data)
						updated.moveSpeedMultiplier = 1
						return savedAdd(self, updated)
					end

					return savedAdd(self, data)
				end
			end
		end

		local character = lplr.Character
		if not character then return end

		local stunned = character:GetAttribute('StunnedUntilTime')

		if type(stunned) == 'number' and stunned > workspace:GetServerTimeNow() then
			character:SetAttribute('StunnedUntilTime', -1)
		end

		if type(modifier.modifiers) == 'table' then
			for entry in modifier.modifiers do
				if type(entry) == 'table' and type(entry.moveSpeedMultiplier) == 'number' and entry.moveSpeedMultiplier <= 0 then
					modifier:removeModifier(entry)
				end
			end
		end

		local humanoid = character:FindFirstChildOfClass('Humanoid')
		if humanoid then
			if humanoid.JumpPower == 0 then
				humanoid.JumpPower = 50
			end

			if humanoid.JumpHeight == 0 then
				humanoid.JumpHeight = 7.2
			end
		end
	end

	local function updateTrap()
		if not AntiEffects.Enabled or not AntiTrap.Enabled then return end

		local character = lplr.Character
		if not character then return end

		if character:GetAttribute('SnapTrapMarked') then
			character:SetAttribute('SnapTrapMarked', nil)
		end

		local humanoid = character:FindFirstChildOfClass('Humanoid')
		if not humanoid then return end

		if humanoid.JumpPower == 0 then
			humanoid.JumpPower = 50
		end

		if humanoid.JumpHeight == 0 then
			humanoid.JumpHeight = 7.2
		end

		if humanoid.WalkSpeed < 10 then
			humanoid.WalkSpeed = 16
		end
	end

	local function setFear(enabled)
		if fearActive == enabled then return end
		fearActive = enabled

		if enabled then
			runService:UnbindFromRenderStep('werewolf-fear-status')

			runService:BindToRenderStep('antieffects_fear', Enum.RenderPriority.Character.Value + 2, function()
				runService:UnbindFromRenderStep('werewolf-fear-status')
			end)
		else
			runService:UnbindFromRenderStep('antieffects_fear')
		end
	end

	local function processMagma(object)
		if not magmaActive then return end

		local part = object:IsA('BasePart') and object or object.Parent

		if not part or not part:IsA('BasePart') then return end
		if not part.Name:lower():find('magma', 1, true) then return end

		if magmaParts[part] == nil then
			magmaParts[part] = part.CanTouch
		end

		part.CanTouch = false

		for _, descendant in part:GetDescendants() do
			if descendant:IsA('TouchTransmitter') then
				pcall(function()
					descendant:Destroy()
				end)
			end
		end
	end

	local function setMagna(enabled)
		if magmaActive == enabled then return end
		magmaActive = enabled

		if enabled then
			magmaScan = scanDescendants(workspace, processMagma)

			magmaConnection = workspace.DescendantAdded:Connect(function(object)
				if magmaActive then
					processMagma(object)
				end
			end)
		else
			if magmaScan then
				magmaScan.cancelled = true
				magmaScan = nil
			end

			if magmaConnection then
				magmaConnection:Disconnect()
				magmaConnection = nil
			end

			for part, value in magmaParts do
				if part.Parent then
					part.CanTouch = value
				end
			end

			table.clear(magmaParts)
		end
	end

	local function refresh()
		if not AntiEffects then return end

		local enabled = AntiEffects.Enabled

		setDizzy(enabled and AntiDizzy and AntiDizzy.Enabled or false)
		setFear(enabled and AntiFear and AntiFear.Enabled or false)
		setMagna(enabled and AntiMagna and AntiMagna.Enabled or false)

		if enabled then
			if not heartbeat then
				heartbeat = runService.Heartbeat:Connect(function(dt)
					elapsed += dt
					if elapsed < 0.1 then return end
					elapsed = 0

					if AntiSleep.Enabled then
						updateSleep()
					end

					if AntiTrap.Enabled then
						updateTrap()
					end
				end)
			end

			if AntiSleep and AntiSleep.Enabled then
				updateSleep()
			else
				restoreSleep()
			end
		else
			if heartbeat then
				heartbeat:Disconnect()
				heartbeat = nil
			end

			restoreSleep()
			elapsed = 0
		end
	end

	AntiEffects = vape.Categories.World:CreateModule({
		Name = 'AntiEffects',
		Tooltip = 'blocks negative effects',
		Function = refresh
	})

	AntiDizzy = AntiEffects:CreateToggle({
		Name = 'Dizzy',
		Default = true,
		Tooltip = 'blocks dizzy mushrooms n toads',
		Function = refresh
	})

	AntiSleep = AntiEffects:CreateToggle({
		Name = 'Sleep',
		Default = true,
		Tooltip = 'blocks sleep effects',
		Function = refresh
	})

	AntiTrap = AntiEffects:CreateToggle({
		Name = 'Trap',
		Default = true,
		Tooltip = 'helps u move when trapped',
		Function = refresh
	})

	AntiFear = AntiEffects:CreateToggle({
		Name = 'Fear',
		Default = true,
		Tooltip = 'blocks werewolf fear movement',
		Function = refresh
	})

	AntiMagna = AntiEffects:CreateToggle({
		Name = 'Magma',
		Default = true,
		Tooltip = 'blocks magma touches so u dont die cuh',
		Function = refresh
	})

	vape:Clean(function()
		setDizzy(false)
		setFear(false)
		setMagna(false)

		if heartbeat then
			heartbeat:Disconnect()
			heartbeat = nil
		end

		restoreSleep()
	end)
end)

run(function()
	local AutoBank
	local UIToggle
	local GUICheck
	local UI
	local Chests
	local Items = {}
	local BankToggles = {
		iron = nil,
		diamond = nil,
		emerald = nil
	}
	local cachedChest
	local lastChestCheck = 0
	local function getPersonalChest()
		local gui = lplr:FindFirstChildOfClass('PlayerGui')
		local priv = gui and gui:FindFirstChild('PrivateInventory')
		local folder = priv and priv:FindFirstChild(lplr.Name .. '_personal')
		if folder then return folder end
		local inv = replicatedStorage:FindFirstChild('Inventories')
		return inv and inv:FindFirstChild(lplr.Name .. '_personal')
	end
	local lastHotbarUpdate = 0
	local Spectators
	local TeamCheck
	local BankOnLeave
	local lastBaseDist
	local baseChestCache, baseChestCheck = nil, 0

	local function getSpectator()
		local myTeam = lplr:GetAttribute('Team')
		for _, plr in playersService:GetPlayers() do
			if plr ~= lplr and (plr:GetAttribute('Spectator') or (plr.Team and plr.Team.Name == 'Spectators')) then
				if not myTeam or plr:GetAttribute('Team') ~= myTeam then
					return plr
				end
			end
		end
		return nil
	end

	local function getBaseChest()
		if baseChestCache and baseChestCache.Parent and tick() - baseChestCheck < 2 then
			return baseChestCache
		end
		baseChestCheck = tick()
		baseChestCache = nil
		local root = entitylib.isAlive and entitylib.character.RootPart
		local best, bestDist
		local myTeam = lplr:GetAttribute('Team')
		for _, chest in pairs(Chests or {}) do
			local personal = chest.Parent and (chest.Name == 'personal_chest' or chest.Name == 'og_personal_chest')
			local team = personal and store.getChestTeam(chest)
			if personal and (team == nil or myTeam == nil or team == tostring(myTeam)) then
				local dist = root and (chest.Position - root.Position).Magnitude or 0
				if not bestDist or dist < bestDist then
					best, bestDist = chest, dist
				end
			end
		end
		baseChestCache = best
		return best
	end

	local lastWithdraw = 0
	local function getOwnShop()
		local root = entitylib.isAlive and entitylib.character.RootPart
		if not root then return nil end
		local myTeam = lplr:GetAttribute('Team')
		local best, bestDist
		for _, v in store.shop do
			local keeper = v.RootPart
			if keeper and keeper.Parent and (v.Shop or v.Upgrades) then
				local team = keeper:GetAttribute('TeamId') or store.getChestTeam(keeper)
				if team == nil or myTeam == nil or tostring(team) == tostring(myTeam) then
					local pos = keeper:IsA('BasePart') and keeper.Position or keeper:GetPivot().Position
					local dist = (pos - root.Position).Magnitude
					if not bestDist or dist < bestDist then
						best, bestDist = pos, dist
					end
				end
			end
		end
		return best
	end

	local bankSeq = 0
	local preconditionFn
	local function getPreconditionFn()
		if preconditionFn == nil then
			preconditionFn = false
			pcall(function()
				preconditionFn = require(replicatedStorage.TS.inventory['inventory-slot-preconditions']).getInventorySlotPreconditions
			end)
		end
		return preconditionFn or nil
	end

	local function getSnapshot(folder)
		local ok, success, snap = pcall(function()
			return bedwars.Client:GetNamespace('Inventory'):Get('GetSlotState'):CallServerAsync(folder):timeout(2):await()
		end)
		if ok and success and type(snap) == 'table' then
			return snap
		end
		return nil
	end

	local draggingController

	local function getDraggingController()
		if draggingController and type(draggingController.sendTransaction) == 'function' then
			return draggingController
		end

		local ok, controller = pcall(function()
			local framework = require(replicatedStorage['rbxts_include']['node_modules']['@flamework'].core.out).Flamework
			return framework.resolveDependency('client/controllers/global/inventory/inventory-dragging-controller@InventoryDraggingController')
		end)

		if ok and controller and type(controller.sendTransaction) == 'function' then
			draggingController = controller
		end

		return draggingController
	end

	local function transact(folder, snapshot, request)
		if not folder or not snapshot then return false end

		local controller = getDraggingController()
		if controller then
			local previousChest = controller.openedChest
			local changedChest = previousChest ~= folder

			if changedChest then
				local opened = pcall(controller.setOpenedChest, controller, folder)
				if not opened then return false, nil end
			end

			local ok, fulfilled, accepted = pcall(function()
				return controller:sendTransaction(request, folder):timeout(2):await()
			end)

			if changedChest then
				pcall(controller.setOpenedChest, controller, previousChest)
			end

			local state = getSnapshot(folder)
			if ok and fulfilled and accepted == true then
				return true, state
			end

			return false, state
		end

		bankSeq += 1
		local transaction = {}
		for k, v in request do transaction[k] = v end

		transaction.chestFolder = folder
		transaction.expectedPlayerRevision = snapshot.player and snapshot.player.revision
		transaction.expectedChestRevision = snapshot.chest and snapshot.chest.revision
		transaction.seq = bankSeq

		local precon = getPreconditionFn()
		if precon then
			local ok, state = pcall(precon, request, snapshot)
			if ok then transaction.expectedState = state end
		end

		local ok, fulfilled, result = pcall(function()
			return bedwars.Client:GetNamespace('Inventory'):Get('TransactSlots'):CallServerAsync(transaction):timeout(2):await()
		end)

		if ok and fulfilled and type(result) == 'table' then
			return result.ok == true, result.state
		end

		return false, nil
	end

	local function findSlot(snapshot, container, itemType)
		if not snapshot then return nil end
		local side = container == 'chest' and snapshot.chest or snapshot.player
		local slots = side and side.slots
		if not slots then return nil end
		for _, slot in slots do
			if slot.container == container and (not itemType or slot.itemType == itemType) then
				return slot
			end
		end
		return nil
	end

	local function withdrawBank()
		if not cachedChest or tick() - lastWithdraw < 0.5 then return end
		lastWithdraw = tick()
		pcall(function()
			bedwars.Client:GetNamespace('Inventory'):Get('SetObservedChest'):SendToServer(cachedChest)
		end)
		local snapshot = getSnapshot(cachedChest)
		for itemType, toggle in BankToggles do
			if toggle and toggle.Enabled then
				if not snapshot then snapshot = getSnapshot(cachedChest) end
				local slot = snapshot and findSlot(snapshot, 'chest', itemType)
				if slot then
					local ok, newState = transact(cachedChest, snapshot, {
						operation = 'quick_move',
						slot = {index = slot.index, container = 'chest'}
					})
					snapshot = (ok and newState) or nil
				end
			end
		end
	end

	local function addItem(itemType, shop)
		local item = Instance.new('ImageLabel')
		item.Image = bedwars.getIcon({itemType = itemType}, true)
		item.Size = UDim2.fromOffset(32, 32)
		item.Name = itemType
		item.BackgroundTransparency = 1
		item.LayoutOrder = #UI:GetChildren()
		item.Parent = UI
		local itemtext = Instance.new('TextLabel')
		itemtext.Name = 'Amount'
		itemtext.Size = UDim2.fromScale(1, 1)
		itemtext.BackgroundTransparency = 1
		itemtext.Text = ''
		itemtext.TextColor3 = Color3.new(1, 1, 1)
		itemtext.TextSize = 16
		itemtext.TextStrokeTransparency = 0.3
		itemtext.Font = Enum.Font.Arial
		itemtext.Parent = item
		Items[itemType] = {Object = itemtext, Type = shop}
	end

	local function refreshBank(echest)
		for i, v in pairs(Items) do
			local item = echest:FindFirstChild(i)
			v.Object.Text = item and item:GetAttribute('Amount') or ''
		end
	end

	local function nearChest(teamOnly)
		if not entitylib.isAlive then return false end

		local pos = entitylib.character.RootPart.Position
		local maxDistanceSq = 22 * 22

		for _, chest in pairs(Chests) do
			if chest.Parent then
				store.getChestTeam(chest)
				local offset = chest.Position - pos
				local distanceSq = offset.X * offset.X + offset.Y * offset.Y + offset.Z * offset.Z
				if distanceSq < maxDistanceSq and (not teamOnly or store.isMyTeamChest(chest)) then
					return true
				end
			end
		end

		return false
	end

	local lastDeposit = 0

	local function handleState()
		local now = tick()
		if now - lastDeposit < 0.4 then return end

		if not cachedChest or not cachedChest.Parent or now - lastChestCheck > 1 then
			cachedChest = getPersonalChest()
			lastChestCheck = now
		end

		local chest = cachedChest
		if not chest then return end
		if not nearChest(TeamCheck and TeamCheck.Enabled) and not GUICheck.Enabled then
			return
		end

		lastDeposit = now

		pcall(function()
			bedwars.Client:GetNamespace('Inventory'):Get('SetObservedChest'):SendToServer(chest)
		end)

		local snapshot = getSnapshot(chest)
		if not snapshot or not snapshot.player then return end

		local moved = false

		for itemType, toggle in BankToggles do
			if toggle and toggle.Enabled then
				local slot = findSlot(snapshot, 'hotbar', itemType)
					or findSlot(snapshot, 'inventory', itemType)

				if slot and (tonumber(slot.amount) or 1) > 0 then
					local ok, newState = transact(chest, snapshot, {
						operation = 'quick_move',
						slot = {index = slot.index, container = slot.container}
					})

					if ok then moved = true end
					snapshot = newState or getSnapshot(chest)
					if not snapshot then break end
				end
			end
		end

		if moved and UIToggle.Enabled and UI then
			task.defer(function()
				if cachedChest == chest and chest.Parent then
					refreshBank(chest)
				end
			end)
		end
	end


	AutoBank = vape.Categories.Inventory:CreateModule({
		Name = 'AutoBank',
		Function = function(callback)
			if callback then
				Chests = collection('chest', AutoBank)
				cachedChest = nil
				lastChestCheck = 0
				lastHotbarUpdate = 0
				UI = Instance.new('Frame')
				UI.Size = UDim2.new(1, 0, 0, 44)
				UI.Position = UDim2.fromOffset(0, -256)
				UI.BackgroundTransparency = 1
				UI.Visible = UIToggle.Enabled
				UI.Parent = vape.gui
				AutoBank:Clean(UI)

				local Sort = Instance.new('UIListLayout')
				Sort.FillDirection = Enum.FillDirection.Horizontal
				Sort.HorizontalAlignment = Enum.HorizontalAlignment.Center
				Sort.SortOrder = Enum.SortOrder.LayoutOrder
				Sort.Parent = UI

				addItem('iron', true)
				addItem('diamond', false)
				addItem('emerald', true)
				addItem('serpents_touch_potion', false)
				addItem('jump_potion', false)
				addItem('mini_shield', false)

				local cachedHotbar
				local guiInset = guiService:GetGuiInset().Y

				repeat
					local currentTime = tick()

					if (currentTime - lastHotbarUpdate) > 0.5 then
						local playerGui = lplr.PlayerGui
						if playerGui then
							local hotbar = playerGui:FindFirstChild('hotbar')
							if hotbar then
								local container = hotbar['1']:FindFirstChild('HotbarHealthbarContainer')
								if container then
									cachedHotbar = container
									UI.Position = UDim2.fromOffset(0, (container.AbsolutePosition.Y + guiInset) - 40)
									lastHotbarUpdate = currentTime
								end
							end
						end
					end

					if not cachedChest or not cachedChest.Parent or (currentTime - lastChestCheck) > 1 then
						cachedChest = getPersonalChest()
						lastChestCheck = currentTime
					end
					if UIToggle.Enabled and UI and cachedChest then
						refreshBank(cachedChest)
					end

					local spectated = Spectators.Enabled and getSpectator()

					if BankOnLeave.Enabled then
						local shop = getOwnShop()
						local root = entitylib.isAlive and entitylib.character.RootPart
						if shop and root and cachedChest and not spectated then
							local offset = root.Position - shop
							local dist = offset.Magnitude
							local flat = Vector3.new(offset.X, 0, offset.Z)
							local vel = root.AssemblyLinearVelocity
							local outward = flat.Magnitude > 0.5 and Vector3.new(vel.X, 0, vel.Z):Dot(flat.Unit) or 0
							if dist <= 40 then
								if outward > 4 and dist >= 12 then
									handleState()
								elseif outward <= 1 and dist <= 30 and not entitylib.EntityPosition({Origin = shop, Range = 40, Part = 'RootPart', Players = true}) then
									withdrawBank()
								end
							end
						end
					else
						local shouldBank = false

						if GUICheck.Enabled then
							shouldBank = bedwars.AppController:isAppOpen('ChestApp') or
							             bedwars.AppController:isAppOpen('BedwarsAppIds.CHEST_INVENTORY')
						else
							shouldBank = nearChest()
						end

						if shouldBank and not spectated and (not (TeamCheck and TeamCheck.Enabled) or nearChest(true)) then
							handleState()
						end
					end

					task.wait(0.1)
				until (not AutoBank.Enabled)
			else
				table.clear(Items)
				cachedChest = nil
			end
		end,
		Tooltip = 'automatically puts resources in pchest'
	})

	UIToggle = AutoBank:CreateToggle({
		Name = 'UI',
		Function = function(callback)
			if AutoBank.Enabled and UI then
				UI.Visible = callback
			end
		end,
		Default = true
	})

	GUICheck = AutoBank:CreateToggle({
		Name = 'GUI Check',
	})

	BankToggles.iron = AutoBank:CreateToggle({
		Name = 'Bank Iron',
		Default = true
	})

	BankToggles.diamond = AutoBank:CreateToggle({
		Name = 'Bank Diamond',
		Default = true
	})

	BankToggles.emerald = AutoBank:CreateToggle({
		Name = 'Bank Emerald',
		Default = true
	})

	BankToggles.serpents_touch_potion = AutoBank:CreateToggle({
		Name = 'Bank Serpent Potion',
		Default = false
	})

	BankToggles.jump_potion = AutoBank:CreateToggle({
		Name = 'Bank Jump Potion',
		Default = false
	})

	BankToggles.mini_shield = AutoBank:CreateToggle({
		Name = 'Bank Shield Potion',
		Default = false
	})

	TeamCheck = AutoBank:CreateToggle({
		Name = 'Team Check',
		Default = false,
		Tooltip = 'only banks at ur own base'
	})
	Spectators = AutoBank:CreateToggle({
		Name = 'Spectator Check',
		Tooltip = 'wont bank or take stuff out while an enemy is spectating'
	})
	BankOnLeave = AutoBank:CreateToggle({
		Name = 'Bank On Leave',
		Tooltip = 'keeps ur loot on u at base, banks it right before u leave the bank range and takes it back out when u come home',
		Function = function()
			lastBaseDist = nil
		end
	})
end)

run(function()
	local AutoConsume
	local Health
	local SpeedPotion
	local Apple
	local ShieldPotion
	local SerpentsTouch
	local JumpPotion
	local LimitToItem
	local Delay
	local GoldenApple
	local GoldenAppleHealth
	local SpeedPie
	local FuryPotion
	local busy = false
	local retryAt = {}
	local status = {started = 0, finished = 0, lastError = nil, currentItem = nil}
	getgenv().aeroConsumeStatus = status

	local furyUtil, furyType
	pcall(function()
		local folder = replicatedStorage.TS['status-effect']
		furyUtil = require(folder['status-effect-util']).StatusEffectUtil
		furyType = require(folder['status-effect-type']).StatusEffectType.FURY_POTION
	end)

	local function effectActive(attribute)
		local char = lplr.Character
		local value = char and char:GetAttribute(attribute)
		return value ~= nil and value ~= false and value ~= 0
	end

	local function furyActive()
		local char = lplr.Character
		if not char then return false end
		if furyUtil and furyType then
			local ok, active = pcall(function()
				return furyUtil:isActive(char, furyType)
			end)
			if ok then return active == true end
		end
		return effectActive('StatusEffect_fury_potion')
	end

	local function inventoryItem(name)
		local item = getItem(name)
		if item and item.tool and item.tool.Parent then return item end
		local gui = lplr:FindFirstChild('PlayerGui')
		local inventory = gui and gui:FindFirstChild('PrivateInventory')
		local folder = inventory and inventory:FindFirstChild(lplr.Name)
		local tool = folder and folder:FindFirstChild(name)
		return tool and {itemType = name, tool = tool} or nil
	end

	local function consumeTool(item)
		if busy or not AutoConsume or not AutoConsume.Enabled then return false end
		local tool = typeof(item) == 'Instance' and item or (item and item.tool)
		local itemType = typeof(item) == 'Instance' and item.Name or (item and item.itemType)
		if not tool or not tool.Parent or not itemType or tick() < (retryAt[itemType] or 0) then return false end
		local meta = bedwars.ItemMeta and bedwars.ItemMeta[itemType]
		if not meta or not meta.consumable then return false end
		local char = lplr.Character
		local hand = char and char:FindFirstChild('HandInvItem')
		local start = getNetRemote('StartConsume')
		local finish = getNetRemote('ConsumeItem')
		if not hand or not start or not finish then
			status.lastError = 'missing hand or consume remote'
			return false
		end
		busy = true
		status.currentItem = itemType
		task.spawn(function()
			local previous = hand.Value
			local switched = not previous or previous.Name ~= itemType
			local ok, err = pcall(function()
				local controller = bedwars.ConsumeController
				if controller and type(controller.isConsumeDisabled) == 'function' then
					local checked, disabled = pcall(controller.isConsumeDisabled, controller, itemType, false)
					if checked and disabled then error('item consumption disabled') end
				end
				if switched then
					local equip = bedwars.Client:Get(remotes.EquipItem)
					if not equip then error('equip remote missing') end
					local promise = equip:CallServerAsync({hand = tool})
					if promise and type(promise.timeout) == 'function' and type(promise.await) == 'function' then
						local success, value = promise:timeout(0.8):await()
						if not success or value == false then error('equip rejected') end
					else
						task.wait(0.12)
					end
				end
				local deadline = os.clock() + 0.35
				while hand.Parent and (not hand.Value or hand.Value.Name ~= itemType) and os.clock() < deadline do
					task.wait(0.03)
				end
				if not hand.Value or hand.Value.Name ~= itemType then error('item not equipped') end
				tool = hand.Value
				start:FireServer({item = tool})
				status.started += 1
				local duration = tonumber(meta.consumable.consumeTime) or 1
				local modifier = bedwars.ClientSyncEvents and bedwars.ClientSyncEvents.ConsumableConsumeTimeModifierCheck
				if modifier and type(modifier.fire) == 'function' then
					local worked, event = pcall(function() return modifier:fire(duration) end)
					if worked and event and tonumber(event.consumeTime) then
						duration = tonumber(event.consumeTime)
					end
				end
				local remaining = math.max(duration, 0.05)
				local untilTime = os.clock() + remaining
				while os.clock() < untilTime do
					if not AutoConsume.Enabled or not tool.Parent or not hand.Parent then return end
					task.wait(math.min(0.07, math.max(untilTime - os.clock(), 0.01)))
				end
				if not AutoConsume.Enabled or hand.Value ~= tool then return end
				local response = finish:InvokeServer({item = tool})
				status.finished += 1
				if response == false then error('server rejected consumption') end
			end)
			if switched and previous and previous.Parent and hand.Parent and hand.Value and hand.Value.Name == itemType then
				pcall(function()
					bedwars.Client:Get(remotes.EquipItem):CallServerAsync({hand = previous})
				end)
			end
			retryAt[itemType] = tick() + (itemType == 'fury_potion' and 8 or (itemType == 'pie' or itemType == 'jump_potion' or itemType == 'serpents_touch_potion') and 10 or 1.2)
			status.currentItem = nil
			busy = false
			status.lastError = ok and nil or tostring(err)
		end)
		return true
	end

	local function tryItem(name)
		local item = inventoryItem(name)
		return item and consumeTool(item) or false
	end

	local function speedPieActive()
		local gui = lplr:FindFirstChild('PlayerGui')
		local screen = gui and gui:FindFirstChild('StatusEffectHudScreen')
		local hud = screen and screen:FindFirstChild('StatusEffectHud')
		local frame = hud and hud:FindFirstChild('Speed Pie')
		local label = frame and frame:FindFirstChild('4')
		return label and label:IsA('TextLabel') and (tonumber(label.Text) or 0) > 0
	end

	local function checkAutomatic()
		if busy or not entitylib.isAlive or not lplr.Character then return end
		local char = lplr.Character
		local hum = char:FindFirstChildOfClass('Humanoid')
		local hp = tonumber(char:GetAttribute('Health')) or (hum and hum.Health)
		local maxHp = tonumber(char:GetAttribute('MaxHealth')) or (hum and hum.MaxHealth)
		local hpPercent = hp and maxHp and maxHp > 0 and hp / maxHp * 100 or 100

		if GoldenApple.Enabled and hpPercent <= GoldenAppleHealth.Value and tryItem('golden_apple') then return end
		if Apple.Enabled and hpPercent <= Health.Value then
			if tryItem('orange') or tryItem('apple') then return end
		end
		if ShieldPotion.Enabled and (tonumber(char:GetAttribute('Shield_POTION')) or 0) <= 0 then
			if tryItem('big_shield') or tryItem('mini_shield') then return end
		end
		if FuryPotion.Enabled and not furyActive() and tryItem('fury_potion') then return end
		if SpeedPotion.Enabled and not effectActive('StatusEffect_speed') and tryItem('speed_potion') then return end
		if SpeedPie.Enabled and not speedPieActive() and tryItem('pie') then return end
		if JumpPotion.Enabled and not effectActive('StatusEffect_jump') and tryItem('jump_potion') then return end
		if SerpentsTouch.Enabled and not effectActive('StatusEffect_serpents_touch') then
			tryItem('serpents_touch_potion')
		end
	end

	AutoConsume = vape.Categories.Inventory:CreateModule({
		Name = 'AutoConsume',
		Function = function(callback)
			local alive = newRun(AutoConsume)
			if not callback then return end
			task.spawn(function()
				local lastHeld, heldSince, heldStarted
				while alive() do
					if LimitToItem.Enabled then
						local hand = lplr.Character and lplr.Character:FindFirstChild('HandInvItem')
						local tool = hand and hand.Value
						if tool ~= lastHeld then
							lastHeld, heldSince, heldStarted = tool, tick(), false
						end
						if tool and not heldStarted and tick() - heldSince >= Delay.Value then
							heldStarted = consumeTool(tool) or false
						end
					else
						lastHeld = nil
						checkAutomatic()
					end
					task.wait(0.2)
				end
			end)
		end,
		Tooltip = 'automatically consumes selected items'
	})
	SpeedPotion = AutoConsume:CreateToggle({Name = 'Speed Potions', Default = true})
	Apple = AutoConsume:CreateToggle({Name = 'Apple', Default = true, Function = function(state)
		if Health then Health.Object.Visible = state end
	end})
	Health = AutoConsume:CreateSlider({Name = 'Health Percent', Min = 1, Max = 99, Default = 70, Suffix = '%', Visible = false})
	ShieldPotion = AutoConsume:CreateToggle({Name = 'Shield Potions', Default = true})
	GoldenApple = AutoConsume:CreateToggle({Name = 'Golden Apple', Default = false, Function = function(state)
		if GoldenAppleHealth then GoldenAppleHealth.Object.Visible = state end
	end})
	GoldenAppleHealth = AutoConsume:CreateSlider({Name = 'Eat At HP%', Min = 1, Max = 99, Default = 50, Suffix = '%', Visible = false})
	SpeedPie = AutoConsume:CreateToggle({Name = 'Speed Pie', Default = false})
	SerpentsTouch = AutoConsume:CreateToggle({Name = 'Serpents Potion', Default = true})
	JumpPotion = AutoConsume:CreateToggle({Name = 'Jump Potion', Default = true})
	FuryPotion = AutoConsume:CreateToggle({Name = 'Fury Potion', Default = false})
	LimitToItem = AutoConsume:CreateToggle({Name = 'Limit To Item', Default = false, Function = function(state)
		if Delay then Delay.Object.Visible = state end
	end})
	Delay = AutoConsume:CreateSlider({Name = 'Delay', Min = 0, Max = 3, Default = 1, Suffix = 's', Visible = false})
end)

run(function()
    local BedPlates
    local Background
    local TeamColor
    local Color = {}
    local Reference = {}
    local BlockCache = {}
	local LayerCounter
	local LayerColor
	local UIStyle
	local PositionDropdown
	local IgnoreTeam
    local Folder = Instance.new('Folder')
    Folder.Parent = vape.gui

    local compactUI = Instance.new('ScreenGui')
    compactUI.Name = 'BedPlatesCompactUI'
    compactUI.Parent = vape.gui
    compactUI.Enabled = false
    compactUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    compactUI.DisplayOrder = 10
    compactUI.ResetOnSpawn = false
    local compactMainFrame = Instance.new('Frame')
    compactMainFrame.Name = 'MainFrame'
    compactMainFrame.Parent = compactUI
    compactMainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
    compactMainFrame.BackgroundTransparency = 0.3
    compactMainFrame.BorderSizePixel = 0
    compactMainFrame.Position = UDim2.new(1, -8, 1, -8)
    compactMainFrame.Size = UDim2.new(0, 150, 0, 0)
    compactMainFrame.AutomaticSize = Enum.AutomaticSize.Y
    compactMainFrame.AnchorPoint = Vector2.new(1, 1)
    local compactCorner = Instance.new('UICorner')
    compactCorner.CornerRadius = UDim.new(0, 8)
    compactCorner.Parent = compactMainFrame
    local compactListLayout = Instance.new('UIListLayout')
    compactListLayout.Padding = UDim.new(0, 4)
    compactListLayout.SortOrder = Enum.SortOrder.LayoutOrder
    compactListLayout.Parent = compactMainFrame
    local compactPadding = Instance.new('UIPadding')
    compactPadding.PaddingTop = UDim.new(0, 6)
    compactPadding.PaddingBottom = UDim.new(0, 6)
    compactPadding.PaddingLeft = UDim.new(0, 6)
    compactPadding.PaddingRight = UDim.new(0, 6)
    compactPadding.Parent = compactMainFrame
    
	local teamColors = getgenv().aeroTeamColors
    
    local function getBedTeamColor(bed)
        local teamId = bed:GetAttribute('TeamID') or bed:GetAttribute('Team') or bed:GetAttribute('TeamId')
        teamId = tonumber(teamId)
        if teamId and teamColors[teamId] then
            return teamColors[teamId]
        end
        return {name = 'Enemy', color = Color3.new(1, 1, 1)}
    end
    
    local function isMyBed(bed)
        local myTeam = lplr.Character and (lplr.Character:GetAttribute('Team') or lplr.Character:GetAttribute('TeamId'))
        local bedTeam = bed:GetAttribute('TeamID') or bed:GetAttribute('Team') or bed:GetAttribute('TeamId')
        if not myTeam or not bedTeam then return false end
        return tonumber(myTeam) == tonumber(bedTeam)
    end
    
	local function updateLayerTextColor()
		local textColor = LayerColor and Color3.fromHSV(LayerColor.Hue, LayerColor.Sat, LayerColor.Value) or Color3.fromRGB(250, 250, 250)
		for _, ref in pairs(Reference) do
			for _, holder in {ref.billboard.Frame, ref.compactRow and ref.compactRow.iconsFrame} do
				for _, img in holder:GetChildren() do
					if img:IsA('ImageLabel') then
						local txt = img:FindFirstChild('Amount')
						if txt then
							txt.TextColor3 = textColor
						end
					end
				end
			end
		end
	end

	local layerDirs = {
		Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0),
		Vector3.new(0, 0, 1), Vector3.new(0, 0, -1),
		Vector3.new(0, 1, 0),
	}

	local function getBedCells(bed)
		local ok, cells = pcall(function()
			local handler = bedwars.BlockController:getHandlerRegistry():getHandler(bed.Name)
			return handler and handler:getContainedPositions(bed)
		end)
		if ok and type(cells) == 'table' and #cells > 0 then
			return cells
		end
		local start = bedwars.BlockController:getBlockPosition(bed.Position)
		return {start, start + Vector3.new(0, 0, 1)}
	end
    
	local cellParams = OverlapParams.new()
	cellParams.FilterType = Enum.RaycastFilterType.Include
	local cellSize = Vector3.new(1, 1, 1)

	local function getBedLayers(bed)
		local store = bedwars.BlockController:getStore()
		local world = getWorldFolder()
		local blocksFolder = world and world:FindFirstChild('Blocks')
		if blocksFolder then
			cellParams.FilterDescendantsInstances = {blocksFolder}
		end
		local function blockAt(n)
			local known = store:getBlockAt(n)
			if typeof(known) == 'Instance' and known.Parent then
				return known
			end
			if not blocksFolder then return nil end
			for _, part in workspace:GetPartBoundsInBox(CFrame.new(n * 3), cellSize, cellParams) do
				local inst = part
				while inst.Parent and inst.Parent ~= blocksFolder do
					inst = inst.Parent
				end
				if inst.Parent == blocksFolder then
					return inst
				end
			end
			return nil
		end

		local seen, frontier = {}, {}
		for _, cell in getBedCells(bed) do
			seen[cell] = true
			table.insert(frontier, cell)
		end

		local entries, byBlock = {}, {}
		local layerCount = 0
		for ring = 1, 8 do
			local nextFrontier, total, filled, counts = {}, 0, 0, {}
			for _, cell in frontier do
				for _, dir in layerDirs do
					local n = cell + dir
					if not seen[n] then
						seen[n] = true
						table.insert(nextFrontier, n)
						total += 1
						local blk = blockAt(n)
						if blk and blk.Name ~= 'bed' and not blk:GetAttribute('NoBreak') then
							filled += 1
							counts[blk.Name] = (counts[blk.Name] or 0) + 1
						end
					end
				end
			end
			frontier = nextFrontier

			local main, mainCount = nil, 0
			for name, count in counts do
				if count > mainCount or (count == mainCount and main and name < main) then
					main, mainCount = name, count
				end
			end

			if ring == 1 then
				if not main then break end
			elseif filled < total * 0.5 then
				break
			end

			layerCount = ring

			for name in counts do
				local entry = byBlock[name]
				if entry then
					entry.amt += 1
				else
					entry = {block = name, amt = 1}
					byBlock[name] = entry
					table.insert(entries, entry)
				end

				if ring == 1 and filled < total and name == main then
					entry.text = filled..'/'..total
				end
			end
		end

		table.sort(entries, function(a, b)
			return a.block < b.block
		end)
		return entries, layerCount
	end

	local function renderLayers(frame, entries)
		for _, obj in frame:GetChildren() do
			if obj and ((obj:IsA('ImageLabel') and obj.Name ~= 'Blur') or obj.Name == 'Fraction') then
				obj:Destroy()
			end
		end
		for i, e in entries do
			local image = Instance.new('ImageLabel')
			image.LayoutOrder = i
			image.Size = UDim2.fromOffset(32, 32)
			image.BackgroundTransparency = 1
			image.Image = bedwars.getIcon({itemType = e.block}, true)
			image.Parent = frame
			local label = e.text or (e.amt and e.amt >= 2 and (not LayerCounter or LayerCounter.Enabled) and tostring(e.amt)) or nil
			if label then
				local txt = Instance.new('TextLabel')
				txt.Name = 'Amount'
				txt.Size = UDim2.fromScale(1, 1)
				txt.BackgroundTransparency = 1
				txt.Text = label
				txt.TextColor3 = LayerColor and Color3.fromHSV(LayerColor.Hue, LayerColor.Sat, LayerColor.Value) or Color3.fromRGB(250, 250, 250)
				txt.TextSize = e.text and 16 or 24
				txt.TextStrokeTransparency = 0.3
				txt.Font = e.text and Enum.Font.GothamBold or Enum.Font.Arial
				txt.Parent = image
			end
		end
	end

	local function refreshAdornee(v)
		local bed = v.Adornee
		local entries, layers = getBedLayers(bed)
		local sig = (LayerCounter and LayerCounter.Enabled) and '1' or '0'
		for _, e in entries do
			sig ..= e.block..(e.amt or '')..(e.text or '')..','
		end
		local changed = BlockCache[bed] ~= sig
		BlockCache[bed] = sig
		local mine = isMyBed(bed)
		local hasPlates = #entries > 0
		v.Enabled = hasPlates and UIStyle.Value == 'Original' and not mine
		if changed then
			renderLayers(v.Frame, entries)
		end
		if Reference[bed] and Reference[bed].compactRow then
			if changed then
				renderLayers(Reference[bed].compactRow.iconsFrame, entries)
			end
			Reference[bed].compactRow.countLabel.Text = tostring(layers)
			Reference[bed].compactRow.frame.Visible = hasPlates and not (mine and IgnoreTeam and IgnoreTeam.Enabled)
		end
	end
    
    local function Added(v)
        if Reference[v] then return end
        local _bpUserId = v:GetAttribute('PlacedByUserId')
        if _bpUserId then
            local _bpOk, _bpOwner = pcall(function() return playersService:GetPlayerByUserId(_bpUserId) end)
        end
        
        local billboard = Instance.new('BillboardGui')
        billboard.Parent = Folder
        billboard.Name = 'bed'
        billboard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
        billboard.Size = UDim2.fromOffset(36, TeamColor.Enabled and 50 or 36)
        billboard.AlwaysOnTop = true
        billboard.ClipsDescendants = false
        billboard.Adornee = v
        billboard.Enabled = UIStyle.Value == 'Original'
        
        local blur = addBlur(billboard)
        blur.Visible = Background.Enabled
        
        local frame = Instance.new('Frame')
        frame.Size = TeamColor.Enabled and UDim2.new(1, 0, 1, -16) or UDim2.fromScale(1, 1)
        frame.Position = TeamColor.Enabled and UDim2.new(0, 0, 0, 16) or UDim2.new(0, 0, 0, 0)
        frame.BackgroundColor3 = TeamColor.Enabled and getBedTeamColor(v).color or Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
        frame.BackgroundTransparency = 1 - (Background.Enabled and (TeamColor.Enabled and 0.5 or Color.Opacity) or 0)
        frame.Parent = billboard

        local teamLabel = Instance.new('TextLabel')
        teamLabel.Name = 'TeamLabel'
        teamLabel.Size = UDim2.new(1, 0, 0, 14)
        teamLabel.Position = UDim2.new(0, 0, 0, 0)
        teamLabel.BackgroundTransparency = 1
        teamLabel.Text = getBedTeamColor(v).name
        teamLabel.TextColor3 = getBedTeamColor(v).color
        teamLabel.TextSize = 13
        teamLabel.Font = Enum.Font.GothamBold
        teamLabel.TextStrokeTransparency = 0.4
        teamLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
        teamLabel.Visible = TeamColor.Enabled
        teamLabel.Parent = billboard
        
        local layout = Instance.new('UIListLayout')
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.FillDirection = Enum.FillDirection.Horizontal
        layout.Padding = UDim.new(0, 4)
        layout.VerticalAlignment = Enum.VerticalAlignment.Center
        layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
        layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
            billboard.Size = UDim2.fromOffset(math.max(layout.AbsoluteContentSize.X + 4, 36), TeamColor.Enabled and 50 or 36)
        end)
        layout.Parent = frame
        
        local corner = Instance.new('UICorner')
        corner.CornerRadius = UDim.new(0, 4)
        corner.Parent = frame

        local rowFrame = Instance.new('Frame')
        rowFrame.BackgroundTransparency = 1
        rowFrame.Size = UDim2.new(1, 0, 0, 50)
        rowFrame.AutomaticSize = Enum.AutomaticSize.Y
        rowFrame.LayoutOrder = #compactMainFrame:GetChildren()
        rowFrame.Visible = false
        rowFrame.Parent = compactMainFrame

        local rowTeamLabel = Instance.new('TextLabel')
        rowTeamLabel.Size = UDim2.new(1, 0, 0, 14)
        rowTeamLabel.BackgroundTransparency = 1
        rowTeamLabel.Text = getBedTeamColor(v).name
        rowTeamLabel.TextColor3 = getBedTeamColor(v).color
        rowTeamLabel.TextSize = 13
        rowTeamLabel.Font = Enum.Font.GothamBold
        rowTeamLabel.TextStrokeTransparency = 0.4
        rowTeamLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
        rowTeamLabel.Parent = rowFrame

        local rowBG = Instance.new('Frame')
        rowBG.Position = UDim2.new(0, 0, 0, 16)
        rowBG.Size = UDim2.new(1, 0, 0, 34)
        rowBG.AutomaticSize = Enum.AutomaticSize.Y
        rowBG.BackgroundColor3 = Color3.new(0, 0, 0)
        rowBG.BackgroundTransparency = 0.3
        rowBG.Parent = rowFrame

        local rowCorner = Instance.new('UICorner')
        rowCorner.CornerRadius = UDim.new(0, 4)
        rowCorner.Parent = rowBG

        local rowIcons = Instance.new('Frame')
        rowIcons.BackgroundTransparency = 1
        rowIcons.Size = UDim2.new(1, -30, 0, 34)
        rowIcons.AutomaticSize = Enum.AutomaticSize.Y
        rowIcons.Parent = rowBG

        local rowIconLayout = Instance.new('UIListLayout')
        rowIconLayout.FillDirection = Enum.FillDirection.Horizontal
        rowIconLayout.SortOrder = Enum.SortOrder.LayoutOrder
        rowIconLayout.Padding = UDim.new(0, 2)
        rowIconLayout.VerticalAlignment = Enum.VerticalAlignment.Center
        rowIconLayout.Wraps = true
        rowIconLayout.Parent = rowIcons

        local rowCount = Instance.new('TextLabel')
        rowCount.Size = UDim2.new(0, 28, 1, 0)
        rowCount.Position = UDim2.new(1, -28, 0, 0)
        rowCount.BackgroundTransparency = 1
        rowCount.Text = "0"
        rowCount.TextColor3 = Color3.fromRGB(255, 255, 255)
        rowCount.TextSize = 14
        rowCount.Font = Enum.Font.GothamBold
        rowCount.Parent = rowBG

        Reference[v] = {
            billboard = billboard,
            compactRow = {
                frame = rowFrame,
                iconsFrame = rowIcons,
                countLabel = rowCount
            }
        }
        BlockCache[v] = ""
        refreshAdornee(billboard)
    end
    
	local pendingBeds = {}
	local _refreshNearPending = false
	local function refreshNear(data)
		local blockPos = data and data.blockRef and data.blockRef.blockPosition
		if not blockPos then return end
		blockPos *= 3
		for bed in pairs(Reference) do
			if bed.Parent and (blockPos - bed.Position).Magnitude <= 30 then
				pendingBeds[bed] = true
			end
		end
		if _refreshNearPending or not next(pendingBeds) then return end
		_refreshNearPending = true
		task.delay(0.1, function()
			_refreshNearPending = false
			local done = {}
			for bed in pairs(pendingBeds) do
				pendingBeds[bed] = nil
				local ref = Reference[bed]
				if ref and bed.Parent then
					refreshAdornee(ref.billboard)
					table.insert(done, bed)
				end
			end
			task.delay(0.5, function()
				for _, bed in done do
					local ref = Reference[bed]
					if ref and bed.Parent then
						refreshAdornee(ref.billboard)
					end
				end
			end)
		end)
	end

    local currentCorner = 'Bottom Right'

    local function updateCompactPosition()
        local genUI = vape.gui:FindFirstChild('GeneratorCompactUI')
        local offset = 8
        if genUI and genUI.Enabled and currentCorner == 'Bottom Right' then
            offset = offset + 128
        end
        local invHost = (gethui and gethui()) or game:GetService('CoreGui')
        if currentCorner == 'Top Right' then
            compactMainFrame.AnchorPoint = Vector2.new(1, 0)
            compactMainFrame.Position = UDim2.new(1, -offset, 0, 8)
        elseif currentCorner == 'Top Left' then
            compactMainFrame.AnchorPoint = Vector2.new(0, 0)
            compactMainFrame.Position = UDim2.new(0, 8, 0, 8)
        elseif currentCorner == 'Bottom Left' then
            compactMainFrame.AnchorPoint = Vector2.new(0, 1)
            compactMainFrame.Position = UDim2.new(0, 8, 1, -8)
        else
            compactMainFrame.AnchorPoint = Vector2.new(1, 1)
            compactMainFrame.Position = UDim2.new(1, -offset, 1, -8)
        end
    end
    
    BedPlates = vape.Categories.Minigames:CreateModule({
        Name = 'BedPlates',
        Function = function(callback)
            if callback then
                table.clear(BlockCache)
                compactUI.Enabled = UIStyle.Value == 'Compact'
                
                local tagged = collectionService:GetTagged('bed')
                for _, v in ipairs(tagged) do 
                    Added(v)
                end
                
                BedPlates:Clean(vapeEvents.PlaceBlockEvent.Event:Connect(refreshNear))
                BedPlates:Clean(vapeEvents.BreakBlockEvent.Event:Connect(refreshNear))
                BedPlates:Clean(collectionService:GetInstanceAddedSignal('bed'):Connect(Added))

                local worldFolder = getWorldFolder()
                local blocksFolder = worldFolder and worldFolder:FindFirstChild('Blocks')
                if blocksFolder then
                    local function onBlockChange(obj)
                        local part = obj:IsA('BasePart') and obj or (obj:IsA('Model') and obj:FindFirstChildWhichIsA('BasePart', true))
                        if not part then return end
                        refreshNear({blockRef = {blockPosition = part.Position / 3}})
                    end
                    BedPlates:Clean(blocksFolder.DescendantAdded:Connect(onBlockChange))
                    BedPlates:Clean(blocksFolder.DescendantRemoving:Connect(onBlockChange))
                end
                BedPlates:Clean(collectionService:GetInstanceRemovedSignal('bed'):Connect(function(v)
                    if Reference[v] then
                        Reference[v].billboard:Destroy()
                        Reference[v].compactRow.frame:Destroy()
                        Reference[v] = nil
                        BlockCache[v] = nil
                    end
                end))
				local lastCompact = 0
				BedPlates:Clean(runService.Heartbeat:Connect(function()
					if compactUI.Enabled and tick() - lastCompact > 0.5 then
						lastCompact = tick()
						updateCompactPosition()
					end
				end))
            else
                for _, v in pairs(Reference) do
                    v.billboard:Destroy()
                    v.compactRow.frame:Destroy()
                end
                table.clear(Reference)
                table.clear(BlockCache)
                compactUI.Enabled = false
            end
        end,
        Tooltip = 'shows enemys bed defence'
    })

    UIStyle = BedPlates:CreateDropdown({
        Name = 'UI Style',
        List = {'Original', 'Compact'},
        Default = 'Original',
        Function = function(val)
            local isOriginal = val == 'Original'
            compactUI.Enabled = BedPlates.Enabled and not isOriginal
            for bed, ref in pairs(Reference) do
                ref.billboard.Enabled = isOriginal
                refreshAdornee(ref.billboard)
            end
            if PositionDropdown.Object then
                PositionDropdown.Object.Visible = not isOriginal
            end
            if IgnoreTeam and IgnoreTeam.Object then
                IgnoreTeam.Object.Visible = not isOriginal
            end
        end,
        Tooltip = 'pick between the floating world esp or a corner panel'
    })

    PositionDropdown = BedPlates:CreateDropdown({
        Name = 'Position',
        List = {'Top Right', 'Top Left', 'Bottom Left', 'Bottom Right'},
        Default = 'Bottom Right',
        Function = function(val)
            currentCorner = val
            updateCompactPosition()
        end,
        Tooltip = 'pick w corner u want the panel chillin in'
    })

    task.defer(function()
        if PositionDropdown and PositionDropdown.Object then
            PositionDropdown.Object.Visible = (UIStyle.Value == 'Compact')
        end
        if IgnoreTeam and IgnoreTeam.Object then
            IgnoreTeam.Object.Visible = (UIStyle.Value == 'Compact')
        end
    end)
    
    IgnoreTeam = BedPlates:CreateToggle({
        Name = 'Ignore Team',
        Default = false,
        Function = function(callback)
            for bed, ref in pairs(Reference) do
                refreshAdornee(ref.billboard)
            end
        end,
        Tooltip = 'wont show ur own team bed on the compact panel'
    })
    
    Background = BedPlates:CreateToggle({
        Name = 'Background',
        Function = function(callback)
            if Color.Object then 
                Color.Object.Visible = callback and not TeamColor.Enabled
            end
            for _, v in pairs(Reference) do
                v.billboard.Frame.BackgroundTransparency = 1 - (callback and (TeamColor.Enabled and 0.5 or Color.Opacity) or 0)
                local blur = v.billboard:FindFirstChild('Blur')
                if blur then
                    blur.Visible = callback
                end
            end
        end,
        Default = true
    })

    Color = BedPlates:CreateColorSlider({
        Name = 'Background Color',
        DefaultValue = 0,
        DefaultOpacity = 0.5,
        Function = function(hue, sat, val, opacity)
            for bed, v in pairs(Reference) do
                if not TeamColor.Enabled then
                    v.billboard.Frame.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
                end
                if Background.Enabled and not TeamColor.Enabled then
                    v.billboard.Frame.BackgroundTransparency = 1 - opacity
                end
            end
        end,
        Visible = false,
        Darker = true
    })
    
    TeamColor = BedPlates:CreateToggle({
        Name = 'Team Color',
        Default = true,
        Function = function(callback)
            if Color.Object then
                Color.Object.Visible = Background.Enabled and not callback
            end
            for bed, ref in pairs(Reference) do
                ref.billboard.Frame.BackgroundColor3 = callback and getBedTeamColor(bed).color or Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
                ref.billboard.Frame.BackgroundTransparency = 1 - (Background.Enabled and (callback and 0.5 or Color.Opacity) or 0)
            end
        end
    })

	LayerCounter = BedPlates:CreateToggle({
		Name = 'Layer Counter',
		Function = function(callback)
			if LayerColor and LayerColor.Object then
				LayerColor.Object.Visible = callback
			end
			for _, ref in pairs(Reference) do
				refreshAdornee(ref.billboard)
			end
		end,
		Default = true
	})
	LayerColor = BedPlates:CreateColorSlider({
		Name = 'Counter Text Color',
		DefaultSat = 1,
		DefaultValue = 1,
		Function = function()
			updateLayerTextColor()
		end,
		Visible = LayerCounter.Enabled
	})	
end)

run(function()
	local Nuker
	local TargetMode
	local BreakType
	local Range
	local BreakSpeed
	local UpdateRate
	local Bed
	local BedCheck
	local LuckyBlock
	local IronOre
	local Tesla
	local Hive
	local Pinata
	local Crops
	local Chimney
	local Snow
	local Effect
	local CustomHealth = {}
	local Animation
	local SelfBreak
	local LimitItem
	local AutoTool
	local MouseDown
	local ShowPath
	local BlockHighlight
	local BreakerHighlightColor
	local BreakerAngle
	local FACES = {Vector3.new(3, 0, 0), Vector3.new(-3, 0, 0), Vector3.new(0, 3, 0), Vector3.new(0, -3, 0), Vector3.new(0, 0, 3), Vector3.new(0, 0, -3)}
	local parts = {}
	local highlightBox
	local plan
	local lastHit = 0
	local breakableCache = setmetatable({}, {__mode = 'k'})
	local hbMounted, hbPart, hbRef, hbBlock, hbMax, hbLast, hbPercent = nil, nil, nil, nil, 1, 0, -1

	local function cleanupHealthbar()
		if hbMounted then
			pcall(bedwars.Roact.unmount, hbMounted)
			hbMounted = nil
		end
		if hbPart then
			pcall(function() hbPart:Destroy() end)
			hbPart = nil
		end
		hbRef, hbBlock, hbPercent = nil, nil, -1
	end

	local function setHealthbarPercent(percent)
		percent = math.clamp(percent, 0, 1)
		if math.abs(percent - hbPercent) < 0.001 then return end
		hbPercent = percent
		local bar = hbRef and hbRef:getValue()
		if bar then
			tweenService:Create(bar, TweenInfo.new(0.15), {
				Size = UDim2.fromScale(percent, 1),
				BackgroundColor3 = Color3.fromHSV(math.clamp(percent / 2.5, 0, 1), 0.89, 0.75)
			}):Play()
		end
		if percent <= 0 then
			local mine = hbBlock
			task.delay(0.25, function()
				if hbBlock == mine then
					cleanupHealthbar()
				end
			end)
		end
	end

	local function customHealthbar(_, blockRef, health, maxHealth, changeHealth, block)
		if not Nuker or not Nuker.Enabled or not block then return end
		health = math.max((tonumber(health) or 0) - (tonumber(changeHealth) or 0), 0)
		maxHealth = math.max(tonumber(block:GetAttribute('MaxHealth') or maxHealth) or 1, 1)
		if hbBlock ~= block then
			cleanupHealthbar()
			hbBlock = block
			local create = bedwars.Roact.createElement
			local percent = math.clamp((health + (tonumber(changeHealth) or 0)) / maxHealth, 0, 1)
			local name = (bedwars.ItemMeta[block.Name] and bedwars.ItemMeta[block.Name].displayName) or block.Name
			hbRef = bedwars.Roact.createRef()
			local part = Instance.new('Part')
			part.Name = 'AeroNukerHB'
			part.Size = Vector3.one
			part.CFrame = CFrame.new(bedwars.BlockController:getWorldPosition(blockRef.blockPosition))
			part.Transparency = 1
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.Parent = workspace
			hbPart = part
			pcall(function() bedwars.QueryUtil:setQueryIgnored(part, true) end)
			hbMounted = bedwars.Roact.mount(create('BillboardGui', {
				Size = UDim2.fromOffset(249, 102),
				StudsOffset = Vector3.new(0, 2.5, 0),
				Adornee = part,
				MaxDistance = 40,
				AlwaysOnTop = true
			}, {
				create('Frame', {
					Size = UDim2.fromOffset(160, 50),
					Position = UDim2.fromOffset(44, 32),
					BackgroundColor3 = Color3.new(),
					BackgroundTransparency = 0.5
				}, {
					create('UICorner', {CornerRadius = UDim.new(0, 5)}),
					create('ImageLabel', {
						Size = UDim2.new(1, 89, 1, 52),
						Position = UDim2.fromOffset(-48, -31),
						BackgroundTransparency = 1,
						Image = getcustomasset('aerov4/assets/new/blur.png'),
						ScaleType = Enum.ScaleType.Slice,
						SliceCenter = Rect.new(52, 31, 261, 502)
					}),
					create('TextLabel', {
						Size = UDim2.fromOffset(145, 14),
						Position = UDim2.fromOffset(13, 12),
						BackgroundTransparency = 1,
						Text = name,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextYAlignment = Enum.TextYAlignment.Top,
						TextColor3 = Color3.new(),
						TextScaled = true,
						Font = Enum.Font.Arial
					}),
					create('TextLabel', {
						Size = UDim2.fromOffset(145, 14),
						Position = UDim2.fromOffset(12, 11),
						BackgroundTransparency = 1,
						Text = name,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextYAlignment = Enum.TextYAlignment.Top,
						TextColor3 = color.Dark(uipallet.Text, 0.16),
						TextScaled = true,
						Font = Enum.Font.Arial
					}),
					create('Frame', {
						Size = UDim2.fromOffset(138, 4),
						Position = UDim2.fromOffset(12, 32),
						BackgroundColor3 = uipallet.Main
					}, {
						create('UICorner', {CornerRadius = UDim.new(1, 0)}),
						create('Frame', {
							[bedwars.Roact.Ref] = hbRef,
							Size = UDim2.fromScale(percent, 1),
							BackgroundColor3 = Color3.fromHSV(math.clamp(percent / 2.5, 0, 1), 0.89, 0.75)
						}, {create('UICorner', {CornerRadius = UDim.new(1, 0)})})
					})
				})
			}), part)
			hbPercent = percent
		end
		hbMax = maxHealth
		hbLast = tick()
		setHealthbarPercent(health / hbMax)
	end

	local function refreshHealthbar()
		if not hbBlock then return end
		if not hbBlock.Parent or tick() - hbLast > 1.5 then
			cleanupHealthbar()
			return
		end
		local live = hbBlock:GetAttribute('Health')
		if live and live / hbMax < hbPercent then
			setHealthbarPercent(live / hbMax)
		end
	end

	local function teamKey(value)
		if value == nil then return nil end
		if typeof(value) == 'Instance' then
			return tostring(value.Name)
		end
		return tostring(value)
	end

	local function playerTeamKey(plr)
		if not plr then return nil end
		return teamKey(plr:GetAttribute('Team') or plr:GetAttribute('TeamId') or plr:GetAttribute('TeamID') or plr.Team)
	end

	local function isOwnTeamBlock(v)
		local mine = playerTeamKey(lplr)
		local blockTeam = teamKey(v:GetAttribute('Team') or v:GetAttribute('TeamId') or v:GetAttribute('TeamID'))
		if mine and blockTeam and mine == blockTeam then
			return true
		end
		local placedBy = tonumber(v:GetAttribute('PlacedByUserId'))
		if placedBy == lplr.UserId then
			return true
		end
		local placer = placedBy and playersService:GetPlayerByUserId(placedBy)
		local theirs = placer and playerTeamKey(placer)
		return mine ~= nil and theirs ~= nil and mine == theirs
	end

	local denied = setmetatable({}, {__mode = 'k'})
	local streak = 0
	local flight = {busy = false, at = 0}

	local function blockAllowed(v)
		if not v or not v.Parent or v:GetAttribute('NoBreak') then
			return false
		end
		if denied[v] and tick() < denied[v] then
			return false
		end
		local mine = lplr:GetAttribute('Team')
		if mine and v:GetAttribute('Team'..tostring(mine)..'NoBreak') then
			return false
		end
		if v:GetAttribute('ChimneyID') ~= nil and not SelfBreak.Enabled then
			local owner = v:GetAttribute('ClaimPlayerTeamId')
			if owner ~= nil and owner ~= '' and teamKey(owner) == playerTeamKey(lplr) then
				return false
			end
		end
		return SelfBreak.Enabled or not isOwnTeamBlock(v)
	end

	local function isBreakable(v)
		local cached = breakableCache[v]
		if cached and tick() - cached.t < 0.5 then
			return cached.v
		end
		local ok, result = pcall(function()
			return bedwars.BlockController:isBlockBreakable({blockPosition = bedwars.BlockController:getBlockPosition(v.Position)}, lplr)
		end)
		breakableCache[v] = {v = ok and result or false, t = tick()}
		return ok and result or false
	end

	local function holdingBreakTool()
		local hand = store.hand and store.hand.tool
		local meta = hand and bedwars.ItemMeta[hand.Name]
		return meta ~= nil and meta.breakBlock ~= nil
	end

	local function getBreakType(block)
		if block.Name == 'gumdrop_bounce_pad' then return 'stone' end
		local meta = bedwars.ItemMeta[block.Name]
		return meta and meta.block and meta.block.breakType
	end

	local function blockHealth(block, blockPos)
		local data = bedwars.BlockController:getStore():getBlockData(blockPos)
		local health = data and (data:GetAttribute('1') or data:GetAttribute('Health'))
		if health == nil then
			health = block:GetAttribute('Health')
		end
		if health ~= nil then
			return health
		end
		local meta = bedwars.ItemMeta[block.Name]
		return meta and meta.block and meta.block.health or 10
	end

	local function toolDamage(itemType, breakType)
		local meta = itemType and bedwars.ItemMeta[itemType]
		return meta and meta.breakBlock and breakType and meta.breakBlock[breakType] or 2
	end

	local function containedCells(block)
		local out = {}
		local ok, handler = pcall(function()
			return bedwars.BlockController:getHandlerRegistry():getHandler(block.Name)
		end)
		if ok and handler then
			local ok2, cells = pcall(function()
				return handler:getContainedPositions(block)
			end)
			if ok2 and cells then
				for _, v in cells do
					table.insert(out, v * 3)
				end
			end
		end
		if #out == 0 then
			table.insert(out, bedwars.BlockController:getBlockPosition(block.Position) * 3)
		end
		return out
	end

	local function nearestCellDistance(block, origin)
		local best = math.huge
		for _, cell in containedCells(block) do
			best = math.min(best, (cell - origin).Magnitude)
		end
		return best
	end

	local function planRoute(target, origin, nearFirst)
		return bedwars.planBreakRoute(target, {
			origin = origin,
			anchor = origin,
			nearFirst = nearFirst,
			angle = BreakerAngle.Value,
			filter = blockAllowed
		})
	end

	local function frontOf(current)
		for _, cell in current.route do
			local blk = getPlacedBlock(cell)
			if blk then
				if blk == current.target then
					return cell, blk
				end
				if not blockAllowed(blk) then
					return nil
				end
				return cell, blk
			end
		end
		return nil
	end

	local function ensureParts(count)
		while #parts < count do
			local part = Instance.new('Part')
			part.Anchored = true
			part.CanQuery = false
			part.CanCollide = false
			part.Transparency = 1
			part.Position = Vector3.zero
			part.Parent = gameCamera
			local adorn = Instance.new('BoxHandleAdornment')
			adorn.Size = Vector3.one
			adorn.AlwaysOnTop = true
			adorn.ZIndex = 1
			adorn.Transparency = 0.5
			adorn.Adornee = part
			adorn.Parent = part
			table.insert(parts, part)
		end
	end

	local function hideParts()
		for _, p in parts do
			p.Position = Vector3.zero
		end
	end

	local function destroyParts()
		for _, p in parts do
			pcall(function() p:Destroy() end)
		end
		table.clear(parts)
	end

	local function drawRoute(route, active)
		if not ShowPath.Enabled or not route then
			hideParts()
			return
		end
		local index = 1
		for _, cell in route do
			if index > #parts then break end
			if getPlacedBlock(cell) then
				local part = parts[index]
				part.Position = cell
				part.BoxHandleAdornment.Color3 = cell == active and Color3.new(1, 0.2, 0.2) or Color3.new(0.2, 1, 0.2)
				index += 1
			end
		end
		for i = index, #parts do
			parts[i].Position = Vector3.zero
		end
	end

	local function setHighlight(block)
		if not BlockHighlight.Enabled or not block or not block.Parent then
			if highlightBox then highlightBox.Adornee = nil end
			return
		end
		if not highlightBox then
			highlightBox = Instance.new('BoxHandleAdornment')
			highlightBox.AlwaysOnTop = true
			highlightBox.ZIndex = 10
			highlightBox.Transparency = 0.3
			highlightBox.Parent = gameCamera
		end
		highlightBox.Color3 = Color3.fromHSV(BreakerHighlightColor.Hue, BreakerHighlightColor.Sat, BreakerHighlightColor.Value)
		highlightBox.Size = block.Size + Vector3.new(0.05, 0.05, 0.05)
		highlightBox.Adornee = block
	end

	local function clearVisuals()
		hideParts()
		setHighlight(nil)
	end

	local function cleanupAll()
		plan = nil
		table.clear(breakableCache)
		if highlightBox then
			pcall(function() highlightBox:Destroy() end)
			highlightBox = nil
		end
		destroyParts()
		cleanupHealthbar()
	end

	local function holdingCorrectTool(block)
		if AutoTool.Enabled then return true end
		local breakType = getBreakType(block)
		local correct = breakType and store.tools[breakType]
		if not correct then return true end
		local hand = store.hand and store.hand.tool
		return hand ~= nil and hand.Name == correct.tool.Name
	end

	local function faceNormal(cell, origin)
		local d = origin - cell
		local options = {
			{math.abs(d.Y), Vector3.new(0, d.Y >= 0 and 1 or -1, 0)},
			{math.abs(d.X), Vector3.new(d.X >= 0 and 1 or -1, 0, 0)},
			{math.abs(d.Z), Vector3.new(0, 0, d.Z >= 0 and 1 or -1)}
		}
		table.sort(options, function(a, b)
			return a[1] > b[1]
		end)
		for _, option in options do
			if not getPlacedBlock(cell + option[2] * 3) then
				return option[2]
			end
		end
		return options[1][2]
	end

	local function hitCell(cell, block, origin)
		local blockPos = bedwars.BlockController:getBlockPosition(cell)
		local breakType = getBreakType(block)
		local hand = store.hand and store.hand.tool
		local hitType = hand and hand.Name
		if AutoTool.Enabled and holdingBreakTool() and (workspace:GetServerTimeNow() - (bedwars.SwordController.lastAttack or 0)) > 0.4 then
			local tool = breakType and store.tools[breakType]
			if tool and tool.itemType ~= hitType then
				for i, v in store.inventory.hotbar or {} do
					if v.item and v.item.itemType == tool.itemType then
						hotbarSwitch(i - 1)
						hitType = tool.itemType
						break
					end
				end
			end
		end
		if Animation.Enabled and tick() - (store.lastBreakerAnimation or 0) >= 0.18 then
			store.lastBreakerAnimation = tick()
			task.spawn(function()
				local animation
				pcall(function()
					animation = bedwars.AnimationUtil:playAnimation(lplr, bedwars.BlockController:getAnimationController():getAssetId(1))
				end)
				pcall(function()
					bedwars.ViewmodelController:playAnimation(15)
				end)
				task.wait(0.3)
				if animation then
					pcall(function()
						animation:Stop()
						animation:Destroy()
					end)
				end
			end)
		end
		flight.busy = true
		flight.at = tick()
		local normal = faceNormal(cell, origin)
		local before = blockHealth(block, blockPos)
		local dmg = toolDamage(hitType, breakType)
		bedwars.ClientDamageBlock:Get('DamageBlock'):CallServerAsync({
			blockRef = {blockPosition = blockPos},
			hitPosition = cell,
			hitNormal = normal
		}):andThen(function(result)
			flight.busy = false
			if result == 'cancelled' then
				streak = streak + 1
				if streak >= 12 then
					streak = 0
					denied[block] = tick() + 15
					plan = nil
				end
				return
			end
			streak = 0
			if result == 'failed' then
				plan = nil
				return
			end
			if not Effect.Enabled then return end
			local predicted = math.max(before - dmg, 0)
			local after = result == 'destroyed' and 0 or math.min(blockHealth(block, blockPos) or predicted, predicted)
			local meta = bedwars.ItemMeta[block.Name]
			local maxHealth = block:GetAttribute('MaxHealth') or (meta and meta.block and meta.block.health) or math.max(before, 1)
			local show = CustomHealth.Enabled and customHealthbar or bedwars.BlockBreaker.updateHealthbar
			pcall(show, bedwars.BlockBreaker, {blockPosition = blockPos}, before, maxHealth, math.max(before - after, 0), block)
			pcall(function()
				if after <= 0 then
					bedwars.BlockBreaker.breakEffect:playBreak(block.Name, blockPos, lplr)
				else
					bedwars.BlockBreaker.breakEffect:playHit(block.Name, blockPos, lplr)
				end
			end)
		end)
	end

	Nuker = vape.Categories.Minigames:CreateModule({
		Name = 'Nuker',
		Function = function(callback)
			local aeroAlive = newRun(Nuker)
			if callback then
				local beds = {}
				local function bedAdd(obj)
					if obj.Name == 'bed' and obj:IsA('BasePart') and not table.find(beds, obj) then
						table.insert(beds, obj)
					end
				end
				local function bedRemove(obj)
					local i = table.find(beds, obj)
					if i then table.remove(beds, i) end
				end
				for _, obj in workspace:GetChildren() do
					bedAdd(obj)
				end
				Nuker:Clean(workspace.ChildAdded:Connect(bedAdd))
				Nuker:Clean(workspace.ChildRemoved:Connect(bedRemove))
				local luckyblock = collection('LuckyBlock', Nuker)
				local ironores = collection('iron_ore_mesh_block', Nuker)
				local chimneys = collection('SantaChimney', Nuker)
				local tracked = {tesla_trap = {}, beehive = {}, pinata = {}, carrot = {}, melon = {}, pumpkin = {}, chicken_egg_block = {}, snow_pile = {}}
				local function trackAdd(obj)
					local t = tracked[obj.Name]
					if not t then return end
					local part = obj:IsA('BasePart') and obj or obj:IsA('Model') and (obj.PrimaryPart or obj:FindFirstChildWhichIsA('BasePart'))
					if part and not table.find(t, part) then
						table.insert(t, part)
					end
				end
				local function trackRemove(obj)
					local t = tracked[obj.Name]
					if not t then return end
					local part = obj:IsA('Model') and (obj.PrimaryPart or obj:FindFirstChildWhichIsA('BasePart')) or obj
					local i = part and table.find(t, part)
					if i then table.remove(t, i) end
					breakableCache[obj] = nil
				end
				ensureParts(24)
				scanDescendants(workspace, trackAdd, Nuker)
				Nuker:Clean(workspace.DescendantAdded:Connect(trackAdd))
				Nuker:Clean(workspace.DescendantRemoving:Connect(trackRemove))

				local function candidateLists()
					local lists = {}
					if Bed.Enabled then table.insert(lists, beds) end
					if Tesla.Enabled then table.insert(lists, tracked.tesla_trap) end
					if Hive.Enabled then table.insert(lists, tracked.beehive) end
					if LuckyBlock.Enabled then table.insert(lists, luckyblock) end
					if IronOre.Enabled then table.insert(lists, ironores) end
					if Snow.Enabled then table.insert(lists, tracked.snow_pile) end
					if Pinata.Enabled then table.insert(lists, tracked.pinata) end
					if Crops.Enabled then
						table.insert(lists, tracked.carrot)
						table.insert(lists, tracked.melon)
						table.insert(lists, tracked.pumpkin)
						table.insert(lists, tracked.chicken_egg_block)
					end
					if Chimney.Enabled then table.insert(lists, chimneys) end
					return lists
				end

				local function valid(v, origin)
					if not v or not v.Parent then return false end
					if (v:GetAttribute('BedShieldEndTime') or 0) > workspace:GetServerTimeNow() then return false end
					if nearestCellDistance(v, origin) >= Range.Value then return false end
					return blockAllowed(v) and isBreakable(v)
				end

				local function pickTarget(origin)
					if plan and plan.blatant and valid(plan.target, origin) then
						return plan.target
					end
					if Bed.Enabled then
						local bestBed, bestBedDist
						for _, v in beds do
							if valid(v, origin) then
								local d = nearestCellDistance(v, origin)
								if not bestBedDist or d < bestBedDist then
									bestBed, bestBedDist = v, d
								end
							end
						end
						if bestBed then return bestBed end
					end
					local best, bestValue
					local byHealth = TargetMode.Value == 'Health'
					for _, list in candidateLists() do
						for _, v in list do
							if valid(v, origin) then
								local value = byHealth and (v:GetAttribute('Health') or 0) or nearestCellDistance(v, origin)
								if not bestValue or value < bestValue then
									best, bestValue = v, value
								end
							end
						end
					end
					return best
				end

				repeat
					task.wait(1 / UpdateRate.Value)
					if not Nuker.Enabled then break end
					refreshHealthbar()
					local root = entitylib.isAlive and entitylib.character.RootPart
					local blocked = not root
						or (MouseDown.Enabled and not inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1))
						or (LimitItem.Enabled and not holdingBreakTool())
						or lplr:GetAttribute('DenyBlockBreak')
					if blocked then
						clearVisuals()
						continue
					end
					local ok = pcall(function()
						local origin = root.Position
						local target = pickTarget(origin)
						if not target then
							plan = nil
							clearVisuals()
							return
						end
						local nearFirst = TargetMode.Value == 'Distance'
						local blatant = nearFirst and BreakType.Value == 'Blatant'
						local stale = not plan or plan.target ~= target or plan.blatant ~= blatant
						if not stale and not blatant and ((plan.anchor - origin).Magnitude > 3 or tick() - plan.time > 1) then
							stale = true
						end
						local front, frontBlock
						if not stale then
							front, frontBlock = frontOf(plan)
							stale = front == nil
						end
						if stale then
							local route = planRoute(target, origin, nearFirst)
							if not route then
								plan = nil
								clearVisuals()
								return
							end
							plan = {target = target, route = route, anchor = origin, time = tick(), blatant = blatant}
							front, frontBlock = frontOf(plan)
							if not front then
								plan = nil
								clearVisuals()
								return
							end
						end
						if (front - origin).Magnitude > 30 then
							plan = nil
							clearVisuals()
							return
						end
						drawRoute(plan.route, front)
						setHighlight(frontBlock)
						local gap = BreakSpeed.Value
						if BedCheck.Enabled and frontBlock == target and target.Name == 'bed' then
							gap = math.max(gap, 0.3)
						end
						if tick() - lastHit >= gap and (not flight.busy or tick() - flight.at > 1) and holdingCorrectTool(frontBlock) then
							lastHit = tick()
							hitCell(front, frontBlock, origin)
						end
					end)
					if not ok then
						plan = nil
						table.clear(breakableCache)
					end
				until not aeroAlive()
			else
				cleanupAll()
			end
		end,
		Tooltip = 'breaks beds and other stuff around u for u'
	})
	vape:Clean(cleanupAll)
	TargetMode = Nuker:CreateDropdown({
		Name = 'Target Mode',
		List = {'Distance', 'Health'},
		Default = 'Distance',
		Tooltip = 'distance digs in from the side closest to u, health digs thru the weakest blocks',
		Function = function(val)
			if BreakType and BreakType.Object then
				BreakType.Object.Visible = val == 'Distance'
			end
			plan = nil
		end
	})
	BreakType = Nuker:CreateDropdown({
		Name = 'Break Type',
		List = {'Legit', 'Blatant'},
		Default = 'Legit',
		Darker = true,
		Tooltip = 'legit picks the best path near u and changes it as u move, blatant picks it once and sticks to it',
		Function = function()
			plan = nil
		end
	})
	Range = Nuker:CreateSlider({
		Name = 'Break range',
		Min = 1,
		Max = 30,
		Default = 30,
		Tooltip = 'how far away a block can be for u to hit it'
	})
	BreakerAngle = Nuker:CreateSlider({
		Name = 'Break Angle',
		Min = 0,
		Max = 360,
		Default = 360,
		Tooltip = 'only digs thru blocks inside this cone in front of ur cam'
	})
	BreakSpeed = Nuker:CreateSlider({
		Name = 'Break speed',
		Min = 0,
		Max = 0.3,
		Default = 0.25,
		Decimal = 100,
		Tooltip = 'wait between each hit, lower is faster'
	})
	UpdateRate = Nuker:CreateSlider({
		Name = 'Update rate',
		Min = 1,
		Max = 120,
		Default = 60,
		Tooltip = 'how often it checks for blocks'
	})
	Bed = Nuker:CreateToggle({
		Name = 'Break Bed',
		Default = true,
		Function = function(callback)
			if BedCheck and BedCheck.Object then
				BedCheck.Object.Visible = callback
			end
		end
	})
	BedCheck = Nuker:CreateToggle({
		Name = 'Bed Check',
		Darker = true,
		Tooltip = 'slows down to normal speed once ur actually hittin the bed'
	})
	LuckyBlock = Nuker:CreateToggle({
		Name = 'Break Lucky Block',
		Default = true
	})
	IronOre = Nuker:CreateToggle({
		Name = 'Break Iron Ore',
		Default = true
	})
	Snow = Nuker:CreateToggle({
		Name = 'Break Snow'
	})
	Tesla = Nuker:CreateToggle({
		Name = 'Break Tesla',
		Default = true
	})
	Hive = Nuker:CreateToggle({
		Name = 'Break Hive',
		Default = true
	})
	Pinata = Nuker:CreateToggle({
		Name = 'Break Pinata'
	})
	Crops = Nuker:CreateToggle({
		Name = 'Break Crops',
	})
	Chimney = Nuker:CreateToggle({
		Name = 'Break Chimney',
	})
	Effect = Nuker:CreateToggle({
		Name = 'Show Healthbar & Effects',
		Default = true,
		Function = function(callback)
			if CustomHealth and CustomHealth.Object then
				CustomHealth.Object.Visible = callback
			end
		end
	})
	CustomHealth = Nuker:CreateToggle({
		Name = 'Custom Healthbar',
		Default = true,
		Darker = true
	})
	Animation = Nuker:CreateToggle({
		Name = 'Animation',
		Tooltip = 'plays the swing animation while u dig'
	})
	SelfBreak = Nuker:CreateToggle({
		Name = 'Self Break',
		Tooltip = 'lets it break ur own bed and blocks u or ur team placed',
		Function = function()
			table.clear(breakableCache)
			plan = nil
		end
	})
	AutoTool = Nuker:CreateToggle({
		Name = 'Auto Tool',
		Default = true,
		Tooltip = 'swaps to the right tool while ur holdin a tool, off means it waits till ur holdin the right one'
	})
	LimitItem = Nuker:CreateToggle({
		Name = 'Limit to items',
		Tooltip = 'only works while ur holdin sum that can break blocks'
	})
	MouseDown = Nuker:CreateToggle({
		Name = 'Require Mouse Down',
		Tooltip = 'only digs while u hold left click'
	})
	ShowPath = Nuker:CreateToggle({
		Name = 'Show Path',
		Default = true,
		Tooltip = 'shows u the blocks its diggin thru'
	})
	BlockHighlight = Nuker:CreateToggle({
		Name = 'Block Highlight',
		Function = function(callback)
			if BreakerHighlightColor and BreakerHighlightColor.Object then
				BreakerHighlightColor.Object.Visible = callback
			end
			if not callback and highlightBox then
				highlightBox.Adornee = nil
			end
		end,
		Tooltip = 'boxes the block its hittin rn'
	})
	BreakerHighlightColor = Nuker:CreateColorSlider({
		Name = 'Highlight Color',
		DefaultHue = 0.16,
		Darker = true,
		Visible = false
	})
	task.defer(function()
		CustomHealth.Object.Visible = Effect.Enabled
		BedCheck.Object.Visible = Bed.Enabled
		BreakerHighlightColor.Object.Visible = BlockHighlight.Enabled
		BreakType.Object.Visible = TargetMode.Value == 'Distance'
	end)
end)

run(function()
	targetinfo.GetIcons = function(ent)
		local plr = ent.Player
		if not plr then return nil end
		local inventory = store.inventories[plr]
		if not inventory and bedwars.getInventory then
			inventory = bedwars.getInventory(plr)
		end
		local gear, kit = {}
		if inventory then
			local armor = inventory.armor
			gear.hand = bedwars.getIcon(inventory.hand or {itemType = ''}, true)
			gear.helmet = bedwars.getIcon(armor and armor[4] or {itemType = ''}, true)
			gear.chest = bedwars.getIcon(armor and armor[5] or {itemType = ''}, true)
			gear.boots = bedwars.getIcon(armor and armor[6] or {itemType = ''}, true)
		end
		local kitname = plr:GetAttribute('PlayingAsKits')
		if type(kitname) == 'string' and kitname ~= '' and kitname ~= 'none' then
			kit = kitImageIds[kitname:lower()]
		end
		return gear, kit
	end
end)

run(function()
	local HitVisuals
	local NoColorToggle
	local HitColorToggle
	local Color
	local conns = {}
	local done = setmetatable({}, {__mode = 'k'})

	local function applyColor(highlight)
		pcall(function()
			highlight.FillColor = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
			highlight.FillTransparency = 0.4
		end)
	end

	local function hook(highlight)
		if done[highlight] then return end
		done[highlight] = true
		applyColor(highlight)
		table.insert(conns, highlight:GetPropertyChangedSignal('Enabled'):Connect(function()
			if highlight.Enabled then
				applyColor(highlight)
			end
		end))
	end

	local function kill(highlight)
		if done[highlight] then return end
		done[highlight] = true
		pcall(function()
			highlight.Enabled = false
			highlight.FillTransparency = 1
			table.insert(conns, highlight:GetPropertyChangedSignal('Enabled'):Connect(function()
				if highlight.Enabled then
					highlight.Enabled = false
				end
			end))
		end)
	end

	local function stop()
		for _, conn in conns do
			pcall(function() conn:Disconnect() end)
		end
		table.clear(conns)
		for highlight in pairs(done) do
			if highlight and highlight.Parent then
				pcall(function()
					highlight.FillColor = Color3.new(1, 0, 0)
					highlight.FillTransparency = 0.4
				end)
			end
		end
		table.clear(done)
	end

	local function start()
		local handle
		if NoColorToggle.Enabled then
			handle = kill
		elseif HitColorToggle.Enabled then
			handle = hook
		else
			return
		end
		local function watch(obj)
			if obj.ClassName ~= 'Highlight' then return end
			if obj.Name == '_DamageHighlight_' then
				handle(obj)
			else
				task.defer(function()
					if obj.Parent and obj.Name == '_DamageHighlight_' then
						handle(obj)
					end
				end)
			end
		end
		local function sweep(character)
			local highlight = character and character:FindFirstChild('_DamageHighlight_')
			if highlight then
				handle(highlight)
			end
		end
		table.insert(conns, workspace.DescendantAdded:Connect(watch))
		table.insert(conns, vapeEvents.EntityDamageEvent.Event:Connect(function(damageTable)
			task.defer(function()
				local entity = damageTable.entityInstance
				local highlight = entity and entity:FindFirstChild('_DamageHighlight_')
				if highlight then
					handle(highlight)
				end
			end)
		end))
		for _, plr in playersService:GetPlayers() do
			sweep(plr.Character)
		end
		for _, v in entitylib.List do
			sweep(v.Character)
		end
	end

	local function refresh()
		if HitVisuals then
			NoColorToggle.Object.Visible = not HitColorToggle.Enabled
			HitColorToggle.Object.Visible = not NoColorToggle.Enabled
			Color.Object.Visible = HitColorToggle.Enabled
			if HitVisuals.Enabled then
				stop()
				start()
			end
		end
	end

	HitVisuals = vape.Categories.Legit:CreateModule({
		Name = 'HitVisuals',
		Function = function(callback)
			if callback then
				start()
			else
				stop()
			end
		end,
		Tooltip = 'change how hits look on players, no hit color or a custom hit color'
	})
	NoColorToggle = HitVisuals:CreateToggle({
		Name = 'no hit color',
		Tooltip = 'stops that red flash when ppl get hit',
		Function = function(callback)
			if callback and HitColorToggle and HitColorToggle.Enabled then
				HitColorToggle:Toggle()
			end
			refresh()
		end
	})
	HitColorToggle = HitVisuals:CreateToggle({
		Name = 'hit color',
		Tooltip = 'change the color of the hit flash',
		Function = function(callback)
			if callback and NoColorToggle.Enabled then
				NoColorToggle:Toggle()
			end
			refresh()
		end
	})
	Color = HitVisuals:CreateColorSlider({
		Name = 'color',
		DefaultOpacity = 0.6
	})
	Color.Object.Visible = false
	NoColorToggle:Toggle()
end)
run(function()
	local HitFix

    HitFix = vape.Categories.Legit:CreateModule({
        Name = 'HitFix',
        Function = function(callback)
            local func = bedwars.SwordController.swingSwordAtMouse
            if not func then return end
            local foundIndex = nil
            pcall(function()
                for i = 1, 50 do
                    local constant = debug.getconstant(func, i)
                    if constant == 'Raycast' or constant == 'raycast' then
                        foundIndex = i
                        break
                    end
                end
            end)
            
            if foundIndex then
                pcall(function()
                    debug.setconstant(func, foundIndex, callback and 'raycast' or 'Raycast')
                end)
            end
            
            pcall(function()
                debug.setupvalue(func, 4, callback and bedwars.QueryUtil or workspace)
            end)
        end,
    })
end)

run(function()
	local DamageIndicator
	local FontOption
	local Color
	local Size
	local Anchor
	local Stroke

	local fn = bedwars.DamageIndicator

	local suc, tab = pcall(function()
		return debug.getupvalue(fn, 2)
	end)
	tab = suc and tab or {}

	local fontIndices = {}
	local strokeIndex
	do
		local ok, consts = pcall(debug.getconstants, fn)
		if ok and consts then
			for i, v in consts do
				if typeof(v) == 'EnumItem' and v.EnumType == Enum.Font then
					table.insert(fontIndices, i)
				elseif v == 'Thickness' or v == 'Enabled' then
					strokeIndex = i
				end
			end
		end
	end
	if #fontIndices == 0 then fontIndices = {86} end
	if not strokeIndex then strokeIndex = 119 end

	local oldvalues = {}
	local oldfonts = {}

	local function applyFont(fontName)
		local font = Enum.Font[fontName]
		if not font then return end
		for _, i in fontIndices do
			pcall(debug.setconstant, fn, i, font)
		end
	end

	local function applyStroke(on)
		pcall(debug.setconstant, fn, strokeIndex, on and 'Thickness' or 'Enabled')
		tab.strokeThickness = on and 1 or false
	end
	
	DamageIndicator = vape.Categories.Legit:CreateModule({
		Name = 'DamageIndicator',
		Function = function(callback)
			if callback then
				oldvalues = table.clone(tab)
				oldfonts = {}
				for _, i in fontIndices do
					oldfonts[i] = debug.getconstant(fn, i)
				end
				applyFont(FontOption.Value)
				applyStroke(Stroke.Enabled)
				tab.textSize = Size.Value
				tab.blowUpSize = Size.Value
				tab.blowUpDuration = 0
				tab.baseColor = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
				tab.blowUpCompleteDuration = 0
				tab.anchoredDuration = Anchor.Value
			else
				for i, v in oldvalues do
					tab[i] = v
				end
				for i, v in oldfonts do
					pcall(debug.setconstant, fn, i, v)
				end
				pcall(debug.setconstant, fn, strokeIndex, 'Thickness')
			end
		end,
		Tooltip = 'customize the damage indicator'
	})
	local fontitems = {'GothamBlack'}
	for _, v in Enum.Font:GetEnumItems() do
		if v.Name ~= 'GothamBlack' then
			table.insert(fontitems, v.Name)
		end
	end
	FontOption = DamageIndicator:CreateDropdown({
		Name = 'Font',
		List = fontitems,
		Function = function(val)
			if DamageIndicator.Enabled then
				applyFont(val)
			end
		end
	})
	Color = DamageIndicator:CreateColorSlider({
		Name = 'Color',
		DefaultHue = 0,
		Function = function(hue, sat, val)
			if DamageIndicator.Enabled then
				tab.baseColor = Color3.fromHSV(hue, sat, val)
			end
		end
	})
	Size = DamageIndicator:CreateSlider({
		Name = 'Size',
		Min = 1,
		Max = 32,
		Default = 32,
		Function = function(val)
			if DamageIndicator.Enabled then
				tab.textSize = val
				tab.blowUpSize = val
			end
		end
	})
	Anchor = DamageIndicator:CreateSlider({
		Name = 'Anchor',
		Min = 0,
		Max = 1,
		Decimal = 10,
		Function = function(val)
			if DamageIndicator.Enabled then
				tab.anchoredDuration = val
			end
		end
	})
	Stroke = DamageIndicator:CreateToggle({
		Name = 'Stroke',
		Function = function(callback)
			if DamageIndicator.Enabled then
				applyStroke(callback)
			end
		end
	})
end)

run(function()
	local ContractKits
	local icons = {}

	local function clear()
		for label, icon in icons do
			icon:Destroy()
			icons[label] = nil
		end
	end

	local function getNameLabel(card)
		for _, section in card:GetChildren() do
			if section:IsA('GuiObject') and section.LayoutOrder == 1 then
				local nameLabel
				local teamLabel

				for _, child in section:GetChildren() do
					if child:IsA('TextLabel') then
						if child.LayoutOrder == 0 then
							nameLabel = child
						elseif child.LayoutOrder == 1 then
							teamLabel = child
						end
					end
				end

				if nameLabel then
					return section, nameLabel, teamLabel
				end
			end
		end
	end

	local function getSwordIcon(card, section)
		local best
		local bestDistance = math.huge

		for _, child in card:GetDescendants() do
			if child:IsA('ImageLabel') and child.Name ~= 'ContractKitIcon' and child.Visible then
				local size = child.AbsoluteSize
				if size.X >= 12 and size.X <= 40 and size.Y >= 12 and size.Y <= 40 then
					local dx = section.AbsolutePosition.X - child.AbsolutePosition.X
					if dx >= 0 and dx < bestDistance then
						bestDistance = dx
						best = child
					end
				end
			end
		end

		return best
	end

	local function update()
		local state = bedwars.Store and bedwars.Store:getState()
		local kitState = state and state.Kit
		if not kitState then return end

		local seen = {}
		local available = kitState.availableContracts or {}

		for _, header in lplr.PlayerGui:GetDescendants() do
			if not header:IsA('TextLabel') then continue end

			local active = header.Text == 'ACTIVE CONTRACT'
			local picking = header.Text:find('CONTRACTS <font', 1, true) == 1

			if not active and not picking then continue end

			local container = header.Parent
			if not container then continue end

			for _, card in container:GetChildren() do
				if not card:IsA('Frame') or card.LayoutOrder < 2 then
					continue
				end

				local contract = active and kitState.activeContract or available[card.LayoutOrder - 1]
				local target = contract and contract.target

				if typeof(target) ~= 'Instance' or not target:IsA('Player') then
					continue
				end

				local section, nameLabel, teamLabel = getNameLabel(card)
				if not nameLabel then continue end

				seen[nameLabel] = true

				local icon = icons[nameLabel]
				if not icon or not icon.Parent then
					icon = Instance.new('ImageLabel')
					icon.Name = 'ContractKitIcon'
					icon.Size = UDim2.fromOffset(24, 24)
					icon.AnchorPoint = Vector2.new(0.5, 0.5)
					icon.BackgroundTransparency = 1
					icon.BorderSizePixel = 0
					icon.ImageTransparency = 0.1
					icon.ScaleType = Enum.ScaleType.Fit
					icon.ZIndex = nameLabel.ZIndex + 3
					icon.Parent = card
					icons[nameLabel] = icon
				end

				local swordIcon = getSwordIcon(card, section)

				if swordIcon then
					local cardPos = card.AbsolutePosition
					local swordPos = swordIcon.AbsolutePosition
					local swordSize = swordIcon.AbsoluteSize
					local size = math.max(swordSize.X, swordSize.Y) + 4

					icon.Size = UDim2.fromOffset(size, size)
					icon.Position = UDim2.fromOffset(
						math.floor(swordPos.X - cardPos.X + swordSize.X / 2),
						math.floor(swordPos.Y - cardPos.Y + swordSize.Y / 2)
					)
				else
					local targetLabel = teamLabel or nameLabel
					local y = targetLabel.AbsolutePosition.Y - card.AbsolutePosition.Y
					y += targetLabel.AbsoluteSize.Y / 2

					icon.Size = UDim2.fromOffset(24, 24)
					icon.Position = UDim2.fromOffset(18, math.floor(y))
				end

				icon.Image = resolvePlayerKitImage(target)
				icon.Visible = true
			end
		end

		for label, icon in icons do
			if not seen[label] then
				icon:Destroy()
				icons[label] = nil
			end
		end
	end

	ContractKits = vape.Categories.Kits:CreateModule({
		Name = 'ContractKitRender',
		Function = function(enabled)
			local alive = newRun(ContractKits)

			if enabled then
				task.spawn(function()
					while alive() do
						update()
						task.wait(0.25)
					end
				end)
			else
				clear()
			end
		end,
		Tooltip = 'shows player kits in caitlyn contracts'
	})
end)

run(function()
    local Caitlyn
    local MethodDropdown
    local LowHealthSlider
    local ExecuteRangeSlider
    local HitRangeSlider
    local ProximityRangeSlider
    local connections = {}
    local Players = playersService
    local lplr = Players.LocalPlayer
    local currentTarget = nil
    local lastHitTime = 0
    local lastContractSelect = 0
    
    local function selectContract(targetPlayer)
        if not entitylib.isAlive then return false end
        if tick() - lastContractSelect < 0.1 then return false end
        
        local storeState = bedwars.Store:getState()
        local activeContract = storeState.Kit.activeContract
        local availableContracts = storeState.Kit.availableContracts or {}
        
        if activeContract then return false end
        if #availableContracts == 0 then return false end
        
        for _, contract in pairs(availableContracts) do
            if contract.target == targetPlayer then
                bedwars.Client:Get(remotes.BloodAssassinSelectContract):SendToServer({
                    contractId = contract.id
                })
                lastContractSelect = tick()
                return true
            end
        end
        return false
    end
    
    local function executeOnLowHealth()
        if not currentTarget or tick() - lastHitTime > 3 then
            currentTarget = nil
            return
        end
        
        if not currentTarget.Character then return end
        
        local humanoid = currentTarget.Character:FindFirstChild("Humanoid")
        local rootPart = currentTarget.Character:FindFirstChild("HumanoidRootPart")
        
        if humanoid and rootPart and lplr.Character and lplr.Character:FindFirstChild("HumanoidRootPart") then
            local health = humanoid.Health
            local distance = (lplr.Character.HumanoidRootPart.Position - rootPart.Position).Magnitude
            
            if health > 0 and health <= LowHealthSlider.Value and distance <= ExecuteRangeSlider.Value then
                selectContract(currentTarget)
            end
        end
    end
    
    local function contractOnHit()
        if not currentTarget or tick() - lastHitTime > 0.5 then
            currentTarget = nil
            return
        end
        
        if not currentTarget.Character then return end
        
        local rootPart = currentTarget.Character:FindFirstChild("HumanoidRootPart")
        
        if rootPart and lplr.Character and lplr.Character:FindFirstChild("HumanoidRootPart") then
            local distance = (lplr.Character.HumanoidRootPart.Position - rootPart.Position).Magnitude
            
            if distance <= HitRangeSlider.Value then
                selectContract(currentTarget)
            end
        end
    end
    
    local function proximityContract()
        if not entitylib.isAlive then return end
        
        local myRoot = lplr.Character and lplr.Character:FindFirstChild("HumanoidRootPart")
        if not myRoot then return end
        
        local closestPlayer = nil
        local closestDistance = ProximityRangeSlider.Value
        
        for _, player in pairs(Players:GetPlayers()) do
            if player ~= lplr and player.Character then
                local theirRoot = player.Character:FindFirstChild("HumanoidRootPart")
                local humanoid = player.Character:FindFirstChild("Humanoid")
                
                if theirRoot and humanoid and humanoid.Health > 0 then
                    local distance = (myRoot.Position - theirRoot.Position).Magnitude
                    
                    if distance < closestDistance then
                        closestDistance = distance
                        closestPlayer = player
                    end
                end
            end
        end
        
        if closestPlayer then
            selectContract(closestPlayer)
        end
    end
    
    Caitlyn = vape.Categories.Kits:CreateModule({
        Name = 'AutoCaitlyn',
        Function = function(callback)
            local aeroAlive = newRun(Caitlyn)
            if callback then
                local damageConnection = vapeEvents.EntityDamageEvent.Event:Connect(function(damageTable)
                    if not entitylib.isAlive then return end
                    
                    local attacker = playersService:GetPlayerFromCharacter(damageTable.fromEntity)
                    local victim = playersService:GetPlayerFromCharacter(damageTable.entityInstance)
                
                    if attacker == lplr and victim and victim ~= lplr then
                        currentTarget = victim
                        lastHitTime = tick()
                    end
                end)
                table.insert(connections, damageConnection)
                
                task.spawn(function()
                    repeat
                        if entitylib.isAlive then
                            local method = MethodDropdown.Value
                            
                            if method == "Execute on Low HP" then
                                executeOnLowHealth()
                            elseif method == "Contract on Hit" then
                                contractOnHit()
                            elseif method == "Proximity Select" then
                                proximityContract()
                            end
                        end
                        task.wait(0.1)
                    until not aeroAlive()
                end)
            else
                for _, conn in pairs(connections) do
                    if typeof(conn) == "RBXScriptConnection" then
                        conn:Disconnect()
                    end
                end
                table.clear(connections)
                
                currentTarget = nil
                lastHitTime = 0
            end
        end,
        Tooltip = 'auto contract selection for caitlyn'
    })
    
    MethodDropdown = Caitlyn:CreateDropdown({
        Name = 'Method',
        List = {"Execute on Low HP", "Contract on Hit", "Proximity Select"},
        Default = "Execute on Low HP",
        Tooltip = 'contract selection method',
        Function = function(value)
            LowHealthSlider.Object.Visible = (value == "Execute on Low HP")
            ExecuteRangeSlider.Object.Visible = (value == "Execute on Low HP")
            HitRangeSlider.Object.Visible = (value == "Contract on Hit")
            ProximityRangeSlider.Object.Visible = (value == "Proximity Select")
        end
    })
    
    LowHealthSlider = Caitlyn:CreateSlider({
        Name = 'Select HP',
        Min = 10,
        Max = 100,
        Default = 30,
        Tooltip = 'hp value to execute contract'
    })
    
    ExecuteRangeSlider = Caitlyn:CreateSlider({
        Name = 'Select Range',
        Min = 5,
        Max = 50,
        Default = 20,
        Suffix = ' studs',
        Tooltip = 'range to select contract'
    })
    
    HitRangeSlider = Caitlyn:CreateSlider({
        Name = 'Hit Range',
        Min = 10,
        Max = 200,
        Default = 100,
        Suffix = ' studs',
        Tooltip = 'max range to select a contract when hitting the player'
    })
    
    ProximityRangeSlider = Caitlyn:CreateSlider({
        Name = 'Proximity Range',
        Min = 10,
        Max = 200,
        Default = 50,
        Suffix = ' studs',
        Tooltip = 'range to auto select nearby players'
    })
    
    LowHealthSlider.Object.Visible = true
    ExecuteRangeSlider.Object.Visible = true
    HitRangeSlider.Object.Visible = false
    ProximityRangeSlider.Object.Visible = false
end)

run(function()
    local AutoMetal
    local CollectionToggle
    local LimitToItem
    local Animation
    local CollectionDelay
    local DelaySlider
    local RangeSlider
    local ESPToggle
    local ESPNotify
    local ESPBackground
    local ESPColor
    local HoldingCheck
    local DistanceCheck
    local DistanceLimit
    local Folder = Instance.new('Folder')
    Folder.Parent = vape.gui
    local Reference = {}
    local lastNotification = 0
    local notificationPending = false
    local spawnQueue = {}
    local notificationCooldown = 1
    local collectionActive = false
    local collectedMetals = {}
    local animationDebounce = {}

    local function isHoldingAutoMetal()
        if not store.hand or not store.hand.tool then return false end
        return store.hand.tool.Name == 'metal_detector'
    end

    local function sendNotification(count)
        notif("Metal ESP", string.format("%d metals spawned", count), 3)
    end

    local function processSpawnQueue()
        if #spawnQueue == 0 then return end
        local currentTime = tick()
        local remaining = notificationCooldown - (currentTime - lastNotification)
        if remaining <= 0 then
            sendNotification(#spawnQueue)
            lastNotification = currentTime
            spawnQueue = {}
            notificationPending = false
        elseif not notificationPending then
            notificationPending = true
            task.delay(remaining, function()
                if #spawnQueue > 0 then
                    sendNotification(#spawnQueue)
                    lastNotification = tick()
                    spawnQueue = {}
                end
                notificationPending = false
            end)
        end
    end

    local function getProperImage()
        return bedwars.getIcon({itemType = 'iron'}, true)
    end

    local function Added(v)
        if Reference[v] then return end
        local _bpUserId = v:GetAttribute('PlacedByUserId')
        if _bpUserId then
            local _bpOk, _bpOwner = pcall(function() return playersService:GetPlayerByUserId(_bpUserId) end)
        end
        
        local billboard = Instance.new('BillboardGui')
        billboard.Parent = Folder
        billboard.Name = 'hidden-metal'
        billboard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
        billboard.Size = UDim2.fromOffset(36, 36)
        billboard.AlwaysOnTop = true
        billboard.ClipsDescendants = false
        billboard.Adornee = v
        
        local blur = addBlur(billboard)
        blur.Visible = ESPBackground.Enabled
        
        local image = Instance.new('ImageLabel')
        image.Size = UDim2.fromOffset(36, 36)
        image.Position = UDim2.fromScale(0.5, 0.5)
        image.AnchorPoint = Vector2.new(0.5, 0.5)
        image.BackgroundColor3 = Color3.fromHSV(ESPColor.Hue, ESPColor.Sat, ESPColor.Value)
        image.BackgroundTransparency = 1 - (ESPBackground.Enabled and ESPColor.Opacity or 0)
        image.BorderSizePixel = 0
        image.Image = getProperImage()
        image.Parent = billboard
        
        local uicorner = Instance.new('UICorner')
        uicorner.CornerRadius = UDim.new(0, 4)
        uicorner.Parent = image
        
        Reference[v] = billboard
        
        if ESPNotify.Enabled then
            table.insert(spawnQueue, {item = 'metal', time = tick()})
            processSpawnQueue()
        end
    end

    local function Removed(v)
        if Reference[v] then
            Reference[v]:Destroy()
            Reference[v] = nil
        end
    end

    local function setupESP()
        for _, v in collectionService:GetTagged('hidden-metal') do
            if v:IsA("Model") and v.PrimaryPart then
                Added(v.PrimaryPart)
            end
        end

        AutoMetal:Clean(collectionService:GetInstanceAddedSignal('hidden-metal'):Connect(function(v)
            if v:IsA("Model") and v.PrimaryPart then
                Added(v.PrimaryPart)
            end
        end))

        AutoMetal:Clean(collectionService:GetInstanceRemovedSignal('hidden-metal'):Connect(function(v)
            if v.PrimaryPart then
                Removed(v.PrimaryPart)
            end
        end))

        local _mdLastUpdate = 0
        AutoMetal:Clean(runService.RenderStepped:Connect(function()
            if not ESPToggle.Enabled then return end
            local _now = tick()
            if _now - _mdLastUpdate < 0.1 then return end
            _mdLastUpdate = _now
            
            for v, billboard in pairs(Reference) do
                if not v or not v.Parent then
                    Removed(v)
                    continue
                end

                local shouldShow = true

                if HoldingCheck.Enabled and not isHoldingAutoMetal() then
                    shouldShow = false
                end

                if shouldShow and DistanceCheck.Enabled and entitylib.isAlive then
                    local distance = (entitylib.character.RootPart.Position - v.Position).Magnitude
                    if distance < DistanceLimit.ValueMin or distance > DistanceLimit.ValueMax then
                        shouldShow = false
                    end
                end

                billboard.Enabled = shouldShow
            end
        end))
    end

    local function collectMetal(metalModel)
        local metalId = metalModel:GetAttribute('Id')
        if not metalId then return false end
        if collectedMetals[metalId] then return false end

        collectedMetals[metalId] = true

        local success = pcall(function()
            bedwars.Client:Get(remotes.CollectCollectableEntity).instance:FireServer({ id = metalId })
        end)

        if Animation.Enabled then
            local currentTick = tick()
            if not animationDebounce[metalId] or (currentTick - animationDebounce[metalId]) >= 0.5 then
                animationDebounce[metalId] = currentTick
                pcall(function()
                    bedwars.GameAnimationUtil:playAnimation(lplr, bedwars.AnimationType.SHOVEL_DIG)
                    bedwars.SoundManager:playSound(bedwars.SoundList.SNAP_TRAP_CONSUME_MARK)
                end)
            end
        end

        task.delay(2, function()
            collectedMetals[metalId] = nil
            animationDebounce[metalId] = nil
        end)
        
        return success
    end

    local function startAutoCollect()
        if collectionActive then return end
        collectionActive = true
        
        task.spawn(function()
            while AutoMetal.Enabled and CollectionToggle.Enabled and collectionActive do
                if not entitylib.isAlive then 
                    task.wait(0.5)
                    continue 
                end
                
                if LimitToItem.Enabled and not isHoldingAutoMetal() then 
                    task.wait(0.5)
                    continue 
                end
                
                local localPosition = entitylib.character.RootPart.Position
                local range = RangeSlider.Value
                local collectedThisCycle = false
								
				for _, v in collectionService:GetTagged('hidden-metal') do
					if not AutoMetal.Enabled or not CollectionToggle.Enabled or not collectionActive then 
						break 
					end
					
					if v:IsA("Model") and v.PrimaryPart then
						local distance = (localPosition - v.PrimaryPart.Position).Magnitude
						
						if distance <= range then
							if CollectionDelay.Enabled and DelaySlider.Value > 0 then
								task.wait(DelaySlider.Value)
							end
							if collectMetal(v) then
								collectedThisCycle = true
								if Animation.Enabled then
									task.wait(0.15)
								end
							end
						end
					end
				end
                
                task.wait(collectedThisCycle and (Animation.Enabled and 0.3 or 0.05) or 0.5)
            end
            
            collectionActive = false
        end)
    end

    local function stopAutoCollect()
        collectionActive = false
        table.clear(collectedMetals)
        table.clear(animationDebounce)
    end

    AutoMetal = vape.Categories.Kits:CreateModule({
        Name = 'AutoMetal',
        Function = function(callback)
            if callback then
                if ESPToggle.Enabled then 
                    setupESP() 
                end
                if CollectionToggle.Enabled then
                    startAutoCollect()
                end
            else
                stopAutoCollect()
                Folder:ClearAllChildren()
                table.clear(Reference)
                spawnQueue = {}
                lastNotification = 0
                notificationPending = false
            end
        end,
        Tooltip = 'automatically collects metal loot and esp'
    })
    
    CollectionToggle = AutoMetal:CreateToggle({
        Name = 'Auto Collect',
        Default = true,
        Function = function(callback)
            if LimitToItem and LimitToItem.Object then LimitToItem.Object.Visible = callback end
            if Animation and Animation.Object then Animation.Object.Visible = callback end
            if CollectionDelay and CollectionDelay.Object then CollectionDelay.Object.Visible = callback end
            if RangeSlider and RangeSlider.Object then RangeSlider.Object.Visible = callback end
            if DelaySlider and DelaySlider.Object then
                DelaySlider.Object.Visible = callback and CollectionDelay and CollectionDelay.Enabled
            end
            
            if AutoMetal.Enabled then
                if callback then
                    startAutoCollect()
                else
                    stopAutoCollect()
                end
            end
        end
    })
    
    LimitToItem = AutoMetal:CreateToggle({
        Name = 'Limit to Items',
        Default = true,
    })
    
    Animation = AutoMetal:CreateToggle({
        Name = 'Animation',
        Default = true,
    })
    
    CollectionDelay = AutoMetal:CreateToggle({
        Name = 'Collection Delay',
        Default = false,
        Function = function(callback)
            if DelaySlider and DelaySlider.Object then
                DelaySlider.Object.Visible = callback
            end
        end
    })
    
    DelaySlider = AutoMetal:CreateSlider({
        Name = 'Delay',
        Min = 0,
        Max = 2,
        Default = 0.5,
        Decimal = 10,
        Suffix = 's',
        Visible = false,
    })
    
    RangeSlider = AutoMetal:CreateSlider({
        Name = 'Range',
        Min = 1, 
        Max = 10,
        Default = 10,
        Decimal = 1,
        Suffix = ' studs',
    })
    
    ESPToggle = AutoMetal:CreateToggle({
        Name = 'Metal ESP',
        Default = false,
        Function = function(callback)
            if ESPNotify and ESPNotify.Object then ESPNotify.Object.Visible = callback end
            if ESPBackground and ESPBackground.Object then ESPBackground.Object.Visible = callback end
            if ESPColor and ESPColor.Object then ESPColor.Object.Visible = callback end
            if HoldingCheck and HoldingCheck.Object then HoldingCheck.Object.Visible = callback end
            if DistanceCheck and DistanceCheck.Object then DistanceCheck.Object.Visible = callback end
            if DistanceLimit and DistanceLimit.Object then
                DistanceLimit.Object.Visible = (callback and DistanceCheck.Enabled)
            end

            if not callback then
                if ESPColor and ESPColor.Object then
                    ESPColor.Object.Visible = false
                end
                if DistanceLimit and DistanceLimit.Object then
                    DistanceLimit.Object.Visible = false
                end
            else
                if ESPBackground and ESPBackground.Enabled then
                    if ESPColor and ESPColor.Object then
                        ESPColor.Object.Visible = true
                    end
                end
                if DistanceCheck and DistanceCheck.Enabled then
                    if DistanceLimit and DistanceLimit.Object then
                        DistanceLimit.Object.Visible = true
                    end
                end
            end
            
            if AutoMetal.Enabled then
                if callback then setupESP() else
                    Folder:ClearAllChildren()
                    table.clear(Reference)
                end
            end
        end
    })
    
    ESPNotify = AutoMetal:CreateToggle({
        Name = 'Notify',
        Default = false,
    })
    
    ESPBackground = AutoMetal:CreateToggle({
        Name = 'Background',
        Default = true,
        Function = function(callback)
            if ESPColor and ESPColor.Object then ESPColor.Object.Visible = callback end
            for _, v in Reference do
                if v and v:FindFirstChild("ImageLabel") then
                    local blur = v:FindFirstChild("Blur")
                    if blur then blur.Visible = callback end
                    v.ImageLabel.BackgroundTransparency = 1 - (callback and ESPColor.Opacity or 0)
                end
            end
        end
    })
    
    ESPColor = AutoMetal:CreateColorSlider({
        Name = 'Background Color',
        DefaultValue = 0,
        DefaultOpacity = 0.5,
        Function = function(hue, sat, val, opacity)
            for _, v in Reference do
                if v and v:FindFirstChild("ImageLabel") then
                    v.ImageLabel.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
                    v.ImageLabel.BackgroundTransparency = 1 - opacity
                end
            end
        end,
        Darker = true
    })
    
    HoldingCheck = AutoMetal:CreateToggle({
        Name = 'Holding Detector',
        Default = false,
    })
    
    DistanceCheck = AutoMetal:CreateToggle({
        Name = 'Distance Check',
        Default = false,
        Function = function(callback)
            if DistanceLimit and DistanceLimit.Object then
                DistanceLimit.Object.Visible = callback
            end
        end
    })
    
    DistanceLimit = AutoMetal:CreateTwoSlider({
        Name = 'Metal Distance',
        Min = 0,
        Max = 256,
        DefaultMin = 0,
        DefaultMax = 64,
        Darker = true,
    })

    task.defer(function()
        if DelaySlider and DelaySlider.Object then
            DelaySlider.Object.Visible = CollectionDelay.Enabled  
        end
        local espOn = ESPToggle and ESPToggle.Enabled
        if ESPNotify and ESPNotify.Object then ESPNotify.Object.Visible = espOn end
        if ESPBackground and ESPBackground.Object then ESPBackground.Object.Visible = espOn end
        if ESPColor and ESPColor.Object then ESPColor.Object.Visible = (espOn and ESPBackground.Enabled) end
        if HoldingCheck and HoldingCheck.Object then HoldingCheck.Object.Visible = espOn end
        if DistanceCheck and DistanceCheck.Object then DistanceCheck.Object.Visible = espOn end
        if DistanceLimit and DistanceLimit.Object then DistanceLimit.Object.Visible = (espOn and DistanceCheck.Enabled) end
    end)
end)

run(function()
	local InfStamina
	local dismountRemote
	task.spawn(function()
		local net = getNetManaged(true)
		dismountRemote = net:WaitForChild('CatWallClimbDismount')
	end)

	InfStamina = vape.Categories.Kits:CreateModule({
		Name = 'InfYamini',
		Function = function(callback)
			local aeroAlive = newRun(InfStamina)
			if callback then
				cleanThread(InfStamina, task.spawn(function()
					repeat
						if entitylib.isAlive and dismountRemote and table.find(getLocalKits(), 'cat') then
							pcall(function()
								dismountRemote:FireServer({direction = vector.create(-0, -0, -1)})
							end)
						end
						task.wait(0.25)
					until not aeroAlive()
				end))
			end
		end,
		Tooltip = 'infinite stamina with yamini kit'
	})
end)

run(function()
	local KitSpy
	local BeehiveToggle, BeehiveBackground, BeehiveColor, BeehiveIgnoreTeammates
	local LuciaToggle, LuciaIgnoreTeammates, LuciaDisplayName
	local FishermanToggle, FishermanIgnoreTeammates
	local BountyHunterToggle, BountyTargetToggle, BountyLootToggle, BountyIgnoreTeammates
	local TaliyahToggle, TaliyahIgnoreTeammates
	local CropsToggle, CropsIgnoreTeammates
	local SantaToggle, SantaIgnoreTeammates
	local ESP, ESPScale, Compact, Position
	local espFolder = Instance.new('Folder')
	espFolder.Name = 'KitSpyESP'
	espFolder.Parent = vape.gui
	local hiveConnections = {}
	local pinataConnections = {}
	local fishConnections = {}
	local bountyConnections = {}
	local cropConnections = {}
	local chickenConnections = {}
	local chimneyConnections = {}
	local pinatas = {}
	local bounties = {}
	local hives = {}
	local hiveSeq = 0
	local crops = {}
	local chickens = {}
	local chimneys = {}
	local partKeys = setmetatable({}, {__mode = 'k'})
	local pending = {}
	local ownerTeams = {}
	local iconCache = {}
	local stageTimeCache = {}
	local stageObs = {}
	local convOf = {}
	local convLocked = {}
	local panelRefs = {}
	local hiveScan, pinataScan, cropScan, chickenScan
	local fishGeneration, bountyGeneration, loopGeneration = 0, 0, 0
	local panelSignature = ''
	local appliedPlacement = ''
	local ripeTag = 'HarvestableCrop'
	local teamColors = getgenv().aeroTeamColors
	local ripeColor = Color3.fromRGB(95, 255, 125)
	local growingColor = Color3.fromRGB(255, 205, 70)
	local guessColor = Color3.fromRGB(190, 190, 190)
	local textColor = Color3.new(1, 1, 1)
	local levelColor = Color3.fromRGB(255, 214, 10)
	local outlineColor = Color3.fromRGB(255, 60, 60)

	local names = {
		beehive = true,
		beekeeper_chroma_beehive = true,
		beekeeper_meadow_beehive = true
	}
	local fishNames = {
		fish_iron = 'Iron Fish',
		fish_diamond = 'Diamond Fish',
		fish_emerald = 'Emerald Fish',
		fish_special = 'Special Fish',
		fish_gold = 'Gold Fish'
	}

	local function bind(group, signal, callback)
		local connection = signal:Connect(callback)
		table.insert(group, connection)
		return connection
	end

	local function disconnect(group)
		for _, connection in group do
			connection:Disconnect()
		end
		table.clear(group)
	end

	local function displayName(player)
		if not player then return 'Unknown' end
		return LuciaDisplayName and LuciaDisplayName.Enabled and player.DisplayName or player.Name
	end

	local function teamName(player)
		return player and player.Team and player.Team.Name or 'Unknown'
	end

	local function ownerId(object)
		if not object then return nil end

		local id = object:GetAttribute('PlacedByUserId') or object:GetAttribute('PlacerId')

		if id == nil and object:IsA('Model') and object.PrimaryPart then
			id = object.PrimaryPart:GetAttribute('PlacedByUserId') or object.PrimaryPart:GetAttribute('PlacerId')
		end

		if id == nil and object.Parent and object.Parent:IsA('Model') then
			id = object.Parent:GetAttribute('PlacedByUserId') or object.Parent:GetAttribute('PlacerId')
		end

		return tonumber(id)
	end


	local function candy(pinata)
		return tonumber(pinata:GetAttribute('Coin')) or 0
	end

	local function pinataOwner(pinata)
		local id = ownerId(pinata) or ownerId(pinata.Parent)
		return id and playersService:GetPlayerByUserId(id) or nil
	end

	local function ignorePinata(pinata)
		if not LuciaIgnoreTeammates.Enabled then return false end

		local id = ownerId(pinata) or ownerId(pinata.Parent)
		local owner = id and playersService:GetPlayerByUserId(id)

		return id == lplr.UserId or owner ~= nil and owner.Team == lplr.Team
	end

	local function addPinata(object)
		if not object:IsA('BasePart') or object.Name ~= 'pinata' or pinatas[object] then return end
		if ignorePinata(object) then return end

		pinatas[object] = {
			amount = candy(object),
			placed = tick(),
			owner = pinataOwner(object)
		}
	end

	local function stopLucia()
		if pinataScan then
			pinataScan.cancelled = true
			pinataScan = nil
		end

		disconnect(pinataConnections)
		table.clear(pinatas)
	end

	local function startLucia()
		stopLucia()

		pinataScan = scanDescendants(workspace, addPinata)

		bind(pinataConnections, workspace.DescendantAdded, function(object)
			if object:IsA('BasePart') and object.Name == 'pinata' then
				task.delay(0.2, function()
					if KitSpy.Enabled and LuciaToggle.Enabled and object.Parent then
						addPinata(object)
					end
				end)
			end
		end)

		local ok, remote = pcall(function()
			return bedwars.Client:Get('PiggyBankPop')
		end)

		if ok and remote then
			local connected, event = pcall(function()
				return remote:Connect(function(data)
					if not KitSpy.Enabled or not LuciaToggle.Enabled then return end

					local player = data.awardedPlayer

					if not player or LuciaIgnoreTeammates.Enabled and (player == lplr or player.Team == lplr.Team) then
						return
					end

					local success, rewards = pcall(function()
						local util = require(
							replicatedStorage.TS.games.bedwars.kit.kits['piggy-bank']['piggy-bank-util']
						).PiggyBankUtil

						return util:getRewardsFromCoins(data.coins)
					end)

					if not success or type(rewards) ~= 'table' then return end

					local amounts = {iron = 0, diamond = 0, emerald = 0}

					for _, reward in rewards do
						if amounts[reward.itemType] then
							amounts[reward.itemType] += reward.amount or 0
						end
					end

					notif('KitSpy', string.format(
						'%s (%s) opened their pinata: %d iron, %d diamond, %d emerald',
						displayName(player),
						teamName(player),
						amounts.iron,
						amounts.diamond,
						amounts.emerald
					), 8)

					for part, entry in pinatas do
						if entry.owner == player then
							pinatas[part] = nil
						end
					end
				end)
			end)

			if connected and event then
				table.insert(pinataConnections, event)
			end
		end

		local elapsed = 0

		bind(pinataConnections, runService.Heartbeat, function(dt)
			elapsed += dt
			if elapsed < 0.1 then return end
			elapsed = 0

			for part, entry in pinatas do
				if not part.Parent then
					if entry.owner and tick() - entry.placed > 2 then
						notif('KitSpy', displayName(entry.owner) .. ' (' .. teamName(entry.owner) .. ') broke their pinata', 5)
					end

					pinatas[part] = nil
				else
					if not entry.owner then
						entry.owner = pinataOwner(part)
					end

					if ignorePinata(part) then
						pinatas[part] = nil
						continue
					end

					local amount = candy(part)

					if amount > entry.amount and entry.owner then
						notif('KitSpy', string.format(
							'%s deposited %d candy (now %d)',
							displayName(entry.owner),
							amount - entry.amount,
							amount
						), 5)
					end

					entry.amount = amount
				end
			end
		end)
	end

	local function stopFisherman()
		fishGeneration += 1
		disconnect(fishConnections)
	end

	local function startFisherman()
		stopFisherman()
		local generation = fishGeneration

		bedwars.Client:WaitFor(remotes.FishCaught):andThen(function(remote)
			if generation ~= fishGeneration or not KitSpy.Enabled or not FishermanToggle.Enabled then return end

			bind(fishConnections, remote, function(data)
				if not KitSpy.Enabled or not FishermanToggle.Enabled then return end

				local player = data.catchingPlayer
				if not player then return end

				if FishermanIgnoreTeammates.Enabled and player.Team == lplr.Team then
					return
				end

				local fish = fishNames[tostring(data.dropData and data.dropData.fishModel)] or 'Unknown Fish'
				local totals, order = {}, {}

				for _, item in data.dropData and data.dropData.drops or {} do
					local name = tostring(item.itemType or 'unknown')

					if totals[name] == nil then
						totals[name] = 0
						table.insert(order, name)
					end

					totals[name] += tonumber(item.amount) or 0
				end

				local items = {}

				for _, name in order do
					table.insert(items, name .. ' x' .. math.ceil(totals[name] * 1.4))
				end

				notif('KitSpy', displayName(player) .. ' caught ' .. fish .. (
					#items > 0 and ' | Loot: ' .. table.concat(items, ', ') or ''
				), 8)
			end)
		end)
	end

	local function isTeammate(player)
		if player == lplr then return true end
		local mine = lplr:GetAttribute('Team')
		local theirs = player:GetAttribute('Team')
		if mine ~= nil and theirs ~= nil then
			return tostring(mine) == tostring(theirs)
		end
		return player.Team ~= nil and player.Team == lplr.Team
	end

	local function stopBounty()
		bountyGeneration += 1
		disconnect(bountyConnections)
		table.clear(bounties)
	end

	local function startBounty()
		stopBounty()
		local generation = bountyGeneration

		bedwars.Client:WaitFor(remotes.BountyHunterTargetChanged):andThen(function(remote)
			if generation ~= bountyGeneration or not KitSpy.Enabled or not BountyHunterToggle.Enabled then return end

			bind(bountyConnections, remote, function(data)
				if not KitSpy.Enabled or not BountyHunterToggle.Enabled then return end

				local hunter = data.hunter
				if not hunter then return end
				if BountyIgnoreTeammates.Enabled and isTeammate(hunter) then return end

				bounties[hunter] = {
					target = data.newTargetUserId,
					reward = data.reward
				}

				if not BountyTargetToggle.Enabled then return end

				local target = data.newTargetUserId and playersService:GetPlayerByUserId(data.newTargetUserId)

				notif('KitSpy', displayName(hunter) .. (
					target and ' is hunting ' .. displayName(target) or ' lost their target'
				), 8)
			end)
		end)

		bind(bountyConnections, vapeEvents.EntityDeathEvent.Event, function(data)
			if not KitSpy.Enabled or not BountyHunterToggle.Enabled or not BountyLootToggle.Enabled then return end

			local killer = playersService:GetPlayerFromCharacter(data.fromEntity)
			local victim = playersService:GetPlayerFromCharacter(data.entityInstance)
			local record = killer and bounties[killer]

			if not record or not victim or record.target ~= victim.UserId then return end

			local reward = record.reward or {}

			notif('KitSpy', string.format(
				'%s bounty killed %s | Loot: iron x%d, emerald x%d',
				displayName(killer),
				displayName(victim),
				reward.iron or 0,
				reward.emerald or 0
			), 8)

			bounties[killer] = nil
		end)
	end


	local kinds = {
		beehive = {order = 1, name = 'hive', icons = {'beehive'}},
		chicken_egg_block = {order = 3, name = 'egg', icons = {'chicken_egg', 'collected_egg'}, stages = {13.75, 13.75, 13.75, 13.75}, learn = true},
		chicken = {order = 4, name = 'chicken', icons = {'chicken_deploy'}},
		carrot = {order = 5, name = 'carrot', icons = {'carrot_seeds', 'carrot'}, stages = {35, 40, 45}},
		melon = {order = 6, name = 'watermelon', icons = {'melon_seeds', 'melon'}, stages = {40, 50, 50}},
		pumpkin = {order = 7, name = 'pumpkin', icons = {'pumpkin_seeds', 'pumpkin'}, stages = {15, 15, 15}},
		green_present = {order = 8, name = 'green present', icons = {'green_present'}},
		red_present = {order = 9, name = 'red present', icons = {'red_present'}},
		silver_present = {order = 10, name = 'silver present', icons = {'silver_present'}}
	}
	local santaKinds = {green_present = true, red_present = true, silver_present = true}
	local tierNames = {[0] = 'leather', [1] = 'iron', [2] = 'diamond', [3] = 'emerald', [4] = 'void'}
	local placements = {
		['Top Left'] = {Vector2.new(0, 0), 0, 8, 0, 8},
		['Top Center'] = {Vector2.new(0.5, 0), 0.5, 0, 0, 8},
		['Top Right'] = {Vector2.new(1, 0), 1, -8, 0, 8},
		['Left'] = {Vector2.new(0, 0.5), 0, 8, 0.5, 0},
		['Right'] = {Vector2.new(1, 0.5), 1, -8, 0.5, 0},
		['Bottom Left'] = {Vector2.new(0, 1), 0, 8, 1, -8},
		['Bottom Center'] = {Vector2.new(0.5, 1), 0.5, 0, 1, -8},
		['Bottom Right'] = {Vector2.new(1, 1), 1, -8, 1, -8}
	}
	local chipWidth, chipGap, chipHeight, perRow = 62, 4, 34, 3

	local function make(class, props, parent)
		local object = Instance.new(class)
		for key, value in props do
			object[key] = value
		end
		object.Parent = parent
		return object
	end

	local compactUI = make('ScreenGui', {
		Name = 'KitSpyCompactUI',
		Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 10,
		ResetOnSpawn = false
	}, vape.gui)

	local mainFrame = make('Frame', {
		Name = 'MainFrame',
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = Color3.fromRGB(20, 20, 20),
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0
	}, compactUI)
	make('UICorner', {CornerRadius = UDim.new(0, 8)}, mainFrame)
	local scaler = make('UIScale', {Scale = 1}, mainFrame)
	make('UIPadding', {
		PaddingLeft = UDim.new(0, 5),
		PaddingRight = UDim.new(0, 5),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4)
	}, mainFrame)
	make('UIListLayout', {
		Padding = UDim.new(0, 5),
		SortOrder = Enum.SortOrder.LayoutOrder
	}, mainFrame)

	local function rich(color)
		return string.format('rgb(%d,%d,%d)', math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
	end

	local function clock(seconds)
		seconds = math.max(0, math.ceil(seconds))
		return string.format('%d:%02d', math.floor(seconds / 60), seconds % 60)
	end

	local function S(value)
		local scale = ESPScale and ESPScale.Value or 1
		return math.max(1, math.floor(value * scale + 0.5))
	end

	local function ownerTeam(owner)
		if not owner then return nil end
		local player = playersService:GetPlayerByUserId(owner)
		local team = player and player:GetAttribute('Team')
		if team ~= nil then
			ownerTeams[owner] = tonumber(team) or team
		end
		return ownerTeams[owner]
	end

	local function isMine(team, owner)
		if owner == lplr.UserId then return true end
		local mine = lplr:GetAttribute('Team')
		return mine ~= nil and team ~= nil and tostring(mine) == tostring(team)
	end

	local function colorOfTeam(team)
		local entry = team ~= nil and teamColors[tonumber(team)]
		return entry and entry.color or Color3.fromRGB(200, 200, 200)
	end

	local function nameOfTeam(team)
		local entry = team ~= nil and teamColors[tonumber(team)]
		return entry and entry.name or 'unknown'
	end

	local function nameOfOwner(owner)
		local player = owner and playersService:GetPlayerByUserId(owner)
		if not player then return owner and 'player' or 'unknown' end
		return displayName(player)
	end

	local function iconOf(kind)
		local cached = iconCache[kind]
		if cached then return cached end
		for _, name in kinds[kind].icons do
			local ok, icon = pcall(bedwars.getIcon, {itemType = name}, true)
			if ok and type(icon) == 'string' and icon ~= '' then
				iconCache[kind] = icon
				return icon
			end
		end
		return ''
	end

	local function partOf(object)
		if not object then return nil end
		if object:IsA('BasePart') then return object end
		if object:IsA('Model') then
			return object.PrimaryPart or object:FindFirstChildWhichIsA('BasePart', true)
		end
		return object:FindFirstChildWhichIsA('BasePart', true)
	end

	local function stageTimes(kind)
		local cached = stageTimeCache[kind]
		if cached == nil then
			local list
			if vape.ThreadFix then setthreadidentity(8) end
			local ok, config = pcall(function()
				return require(replicatedStorage.TS.crop['crop-meta']).getCropConfig(kind)
			end)
			if ok and type(config) == 'table' and type(config.stages) == 'table' then
				list = {}
				for _, stage in config.stages do
					list[#list + 1] = tonumber(stage.time) or 0
				end
			end
			if not list or #list == 0 or (list[1] or 0) <= 0 then
				list = table.clone(kinds[kind].stages)
			end
			stageTimeCache[kind] = list
			cached = list
		end
		local obs = stageObs[kind]
		if obs and obs.list then return obs.list end
		return cached
	end

	local function learnStage(kind, seconds)
		if not kinds[kind].learn or seconds < 8 or seconds > 20 then return end
		local obs = stageObs[kind]
		if not obs then
			obs = {sum = 0, n = 0}
			stageObs[kind] = obs
		end
		obs.sum += seconds
		obs.n += 1
		local each = obs.sum / obs.n
		local list = {}
		for i = 1, #stageTimes(kind) do list[i] = each end
		obs.list = list
	end

	local function stageOf(part)
		local best
		for _, child in part:GetChildren() do
			local n = tonumber(child.Name:match('^stage_(%d+)$'))
			if n and (not best or n > best) then best = n end
		end
		return best
	end

	local function trackStage(plot, now)
		local part = plot.part
		if not part or plot.ripe then return end
		local n = stageOf(part)
		if n == nil or n == plot.stage then return end
		local prev = plot.stage
		plot.stage = n
		if prev == nil then
			if plot.freshAt then
				if now - plot.freshAt < 2 then
					plot.stageAt = plot.freshAt
					if n == 1 and not convLocked[plot.type] then convOf[plot.type] = 'start' end
				else
					plot.stageAt = now
					if n == 1 then
						learnStage(plot.type, now - plot.freshAt)
						if not convLocked[plot.type] then convOf[plot.type] = 'end' end
					end
				end
			else
				plot.stageAt = nil
				plot.seenAt = plot.seenAt or now
			end
		else
			if plot.stageAt and n == prev + 1 then
				learnStage(plot.type, now - plot.stageAt)
			end
			plot.stageAt = now
		end
	end

	local function remaining(plot, now)
		if plot.ripe then return nil end
		local list = stageTimes(plot.type)
		local count = #list
		local n = plot.stage
		local stageAt = plot.stageAt
		if n == nil then
			if not plot.freshAt then return nil end
			n = 0
			stageAt = plot.freshAt
		end
		local first = (convOf[plot.type] or 'start') == 'start' and math.max(n, 1) or n + 1
		local left = 0
		for i = first + 1, count do
			left += list[i] or 0
		end
		local current = list[first] or 0
		if stageAt then
			left += math.max(current - (now - stageAt), 0)
			return left, true
		end
		left += math.max((current - (now - (plot.seenAt or now))) / 2, 0)
		return left, false
	end

	local function progress(plot, now)
		if plot.ripe then return 1 end
		local left = remaining(plot, now)
		if not left then return 0 end
		local total = 0
		for _, time in stageTimes(plot.type) do
			total += time
		end
		if total <= 0 then return 0 end
		return math.clamp(1 - left / total, 0, 0.98)
	end

	local function readyWord(kind)
		return kind == 'chicken_egg_block' and 'hatched' or 'ripe'
	end

	local function timerWord(kind, left)
		if not left then return '?' end
		if left <= 0 then return 'soon' end
		return clock(left)
	end

	local function destroyGui(record)
		if record.gui then
			record.gui:Destroy()
			record.gui = nil
			record.refs = nil
		end
	end

	local function kitOn(kind)
		if kind == 'chicken_egg_block' or kind == 'chicken' then
			return TaliyahToggle.Enabled
		end
		return CropsToggle.Enabled
	end

	local function ignoring(kind)
		if kind == 'chicken_egg_block' or kind == 'chicken' then
			return TaliyahIgnoreTeammates.Enabled
		end
		return CropsIgnoreTeammates.Enabled
	end

	local function visibleFor(kind, owner)
		if not kitOn(kind) then return false end
		if not ignoring(kind) then return true end
		return not isMine(ownerTeam(owner), owner)
	end

	local function hivePart(hive)
		if hive:IsA('BasePart') then return hive end

		if hive:IsA('Model') then
			return hive.PrimaryPart or hive:FindFirstChildWhichIsA('BasePart', true)
		end

		return nil
	end

	local function isHive(hive)
		if not hive:IsA('Model') and not hive:IsA('BasePart') then return false end
		return names[hive.Name:lower()] == true or collectionService:HasTag(hive, 'beehive')
	end

	local function hideHive(hive)
		if not BeehiveIgnoreTeammates.Enabled then return false end
		local owner = ownerId(hive)
		return isMine(ownerTeam(owner), owner)
	end

	local function canonicalHive(hive)
		local parent = hive.Parent

		if hive:IsA('BasePart') and parent and parent:IsA('Model') and names[parent.Name:lower()] then
			return parent
		end

		return hive
	end

	local function readHive(record)
		local hive = record.hive
		local part = hivePart(hive)
		if part then record.part = part end
		record.owner = ownerId(hive)
		local level = hive:GetAttribute('Level')
		if level == nil and part then
			level = part:GetAttribute('Level')
		end
		record.level = tonumber(level) or 0
	end

	local function removeHive(hive)
		local record = hives[hive]
		if not record then return end
		hives[hive] = nil
		destroyGui(record)
	end

	local function addHive(hive)
		hive = canonicalHive(hive)

		if not KitSpy.Enabled or not BeehiveToggle.Enabled then return end
		if hives[hive] or not hive:IsDescendantOf(workspace) or not isHive(hive) or hideHive(hive) then return end

		if not hivePart(hive) then
			task.delay(0.2, function()
				if KitSpy.Enabled and BeehiveToggle.Enabled and hive.Parent then
					addHive(hive)
				end
			end)
			return
		end

		hiveSeq += 1
		local record = {hive = hive, id = hiveSeq}
		readHive(record)
		hives[hive] = record
	end

	local function stopHives()
		if hiveScan then
			hiveScan.cancelled = true
			hiveScan = nil
		end

		disconnect(hiveConnections)

		for hive in hives do
			removeHive(hive)
		end
	end

	local function startHives()
		stopHives()

		local function check(object)
			if KitSpy.Enabled and BeehiveToggle.Enabled and isHive(object) then
				addHive(object)
			end
		end

		for _, object in collectionService:GetTagged('beehive') do
			check(object)
		end

		hiveScan = scanDescendants(workspace, check)

		bind(hiveConnections, collectionService:GetInstanceAddedSignal('beehive'), function(object)
			task.defer(check, object)
		end)

		bind(hiveConnections, collectionService:GetInstanceRemovedSignal('beehive'), function(object)
			if not object:IsDescendantOf(workspace) then
				removeHive(canonicalHive(object))
			end
		end)

		bind(hiveConnections, workspace.DescendantAdded, function(object)
			if names[object.Name:lower()] then
				task.defer(check, object)
			end
		end)

		bind(hiveConnections, workspace.DescendantRemoving, function(object)
			if hives[object] then
				removeHive(object)
			end
		end)
	end

	local function plotKey(part)
		local position = part.Position
		return string.format('%d,%d,%d', math.floor(position.X * 2 + 0.5), math.floor(position.Y * 2 + 0.5), math.floor(position.Z * 2 + 0.5))
	end

	local function dropPlot(key)
		local plot = crops[key]
		if plot then
			if plot.conn then
				plot.conn:Disconnect()
				plot.conn = nil
			end
			destroyGui(plot)
			crops[key] = nil
		end
	end

	local function ripen(plot, now)
		local list = stageTimes(plot.type)
		if plot.stageAt and plot.stage and plot.stage >= #list and plot.stage > 0 then
			local waited = now - plot.stageAt
			if waited < 1.5 then
				convOf[plot.type] = 'end'
			else
				convOf[plot.type] = 'start'
				learnStage(plot.type, waited)
			end
			convLocked[plot.type] = true
		end
		plot.ripe = true
	end

	local attach

	function attach(part, existing)
		if partKeys[part] or pending[part] then return end
		if not kinds[part.Name] or not kinds[part.Name].stages or not part:IsA('BasePart') then return end
		local owner = part:GetAttribute('PlacedByUserId')
		if type(owner) ~= 'number' then
			pending[part] = part:GetAttributeChangedSignal('PlacedByUserId'):Connect(function()
				if type(part:GetAttribute('PlacedByUserId')) == 'number' then
					local conn = pending[part]
					pending[part] = nil
					if conn then conn:Disconnect() end
					attach(part, existing)
				end
			end)
			return
		end

		local key = plotKey(part)
		local ripe = collectionService:HasTag(part, ripeTag)
		local now = os.clock()
		local plot = crops[key]

		if plot and plot.type == part.Name then
			plot.part = part
			plot.owner = owner
			if plot.goneAt and not plot.ripe then
				local back = stageOf(part)
				if back ~= plot.stage then
					plot.stage, plot.stageAt, plot.seenAt = back, nil, now
				end
			end
			plot.goneAt = nil
			if ripe and not plot.ripe then
				ripen(plot, now)
			elseif not ripe and plot.ripe then
				plot.ripe = false
				plot.stage, plot.stageAt, plot.seenAt = nil, nil, now
				plot.freshAt = now
			end
		else
			if plot then
				if plot.conn then
					plot.conn:Disconnect()
					plot.conn = nil
				end
				destroyGui(plot)
			end
			local fresh = not ripe and not existing
			if fresh and workspace.StreamingEnabled then
				local first = stageOf(part)
				fresh = first == nil or first <= 1
			end
			plot = {
				key = key,
				type = part.Name,
				owner = owner,
				part = part,
				ripe = ripe,
				freshAt = fresh and now or nil,
				seenAt = now
			}
			crops[key] = plot
		end
		if not plot.conn then
			plot.conn = part.ChildAdded:Connect(function()
				trackStage(plot, os.clock())
			end)
		end
		trackStage(plot, now)
		partKeys[part] = key
	end

	local function detach(part)
		local conn = pending[part]
		if conn then
			conn:Disconnect()
			pending[part] = nil
		end
		local key = partKeys[part]
		if key then
			partKeys[part] = nil
			local plot = crops[key]
			if plot and plot.part == part then
				plot.part = nil
				plot.goneAt = os.clock()
				if plot.conn then
					plot.conn:Disconnect()
					plot.conn = nil
				end
				destroyGui(plot)
			end
		end
	end

	local function stopCrops()
		if cropScan then
			cropScan.cancelled = true
			cropScan = nil
		end
		disconnect(cropConnections)
		for part, conn in pending do
			conn:Disconnect()
		end
		table.clear(pending)
		for key in crops do
			dropPlot(key)
		end
		table.clear(partKeys)
	end

	local function startCrops()
		stopCrops()

		for _, object in collectionService:GetTagged(ripeTag) do
			attach(object, true)
		end

		cropScan = scanDescendants(workspace, function(object)
			if kinds[object.Name] and kinds[object.Name].stages then
				attach(object, true)
			end
		end)

		bind(cropConnections, workspace.DescendantAdded, function(object)
			if kinds[object.Name] and kinds[object.Name].stages then
				attach(object, false)
			end
		end)

		bind(cropConnections, workspace.DescendantRemoving, function(object)
			if partKeys[object] or pending[object] then
				detach(object)
			end
		end)

		bind(cropConnections, collectionService:GetInstanceAddedSignal(ripeTag), function(object)
			local key = partKeys[object]
			local plot = key and crops[key]
			if plot and plot.part == object then
				if not plot.ripe then
					ripen(plot, os.clock())
				end
			else
				attach(object, true)
			end
		end)

		bind(cropConnections, collectionService:GetInstanceRemovedSignal(ripeTag), function(object)
			local key = partKeys[object]
			local plot = key and crops[key]
			if plot and plot.part == object and plot.ripe then
				plot.ripe = false
				plot.stage, plot.stageAt = nil, nil
				plot.seenAt = os.clock()
				plot.freshAt = os.clock()
			end
		end)
	end

	local function tierOf(object, part)
		local tier, level
		for _, holder in {object, part} do
			local ok, attrs = pcall(function()
				return holder:GetAttributes()
			end)
			if ok then
				for key, value in attrs do
					local lower = key:lower()
					if not tier and lower:find('tier', 1, true) then
						if type(value) == 'number' then
							tier = {rank = value, text = tierNames[value] or tostring(value)}
						else
							tier = {rank = -1, text = tostring(value):lower()}
						end
					elseif not level and lower:find('level', 1, true) and type(value) == 'number' then
						level = {rank = value, text = 'lv ' .. value}
					end
				end
			end
		end
		return tier or level
	end

	local function readChicken(record)
		local object = record.object
		local part = partOf(object)
		if part then record.part = part end
		local owner = tonumber(object:GetAttribute('PlacedByUserId'))
		record.owner = owner ~= 0 and owner or nil
		record.tier = tierOf(object, part or object)
	end

	local function removeChicken(object)
		local record = chickens[object]
		if not record then return end
		chickens[object] = nil
		destroyGui(record)
	end

	local function addChicken(object)
		if chickens[object] or object:GetAttribute('MonsterType') ~= 'chicken' then return end
		if not partOf(object) then
			task.delay(0.2, function()
				if KitSpy.Enabled and TaliyahToggle.Enabled and object.Parent then
					addChicken(object)
				end
			end)
			return
		end
		local record = {object = object}
		readChicken(record)
		chickens[object] = record
	end

	local function stopChickens()
		if chickenScan then
			chickenScan.cancelled = true
			chickenScan = nil
		end
		disconnect(chickenConnections)
		for object in chickens do
			removeChicken(object)
		end
	end

	local function startChickens()
		stopChickens()

		for _, object in collectionService:GetTagged('Monster') do
			addChicken(object)
		end

		bind(chickenConnections, collectionService:GetInstanceAddedSignal('Monster'), function(object)
			task.delay(0.2, function()
				if KitSpy.Enabled and TaliyahToggle.Enabled and object.Parent then
					addChicken(object)
				end
			end)
		end)

		bind(chickenConnections, collectionService:GetInstanceRemovedSignal('Monster'), removeChicken)
	end

	local function readChimney(record)
		local part = record.part
		local present = part:GetAttribute('ClaimPresent')
		record.present = santaKinds[present] and present or nil
		record.claimed = part:GetAttribute('IsClaimed') == true
		record.owner = tonumber(part:GetAttribute('ClaimPlayerId'))
		record.tier = tonumber(part:GetAttribute('EffectTier')) or 1
	end

	local function chimneyVisible(record)
		if not SantaToggle.Enabled or not record.claimed or not record.present then return false end
		if not SantaIgnoreTeammates.Enabled then return true end
		local team = ownerTeam(record.owner)
		if team == nil then
			team = record.part:GetAttribute('ClaimPlayerTeamId')
		end
		return not isMine(team, record.owner)
	end

	local function removeChimney(object)
		local record = chimneys[object]
		if not record then return end
		chimneys[object] = nil
		destroyGui(record)
	end

	local function addChimney(object)
		if chimneys[object] or not object:IsA('BasePart') then return end
		local record = {part = object}
		readChimney(record)
		chimneys[object] = record
	end

	local function stopChimneys()
		disconnect(chimneyConnections)
		for object in chimneys do
			removeChimney(object)
		end
	end

	local function startChimneys()
		stopChimneys()

		for _, object in collectionService:GetTagged('SantaChimney') do
			addChimney(object)
		end

		bind(chimneyConnections, collectionService:GetInstanceAddedSignal('SantaChimney'), addChimney)
		bind(chimneyConnections, collectionService:GetInstanceRemovedSignal('SantaChimney'), removeChimney)
	end

	local function buildChimneyGui(record)
		local gui = make('BillboardGui', {
			Name = 'KitSpy_chimney',
			Adornee = record.part,
			AlwaysOnTop = true,
			StudsOffsetWorldSpace = Vector3.new(0, 3, 0),
			Size = UDim2.fromOffset(S(70), S(50))
		}, espFolder)
		make('Highlight', {
			Adornee = record.part,
			DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
			FillTransparency = 1,
			OutlineColor = outlineColor,
			OutlineTransparency = 0
		}, gui)
		local frame = make('Frame', {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.fromOffset(S(30), S(30)),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0
		}, gui)
		make('UICorner', {CornerRadius = UDim.new(0, S(6))}, frame)
		make('ImageLabel', {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.82, 0.82),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			Image = iconOf(record.present)
		}, frame)
		local count = make('TextLabel', {
			Position = UDim2.new(0.5, S(18), 0, S(6)),
			Size = UDim2.fromOffset(S(24), S(18)),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = S(13),
			TextColor3 = textColor,
			TextStrokeTransparency = 0.4,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = ''
		}, gui)
		local level = make('TextLabel', {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, S(32)),
			Size = UDim2.new(1, 0, 0, S(14)),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = S(12),
			TextColor3 = levelColor,
			TextStrokeTransparency = 0.4,
			Text = ''
		}, gui)
		record.gui = gui
		record.refs = {count = count, level = level, countText = '', levelText = ''}
	end

	local function updateChimneyGui(record, owned)
		if not ESP.Enabled or not record.part or not chimneyVisible(record) then
			destroyGui(record)
			return
		end
		if not record.gui then
			buildChimneyGui(record)
		end
		local refs = record.refs
		local countText = 'x' .. tostring(owned[record.owner] or 1)
		local levelText = 'lvl ' .. tostring(record.tier)
		if refs.countText ~= countText then
			refs.countText = countText
			refs.count.Text = countText
		end
		if refs.levelText ~= levelText then
			refs.levelText = levelText
			refs.level.Text = levelText
		end
	end

	local function syncGrowth()
		if KitSpy.Enabled and (TaliyahToggle.Enabled or CropsToggle.Enabled) then
			if not cropScan and #cropConnections == 0 then startCrops() end
		else
			stopCrops()
		end

		if KitSpy.Enabled and TaliyahToggle.Enabled then
			if #chickenConnections == 0 then startChickens() end
		else
			stopChickens()
		end
	end

	local function hiveFill()
		local hue = BeehiveColor and BeehiveColor.Hue or 0
		local sat = BeehiveColor and BeehiveColor.Sat or 0
		local val = BeehiveColor and BeehiveColor.Value or 1
		local opacity = BeehiveColor and BeehiveColor.Opacity or 0.5
		local visible = BeehiveBackground and BeehiveBackground.Enabled
		return Color3.fromHSV(hue, sat, val), visible and 1 - opacity or 1
	end

	local function styleHives()
		local color, transparency = hiveFill()

		for _, record in hives do
			if record.refs then
				record.refs.frame.BackgroundColor3 = color
				record.refs.frame.BackgroundTransparency = transparency
			end
		end
	end

	local function buildHiveGui(record)
		local color, transparency = hiveFill()
		local gui = make('BillboardGui', {
			Name = 'beehive-spy',
			Size = UDim2.fromOffset(S(120), S(40)),
			StudsOffsetWorldSpace = Vector3.new(0, 4, 0),
			AlwaysOnTop = true,
			Adornee = record.part
		}, espFolder)
		local frame = make('Frame', {
			Size = UDim2.fromScale(1, 1),
			BorderSizePixel = 0,
			BackgroundColor3 = color,
			BackgroundTransparency = transparency
		}, gui)
		make('UICorner', {CornerRadius = UDim.new(0, S(6))}, frame)
		local owner = make('TextLabel', {
			Name = 'OwnerName',
			Position = UDim2.fromOffset(0, -S(17)),
			Size = UDim2.new(1, 0, 0, S(17)),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextColor3 = textColor,
			TextStrokeTransparency = 0.4,
			TextSize = S(12)
		}, gui)
		make('ImageLabel', {
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(S(22), S(22)),
			Position = UDim2.new(0, S(6), 0.5, -S(11)),
			Image = iconOf('beehive')
		}, frame)
		local level = make('TextLabel', {
			Name = 'Level',
			Size = UDim2.new(0, S(35), 1, 0),
			Position = UDim2.new(1, -S(38), 0, 0),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextColor3 = textColor,
			TextStrokeTransparency = 0.4,
			TextSize = S(16)
		}, frame)
		record.gui = gui
		record.refs = {frame = frame, owner = owner, level = level, ownerText = '', levelText = ''}
	end

	local function updateHiveGui(record)
		if not ESP.Enabled then
			destroyGui(record)
			return
		end
		if not record.gui then
			buildHiveGui(record)
		end
		if record.gui.Adornee ~= record.part then
			record.gui.Adornee = record.part
		end
		local refs = record.refs
		local ownerText = nameOfOwner(record.owner)
		local levelText = tostring(record.level)
		if refs.ownerText ~= ownerText then
			refs.ownerText = ownerText
			refs.owner.Text = ownerText
		end
		if refs.levelText ~= levelText then
			refs.levelText = levelText
			refs.level.Text = levelText
		end
	end

	local function buildCropGui(plot)
		local gui = make('BillboardGui', {
			Name = 'KitSpy_' .. plot.type,
			Adornee = plot.part,
			AlwaysOnTop = true,
			StudsOffsetWorldSpace = Vector3.new(0, 2.8, 0),
			Size = UDim2.fromOffset(S(64), S(56))
		}, espFolder)
		local frame = make('Frame', {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.fromOffset(S(34), S(34)),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0
		}, gui)
		make('UICorner', {CornerRadius = UDim.new(0, S(6))}, frame)
		local icon = make('ImageLabel', {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.82, 0.82),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			Image = iconOf(plot.type)
		}, frame)
		local track = make('Frame', {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, S(38)),
			Size = UDim2.fromOffset(S(34), S(3)),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0
		}, gui)
		make('UICorner', {CornerRadius = UDim.new(1, 0)}, track)
		local fill = make('Frame', {
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = growingColor,
			BorderSizePixel = 0
		}, track)
		make('UICorner', {CornerRadius = UDim.new(1, 0)}, fill)
		local label = make('TextLabel', {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, S(43)),
			Size = UDim2.new(1, 0, 0, S(13)),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = S(12),
			TextColor3 = growingColor,
			TextStrokeTransparency = 0.4,
			Text = ''
		}, gui)
		plot.gui = gui
		plot.refs = {icon = icon, fill = fill, label = label, text = '', ripe = nil}
	end

	local function updateCropGui(plot, now)
		if not ESP.Enabled or not plot.part or not visibleFor(plot.type, plot.owner) then
			destroyGui(plot)
			return
		end
		if not plot.gui then
			buildCropGui(plot)
		end
		if plot.gui.Adornee ~= plot.part then
			plot.gui.Adornee = plot.part
		end
		local refs = plot.refs
		local text
		local exact = true
		if plot.ripe then
			text = readyWord(plot.type)
		else
			trackStage(plot, now)
			local left
			left, exact = remaining(plot, now)
			text = timerWord(plot.type, left)
		end
		if refs.text ~= text then
			refs.text = text
			refs.label.Text = text
		end
		local guess = not plot.ripe and not exact
		if refs.ripe ~= plot.ripe or refs.guess ~= guess then
			refs.ripe = plot.ripe
			refs.guess = guess
			local color = plot.ripe and ripeColor or growingColor
			refs.label.TextColor3 = guess and guessColor or color
			refs.fill.BackgroundColor3 = color
			refs.icon.ImageTransparency = plot.ripe and 0 or 0.4
		end
		refs.fill.Size = UDim2.fromScale(progress(plot, now), 1)
	end

	local function buildChickenGui(record)
		local gui = make('BillboardGui', {
			Name = 'KitSpy_chicken',
			Adornee = record.part,
			AlwaysOnTop = true,
			StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0),
			Size = UDim2.fromOffset(S(90), S(48))
		}, espFolder)
		local frame = make('Frame', {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.fromOffset(S(30), S(30)),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0
		}, gui)
		make('UICorner', {CornerRadius = UDim.new(0, S(6))}, frame)
		make('ImageLabel', {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.82, 0.82),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			Image = iconOf('chicken')
		}, frame)
		local label = make('TextLabel', {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, S(32)),
			Size = UDim2.new(1, 0, 0, S(14)),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = S(12),
			TextColor3 = textColor,
			TextStrokeTransparency = 0.4,
			Text = ''
		}, gui)
		record.gui = gui
		record.refs = {label = label, text = ''}
	end

	local function updateChickenGui(record)
		if not ESP.Enabled or not record.part or not visibleFor('chicken', record.owner) then
			destroyGui(record)
			return
		end
		if not record.gui then
			buildChickenGui(record)
		end
		if record.gui.Adornee ~= record.part then
			record.gui.Adornee = record.part
		end
		local text = nameOfOwner(record.owner)
		if record.tier then
			text = text .. ' ' .. record.tier.text
		end
		if record.refs.text ~= text then
			record.refs.text = text
			record.refs.label.Text = text
		end
	end

	local function aggregate(now)
		local teams = {}
		local function bucket(owner)
			local team = ownerTeam(owner)
			local key = team ~= nil and tostring(team) or 'unknown'
			local entry = teams[key]
			if not entry then
				entry = {team = team, key = key, kinds = {}}
				teams[key] = entry
			end
			return entry
		end
		local function slotOf(entry, kind)
			local slot = entry.kinds[kind]
			if not slot then
				slot = {total = 0, ripe = 0, growing = 0, unknown = 0, nextLeft = nil, level = 0, kind = nil, tier = nil, tierRank = -2}
				entry.kinds[kind] = slot
			end
			return slot
		end

		for _, plot in crops do
			if plot.part and visibleFor(plot.type, plot.owner) then
				local slot = slotOf(bucket(plot.owner), plot.type)
				slot.total += 1
				if plot.ripe then
					slot.ripe += 1
				else
					slot.growing += 1
					trackStage(plot, now)
					local left = remaining(plot, now)
					if left then
						if not slot.nextLeft or left < slot.nextLeft then
							slot.nextLeft = left
						end
					else
						slot.unknown += 1
					end
				end
			end
		end

		local hiveList = {}
		for _, record in hives do
			if record.part and not hideHive(record.hive) then
				table.insert(hiveList, record)
			end
		end
		table.sort(hiveList, function(a, b)
			return a.id < b.id
		end)
		for _, record in hiveList do
			local entry = bucket(record.owner)
			entry.hiveCount = (entry.hiveCount or 0) + 1
			local slot = slotOf(entry, string.format('beehive%03d', entry.hiveCount))
			slot.kind = 'beehive'
			slot.total = 1
			slot.level = record.level
		end

		for _, record in chickens do
			if record.part and visibleFor('chicken', record.owner) then
				local slot = slotOf(bucket(record.owner), 'chicken')
				slot.total += 1
				if record.tier and record.tier.rank > slot.tierRank then
					slot.tierRank = record.tier.rank
					slot.tier = record.tier.text
				end
			end
		end

		for _, record in chimneys do
			if record.part and chimneyVisible(record) then
				local slot = slotOf(bucket(record.owner), record.present)
				slot.total += 1
				slot.level = math.max(slot.level, record.tier)
			end
		end

		local list = {}
		for _, entry in teams do
			table.insert(list, entry)
		end
		table.sort(list, function(a, b)
			return (tonumber(a.team) or 99) < (tonumber(b.team) or 99)
		end)
		return list
	end

	local function sortedKinds(entry)
		local list = {}
		for name in entry.kinds do
			table.insert(list, name)
		end
		table.sort(list, function(a, b)
			local kindA = entry.kinds[a].kind or a
			local kindB = entry.kinds[b].kind or b
			if kindA ~= kindB then
				return kinds[kindA].order < kinds[kindB].order
			end
			return a < b
		end)
		return list
	end

	local function signatureOf(list)
		if #list == 0 then return 'empty' end
		local parts = {}
		for _, entry in list do
			table.insert(parts, entry.key)
			for _, name in sortedKinds(entry) do
				table.insert(parts, name)
			end
		end
		return table.concat(parts, '|')
	end

	local function cell(parent, props)
		props.BackgroundTransparency = 1
		props.RichText = true
		props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
		props.Font = props.Font or Enum.Font.GothamBold
		props.TextSize = props.TextSize or 12
		props.Text = props.Text or ''
		return make('TextLabel', props, parent)
	end

	local function clearPanel()
		for _, child in mainFrame:GetChildren() do
			if child:IsA('Frame') then
				child:Destroy()
			end
		end
		table.clear(panelRefs)
		panelSignature = ''
		compactUI.Enabled = false
	end

	local function rebuildPanel(list)
		for _, child in mainFrame:GetChildren() do
			if child:IsA('Frame') then
				child:Destroy()
			end
		end
		table.clear(panelRefs)

		if #list == 0 then
			local empty = make('Frame', {
				Name = 'Empty',
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(110, 14),
				LayoutOrder = 1
			}, mainFrame)
			cell(empty, {
				Size = UDim2.fromScale(1, 1),
				TextColor3 = textColor,
				Text = 'nothing to show yet'
			})
			return
		end

		for index, entry in list do
			local refs = {kinds = {}}
			panelRefs[entry.key] = refs
			local names = sortedKinds(entry)
			local columns = math.min(#names, perRow)
			local rows = math.ceil(#names / perRow)
			local width = math.max(100, columns * (chipWidth + chipGap) - chipGap)

			local block = make('Frame', {
				Name = 'Team',
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(width, 18 + rows * (chipHeight + chipGap) - chipGap),
				LayoutOrder = index
			}, mainFrame)

			cell(block, {
				Position = UDim2.fromOffset(1, 0),
				Size = UDim2.new(1, -1, 0, 16),
				TextColor3 = colorOfTeam(entry.team),
				Text = nameOfTeam(entry.team)
			})

			for order, name in names do
				local column = (order - 1) % perRow
				local row = math.floor((order - 1) / perRow)
				local chip = make('Frame', {
					Position = UDim2.fromOffset(column * (chipWidth + chipGap), 18 + row * (chipHeight + chipGap)),
					Size = UDim2.fromOffset(chipWidth, chipHeight),
					BackgroundColor3 = Color3.new(1, 1, 1),
					BackgroundTransparency = 0.92,
					BorderSizePixel = 0
				}, block)
				make('UICorner', {CornerRadius = UDim.new(0, 6)}, chip)
				local base = entry.kinds[name].kind or name
				if base == 'beehive' then
					make('ImageLabel', {
						Position = UDim2.fromOffset((chipWidth - 24) / 2, 5),
						Size = UDim2.fromOffset(24, 24),
						BackgroundTransparency = 1,
						ScaleType = Enum.ScaleType.Fit,
						Image = iconOf(base)
					}, chip)
					refs.kinds[name] = {
						chip = chip,
						count = cell(chip, {
							Position = UDim2.fromOffset((chipWidth - 24) / 2, 5),
							Size = UDim2.fromOffset(24, 24),
							TextColor3 = Color3.new(1, 1, 1),
							TextSize = 14,
							TextXAlignment = Enum.TextXAlignment.Center,
							TextStrokeTransparency = 0,
							ZIndex = 2
						}),
						timer = cell(chip, {
							Position = UDim2.fromOffset(0, 21),
							Size = UDim2.fromOffset(chipWidth, 12),
							TextColor3 = textColor,
							TextSize = 11,
							TextXAlignment = Enum.TextXAlignment.Center
						}),
						text = {},
						tint = nil
					}
				else
					make('ImageLabel', {
						Position = UDim2.fromOffset(5, 3),
						Size = UDim2.fromOffset(20, 20),
						BackgroundTransparency = 1,
						ScaleType = Enum.ScaleType.Fit,
						Image = iconOf(base)
					}, chip)
					refs.kinds[name] = {
						chip = chip,
						count = cell(chip, {
							Position = UDim2.fromOffset(28, 3),
							Size = UDim2.fromOffset(32, 20),
							TextColor3 = textColor
						}),
						timer = cell(chip, {
							Position = UDim2.fromOffset(5, 21),
							Size = UDim2.fromOffset(chipWidth - 8, 12),
							TextColor3 = textColor,
							TextSize = 11
						}),
						text = {},
						tint = nil
					}
				end
			end
		end
	end

	local function setText(ref, key, label, text)
		if ref.text[key] ~= text then
			ref.text[key] = text
			label.Text = text
		end
	end

	local function paint(entry, refs)
		for name, slot in entry.kinds do
			local ref = refs.kinds[name]
			if ref then
				local countText, timerText
				local tint = false
				if slot.kind == 'beehive' then
					countText = tostring(slot.level)
					timerText = ''
				elseif santaKinds[name] then
					countText = tostring(slot.total)
					timerText = string.format('<font color="%s">lvl %d</font>', rich(levelColor), slot.level)
				elseif name == 'chicken' then
					countText = tostring(slot.total)
					timerText = string.format('<font color="%s">%s</font>', rich(growingColor), slot.tier or 'chickens')
				else
					tint = slot.ripe > 0
					countText = string.format('<font color="%s">%d</font>/%d', tint and rich(ripeColor) or rich(textColor), slot.ripe, slot.total)
					if slot.growing == 0 then
						timerText = string.format('<font color="%s">%s</font>', rich(ripeColor), readyWord(name))
					else
						timerText = string.format('<font color="%s">%s</font>', rich(growingColor), timerWord(name, slot.nextLeft))
					end
				end
				setText(ref, 'count', ref.count, countText)
				setText(ref, 'timer', ref.timer, timerText)
				if ref.tint ~= tint then
					ref.tint = tint
					ref.chip.BackgroundColor3 = tint and ripeColor or Color3.new(1, 1, 1)
					ref.chip.BackgroundTransparency = tint and 0.82 or 0.92
				end
			end
		end
	end

	local function place()
		local choice = Position.Value
		local spec = placements[choice] or placements['Left']
		local offset = spec[3]
		local generator = vape.gui:FindFirstChild('GeneratorCompactUI')
		if choice == 'Bottom Right' and generator and generator.Enabled then
			offset = offset - 128
		end
		local camera = workspace.CurrentCamera
		local screen = camera and camera.ViewportSize
		if not screen or screen.Y <= 0 then
			screen = compactUI.AbsoluteSize
		end
		local width = screen and screen.X or 1440
		local height = screen and screen.Y or 900
		local factor = math.clamp(height / 800, 0.9, 1.3)
		local size = mainFrame.AbsoluteSize
		if size and size.X > 0 and size.Y > 0 and scaler.Scale > 0 then
			local naturalX = size.X / scaler.Scale
			local naturalY = size.Y / scaler.Scale
			factor = math.min(factor, width * 0.3 / naturalX, height * 0.4 / naturalY)
		end
		if math.abs(scaler.Scale - factor) > 0.005 then
			scaler.Scale = factor
		end
		local signature = choice .. ':' .. offset
		if signature ~= appliedPlacement then
			appliedPlacement = signature
			mainFrame.AnchorPoint = spec[1]
			mainFrame.Position = UDim2.new(spec[2], offset, spec[4], spec[5])
		end
	end

	local function update()
		local now = os.clock()

		for key, plot in crops do
			if plot.part and not plot.part.Parent then
				detach(plot.part)
			end
			if not plot.part and plot.goneAt and now - plot.goneAt > 1.5 then
				dropPlot(key)
			end
		end

		for _, plot in crops do
			updateCropGui(plot, now)
		end

		for hive, record in hives do
			if not hive:IsDescendantOf(workspace) or hideHive(hive) then
				removeHive(hive)
			else
				readHive(record)
				updateHiveGui(record)
			end
		end

		for object, record in chickens do
			if not object:IsDescendantOf(workspace) then
				removeChicken(object)
			else
				readChicken(record)
				updateChickenGui(record)
			end
		end

		local owned = {}
		for object, record in chimneys do
			if not object:IsDescendantOf(workspace) then
				removeChimney(object)
			else
				readChimney(record)
				if record.claimed and record.owner then
					owned[record.owner] = (owned[record.owner] or 0) + 1
				end
			end
		end

		for _, record in chimneys do
			updateChimneyGui(record, owned)
		end

		if Compact.Enabled then
			compactUI.Enabled = true
			place()
			local list = aggregate(now)
			local signature = signatureOf(list)
			if signature ~= panelSignature then
				panelSignature = signature
				rebuildPanel(list)
			end
			for _, entry in list do
				local refs = panelRefs[entry.key]
				if refs then
					paint(entry, refs)
				end
			end
		else
			compactUI.Enabled = false
		end
	end

	local function restyle()
		if not KitSpy or not KitSpy.Enabled then return end
		panelSignature = ''
		for _, plot in crops do
			destroyGui(plot)
		end
		for _, record in hives do
			destroyGui(record)
		end
		for _, record in chickens do
			destroyGui(record)
		end
		for _, record in chimneys do
			destroyGui(record)
		end
		update()
	end

	local function applyVisibility()
		if not ESP or not Compact then return end
		if ESPScale and ESPScale.Object then
			ESPScale.Object.Visible = ESP.Enabled
		end
		if Position and Position.Object then
			Position.Object.Visible = Compact.Enabled
		end
	end

	local function startLoop()
		loopGeneration += 1
		local token = loopGeneration

		task.spawn(function()
			while KitSpy.Enabled and loopGeneration == token do
				update()
				task.wait(0.25)
			end
		end)
	end

	local function stopAll()
		loopGeneration += 1
		stopHives()
		stopLucia()
		stopFisherman()
		stopBounty()
		stopCrops()
		stopChickens()
		stopChimneys()
		clearPanel()
	end

	KitSpy = vape.Categories.Kits:CreateModule({
		Name = 'KitSpy',
		Tooltip = 'shows information about other players using certain kits',
		Function = function(enabled)
			if enabled then
				if BeehiveToggle.Enabled then startHives() end
				if LuciaToggle.Enabled then startLucia() end
				if FishermanToggle.Enabled then startFisherman() end
				if BountyHunterToggle.Enabled then startBounty() end
				if SantaToggle.Enabled then startChimneys() end
				syncGrowth()
				startLoop()
			else
				stopAll()
			end
		end
	})

	BeehiveToggle = KitSpy:CreateToggle({
		Name = 'Beehive',
		Tooltip = 'shows beehives with how many bees are inside',
		Function = function(enabled)
			if BeehiveBackground and BeehiveBackground.Object then
				BeehiveBackground.Object.Visible = enabled
			end

			if BeehiveColor and BeehiveColor.Object then
				BeehiveColor.Object.Visible = enabled and BeehiveBackground.Enabled
			end

			if BeehiveIgnoreTeammates and BeehiveIgnoreTeammates.Object then
				BeehiveIgnoreTeammates.Object.Visible = enabled
			end

			if KitSpy.Enabled then
				if enabled then startHives() else stopHives() end
			end
		end
	})

	BeehiveBackground = KitSpy:CreateToggle({
		Name = 'Beehive Background',
		Default = true,
		Darker = true,
		Visible = false,
		Function = function(enabled)
			if BeehiveColor and BeehiveColor.Object then
				BeehiveColor.Object.Visible = enabled and BeehiveToggle.Enabled
			end
			styleHives()
		end
	})

	BeehiveColor = KitSpy:CreateColorSlider({
		Name = 'Beehive Color',
		DefaultValue = 0,
		DefaultOpacity = 0.5,
		Darker = true,
		Visible = false,
		Function = styleHives
	})

	BeehiveIgnoreTeammates = KitSpy:CreateToggle({
		Name = 'Beehive Ignore Teammates',
		Default = true,
		Darker = true,
		Visible = false,
		Tooltip = 'hides hives that belong to your team gng',
		Function = function()
			if KitSpy and KitSpy.Enabled and BeehiveToggle and BeehiveToggle.Enabled then
				startHives()
			end
		end
	})

	LuciaToggle = KitSpy:CreateToggle({
		Name = 'Lucia',
		Function = function(enabled)
			if LuciaIgnoreTeammates and LuciaIgnoreTeammates.Object then
				LuciaIgnoreTeammates.Object.Visible = enabled
			end

			if KitSpy.Enabled then
				if enabled then startLucia() else stopLucia() end
			end
		end
	})

	LuciaIgnoreTeammates = KitSpy:CreateToggle({
		Name = 'Lucia Ignore Teammates',
		Default = true,
		Darker = true,
		Visible = false,
		Function = function()
			if KitSpy and KitSpy.Enabled and LuciaToggle and LuciaToggle.Enabled then
				startLucia()
			end
		end
	})

	FishermanToggle = KitSpy:CreateToggle({
		Name = 'Fisherman',
		Function = function(enabled)
			if FishermanIgnoreTeammates and FishermanIgnoreTeammates.Object then
				FishermanIgnoreTeammates.Object.Visible = enabled
			end

			if KitSpy.Enabled then
				if enabled then startFisherman() else stopFisherman() end
			end
		end
	})

	FishermanIgnoreTeammates = KitSpy:CreateToggle({
		Name = 'Fisherman Ignore Teammates',
		Default = true,
		Darker = true,
		Visible = false
	})

	BountyHunterToggle = KitSpy:CreateToggle({
		Name = 'Bounty Hunter',
		Function = function(enabled)
			if BountyTargetToggle and BountyTargetToggle.Object then
				BountyTargetToggle.Object.Visible = enabled
			end

			if BountyLootToggle and BountyLootToggle.Object then
				BountyLootToggle.Object.Visible = enabled
			end

			if BountyIgnoreTeammates and BountyIgnoreTeammates.Object then
				BountyIgnoreTeammates.Object.Visible = enabled
			end

			if KitSpy.Enabled then
				if enabled then startBounty() else stopBounty() end
			end
		end
	})

	BountyTargetToggle = KitSpy:CreateToggle({
		Name = 'Bounty Hunter Target',
		Default = true,
		Darker = true,
		Visible = false
	})

	BountyLootToggle = KitSpy:CreateToggle({
		Name = 'Bounty Hunter Loot',
		Default = true,
		Darker = true,
		Visible = false
	})

	BountyIgnoreTeammates = KitSpy:CreateToggle({
		Name = 'Bounty Hunter Ignore Teammates',
		Default = true,
		Darker = true,
		Visible = false,
		Tooltip = 'skips bounty messages when the hunter is on your team'
	})

	TaliyahToggle = KitSpy:CreateToggle({
		Name = 'Taliyah',
		Tooltip = 'shows enemy taliyah eggs with a hatch timer and their chickens',
		Function = function(enabled)
			if TaliyahIgnoreTeammates and TaliyahIgnoreTeammates.Object then
				TaliyahIgnoreTeammates.Object.Visible = enabled
			end

			if KitSpy.Enabled then
				syncGrowth()
				restyle()
			end
		end
	})

	TaliyahIgnoreTeammates = KitSpy:CreateToggle({
		Name = 'Taliyah Ignore Teammates',
		Default = true,
		Darker = true,
		Visible = false,
		Function = restyle
	})

	CropsToggle = KitSpy:CreateToggle({
		Name = 'Crops',
		Tooltip = 'shows enemy carrots, watermelons and pumpkins with a ripe timer',
		Function = function(enabled)
			if CropsIgnoreTeammates and CropsIgnoreTeammates.Object then
				CropsIgnoreTeammates.Object.Visible = enabled
			end

			if KitSpy.Enabled then
				syncGrowth()
				restyle()
			end
		end
	})

	CropsIgnoreTeammates = KitSpy:CreateToggle({
		Name = 'Crops Ignore Teammates',
		Default = true,
		Darker = true,
		Visible = false,
		Function = restyle
	})

	SantaToggle = KitSpy:CreateToggle({
		Name = 'Santa',
		Tooltip = 'shows enemy santa chimneys with the present, level and how many they own',
		Function = function(enabled)
			if SantaIgnoreTeammates and SantaIgnoreTeammates.Object then
				SantaIgnoreTeammates.Object.Visible = enabled
			end

			if KitSpy.Enabled then
				if enabled then startChimneys() else stopChimneys() end
				restyle()
			end
		end
	})

	SantaIgnoreTeammates = KitSpy:CreateToggle({
		Name = 'Santa Ignore Teammates',
		Default = true,
		Darker = true,
		Visible = false,
		Tooltip = 'hides chimneys that belong to your team gng',
		Function = restyle
	})

	ESP = KitSpy:CreateToggle({
		Name = 'ESP',
		Default = true,
		Tooltip = 'shows hives, eggs, chickens, crops and chimneys in the world',
		Function = function()
			applyVisibility()
			restyle()
		end
	})

	ESPScale = KitSpy:CreateSlider({
		Name = 'ESP Scale',
		Min = 0.5,
		Max = 2,
		Default = 1,
		Decimal = 10,
		Darker = true,
		Visible = false,
		Function = restyle
	})

	Compact = KitSpy:CreateToggle({
		Name = 'Compact',
		Default = false,
		Tooltip = 'adds a small panel for every team with their hives (bees inside on each), eggs, chickens and crops',
		Function = function()
			applyVisibility()
			restyle()
		end
	})

	Position = KitSpy:CreateDropdown({
		Name = 'Position',
		List = {'Left', 'Right', 'Top Left', 'Top Center', 'Top Right', 'Bottom Left', 'Bottom Center', 'Bottom Right'},
		Default = 'Left',
		Visible = false,
		Darker = true,
		Tooltip = 'pick where the panel chills on ur screen',
		Function = function()
			appliedPlacement = ''
			restyle()
		end
	})

	LuciaDisplayName = KitSpy:CreateToggle({
		Name = 'Display Name',
		Default = false,
		Tooltip = 'shows display names instead of usernames in every kitspy message'
	})

	task.defer(function()
		if not KitSpy then return end

		for _, values in {
			{BeehiveToggle, BeehiveBackground, BeehiveColor, BeehiveIgnoreTeammates},
			{LuciaToggle, LuciaIgnoreTeammates},
			{FishermanToggle, FishermanIgnoreTeammates},
			{BountyHunterToggle, BountyTargetToggle, BountyLootToggle, BountyIgnoreTeammates},
			{TaliyahToggle, TaliyahIgnoreTeammates},
			{CropsToggle, CropsIgnoreTeammates},
			{SantaToggle, SantaIgnoreTeammates}
		} do
			for index = 2, #values do
				local child = values[index]

				if child and child.Object then
					child.Object.Visible = values[1].Enabled
						and (child ~= BeehiveColor or BeehiveBackground.Enabled)
				end
			end
		end

		applyVisibility()
	end)

	vape:Clean(function()
		stopAll()
		compactUI:Destroy()
		espFolder:Destroy()
	end)
end)

run(function()
    local StarCollector
    local CollectionToggle
    local Animation
    local RangeSlider
    local ESPToggle
    local ESPNotify
    local ESPBackground
    local ESPColor
    local SwordCheck
    local Folder = Instance.new('Folder')
    Folder.Parent = vape.gui
    local Reference = {}
    local starCooldowns = {}
    local COOLDOWN_TIME = 0.5
    local lastNotification = 0
    local spawnQueue = {}
    local notificationCooldown = 1
    local collectionRunning = false

    local function sendNotification(count)
        notif("Star ESP", string.format("%d stars spawned", count), 3)
    end

    local function processSpawnQueue()
        if #spawnQueue > 0 then
            local currentTime = tick()
            if currentTime - lastNotification >= notificationCooldown then
                sendNotification(#spawnQueue)
                lastNotification = currentTime
                spawnQueue = {}
            else
                task.delay(notificationCooldown - (currentTime - lastNotification), function()
                    if #spawnQueue > 0 then
                        sendNotification(#spawnQueue)
                        spawnQueue = {}
                    end
                end)
            end
        end
    end

    local function getProperImage(v)
        local parent = v.Parent
        if parent and parent:IsA("Model") then
            local modelName = parent.Name
            if modelName == "CritStar" then
                return bedwars.getIcon({itemType = 'crit_star'}, true)
            elseif modelName == "VitalityStar" then
                return bedwars.getIcon({itemType = 'vitality_star'}, true)
            elseif modelName:find("vitality") or modelName:lower():find("vitality") then
                return bedwars.getIcon({itemType = 'vitality_star'}, true)
            elseif modelName:find("crit") or modelName:lower():find("crit") then
                return bedwars.getIcon({itemType = 'crit_star'}, true)
            end
        end
        return bedwars.getIcon({itemType = 'crit_star'}, true)
    end

    local function Added(v)
        if Reference[v] then return end
        local _bpUserId = v:GetAttribute('PlacedByUserId')
        if _bpUserId then
            local _bpOk, _bpOwner = pcall(function() return playersService:GetPlayerByUserId(_bpUserId) end)
        end
        
        local billboard = Instance.new('BillboardGui')
        billboard.Parent = Folder
        billboard.Name = 'stars'
        billboard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
        billboard.Size = UDim2.fromOffset(36, 36)
        billboard.AlwaysOnTop = true
        billboard.ClipsDescendants = false
        billboard.Adornee = v
        
        local blur = addBlur(billboard)
        blur.Visible = ESPBackground.Enabled
        
        local image = Instance.new('ImageLabel')
        image.Size = UDim2.fromOffset(36, 36)
        image.Position = UDim2.fromScale(0.5, 0.5)
        image.AnchorPoint = Vector2.new(0.5, 0.5)
        image.BackgroundColor3 = Color3.fromHSV(ESPColor.Hue, ESPColor.Sat, ESPColor.Value)
        image.BackgroundTransparency = 1 - (ESPBackground.Enabled and ESPColor.Opacity or 0)
        image.BorderSizePixel = 0
        image.Image = getProperImage(v)
        image.Parent = billboard
        
        local uicorner = Instance.new('UICorner')
        uicorner.CornerRadius = UDim.new(0, 4)
        uicorner.Parent = image
        
        Reference[v] = billboard
        
        if ESPNotify.Enabled then
            table.insert(spawnQueue, {item = 'star', time = tick()})
            processSpawnQueue()
        end
    end

    local function Removed(v)
        if Reference[v] then
            Reference[v]:Destroy()
            Reference[v] = nil
        end
        starCooldowns[v] = nil
    end

    local function setupESP()
        for _, v in collectionService:GetTagged('stars') do
            if v:IsA("Model") and v.PrimaryPart then
                Added(v.PrimaryPart)
            end
        end

        StarCollector:Clean(collectionService:GetInstanceAddedSignal('stars'):Connect(function(v)
            if v:IsA("Model") and v.PrimaryPart then
                task.wait(0.1)
                Added(v.PrimaryPart)
            end
        end))

        StarCollector:Clean(collectionService:GetInstanceRemovedSignal('stars'):Connect(function(v)
            if v.PrimaryPart then
                Removed(v.PrimaryPart)
            end
        end))
        
        local _scLastUpdate = 0
        StarCollector:Clean(runService.RenderStepped:Connect(function()
            if not ESPToggle.Enabled then return end
            local _now = tick()
            if _now - _scLastUpdate < 0.1 then return end
            _scLastUpdate = _now
            
            for v, billboard in pairs(Reference) do
                if not v or not v.Parent then
                    Removed(v)
                    continue
                end

                local shouldShow = true

                if SwordCheck.Enabled and isSword() then
                    shouldShow = false
                end

                billboard.Enabled = shouldShow
            end
        end))
    end

    local function collectStar(star)
        if not star or not star.Parent then return end
        
        if Animation.Enabled and entitylib.isAlive then
            bedwars.GameAnimationUtil:playAnimation(lplr, bedwars.AnimationType.PUNCH)
            bedwars.ViewmodelController:playAnimation(bedwars.AnimationType.FP_USE_ITEM)
        end
        
        bedwars.StarCollectorController:collectEntity(lplr, star, star.Name)
    end

	local function startCollection()
		collectionRunning = true
		task.spawn(function()
			while collectionRunning and StarCollector.Enabled and CollectionToggle.Enabled do
				if not entitylib.isAlive then
					task.wait(0.1)
					continue
				end

				local localPosition = entitylib.character.RootPart.Position
				local range = RangeSlider.Value
				local collected = false

				for _, v in collectionService:GetTagged('stars') do
					if not collectionRunning or not StarCollector.Enabled or not CollectionToggle.Enabled then
						break
					end

					if v:IsA("Model") and v.PrimaryPart then
						local starPos = v.PrimaryPart.Position
						local distance = (localPosition - starPos).Magnitude

						if distance <= range then
							local lastAttempt = starCooldowns[v]
							if lastAttempt and tick() - lastAttempt < COOLDOWN_TIME then
								continue
							end
							starCooldowns[v] = tick()
							collectStar(v)
							collected = true
							break
						end
					end
				end

				task.wait(collected and 0.1 or 0.2)
			end
			collectionRunning = false
		end)
	end

    StarCollector = vape.Categories.Kits:CreateModule({
        Name = 'AutoStar',
        Function = function(callback)
            if callback then
                if ESPToggle.Enabled then 
                    setupESP() 
                end
                
                if CollectionToggle.Enabled then
                    startCollection()
                end
            else
                collectionRunning = false
                Folder:ClearAllChildren()
                table.clear(Reference)
                table.clear(spawnQueue)
                table.clear(starCooldowns)
                lastNotification = 0
            end
        end,
    })
    
    CollectionToggle = StarCollector:CreateToggle({
        Name = 'Auto Collect',
        Default = true,
        Function = function(callback)
            if Animation and Animation.Object then Animation.Object.Visible = callback end
            if RangeSlider and RangeSlider.Object then RangeSlider.Object.Visible = callback end
            
            if callback and StarCollector.Enabled then
                startCollection()
            else
                collectionRunning = false
            end
        end
    })
    
    Animation = StarCollector:CreateToggle({
        Name = 'Animation',
        Default = true,
    })
    
    RangeSlider = StarCollector:CreateSlider({
        Name = 'Range',
        Min = 1, 
        Max = 18,
        Default = 10,
        Decimal = 1,
        Suffix = ' studs',
    })
    
    ESPToggle = StarCollector:CreateToggle({
        Name = 'Star ESP',
        Default = false,
        Function = function(callback)
            if ESPNotify and ESPNotify.Object then ESPNotify.Object.Visible = callback end
            if ESPBackground and ESPBackground.Object then ESPBackground.Object.Visible = callback end
            if ESPColor and ESPColor.Object then ESPColor.Object.Visible = callback end
            if SwordCheck and SwordCheck.Object then SwordCheck.Object.Visible = callback end
            
            if StarCollector.Enabled then
                if callback then 
                    setupESP() 
                else
                    Folder:ClearAllChildren()
                    table.clear(Reference)
                end
            end
        end
    })
    
    ESPNotify = StarCollector:CreateToggle({
        Name = 'Notify',
        Default = false,
    })
    
    ESPBackground = StarCollector:CreateToggle({
        Name = 'Background',
        Default = true,
        Function = function(callback)
            if ESPColor and ESPColor.Object then ESPColor.Object.Visible = callback end
            for _, v in Reference do
                if v and v:FindFirstChild("ImageLabel") then
                    v.ImageLabel.BackgroundTransparency = 1 - (callback and ESPColor.Opacity or 0)
                    if v:FindFirstChild("Blur") then
                        v.Blur.Visible = callback
                    end
                end
            end
        end
    })
    
    ESPColor = StarCollector:CreateColorSlider({
        Name = 'Background Color',
        DefaultValue = 0,
        DefaultOpacity = 0.5,
        Function = function(hue, sat, val, opacity)
            for _, v in Reference do
                if v and v:FindFirstChild("ImageLabel") then
                    v.ImageLabel.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
                    v.ImageLabel.BackgroundTransparency = 1 - opacity
                end
            end
        end,
        Darker = true
    })
    SwordCheck = StarCollector:CreateToggle({
        Name = 'Sword Check',
        Default = false,
    })

    task.defer(function()
        local espOn = ESPToggle and ESPToggle.Enabled
        if ESPNotify and ESPNotify.Object then ESPNotify.Object.Visible = espOn end
        if ESPBackground and ESPBackground.Object then ESPBackground.Object.Visible = espOn end
        if ESPColor and ESPColor.Object then ESPColor.Object.Visible = espOn end
        if SwordCheck and SwordCheck.Object then SwordCheck.Object.Visible = espOn end
    end)
end)

run(function()
    local autoZenoModule
    local targetSettings
    local targetSelectionMode
    local itemLimitToggle
    local shockwaveToggle
    local shockwaveRadius
    local lightningStrikeToggle
    local lightningStormToggle
    local attackRange
    local actionDelay

    local function fetchAttackItem()
        if itemLimitToggle.Enabled then
            local wizardStaff = (store.hand.tool and store.hand.tool.Name:find('wizard_staff')) and store.hand.tool or nil
            return wizardStaff, wizardStaff and getHotbar(wizardStaff) or nil, wizardStaff and (tonumber(wizardStaff.Name:sub(#wizardStaff.Name, #wizardStaff.Name)) or 1) or nil
        end

        if store.hand.tool and store.hand.tool.Name:find('wizard_staff') then
            local item = store.hand.tool
            return item, getHotbar(item), tonumber(item.Name:sub(#item.Name, #item.Name)) or 1
        end

        for index, item in pairs(store.inventory.inventory.items) do
            if item.itemType:find('wizard_staff') then
                switchItem(item, 0)
                return item, index, tonumber(item.itemType:sub(#item.itemType, #item.itemType)) or 1
            end
        end

        return nil
    end

    autoZenoModule = vape.Categories.Kits:CreateModule({
        Name = 'AutoZeno',
        Function = function(callback)
            local aeroAlive = newRun(autoZenoModule)
            if callback then
                repeat
                    if entitylib.isAlive then
                        local staff, _, level = fetchAttackItem()

                        if staff then
                            local playerPosition = entitylib.character.RootPart.Position
                            local nearestEntity = entitylib.EntityPosition({
                                Origin = playerPosition,
                                Range = (attackRange.Value < 6 and shockwaveToggle.Enabled and 7) or attackRange.Value,
                                Part = 'RootPart',
                                Players = targetSettings.Players.Enabled,
                                NPCs = targetSettings.NPCs.Enabled,
                                Sort = sortmethods[targetSelectionMode.Value]
                            })

                            if nearestEntity then
                                if shockwaveToggle.Enabled and level > 2 then
                                    if bedwars.AbilityController:canUseAbility('SHOCKWAVE') and (playerPosition - nearestEntity.RootPart.Position).Magnitude <= shockwaveRadius.Value then
                                        bedwars.AbilityController:useAbility('SHOCKWAVE', newproxy(true), {
                                            target = CFrame.lookAt(playerPosition, nearestEntity.RootPart.Position).LookVector
                                        })
                                        task.wait(actionDelay.Value)
                                    end
                                end

                                if lightningStrikeToggle.Enabled and bedwars.AbilityController:canUseAbility('LIGHTNING_STRIKE') then
                                    bedwars.AbilityController:useAbility('LIGHTNING_STRIKE', newproxy(true), {
                                        target = nearestEntity.RootPart.Position + ((nearestEntity.Humanoid.MoveDirection or Vector3.zero) * (1 + lplr:GetNetworkPing()))
                                    })
                                    task.wait(actionDelay.Value)
                                end

                                if lightningStormToggle.Enabled and level > 1 then
                                    if bedwars.AbilityController:canUseAbility('LIGHTNING_STORM') then
                                        bedwars.AbilityController:useAbility('LIGHTNING_STORM', newproxy(true), {
                                            target = nearestEntity.RootPart.Position + ((nearestEntity.Humanoid.MoveDirection or Vector3.zero) * (1 + lplr:GetNetworkPing()))
                                        })
                                        task.wait(actionDelay.Value)
                                    end
                                end
                            end
                        end
                    end
                    task.wait(0.1)
                until not aeroAlive()
            end
        end,
    })

    targetSettings = autoZenoModule:CreateTargets({
        Players = true,
        NPCs = false
    })

    local availableSortingMethods = {'Damage', 'Distance'}
    for method in sortmethods do
        if not table.find(availableSortingMethods, method) then
            table.insert(availableSortingMethods, method)
        end
    end

    targetSelectionMode = autoZenoModule:CreateDropdown({
        Name = 'Target Mode',
        List = availableSortingMethods,
        Default = 'Distance'
    })

    itemLimitToggle = autoZenoModule:CreateToggle({
        Name = 'Limit to item',
        Default = true
    })

    lightningStrikeToggle = autoZenoModule:CreateToggle({
        Name = 'Use Lightning Strike',
        Default = true
    })

    lightningStormToggle = autoZenoModule:CreateToggle({
        Name = 'Use Lightning Storm'
    })

    shockwaveRadius = autoZenoModule:CreateSlider({
        Name = 'Shockwave Range',
        Visible = false,
        Darker = true,
        Min = 1,
        Max = 12,
        Suffix = function(value)
            return value > 1 and 'studs' or 'stud'
        end,
        Decimal = 5,
        Default = 12
    })

    shockwaveToggle = autoZenoModule:CreateToggle({
        Name = 'Auto Shockwave',
        Function = function(enabled)
            pcall(function()
                shockwaveRadius.Object.Visible = enabled
            end)
        end
    })

    attackRange = autoZenoModule:CreateSlider({
        Name = 'Attack Range',
        Min = 1,
        Max = 60,
        Default = 35,
        Suffix = function(value)
            return value > 1 and 'studs' or 'stud'
        end,
        Decimal = 5
    })

    actionDelay = autoZenoModule:CreateSlider({
        Name = 'Delay',
        Min = 0,
        Max = 10,
        Default = 0.5,
        Decimal = 5,
        Suffix = function(value)
            return value > 1 and 'secs' or 'sec'
        end
    })
end)

run(function()
    local Beekeeper
    local isRealBee
    local CollectionToggle
	local LimitToNet
	local HiveLimit
	local function maxHiveLevel()
		return HiveLimit and HiveLimit.Value or 12
	end
    local maxedBeehives = {}
    local maxedNotificationSent = {}
    local CollectionDelay
    local DelaySlider
    local RangeSlider
    local ESPToggle
    local BeesESP
    local BeesNotify
    local BeesBackground
    local BeesColor
    local BeehiveESP
    local ShowOtherBeehives
    local BeehiveBackground
    local BeehiveColor
    local AutoDeposit
    local DepositDelay
    local DepositDelaySlider
    local DepositRange
    local ESPLimitToNet  
    local collectionRunning = false
    local depositRunning = false
    local BeesFolder = Instance.new('Folder')
    BeesFolder.Parent = vape.gui
    local BeehiveFolder = Instance.new('Folder')
    BeehiveFolder.Parent = vape.gui
    local BeesReference = {}
    local BeehiveReference = {}
    local lastNotification = 0
    local spawnQueue = {}
    local notificationCooldown = 1

    local function sendNotification(count)
        notif("Bee ESP", string.format("%d bees spawned", count), 3)
    end

    local function processSpawnQueue()
        if #spawnQueue > 0 then
            local currentTime = tick()
            if currentTime - lastNotification >= notificationCooldown then
                sendNotification(#spawnQueue)
                lastNotification = currentTime
                spawnQueue = {}
            else
                task.delay(notificationCooldown - (currentTime - lastNotification), function()
                    if #spawnQueue > 0 then
                        sendNotification(#spawnQueue)
                        spawnQueue = {}
                    end
                end)
            end
        end
    end

    local function getBeeIcon()
        return bedwars.getIcon({itemType = 'bee'}, true)
    end

    local function AddedBee(v)
        if BeesReference[v] then return end
        local model = v.Parent
        if model and not isRealBee(model) then
            return
        end
        
        local billboard = Instance.new('BillboardGui')
        billboard.Parent = BeesFolder
        billboard.Name = 'bee'
        billboard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
        billboard.Size = UDim2.fromOffset(36, 36)
        billboard.AlwaysOnTop = true
        billboard.ClipsDescendants = false
        billboard.Adornee = v
        
        local blur = addBlur(billboard)
        blur.Visible = BeesBackground.Enabled
        
        local image = Instance.new('ImageLabel')
        image.Size = UDim2.fromOffset(36, 36)
        image.Position = UDim2.fromScale(0.5, 0.5)
        image.AnchorPoint = Vector2.new(0.5, 0.5)
        image.BackgroundColor3 = Color3.fromHSV(BeesColor.Hue, BeesColor.Sat, BeesColor.Value)
        image.BackgroundTransparency = 1 - (BeesBackground.Enabled and BeesColor.Opacity or 0)
        image.BorderSizePixel = 0
        image.Image = getBeeIcon()
        image.Parent = billboard
        
        local uicorner = Instance.new('UICorner')
        uicorner.CornerRadius = UDim.new(0, 4)
        uicorner.Parent = image
        
        BeesReference[v] = billboard
        
        if BeesNotify.Enabled then
            table.insert(spawnQueue, {item = 'bee', time = tick()})
            processSpawnQueue()
        end
    end

    local function RemovedBee(v)
        if BeesReference[v] then
            BeesReference[v]:Destroy()
            BeesReference[v] = nil
        end
    end

    local function isMyBeehive(beehive)
        if not beehive then return false end
        local placedBy = beehive:GetAttribute("PlacedByUserId")
        return placedBy and placedBy == lplr.UserId
    end
    
    local function getBeehiveOwnerName(beehive)
        if not beehive then return "Unknown" end
        local placedBy = beehive:GetAttribute("PlacedByUserId")
        if not placedBy then return "Unknown" end
        
        local player = game.Players:GetPlayerByUserId(placedBy)
        if player then
            return player.Name
        end
        
        return "Player"
    end

    local function AddedBeehive(beehive)
        local isOwn = isMyBeehive(beehive)
        
        if not isOwn and not (ShowOtherBeehives and ShowOtherBeehives.Enabled) then 
            return 
        end
        
        if BeehiveReference[beehive] then return end
        
        local level = beehive:GetAttribute("Level") or 0
        local isMaxed = level >= maxHiveLevel() and isOwn
        
        if isMaxed and isOwn then
            maxedBeehives[beehive] = true
        end
        
        local ownerName = isOwn and nil or getBeehiveOwnerName(beehive)
        local hasOwnerName = ownerName ~= nil
        
        local billboard = Instance.new('BillboardGui')
        billboard.Parent = BeehiveFolder
        billboard.Name = 'beehive-esp'
        billboard.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
        billboard.Size = isMaxed and UDim2.fromOffset(90, 40) or (hasOwnerName and UDim2.fromOffset(120, 40) or UDim2.fromOffset(80, 30))
        billboard.AlwaysOnTop = true
        billboard.ClipsDescendants = false
        billboard.Adornee = beehive
        
        local blur = addBlur(billboard)
        blur.Visible = BeehiveBackground.Enabled
        
        local frame = Instance.new('Frame')
        frame.Size = UDim2.fromScale(1, 1)
        frame.BackgroundColor3 = isMaxed and Color3.fromRGB(255, 50, 50) or Color3.fromHSV(BeehiveColor.Hue, BeehiveColor.Sat, BeehiveColor.Value)
        frame.BackgroundTransparency = 1 - (BeehiveBackground.Enabled and (isMaxed and 0.5 or BeehiveColor.Opacity) or 0)
        frame.BorderSizePixel = 0
        frame.Parent = billboard
        
        local uicorner = Instance.new('UICorner')
        uicorner.CornerRadius = UDim.new(0, 6)
        uicorner.Parent = frame
        
        if hasOwnerName then
            local nameLabel = Instance.new('TextLabel')
            nameLabel.Name = 'OwnerName'
            nameLabel.Size = UDim2.new(1, 0, 0.4, 0)
            nameLabel.Position = UDim2.new(0, 0, 0, -20)
            nameLabel.BackgroundTransparency = 1
            nameLabel.Text = ownerName
            nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
            nameLabel.TextSize = 12
            nameLabel.Font = Enum.Font.GothamBold
            nameLabel.TextStrokeTransparency = 0.5
            nameLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
            nameLabel.Parent = billboard
        end
        
        local homeImage = Instance.new('ImageLabel')
		homeImage.Size = UDim2.fromOffset(20, 20)
		homeImage.Position = UDim2.new(0, 5, 0.5, 0)
		homeImage.AnchorPoint = Vector2.new(0, 0.5)
		homeImage.BackgroundTransparency = 1
		homeImage.BorderSizePixel = 0
		homeImage.Image = bedwars.getIcon({itemType = 'beehive'}, true)
		homeImage.Parent = frame
        
        local beeImage = Instance.new('ImageLabel')
        beeImage.Size = UDim2.fromOffset(18, 18)
        beeImage.Position = UDim2.new(0.5, -5, 0.5, 0)
        beeImage.AnchorPoint = Vector2.new(0, 0.5)
        beeImage.BackgroundTransparency = 1
        beeImage.Image = getBeeIcon()
        beeImage.Parent = frame
        
        local levelLabel = Instance.new('TextLabel')
        levelLabel.Name = 'Level'
        levelLabel.Size = UDim2.new(0, 25, 1, 0)
        levelLabel.Position = UDim2.new(1, -30, 0, 0)
        levelLabel.BackgroundTransparency = 1
        levelLabel.Text = tostring(level)
        levelLabel.TextColor3 = isMaxed and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(255, 255, 255)
        levelLabel.TextSize = 16
        levelLabel.Font = Enum.Font.GothamBold
        levelLabel.TextStrokeTransparency = 0.5
        levelLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
        levelLabel.Parent = frame
        
        if isMaxed and isOwn then
            local maxText = Instance.new('TextLabel')
            maxText.Name = 'MaxText'
            maxText.Size = UDim2.new(1, 0, 0.4, 0)
            maxText.Position = UDim2.new(0, 0, 0, hasOwnerName and -40 or -20)
            maxText.BackgroundTransparency = 1
            maxText.Text = "MAX"
            maxText.TextColor3 = Color3.fromRGB(255, 50, 50)
            maxText.TextSize = 12
            maxText.Font = Enum.Font.GothamBold
            maxText.TextStrokeTransparency = 0.5
            maxText.TextStrokeColor3 = Color3.new(0, 0, 0)
            maxText.Parent = billboard
        end
        
        BeehiveReference[beehive] = {
            billboard = billboard,
            levelLabel = levelLabel,
            beehive = beehive,
            isMaxed = isMaxed,
            isOwn = isOwn
        }
        
        local function updateLevel()
            local level = beehive:GetAttribute("Level") or 0
            local isMaxed = level >= maxHiveLevel() and isOwn
            
            if isMaxed and isOwn then
                maxedBeehives[beehive] = true
                
                if not maxedNotificationSent[beehive] then
                    notif("Bee Keeper", "beehive is full (max)", 3)
                    maxedNotificationSent[beehive] = true
                end
                
                if BeehiveReference[beehive] and BeehiveReference[beehive].billboard then
                    local maxText = BeehiveReference[beehive].billboard:FindFirstChild("MaxText")
                    if not maxText then
                        maxText = Instance.new('TextLabel')
                        maxText.Name = 'MaxText'
                        maxText.Size = UDim2.new(1, 0, 0.4, 0)
                        maxText.Position = UDim2.new(0, 0, 0, hasOwnerName and -40 or -20)
                        maxText.BackgroundTransparency = 1
                        maxText.Text = "MAX"
                        maxText.TextColor3 = Color3.fromRGB(255, 50, 50)
                        maxText.TextSize = 12
                        maxText.Font = Enum.Font.GothamBold
                        maxText.TextStrokeTransparency = 0.5
                        maxText.TextStrokeColor3 = Color3.new(0, 0, 0)
                        maxText.Parent = BeehiveReference[beehive].billboard
                    end
                    
                    local frame = BeehiveReference[beehive].billboard:FindFirstChild("Frame")
                    if frame then
                        frame.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
                        frame.BackgroundTransparency = 1 - (BeehiveBackground.Enabled and 0.5 or 0)
                    end
                end
            else
                if isOwn then
                    maxedBeehives[beehive] = nil
                    maxedNotificationSent[beehive] = nil
                end
                
                if BeehiveReference[beehive] and BeehiveReference[beehive].billboard then
                    local maxText = BeehiveReference[beehive].billboard:FindFirstChild("MaxText")
                    if maxText then
                        maxText:Destroy()
                    end
                    
                    local frame = BeehiveReference[beehive].billboard:FindFirstChild("Frame")
                    if frame then
                        frame.BackgroundColor3 = Color3.fromHSV(BeehiveColor.Hue, BeehiveColor.Sat, BeehiveColor.Value)
                        frame.BackgroundTransparency = 1 - (BeehiveBackground.Enabled and BeehiveColor.Opacity or 0)
                    end
                end
            end
            
            if BeehiveReference[beehive] and BeehiveReference[beehive].levelLabel then
                BeehiveReference[beehive].levelLabel.Text = tostring(level)
            end
            
            if BeehiveReference[beehive] then
                BeehiveReference[beehive].isMaxed = isMaxed
            end
        end
        
        updateLevel()
        
        if isOwn then
            Beekeeper:Clean(beehive:GetAttributeChangedSignal("Level"):Connect(updateLevel))
        else
            Beekeeper:Clean(beehive:GetAttributeChangedSignal("Level"):Connect(function()
                local level = beehive:GetAttribute("Level") or 0
                if BeehiveReference[beehive] and BeehiveReference[beehive].levelLabel then
                    BeehiveReference[beehive].levelLabel.Text = tostring(level)
                end
            end))
        end
    end


    local function RemovedBeehive(beehive)
        if BeehiveReference[beehive] then
            BeehiveReference[beehive].billboard:Destroy()
            BeehiveReference[beehive] = nil
        end
    end

    local function getBeeId(v)
        if not v then return nil end

        local beeId = v:GetAttribute('BeeId')
        if beeId ~= nil then
            return beeId
        end

        local part = v.PrimaryPart or v:FindFirstChildWhichIsA('BasePart', true)
        return part and part:GetAttribute('BeeId')
    end

    isRealBee = function(v)
        local beeId = getBeeId(v)
        return beeId ~= nil and beeId > -1
    end

    local function setupBeesESP()
        for _, tagName in {'bee', 'MeadowBee', 'ChromaBee'} do
            for _, v in collectionService:GetTagged(tagName) do
                if v:IsA("Model") and v.PrimaryPart then
                    if isRealBee(v) then
                        AddedBee(v.PrimaryPart)
                    end
                end
            end

            Beekeeper:Clean(collectionService:GetInstanceAddedSignal(tagName):Connect(function(v)
                if v:IsA("Model") and v.PrimaryPart then
                    task.wait(0.1)
                    if isRealBee(v) then
                        AddedBee(v.PrimaryPart)
                    end
                end
            end))

            Beekeeper:Clean(collectionService:GetInstanceRemovedSignal(tagName):Connect(function(v)
                if v.PrimaryPart then
                    RemovedBee(v.PrimaryPart)
                end
            end))
        end
    end

    local function setupBeehiveESP()
        for _, beehive in collectionService:GetTagged('beehive') do
            AddedBeehive(beehive)
        end

        Beekeeper:Clean(collectionService:GetInstanceAddedSignal('beehive'):Connect(function(beehive)
            task.wait(0.1)
            AddedBeehive(beehive)
        end))

        Beekeeper:Clean(collectionService:GetInstanceRemovedSignal('beehive'):Connect(function(beehive)
            RemovedBeehive(beehive)
        end))
    end

    local function isHoldingBeeNet()
        if not store.hand or not store.hand.tool then return false end

        local name = store.hand.tool.Name

        return name == 'bee_net'
            or name == 'bee-net'
            or name == 'beekeeper_chroma_bee_net'
            or name == 'beekeeper_meadow_bee_net'
    end

	local function kitCollection(id, func, range, specific)
		repeat
			if entitylib.isAlive then
				local objs = type(id) == 'table' and id or collection(id, Beekeeper)
				local localPosition = entitylib.character.RootPart.Position
				for _, v in objs do
					if not Beekeeper.Enabled then break end
					local part = not v:IsA('Model') and v or v.PrimaryPart
					if part and (part.Position - localPosition).Magnitude <= range then
						local success, err = pcall(func, v)
						task.wait(0.02)
					end
				end
			end
			task.wait(0.05)
		until not Beekeeper.Enabled
	end

    local collectionThreads = {}

    local function startCollection()
        collectionRunning = true
        for _, tagName in {'bee', 'MeadowBee', 'ChromaBee'} do
            local thread = task.spawn(function()
                kitCollection(tagName, function(v)
                    if not isRealBee(v) then return end
                    if LimitToNet.Enabled and not isHoldingBeeNet() then return end
                    bedwars.Client:Get(remotes.BeePickup):SendToServer({beeId = getBeeId(v)})
                end, RangeSlider.Value, false)
            end)
            table.insert(collectionThreads, thread)
        end
        Beekeeper:Clean(function()
            for _, thread in collectionThreads do
                task.cancel(thread)
            end
            table.clear(collectionThreads)
        end)
    end

    local function startDeposit()
        depositRunning = true
        task.spawn(function()
            while depositRunning and Beekeeper.Enabled and AutoDeposit.Enabled do
                if not entitylib.isAlive then 
                    task.wait(0.1) 
                    continue 
                end
                
                local currentTool = store.hand and store.hand.tool
                if not currentTool or currentTool.Name ~= 'bee' then
                    task.wait(0.1)
                    continue
                end
                
                local localPosition = entitylib.character.RootPart.Position
                local range = DepositRange.Value
                local depositedThisCycle = false
                
                local availableBeehives = {}
                for _, beehive in collectionService:GetTagged('beehive') do
                    if isMyBeehive(beehive) and not maxedBeehives[beehive] then
                        local beehivePos = beehive.Position
                        local distance = (localPosition - beehivePos).Magnitude
                        
                        if distance <= range then
                            table.insert(availableBeehives, {
                                beehive = beehive,
                                distance = distance
                            })
                        end
                    end
                end
                
                table.sort(availableBeehives, function(a, b)
                    return a.distance < b.distance
                end)
                
                for _, beehiveData in ipairs(availableBeehives) do
                    if not depositRunning or not Beekeeper.Enabled or not AutoDeposit.Enabled then 
                        break 
                    end
                    local beehive = beehiveData.beehive
                    if maxedBeehives[beehive] then
                        continue
                    end
                    
                    local prompt = beehive:FindFirstChildOfClass("ProximityPrompt")
                    
                    if prompt and prompt.Enabled then
                        if DepositDelay.Enabled and DepositDelaySlider.Value > 0 then
                            local originalDuration = prompt.HoldDuration
                            prompt.HoldDuration = DepositDelaySlider.Value
                            
                            if fireproximityprompt then
                                fireproximityprompt(prompt)
                            else
                                prompt:InputHoldBegin()
                                task.wait(DepositDelaySlider.Value)
                                prompt:InputHoldEnd()
                            end
                            
                            task.wait(DepositDelaySlider.Value + 0.1)
                            prompt.HoldDuration = originalDuration
                        else
                            if fireproximityprompt then
                                fireproximityprompt(prompt)
                            else
                                prompt:InputHoldBegin()
                                prompt:InputHoldEnd()
                            end
                            task.wait(0.1)
                        end
                        
                        depositedThisCycle = true
                        break 
                    end
                end
                
                if not depositedThisCycle and #availableBeehives > 0 then
                    local allMaxed = true
                    for _, beehiveData in ipairs(availableBeehives) do
                        if not maxedBeehives[beehiveData.beehive] then
                            allMaxed = false
                            break
                        end
                    end
                    
                    if allMaxed then
                        notif("Bee Keeper", "all nearby beehives are full", 3)
                    end
                end
                
                task.wait(depositedThisCycle and 0.3 or 0.2)
            end
            depositRunning = false
        end)
    end

    Beekeeper = vape.Categories.Kits:CreateModule({
        Name = 'AutoBeekeeper',
        Function = function(callback)
            if callback then
                if ESPToggle.Enabled then
                    if BeesESP.Enabled then
                        setupBeesESP()
                    end
                    if BeehiveESP.Enabled then
                        setupBeehiveESP()
                    end
                end
                
                if CollectionToggle.Enabled then
                    startCollection()
                end
                
                if AutoDeposit.Enabled then
                    startDeposit()
                end
                
                local _bkLastUpdate = 0
                Beekeeper:Clean(runService.RenderStepped:Connect(function()
                    if not ESPToggle.Enabled then return end
                    local _now = tick()
                    if _now - _bkLastUpdate < 0.1 then return end
                    _bkLastUpdate = _now
                    
                    for v, billboard in pairs(BeesReference) do
                        if not v or not v.Parent then
                            RemovedBee(v)
                            continue
                        end

                        local shouldShow = true

                        if ESPLimitToNet.Enabled and not isHoldingBeeNet() then
                            shouldShow = false
                        end

                        billboard.Enabled = shouldShow
                    end
                    
                    for beehive, ref in pairs(BeehiveReference) do
                        if not beehive or not beehive.Parent then
                            RemovedBeehive(beehive)
                            continue
                        end

                        local shouldShow = true

                        if ESPLimitToNet.Enabled and not isHoldingBeeNet() then
                            shouldShow = false
                        end

                        if ref.billboard then
                            ref.billboard.Enabled = shouldShow
                        end
                    end
                end))
            else
                collectionRunning = false
                depositRunning = false
                BeesFolder:ClearAllChildren()
                BeehiveFolder:ClearAllChildren()
                table.clear(BeesReference)
                table.clear(BeehiveReference)
                table.clear(spawnQueue)
                lastNotification = 0
            end
        end,
    })
    
    CollectionToggle = Beekeeper:CreateToggle({
        Name = 'Auto Collect',
        Default = true,
        Function = function(callback)
            if LimitToNet and LimitToNet.Object then LimitToNet.Object.Visible = callback end
            if CollectionDelay and CollectionDelay.Object then CollectionDelay.Object.Visible = callback end
            if DelaySlider and DelaySlider.Object then DelaySlider.Object.Visible = (callback and CollectionDelay.Enabled) end
            if RangeSlider and RangeSlider.Object then RangeSlider.Object.Visible = callback end
            
            if callback and Beekeeper.Enabled then
                startCollection()
            else
                collectionRunning = false
            end
        end
    })
    
    LimitToNet = Beekeeper:CreateToggle({
        Name = 'Limit to Net',
        Default = false,
    })
    
    CollectionDelay = Beekeeper:CreateToggle({
        Name = 'Collection Delay',
        Default = false,
        Function = function(callback)
            if DelaySlider and DelaySlider.Object then
                DelaySlider.Object.Visible = callback
            end
        end
    })
    
    DelaySlider = Beekeeper:CreateSlider({
        Name = 'Delay',
        Min = 0,
        Max = 2,
        Default = 0.5,
        Decimal = 10,
        Suffix = 's',
    })
    
    RangeSlider = Beekeeper:CreateSlider({
        Name = 'Range',
        Min = 1, 
        Max = 10,
        Default = 10,
        Decimal = 1,
        Suffix = ' studs',
    })
    
    ESPToggle = Beekeeper:CreateToggle({
        Name = 'ESP',
        Default = true,
		Function = function(callback)
			if BeesESP and BeesESP.Object then BeesESP.Object.Visible = callback end
			if BeehiveESP and BeehiveESP.Object then BeehiveESP.Object.Visible = callback end
			if ESPLimitToNet and ESPLimitToNet.Object then ESPLimitToNet.Object.Visible = callback end

			if not callback then
				if BeesNotify and BeesNotify.Object then BeesNotify.Object.Visible = false end
				if BeesBackground and BeesBackground.Object then BeesBackground.Object.Visible = false end
				if BeesColor and BeesColor.Object then BeesColor.Object.Visible = false end
				if ShowOtherBeehives and ShowOtherBeehives.Object then ShowOtherBeehives.Object.Visible = false end
				if BeehiveBackground and BeehiveBackground.Object then BeehiveBackground.Object.Visible = false end
				if BeehiveColor and BeehiveColor.Object then BeehiveColor.Object.Visible = false end
			else
				if BeesESP and BeesESP.Enabled then
					if BeesNotify and BeesNotify.Object then BeesNotify.Object.Visible = true end
					if BeesBackground and BeesBackground.Object then BeesBackground.Object.Visible = true end
					if BeesColor and BeesColor.Object then BeesColor.Object.Visible = BeesBackground.Enabled end
				end
				if BeehiveESP and BeehiveESP.Enabled then
					if ShowOtherBeehives and ShowOtherBeehives.Object then ShowOtherBeehives.Object.Visible = true end
					if BeehiveBackground and BeehiveBackground.Object then BeehiveBackground.Object.Visible = true end
					if BeehiveColor and BeehiveColor.Object then BeehiveColor.Object.Visible = BeehiveBackground.Enabled end
				end
			end

			if Beekeeper.Enabled then
				if callback then
					if BeesESP.Enabled then setupBeesESP() end
					if BeehiveESP.Enabled then setupBeehiveESP() end
				else
					BeesFolder:ClearAllChildren()
					BeehiveFolder:ClearAllChildren()
					table.clear(BeesReference)
					table.clear(BeehiveReference)
				end
			end
		end
    })
    
    ESPLimitToNet = Beekeeper:CreateToggle({
        Name = 'Limit to Net',
        Default = false,
    })
    
    BeesESP = Beekeeper:CreateToggle({
        Name = 'Bees',
        Default = false,
        Function = function(callback)
            if BeesNotify and BeesNotify.Object then BeesNotify.Object.Visible = callback end
            if BeesBackground and BeesBackground.Object then BeesBackground.Object.Visible = callback end
            if BeesColor and BeesColor.Object then BeesColor.Object.Visible = callback end
            
            if Beekeeper.Enabled and ESPToggle.Enabled then
                if callback then setupBeesESP() else
                    BeesFolder:ClearAllChildren()
                    table.clear(BeesReference)
                end
            end
        end
    })
    
    BeesNotify = Beekeeper:CreateToggle({
        Name = 'Notify',
        Default = false,
    })
    
    BeesBackground = Beekeeper:CreateToggle({
        Name = 'Background',
        Default = true,
        Function = function(callback)
            if BeesColor and BeesColor.Object then BeesColor.Object.Visible = callback end
            for _, v in BeesReference do
                if v and v:FindFirstChild("ImageLabel") then
                    v.ImageLabel.BackgroundTransparency = 1 - (callback and BeesColor.Opacity or 0)
                    if v:FindFirstChild("Blur") then
                        v.Blur.Visible = callback
                    end
                end
            end
        end
    })
    
	BeesColor = Beekeeper:CreateColorSlider({
		Name = 'Background Color',
		DefaultValue = 0,
		DefaultOpacity = 0.5,
		Function = function(hue, sat, val, opacity)
			for _, v in BeesReference do
				if v and v:FindFirstChild("ImageLabel") then
					v.ImageLabel.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
					v.ImageLabel.BackgroundTransparency = 1 - opacity
				end
			end
		end,
		Darker = true
	})
    
    BeehiveESP = Beekeeper:CreateToggle({
        Name = 'Beehives',
        Default = false,
        Function = function(callback)
            if ShowOtherBeehives and ShowOtherBeehives.Object then ShowOtherBeehives.Object.Visible = callback end
            if BeehiveBackground and BeehiveBackground.Object then BeehiveBackground.Object.Visible = callback end
            if BeehiveColor and BeehiveColor.Object then BeehiveColor.Object.Visible = callback end
            
            if Beekeeper.Enabled and ESPToggle.Enabled then
                if callback then setupBeehiveESP() else
                    BeehiveFolder:ClearAllChildren()
                    table.clear(BeehiveReference)
                end
            end
        end
    })
    
    ShowOtherBeehives = Beekeeper:CreateToggle({
        Name = 'Show Others',
        Default = false,
        Function = function(callback)
            if Beekeeper.Enabled and ESPToggle.Enabled and BeehiveESP.Enabled then
                BeehiveFolder:ClearAllChildren()
                table.clear(BeehiveReference)
                setupBeehiveESP()
            end
        end
    })
    
    BeehiveBackground = Beekeeper:CreateToggle({
        Name = 'Beehive Background',
        Default = true,
        Function = function(callback)
            if BeehiveColor and BeehiveColor.Object then BeehiveColor.Object.Visible = callback end
            for _, ref in BeehiveReference do
                if ref and ref.billboard then
                    local frame = ref.billboard:FindFirstChild("Frame")
                    if frame then
                        if ref.isMaxed and ref.isOwn then
                            frame.BackgroundTransparency = 1 - (callback and 0.5 or 0)
                        else
                            frame.BackgroundTransparency = 1 - (callback and BeehiveColor.Opacity or 0)
                        end
                    end
                    if ref.billboard:FindFirstChild("Blur") then
                        ref.billboard.Blur.Visible = callback
                    end
                end
            end
        end
    })
    
    BeehiveColor = Beekeeper:CreateColorSlider({
        Name = 'Beehive Color',
        DefaultValue = 0,
        DefaultOpacity = 0.5,
        Function = function(hue, sat, val, opacity)
            for _, ref in BeehiveReference do
                if ref and ref.billboard then
                    local frame = ref.billboard:FindFirstChild("Frame")
                    if frame and not (ref.isMaxed and ref.isOwn) then
                        frame.BackgroundColor3 = Color3.fromHSV(hue, sat, val)
                        frame.BackgroundTransparency = 1 - opacity
                    end
                end
            end
        end,
        Darker = true
    })
    
    AutoDeposit = Beekeeper:CreateToggle({
        Name = 'Auto Deposit',
        Default = false,
		Function = function(callback)
			if DepositDelay and DepositDelay.Object then DepositDelay.Object.Visible = callback end
			if DepositDelaySlider and DepositDelaySlider.Object then DepositDelaySlider.Object.Visible = (callback and DepositDelay.Enabled) end
			if DepositRange and DepositRange.Object then DepositRange.Object.Visible = callback end
			if HiveLimit and HiveLimit.Object then HiveLimit.Object.Visible = callback end
			
			if not callback then
				if DepositDelaySlider and DepositDelaySlider.Object then DepositDelaySlider.Object.Visible = false end
			end

			if callback and Beekeeper.Enabled then
				startDeposit()
			else
				depositRunning = false
			end
		end
    })
    
    DepositDelay = Beekeeper:CreateToggle({
        Name = 'Deposit Delay',
        Default = false,
        Function = function(callback)
            if DepositDelaySlider and DepositDelaySlider.Object then
                DepositDelaySlider.Object.Visible = callback
            end
        end
    })
    
    DepositDelaySlider = Beekeeper:CreateSlider({
        Name = 'Deposit Delay',
        Min = 0,
        Max = 2,
        Default = 0.5,
        Decimal = 10,
        Suffix = 's',
    })
    
    DepositRange = Beekeeper:CreateSlider({
        Name = 'Deposit Range',
        Min = 1,
        Max = 10,
        Default = 10,
        Decimal = 1,
        Suffix = ' studs',
    })
    
    HiveLimit = Beekeeper:CreateSlider({
        Name = 'Hive Limit',
        Min = 1,
        Max = 20,
        Default = 12,
        Decimal = 1,
        Suffix = ' bees',
        Function = function()
            table.clear(maxedBeehives)
            table.clear(maxedNotificationSent)
        end
    })
	task.defer(function()
		if HiveLimit and HiveLimit.Object then HiveLimit.Object.Visible = AutoDeposit.Enabled end
		if DelaySlider and DelaySlider.Object then DelaySlider.Object.Visible = CollectionDelay.Enabled end
		if not ESPToggle.Enabled or not BeesESP.Enabled then
			if BeesNotify and BeesNotify.Object then BeesNotify.Object.Visible = false end
			if BeesBackground and BeesBackground.Object then BeesBackground.Object.Visible = false end
			if BeesColor and BeesColor.Object then BeesColor.Object.Visible = false end
		else
			if BeesColor and BeesColor.Object then BeesColor.Object.Visible = BeesBackground.Enabled end
		end

		if not ESPToggle.Enabled or not BeehiveESP.Enabled then
			if ShowOtherBeehives and ShowOtherBeehives.Object then ShowOtherBeehives.Object.Visible = false end
			if BeehiveBackground and BeehiveBackground.Object then BeehiveBackground.Object.Visible = false end
			if BeehiveColor and BeehiveColor.Object then BeehiveColor.Object.Visible = false end
		else
			if BeehiveColor and BeehiveColor.Object then BeehiveColor.Object.Visible = BeehiveBackground.Enabled end
		end

		if AutoDeposit and not AutoDeposit.Enabled then
			if DepositDelay and DepositDelay.Object then DepositDelay.Object.Visible = false end
			if DepositDelaySlider and DepositDelaySlider.Object then DepositDelaySlider.Object.Visible = false end
			if DepositRange and DepositRange.Object then DepositRange.Object.Visible = false end
		end

		if DepositDelaySlider and DepositDelaySlider.Object then
			DepositDelaySlider.Object.Visible = (AutoDeposit.Enabled and DepositDelay.Enabled)
		end
	end)
end)

run(function()
    local KitESP
    local Notify, Background, BackgroundColor, Sizeable, SizeSlider
    local Distance, DistanceScale, DistanceColor, TextShadow
    local Scale, IconScale, Boxes, BoxStyle, BoxColor, BoxThickness
    local GargoyleStatues, TaliyahEggs, GroveOrbs
    local tracked = {}
    local subscriptions = {}
    local folder = Instance.new('Folder')
    folder.Name = 'Aerov4KitESP'
    folder.Parent = vape.gui
    local overlay
    local generation = 0
    local sourceKey = ''

    local kitTags = {
        alchemist = {
            {'alchemist_ingedients', 'wild_flower'}
        },
        beekeeper = {
            {'bee', 'bee'}
        },
        bigman = {
            {'treeOrb', 'natures_essence_1'}
        },
        black_market_trader = {
            {'shadow_coin', 'shadow_coin'}
        },
        gargoyle = {
            {'gargoyle_statue', 'gargoyle_statue', nil, 'GargoyleStatueFigure'}
        },
        ghost_catcher = {
            {'ghost', 'ghost_orb'}
        },
        metal_detector = {
            {'hidden-metal', 'iron'}
        },
        sheep_herder = {
            {'SheepModel', 'purple_hay_bale', 'folder'}
        },
        sorcerer = {
            {'alchemy_crystal', 'wild_flower'}
        },
        spirit_gardener = {
            {'spirit_gardener_energy', 'rbxassetid://77085257111781'}
        },
        star_collector = {
            {'stars', 'crit_star'}
        },
        taliyah = {
            {'HarvestableCrop', 'chicken_egg_block', nil, nil, 'chicken_egg_block'}
        },
        miner = {
            {'petrified-player', 'large_rock'}
        },
        trapper = {
            {'snap_trap', 'snap_trap'}
        },
        mage = {
            {'ElementTome', 'mage_spellbook'}
        }
    }

    local workspaceModels = {
        necromancer = {
            {'Gravestone', 'rbxassetid://6307844310'}
        },
        battery = {
            {'Open', 'rbxassetid://10159166528'}
        }
    }

    local farmCrops = {
        farmer_cletus = {
            {'carrot', 'carrot_seeds'},
            {'melon', 'melon_seeds'},
            {'pumpkin', 'pumpkin_seeds'}
        }
    }

    local function partOf(obj)
        if not obj or not obj.Parent then
            return nil
        end

        if obj:IsA('BasePart') then
            return obj
        end

        if obj:IsA('Model') then
            return obj.PrimaryPart
                or obj:FindFirstChild('Root', true)
                or obj:FindFirstChildWhichIsA('BasePart', true)
        end

        return obj:FindFirstChildWhichIsA('BasePart', true)
    end

    local function ownedMiner(obj)
        local team = obj:GetAttribute('Team')
            or obj:GetAttribute('TeamId')

        local myTeam = lplr:GetAttribute('Team')
            or lplr:GetAttribute('TeamId')

        if team and myTeam
            and tostring(team) == tostring(myTeam) then
            return true
        end

        local owner = obj:GetAttribute('PlacedByUserId')

        if owner then
            local player = playersService:GetPlayerByUserId(
                tonumber(owner) or -1
            )

            if player then
                return player:GetAttribute('Team') == lplr:GetAttribute('Team')
            end
        end

        return false
    end

    local function validBee(obj)
        if not obj:IsA('Model') then
            return false
        end

        local id = obj:GetAttribute('BeeId')
        local part = partOf(obj)

        if id == nil and part then
            id = part:GetAttribute('BeeId')
        end

        return type(id) == 'number' and id >= 0
    end

    local function imageOf(obj, itemName)
        if itemName:sub(1, 13) == 'rbxassetid://' then
            return itemName
        end

        if itemName == 'wild_flower' then
            if obj.Name == 'Mushrooms' then
                itemName = 'mushrooms'
            elseif obj.Name == 'Thorns' then
                itemName = 'thorns'
            end
        elseif itemName == 'crit_star' then
            local name = (
                obj:IsA('Model') and obj.Name
                or (obj.Parent and obj.Parent.Name)
                or obj.Name
            ):lower()

            if name:find('vitality', 1, true) then
                itemName = 'vitality_star'
            end
        end

        local ok, icon = pcall(
            bedwars.getIcon,
            {itemType = itemName},
            true
        )

        return ok and type(icon) == 'string' and icon or ''
    end

    local function bind(signal, fn)
        local conn = signal:Connect(fn)
        table.insert(subscriptions, conn)
        return conn
    end

    local function remove(obj)
        local record = tracked[obj]
        if not record then return end

        tracked[obj] = nil

        if record.ancestry then
            record.ancestry:Disconnect()
        end

        if record.billboard then
            record.billboard:Destroy()
        end

        if record.box then
            record.box:Destroy()
        end
    end

    local function clear()
        for _, conn in subscriptions do
            conn:Disconnect()
        end

        table.clear(subscriptions)

        for obj in tracked do
            remove(obj)
        end
    end

    local function getIconSize()
        local base = Sizeable.Enabled and SizeSlider.Value or 36

        return math.max(
            8,
            base * Scale.Value * IconScale.Value
        )
    end

    local function style(record)
        if not record.billboard or not record.billboard.Parent then
            return
        end

        local size = getIconSize()

        record.billboard.Size = UDim2.fromOffset(size, size)

        record.background.BackgroundColor3 = Color3.fromHSV(
            BackgroundColor.Hue,
            BackgroundColor.Sat,
            BackgroundColor.Value
        )

        record.background.BackgroundTransparency =
            Background.Enabled and (1 - BackgroundColor.Opacity) or 1

        record.image.Size = UDim2.fromScale(0.9, 0.9)

        record.distance.Visible = Distance.Enabled

        record.distance.TextColor3 = Color3.fromHSV(
            DistanceColor.Hue,
            DistanceColor.Sat,
            DistanceColor.Value
        )

        record.distance.TextStrokeTransparency =
            TextShadow.Enabled and 0.4 or 1

        record.distance.TextSize = math.max(
            10,
            12 * DistanceScale.Value * Scale.Value
        )
    end

    local function add(obj, itemName)
        if tracked[obj] or not obj or not obj.Parent then
            return
        end

        local part = partOf(obj)
        if not part then return end

        if itemName == 'bee' and not validBee(obj) then
            return
        end

        if itemName == 'large_rock' and ownedMiner(obj) then
            return
        end

        local gui = Instance.new('BillboardGui')
        gui.Name = 'KitESP_' .. itemName
        gui.Adornee = part
        gui.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
        gui.AlwaysOnTop = true
        gui.Size = UDim2.fromOffset(36, 36)
        gui.Parent = folder
        local bg = Instance.new('Frame')
        bg.Size = UDim2.fromScale(1, 1)
        bg.BorderSizePixel = 0
        bg.Parent = gui
        local corner = Instance.new('UICorner')
        corner.CornerRadius = UDim.new(0, 5)
        corner.Parent = bg
        local icon = Instance.new('ImageLabel')
        icon.BackgroundTransparency = 1
        icon.AnchorPoint = Vector2.new(0.5, 0.5)
        icon.Position = UDim2.fromScale(0.5, 0.5)
        icon.ScaleType = Enum.ScaleType.Fit
        icon.Image = imageOf(obj, itemName)
        icon.Parent = bg
        local text = Instance.new('TextLabel')
        text.BackgroundTransparency = 1
        text.AnchorPoint = Vector2.new(0.5, 0)
        text.Position = UDim2.new(0.5, 0, 1, 2)
        text.Size = UDim2.fromOffset(120, 22)
        text.Font = Enum.Font.GothamBold
        text.Text = ''
        text.Parent = bg

        local record = {
            billboard = gui,
            background = bg,
            image = icon,
            distance = text,
            part = part
        }

        tracked[obj] = record

        record.ancestry = obj.AncestryChanged:Connect(function()
            if not obj:IsDescendantOf(workspace) then
                remove(obj)
            end
        end)

        style(record)

        if Notify.Enabled then
            vape:CreateNotification(
                'KitESP',
                'New object: ' .. obj.Name,
                2
            )
        end
    end

    local function watchTag(tag, icon, filterName)
        local function added(obj)
            if not filterName or obj.Name == filterName then
                add(obj, icon)
            end
        end

        bind(collectionService:GetInstanceAddedSignal(tag), added)
        bind(collectionService:GetInstanceRemovedSignal(tag), remove)

        for _, obj in collectionService:GetTagged(tag) do
            added(obj)
        end
    end

    local function watchFolder(name, icon)
        local watchedFolders = {}

        local function added(folder)
            if watchedFolders[folder] then return end
            watchedFolders[folder] = true

            bind(folder.ChildAdded, function(child)
                add(child, icon)
            end)

            bind(folder.ChildRemoved, remove)

            for _, child in folder:GetChildren() do
                add(child, icon)
            end
        end

        local existing = workspace:FindFirstChild(name)

        if existing then
            added(existing)
        end

        bind(workspace.ChildAdded, function(obj)
            if obj.Name == name then
                added(obj)
            end
        end)
    end

    local function watchModel(name, icon)
        local function added(obj)
            if obj:IsA('Model') and obj.Name == name then
                add(obj, icon)
            end
        end

        bind(workspace.ChildAdded, added)
        bind(workspace.ChildRemoved, remove)

        for _, obj in workspace:GetChildren() do
            added(obj)
        end
    end

    local function watchDescendant(name, icon, token)
        local function added(obj)
            if obj:IsA('BasePart') and obj.Name == name then
                add(obj, icon)
            end
        end

        bind(workspace.DescendantAdded, added)
        bind(workspace.DescendantRemoving, remove)

        task.spawn(function()
            local pending = {workspace}
            local scanned = 0

            while #pending > 0
                and KitESP.Enabled
                and generation == token do

                local node = table.remove(pending)

                for _, child in node:GetChildren() do
                    added(child)
                    table.insert(pending, child)
                    scanned += 1
                end

                if scanned >= 300 then
                    scanned = 0
                    task.wait()
                end
            end
        end)
    end

    local function refreshSources()
        local kits = getLocalKits()
        local kitSeen = {}

        for _, kit in kits do
            kitSeen[kit] = true
        end

        if store.equippedKit
            and store.equippedKit ~= ''
            and store.equippedKit ~= 'none' then

            kitSeen[store.equippedKit] = true
        end

        local ordered = {}

        for name in kitSeen do
            table.insert(ordered, name)
        end

        table.sort(ordered)

        local key = table.concat(ordered, ',') .. ':'
            .. tostring(GargoyleStatues.Enabled) .. ':'
            .. tostring(TaliyahEggs.Enabled) .. ':'
            .. tostring(GroveOrbs.Enabled)

        if key == sourceKey then return end

        sourceKey = key
        generation += 1

        local token = generation

        clear()

        if GargoyleStatues.Enabled then
            kitSeen.gargoyle = true
        end

        if TaliyahEggs.Enabled then
            kitSeen.taliyah = true
        end

        if GroveOrbs.Enabled then
            kitSeen.spirit_gardener = true
        end

        local activeTags = {}

        for kit in kitSeen do
            for _, def in (kitTags[kit] or {}) do
                local tag = def[1]
                local icon = def[2]
                local mode = def[3]
                local altTag = def[4]
                local filter = def[5]

                local keyName = tag .. ':' .. tostring(filter)

                if mode == 'folder' then
                    watchFolder(tag, icon)
                elseif not activeTags[keyName] then
                    activeTags[keyName] = true

                    watchTag(tag, icon, filter)

                    if altTag then
                        watchTag(altTag, icon)
                    end

                    if tag == 'bee' then
                        watchTag('MeadowBee', icon)
                        watchTag('ChromaBee', icon)
                    end
                end
            end

            for _, def in (workspaceModels[kit] or {}) do
                watchModel(def[1], def[2])
            end

            for _, def in (farmCrops[kit] or {}) do
                watchDescendant(def[1], def[2], token)
            end
        end
    end

    local function makeBox(record)
        if not overlay or record.box then return end
        local box = Instance.new('Frame')
        box.BackgroundTransparency = 1
        box.BorderSizePixel = 0
        box.Visible = false
        box.Parent = overlay
        local stroke = Instance.new('UIStroke')
        stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        stroke.Parent = box
        local round = Instance.new('UICorner')
        round.CornerRadius = UDim.new(0, 7)
        round.Parent = box

        local corners = {}

        for i = 1, 8 do
            local line = Instance.new('Frame')
            line.BorderSizePixel = 0
            line.Visible = false
            line.Parent = box
            corners[i] = line
        end

        record.box = box
        record.stroke = stroke
        record.round = round
        record.corners = corners
    end

    local function drawBox(obj, record, camera)
        local part = partOf(obj)
        if not part then return end

        local cf, size

        if obj:IsA('Model') then
            local ok, a, b = pcall(obj.GetBoundingBox, obj)

            if ok then
                cf, size = a, b
            end
        end

        cf = cf or part.CFrame
        size = size or part.Size
        local half = size * 0.5
        local minX, minY = math.huge, math.huge
        local maxX, maxY = -math.huge, -math.huge

        for x = -1, 1, 2 do
            for y = -1, 1, 2 do
                for z = -1, 1, 2 do
                    local point = cf:PointToWorldSpace(
                        Vector3.new(
                            half.X * x,
                            half.Y * y,
                            half.Z * z
                        )
                    )

                    local screen = camera:WorldToViewportPoint(point)

                    if screen.Z <= 0 then
                        record.box.Visible = false
                        return
                    end

                    minX = math.min(minX, screen.X)
                    minY = math.min(minY, screen.Y)
                    maxX = math.max(maxX, screen.X)
                    maxY = math.max(maxY, screen.Y)
                end
            end
        end

        if maxX < 0 or maxY < 0
            or minX > camera.ViewportSize.X
            or minY > camera.ViewportSize.Y then

            record.box.Visible = false
            return
        end

        record.box.Visible = true
        record.box.Position = UDim2.fromOffset(minX, minY)
        record.box.Size = UDim2.fromOffset(
            maxX - minX,
            maxY - minY
        )

        record.stroke.Color = Color3.fromHSV(
            BoxColor.Hue,
            BoxColor.Sat,
            BoxColor.Value
        )

        local cornersMode = BoxStyle.Value == 'Corners'
        record.stroke.Enabled = not cornersMode
        record.stroke.Thickness = BoxThickness.Value

        record.round.CornerRadius = UDim.new(
            0,
            BoxStyle.Value == 'Rounded' and 7 or 0
        )

        local cornerLength = math.max(
            3,
            math.min(
                (maxX - minX) * 0.25,
                (maxY - minY) * 0.25,
                14
            )
        )

        local thickness = BoxThickness.Value

        local positions = {
            {0, 0, cornerLength, thickness},
            {0, 0, thickness, cornerLength},
            {1, 0, cornerLength, thickness, true},
            {1, 0, thickness, cornerLength, true},
            {0, 1, cornerLength, thickness, false, true},
            {0, 1, thickness, cornerLength, false, true},
            {1, 1, cornerLength, thickness, true, true},
            {1, 1, thickness, cornerLength, true, true}
        }

        local tint = record.stroke.Color

        for i, line in record.corners do
            line.Visible = cornersMode
            line.BackgroundColor3 = tint

            local pos = positions[i]

            line.AnchorPoint = Vector2.new(
                pos[5] and 1 or 0,
                pos[6] and 1 or 0
            )

            line.Position = UDim2.fromScale(pos[1], pos[2])
            line.Size = UDim2.fromOffset(pos[3], pos[4])
        end
    end

    KitESP = vape.Categories.Kits:CreateModule({
        Name = 'KitESP',

        Tooltip = 'ESP for kit objects, Gargoyle statues, Taliyah eggs, and Grove orbs',

        Function = function(enabled)
            generation += 1

            if not enabled then
                clear()

                if overlay then
                    overlay:Destroy()
                    overlay = nil
                end

                sourceKey = ''
                return
            end

            overlay = Instance.new('Frame')
            overlay.Name = 'Aerov4KitESPBoxes'
            overlay.BackgroundTransparency = 1
            overlay.Size = UDim2.fromScale(1, 1)
            overlay.Parent = vape.gui

            KitESP:Clean(overlay)

            task.spawn(function()
                local lastBox = 0

                while KitESP.Enabled do
                    local ok, err = pcall(refreshSources)

                    if not ok then
                        warn('kitesp - source refresh: ' .. tostring(err))
                    end

                    for obj, record in tracked do
                        if not obj.Parent then
                            remove(obj)
                        else
                            local base = partOf(obj)

                            if base then
                                record.part = base
                                record.billboard.Adornee = base

                                if Distance.Enabled
                                    and entitylib.isAlive
                                    and entitylib.character.RootPart then

                                    record.distance.Text = string.format(
                                        '%.0f studs',
                                        (
                                            base.Position
                                            - entitylib.character.RootPart.Position
                                        ).Magnitude
                                    )
                                else
                                    record.distance.Text = ''
                                end
                            end
                        end
                    end

                    if Boxes.Enabled
                        and os.clock() - lastBox >= 1 / 30 then

                        local camera = workspace.CurrentCamera

                        if camera then
                            for obj, record in tracked do
                                makeBox(record)

                                if record.box then
                                    drawBox(obj, record, camera)
                                end
                            end
                        end

                        lastBox = os.clock()
                    elseif not Boxes.Enabled then
                        for _, record in tracked do
                            if record.box then
                                record.box.Visible = false
                            end
                        end
                    end

                    task.wait(Boxes.Enabled and 1 / 30 or 0.1)
                end
            end)
        end
    })

    local function restyle()
        for _, record in tracked do
            style(record)
        end
    end

    Notify = KitESP:CreateToggle({
        Name = 'Notify',
        Default = false
    })

    Background = KitESP:CreateToggle({
        Name = 'Background',
        Default = true,
        Function = function(value)
            if BackgroundColor and BackgroundColor.Object then
                BackgroundColor.Object.Visible = value
            end

            restyle()
        end
    })

    BackgroundColor = KitESP:CreateColorSlider({
        Name = 'Background Color',
        DefaultValue = 0,
        DefaultOpacity = 0.5,
        Darker = true,
        Function = restyle
    })

    Sizeable = KitESP:CreateToggle({
        Name = 'Sizeable',
        Default = false,
        Function = function(value)
            if SizeSlider and SizeSlider.Object then
                SizeSlider.Object.Visible = value
            end

            restyle()
        end
    })

    SizeSlider = KitESP:CreateSlider({
        Name = 'Size',
        Min = 10,
        Max = 80,
        Default = 36,
        Darker = true,
        Visible = false,
        Function = restyle
    })

    Distance = KitESP:CreateToggle({
        Name = 'Distance',
        Function = function(value)
            for _, control in {DistanceScale, DistanceColor} do
                if control and control.Object then
                    control.Object.Visible = value
                end
            end

            restyle()
        end
    })

    DistanceScale = KitESP:CreateSlider({
        Name = 'Distance scale',
        Min = 0.1,
        Max = 2,
        Default = 1,
        Decimal = 10,
        Darker = true,
        Visible = false,
        Function = restyle
    })

    DistanceColor = KitESP:CreateColorSlider({
        Name = 'Distance color',
        DefaultSat = 0,
        DefaultValue = 0.85,
        Darker = true,
        Visible = false,
        Function = restyle
    })

    TextShadow = KitESP:CreateToggle({
        Name = 'Text shadow',
        Default = true,
        Function = restyle
    })

    Scale = KitESP:CreateSlider({
        Name = 'Scale',
        Min = 0.1,
        Max = 1.5,
        Default = 1,
        Decimal = 10,
        Function = restyle
    })

    IconScale = KitESP:CreateSlider({
        Name = 'Icon scale',
        Min = 0.2,
        Max = 2,
        Default = 1,
        Decimal = 10,
        Function = restyle
    })

    Boxes = KitESP:CreateToggle({
        Name = 'Boxes',
        Function = function(value)
            for _, control in {BoxStyle, BoxColor, BoxThickness} do
                if control and control.Object then
                    control.Object.Visible = value
                end
            end
        end
    })
    BoxStyle = KitESP:CreateDropdown({
        Name = 'Box style',
        List = {'Corners', 'Full', 'Rounded'},
        Default = 'Corners',
        Darker = true,
        Visible = false
    })
    BoxColor = KitESP:CreateColorSlider({
        Name = 'Box color',
        DefaultSat = 0,
        Darker = true,
        Visible = false
    })
    BoxThickness = KitESP:CreateSlider({
        Name = 'Box thickness',
        Min = 1,
        Max = 4,
        Default = 1,
        Darker = true,
        Visible = false,
        Suffix = 'px'
    })
    GargoyleStatues = KitESP:CreateToggle({
        Name = 'Gargoyle statues',
    })
    TaliyahEggs = KitESP:CreateToggle({
        Name = 'Taliyah eggs',
    })
    GroveOrbs = KitESP:CreateToggle({
        Name = 'Grove orbs',
    })

    vape:Clean(function()
        generation += 1
        clear()

        if overlay then
            overlay:Destroy()
            overlay = nil
        end

        folder:Destroy()
    end)

    task.defer(function()
        if BackgroundColor and BackgroundColor.Object then
            BackgroundColor.Object.Visible = Background.Enabled
        end
    end)
end)

run(function()
	local AutoKit
	local Legit
	local Targets
	local Toggles = {}
	local Running = {}
	local netFolder, abilityRemote

	local function getNet(name)
		if not netFolder then
			pcall(function()
				netFolder = getNetManaged()
			end)
		end
		return netFolder and netFolder:FindFirstChild(name)
	end

	local function useAbility(name, data)
		if not abilityRemote then
			pcall(function()
				abilityRemote = replicatedStorage['events-@easy-games/game-core:shared/game-core-networking@getEvents.Events'].useAbility
			end)
		end
		if abilityRemote then
			pcall(function()
				if data ~= nil then
					abilityRemote:FireServer(name, data)
				else
					abilityRemote:FireServer(name)
				end
			end)
		end
	end

	local function range(legit, blatant)
		return Legit.Enabled and legit or blatant
	end

	local function NewSession()
		local Session = {Tasks = {}, Active = true}

		function Session:Clean(Task)
			table.insert(self.Tasks, Task)
			return Task
		end

		function Session:Stop()
			self.Active = false
			if self.Thread and coroutine.status(self.Thread) ~= 'dead' then
				pcall(task.cancel, self.Thread)
			end
			for i = #self.Tasks, 1, -1 do
				local Task = self.Tasks[i]
				pcall(function()
					if type(Task) == 'function' then
						Task()
					elseif typeof(Task) == 'RBXScriptConnection' then
						Task:Disconnect()
					elseif typeof(Task) == 'Instance' then
						Task:Destroy()
					elseif type(Task) == 'table' then
						if Task.Disconnect then Task:Disconnect() elseif Task.Destroy then Task:Destroy() end
					end
				end)
			end
			table.clear(self.Tasks)
		end

		return Session
	end

	local function findTarget(dist, extra)
		if not entitylib.isAlive then return nil end
		local options = {
			Range = dist,
			Part = 'RootPart',
			Players = Targets.Players.Enabled,
			NPCs = Targets.NPCs.Enabled,
			Wallcheck = Targets.Walls.Enabled or nil,
			Sort = sortmethods.Distance
		}
		for k, v in extra or {} do
			options[k] = v
		end
		return entitylib.EntityPosition(options)
	end

	local function KitCollection(Session, Tag, Range, Callback)
		local Objects = type(Tag) == 'table' and Tag or collection(Tag, Session)
		repeat
			if entitylib.isAlive then
				local here = entitylib.character.RootPart.Position
				for _, v in Objects do
					if not Session.Active then break end
					local part = typeof(v) == 'Instance' and (v:IsA('BasePart') and v or (v:IsA('Model') and (v.PrimaryPart or v:FindFirstChildWhichIsA('BasePart', true))))
					if part and part.Parent and (part.Position - here).Magnitude <= Range() then
						local ok, err = pcall(Callback, v, part)
						if not ok and Session.LastError ~= tostring(err) then
							Session.LastError = tostring(err)
							warn('autokit: ' .. tostring(err))
						end
					end
				end
			end
			task.wait(0.1)
		until not Session.Active
	end

	local function sameTeam(plr)
		local mine, theirs = lplr:GetAttribute('Team'), plr:GetAttribute('Team')
		if mine ~= nil and theirs ~= nil then
			return mine == theirs
		end
		return lplr.Team ~= nil and plr.Team == lplr.Team
	end

	local AutoKitFunctions = {
		trapper = function(Session)
			local traps = setmetatable({}, {__mode = 'k'})
			local nextBoom = 0
			local function isExplosive(trap)
				local kind = tostring(trap:GetAttribute('trapType') or trap:GetAttribute('TrapType') or trap:GetAttribute('Type') or ''):lower()
				return kind:find('explosive', 1, true) or trap.Name:lower():find('explosive', 1, true) or trap:FindFirstChild('explosive_trap', true)
			end
			local function isMine(trap)
				local owner = tonumber(trap:GetAttribute('PlacedByUserId') or trap:GetAttribute('OwnerUserId') or trap:GetAttribute('PlayerUserId') or trap:GetAttribute('ownerId'))
				if owner then return owner == lplr.UserId end
				local team = trap:GetAttribute('TrapperTeamId') or trap:GetAttribute('TeamId')
				return team ~= nil and tostring(team) == tostring(lplr:GetAttribute('Team'))
			end
			local function radiusOf(trap)
				for _, name in {'TriggerRadius', 'DetonationRadius', 'ExplosionRadius', 'ActivationRadius', 'Radius'} do
					local value = tonumber(trap:GetAttribute(name))
					if value and value > 0 then return value end
				end
				local best = 0
				for _, part in trap:GetDescendants() do
					if part:IsA('BasePart') then
						local name = part.Name:lower()
						if name:find('radius', 1, true) or name:find('range', 1, true) or name:find('circle', 1, true) or name:find('trigger', 1, true) or name:find('hitbox', 1, true) then
							best = math.max(best, math.max(part.Size.X, part.Size.Z) / 2)
						end
					end
				end
				return best > 0 and best or 8
			end
			local function track(trap)
				task.wait()
				if trap.Parent and isExplosive(trap) and isMine(trap) then
					traps[trap] = true
				end
			end
			Session:Clean(collectionService:GetInstanceAddedSignal('trapper_trap'):Connect(track))
			Session:Clean(collectionService:GetInstanceRemovedSignal('trapper_trap'):Connect(function(trap)
				traps[trap] = nil
			end))
			for _, trap in collectionService:GetTagged('trapper_trap') do
				task.spawn(track, trap)
			end
			repeat
				if tick() >= nextBoom then
					for trap in traps do
						local part = trap.Parent and (trap:IsA('BasePart') and trap or trap.PrimaryPart or trap:FindFirstChildWhichIsA('BasePart', true))
						if not part then
							traps[trap] = nil
							continue
						end
						local reach = radiusOf(trap)
						for _, plr in playersService:GetPlayers() do
							local root = plr ~= lplr and not sameTeam(plr) and plr.Character and plr.Character:FindFirstChild('HumanoidRootPart')
							local hum = root and plr.Character:FindFirstChildOfClass('Humanoid')
							if hum and hum.Health > 0 and (root.Position - part.Position).Magnitude <= reach then
								nextBoom = tick() + 0.25
								useAbility('trapper_detonate')
								break
							end
						end
						if tick() < nextBoom then break end
					end
				end
				task.wait(0.03)
			until not Session.Active
		end,

		jellyfish = function(Session)
			local jellies = collection('jellyfish', Session, function(list, obj)
				task.delay(0, function()
					if obj:GetAttribute('PlacedByUserId') == lplr.UserId then
						table.insert(list, obj)
					end
				end)
			end)
			repeat
				if entitylib.isAlive and bedwars.AbilityController:canUseAbility('electrify_jellyfish') then
					for _, jelly in jellies do
						if jelly.PrimaryPart and findTarget(range(14, 18), {Origin = jelly.PrimaryPart.Position, Wallcheck = nil}) then
							bedwars.AbilityController:useAbility('electrify_jellyfish')
							break
						end
					end
				end
				task.wait(0.1)
			until not Session.Active
		end,

		tinker = function(Session)
			local abilityNames = {
				'hephaestus_self_repair', 'tinker_self_repair', 'hephaestus_repair', 'tinker_repair',
				'HEPHAESTUS_SELF_REPAIR', 'TINKER_SELF_REPAIR', 'HEPHAESTUS_REPAIR', 'TINKER_REPAIR',
				'self_repair', 'SELF_REPAIR', 'shield_repair', 'SHIELD_REPAIR', 'kit_repair', 'KIT_REPAIR'
			}
			local repairingUntil = 0
			local function kitShield(char)
				local best = 0
				for name, value in char:GetAttributes() do
					if name:find('Shield') and type(value) == 'number' and value > best and name ~= 'Shield_POTION' and name ~= 'TotalShield' then
						best = value
					end
				end
				return best
			end
			local function repair()
				local names = table.clone(abilityNames)
				for _, obj in {lplr.Character, lplr} do
					if obj then
						for _, value in obj:GetAttributes() do
							if type(value) == 'string' and value:lower():find('repair') and not table.find(names, value) then
								table.insert(names, 1, value)
							end
						end
					end
				end
				for _, name in names do
					local ok, can = pcall(bedwars.AbilityController.canUseAbility, bedwars.AbilityController, name)
					if ok and can then
						pcall(bedwars.AbilityController.useAbility, bedwars.AbilityController, name)
						return true
					end
				end
				return false
			end
			local function attackUnlocked()
				return not Legit.Enabled and tick() < repairingUntil
			end
			local oldClicking = bedwars.SwordController.isClickingTooFast
			bedwars.SwordController.isClickingTooFast = function(self, ...)
				if attackUnlocked() then
					return false
				end
				return oldClicking(self, ...)
			end
			Session:Clean(function()
				bedwars.SwordController.isClickingTooFast = oldClicking
			end)
			local function watchStun(char)
				if not char then return end
				Session:Clean(char:GetAttributeChangedSignal('StunnedUntilTime'):Connect(function()
					local value = char:GetAttribute('StunnedUntilTime')
					if attackUnlocked() and value and value > workspace:GetServerTimeNow() then
						pcall(function() char:SetAttribute('StunnedUntilTime', 0) end)
					end
				end))
			end
			watchStun(lplr.Character)
			Session:Clean(lplr.CharacterAdded:Connect(watchStun))
			local maxShield, lastRepair, wasAlive = 0, 0, false
			repeat
				task.wait(0.1)
				local char = entitylib.isAlive and lplr.Character
				if not char then
					maxShield, wasAlive = 0, false
					continue
				end
				local current = kitShield(char)
				if not wasAlive or current > maxShield then
					maxShield = current
				end
				wasAlive = true
				if maxShield > 0 and current <= maxShield * 0.5 and tick() - lastRepair >= 6 and repair() then
					lastRepair = tick()
					repairingUntil = tick() + 2
				end
			until not Session.Active
		end,

		soul_broker = function(Session)
			local linked = {}
			repeat
				local ent = findTarget(range(14, 60))
				local count = 0
				for _ in linked do count += 1 end
				if ent and ent.Character and count < 8 and not linked[ent.Character] then
					local char = ent.Character
					useAbility('soul_link')
					task.wait(0.1)
					local remote = getNet('AttemptSoulLink')
					local ok, result = pcall(function() return remote:InvokeServer(char) end)
					if ok and type(result) == 'table' and result.result then
						linked[char] = true
						Session:Clean(char.AncestryChanged:Connect(function()
							if not char.Parent then linked[char] = nil end
						end))
					end
				end
				task.wait(0.3)
			until not Session.Active
		end,

		warrior = function(Session)
			repeat
				if (lplr:GetAttribute('Grit') or 0) >= 100 and findTarget(range(14, 40)) then
					useAbility('warrior_strike')
				end
				task.wait(0.1)
			until not Session.Active
		end,

		builder = function(Session)
			local fortified = {}
			local shapes = {}
			local function pyramid(size)
				if shapes[size] then return shapes[size] end
				local list = {}
				for h = size, 0, -1 do
					for w = h, 0, -1 do
						table.insert(list, Vector3.new(w, size - h, (h + 1) - w) * 3)
						table.insert(list, Vector3.new(-w, size - h, (h + 1) - w) * 3)
						table.insert(list, Vector3.new(w, size - h, -(h - w)) * 3)
						table.insert(list, Vector3.new(-w, size - h, -(h - w)) * 3)
					end
				end
				shapes[size] = list
				return list
			end
			repeat
				local team = lplr:GetAttribute('Team')
				local bedCFrame
				for _, bed in collectionService:GetTagged('bed') do
					if team and bed.Parent and bed:GetAttribute('Team' .. team .. 'NoBreak') then
						bedCFrame = bed:IsA('BasePart') and bed.CFrame or bed:GetPivot()
						break
					end
				end
				local remote = getNet('FortifyBlock')
				if bedCFrame and remote then
					for layer = 1, 3 do
						local sent = false
						for _, offset in pyramid(layer) do
							if not Session.Active then break end
							local block, rounded = getPlacedBlock((bedCFrame * CFrame.new(offset)).Position)
							if block and block.Name ~= 'bed' and fortified[tostring(rounded)] ~= block then
								pcall(function() remote:FireServer(rounded) end)
								fortified[tostring(rounded)] = block
								sent = true
								task.wait(0.05)
							end
						end
						if sent then break end
					end
				end
				task.wait(0.1)
			until not Session.Active
		end,

		dragon_slayer = function(Session)
			local controller = bedwars.DragonSlayerController
			local oldPunch = controller and controller.playPunchAnimation
			if oldPunch then
				controller.playPunchAnimation = function(self, look)
					if Legit.Enabled then
						return oldPunch(self, look)
					end
					local Maid = debug.getupvalue(oldPunch, 1)
					local AnimUtil = debug.getupvalue(oldPunch, 2)
					local Players = debug.getupvalue(oldPunch, 3)
					local AnimType = debug.getupvalue(oldPunch, 4)
					local Run = debug.getupvalue(oldPunch, 6)
					local maid = Maid.new()
					local track = AnimUtil:playAnimation(Players.LocalPlayer, AnimType.DRAGON_SLAYER_PUNCH)
					maid:GiveTask(function()
						if track then track:Stop() end
					end)
					maid:GiveTask(Run.Heartbeat:Connect(function()
						local char = Players.LocalPlayer.Character
						if not (char and char.PrimaryPart) then
							maid:DoCleaning()
							return
						end
						char:PivotTo(CFrame.new(char:GetPrimaryPartCFrame().Position) * look)
					end))
					task.delay(0.46, function()
						maid:DoCleaning()
					end)
					return maid
				end
				Session:Clean(function()
					controller.playPunchAnimation = oldPunch
				end)
			end
			local cooldown = {}
			repeat
				local punched = false
				if entitylib.isAlive and controller and controller.dragonEmblems then
					local here = entitylib.character.RootPart.Position
					local list = {}
					for model, emblem in controller.dragonEmblems do
						if emblem.stackCount >= 3 and model.PrimaryPart and (here - model.PrimaryPart.Position).Magnitude <= range(14, 18) then
							table.insert(list, model)
						end
					end
					table.sort(list, function(a, b)
						return (here - a.PrimaryPart.Position).Magnitude < (here - b.PrimaryPart.Position).Magnitude
					end)
					for _, model in list do
						if not Session.Active then break end
						if not cooldown[model] and bedwars.AbilityController:canUseAbility('dragon_slayer_punch', {disableBlockedAbilityAlert = true}) then
							if Legit.Enabled then
								task.wait(1)
							end
							cooldown[model] = true
							task.delay(0.4, function() cooldown[model] = nil end)
							local char = lplr.Character
							if char and char.PrimaryPart and model.PrimaryPart then
								local from = char:GetPivot().Position
								local look = CFrame.new(from, model.PrimaryPart.Position * Vector3.new(1, 0, 1) + Vector3.new(0, from.Y, 0))
								char:PivotTo(look)
								pcall(function() controller:playPunchAnimation(look - look.Position) end)
								useAbility('dragon_slayer_punch')
								punched = true
								task.wait(0.2)
							end
						end
					end
				end
				task.wait(punched and 0.15 or 0.1)
			until not Session.Active
		end,

		spirit_gardener = function(Session)
			local gardener = bedwars.SpiritGardenerController
			local oldCharge = gardener and gardener.disableActionsOnCharge
			if oldCharge then
				gardener.disableActionsOnCharge = function(self, maid, character)
					if Legit.Enabled or character ~= lplr.Character then
						return oldCharge(self, maid, character)
					end
					local Knit = bedwars.KnitClient
					Knit.Controllers.SwordController:toggleSwordSwing(true)
					Knit.Controllers.BlockPlacementController:disableBlockPlacer()
					local SyncEvents = debug.getupvalue(oldCharge, 3)
					local block = SyncEvents.BeginProjectileTargeting:connect(function(event)
						event:setCancelled(true)
					end)
					local jump = Knit.Controllers.JumpHeightController:getJumpModifier():addModifier({jumpHeightMultiplier = 0})
					maid:GiveTask(function()
						Knit.Controllers.SwordController:toggleSwordSwing(false)
						Knit.Controllers.BlockPlacementController:enableBlockPlacer()
						block:Destroy()
						jump.Destroy()
					end)
				end
				Session:Clean(function()
					gardener.disableActionsOnCharge = oldCharge
				end)
			end
			local seeds = bedwars.SpiritGardenerSeedController
			local oldPickup = seeds and seeds.checkForPickup
			if oldPickup then
				seeds.checkForPickup = function(self)
					local char = lplr.Character
					if not char or not char.PrimaryPart then return nil end
					local here = char.PrimaryPart.Position
					for _, kind in self:validCollectableEntityTypes() do
						for _, orb in collectionService:GetTagged(kind) do
							local spawned = orb:GetAttribute('SpawnTime')
							if spawned and workspace:GetServerTimeNow() - spawned >= 1 and (here - orb:GetPivot().Position).Magnitude <= 12 then
								self:collectEntity(lplr, orb, kind)
							end
						end
					end
				end
				Session:Clean(function()
					seeds.checkForPickup = oldPickup
				end)
				pcall(function() seeds:listenToPickup() end)
			end
			repeat
				local watered = false
				if entitylib.isAlive then
					local here = entitylib.character.RootPart.Position
					for _, flower in collectionService:GetTagged('SpiritGardenerFlower') do
						if flower:IsA('Model') and flower.PrimaryPart and flower:GetAttribute('PlacedByUserId') == lplr.UserId and not flower:GetAttribute('HasFullyGrown') and (here - flower.PrimaryPart.Position).Magnitude <= range(14, 20) then
							useAbility('spirit_gardener_water')
							watered = true
							break
						end
					end
				end
				task.wait(watered and 0.6 or 0.5)
			until not Session.Active
		end,

		hannah = function(Session)
			KitCollection(Session, 'HannahExecuteInteraction', function() return range(28, 30) end, function(victim, part)
				if not Legit.Enabled and isAboveVoid(part.Position) then return end
				local remote = bedwars.Client:Get(remotes.HannahPromptTrigger).instance
				if remote:InvokeServer({user = lplr, victimEntity = victim}) then
					local icon = victim:FindFirstChild('Hannah Execution Icon')
					if icon then icon:Destroy() end
				end
				task.wait(0.05)
			end)
		end,

		mimic = function(Session)
			repeat
				if entitylib.isAlive and Targets.Players.Enabled then
					local here = entitylib.character.RootPart.Position
					for _, ent in entitylib.List do
						if not Session.Active then break end
						if ent.Targetable and ent.Player and ent.Character and ent.RootPart and (ent.RootPart.Position - here).Magnitude <= range(14, 18) and collectionService:HasTag(ent.Character, 'MimicBLockPickPocketPlayer') then
							if not Targets.Walls.Enabled or not entitylib.Wallcheck(here, ent.RootPart.Position, true, ent) then
								pcall(function()
									bedwars.Client:Get(remotes.MimicBlockPickPocketPlayer).instance:InvokeServer(ent.Player)
								end)
								task.wait(0.5)
							end
						end
					end
				end
				task.wait(0.1)
			until not Session.Active
		end,

		spirit_assassin = function(Session)
			KitCollection(Session, 'EvelynnSoul', function() return range(14, 150) end, function(spirit)
				bedwars.SpiritAssassinController:useSpirit(lplr, spirit)
				task.wait(0.1)
			end)
		end,

		void_dragon = function(Session)
			local dragon = bedwars.VoidDragonController
			local oldFlap = dragon and dragon.flapWings
			if oldFlap then
				dragon.flapWings = function(self, ...)
					local result = oldFlap(self, ...)
					if not Legit.Enabled and result ~= false and self.inDragonForm then
						self.SpeedMaid:GiveTask(bedwars.SprintController:getMovementStatusModifier():addModifier({
							blockSprint = true,
							constantSpeedMultiplier = 2
						}))
					end
					return result
				end
				Session:Clean(function()
					dragon.flapWings = oldFlap
				end)
			end
			repeat
				if dragon and dragon.inDragonForm and findTarget(range(14, 60)) then
					local remote = getNet('DragonBreath')
					if remote then
						pcall(function() remote:FireServer({player = lplr}) end)
					end
					task.wait(1)
				end
				task.wait(0.1)
			until not Session.Active
		end,

		cactus = function(Session)
			repeat
				if bedwars.AbilityController:canUseAbility('cactus_fire') and findTarget(range(14, 40)) then
					pcall(function() bedwars.AbilityController:useAbility('cactus_fire') end)
					task.wait(0.5)
				end
				task.wait(0.1)
			until not Session.Active
		end,

		card = function(Session)
			repeat
				if bedwars.AbilityController:canUseAbility('CARD_THROW') then
					local ent = findTarget(12)
					if ent and ent.Character then
						useAbility('CARD_THROW', {targetEntityInstance = ent.Character})
						task.wait(0.5)
					end
				end
				task.wait(0.1)
			until not Session.Active
		end,

		mage = function(Session)
			KitCollection(Session, 'ElementTome', function() return range(14, 30) end, function(tome)
				local secret = tome:GetAttribute('TomeSecret')
				if not secret then return end
				pcall(function() bedwars.GameAnimationUtil:playAnimation(lplr, bedwars.AnimationType.PUNCH) end)
				pcall(function() bedwars.ViewmodelController:playAnimation(bedwars.AnimationType.FP_USE_ITEM) end)
				local result = bedwars.Client:Get(remotes.LearnElementTome).instance:InvokeServer({secret = secret})
				if type(result) == 'table' and result.success then
					tome:Destroy()
					task.wait(0.5)
				end
			end)
		end,

		warlock = function(Session)
			local last
			repeat
				if entitylib.isAlive and store.hand.tool and store.hand.tool.Name == 'warlock_staff' then
					local dist = range(10, 20)
					if last then
						local hum = last:FindFirstChildOfClass('Humanoid')
						local root = last:FindFirstChild('HumanoidRootPart')
						if not last.Parent or not hum or hum.Health <= 0 or not root or (root.Position - entitylib.character.RootPart.Position).Magnitude > dist then
							last = nil
						end
					end
					if not last then
						local ent = findTarget(dist)
						if ent and ent.Character then
							last = ent.Character
							pcall(function() bedwars.AbilityController:useAbility('WARLOCK_LINK') end)
							task.wait(0.1)
							pcall(function() bedwars.Client:Get(remotes.WarlockTarget):CallServer({target = last}) end)
						end
					end
				else
					last = nil
				end
				task.wait(0.3)
			until not Session.Active
		end,

		drill = function(Session)
			local useDrill, drillAttack = getNet('PlayerUseDrillController'), getNet('DrillAttack')
			local lastShot = 0
			local function release()
				pcall(function()
					local Knit = bedwars.KnitClient
					local tablet = Knit.Controllers.DrillTabletController
					if tablet then
						if tablet.sessionMaid then tablet.sessionMaid:DoCleaning() end
						tablet.enabled = false
						tablet.lastAttackTime = 0
					end
					local item = Knit.Controllers.DrillItemController
					if item and item.sessionMaid then item.sessionMaid:DoCleaning() end
					gameCamera.CameraSubject = entitylib.character and entitylib.character.Humanoid or gameCamera.CameraSubject
					gameCamera.CameraType = Enum.CameraType.Custom
				end)
			end
			local drills = {}
			for _, obj in workspace:GetDescendants() do
				if obj:IsA('Model') and obj.Name == 'Drill' then drills[obj] = true end
			end
			Session:Clean(workspace.DescendantAdded:Connect(function(obj)
				if obj:IsA('Model') and obj.Name == 'Drill' then drills[obj] = true end
			end))
			repeat
				local acted = false
				if entitylib.isAlive and useDrill and drillAttack and tick() - lastShot >= 0.3 then
					for drill in drills do
						if not drill.Parent then
							drills[drill] = nil
							continue
						end
						if drill:GetAttribute('PlacedByUserId') == lplr.UserId then
							local head = drill:FindFirstChild('Head') or drill.PrimaryPart or drill:FindFirstChildWhichIsA('BasePart')
							local ent = head and findTarget(range(14, 18), {Origin = head.Position})
							if ent and ent.RootPart then
								pcall(function() useDrill:InvokeServer({drill = drill}) end)
								release()
								pcall(function() drillAttack:FireServer({targetPosition = ent.RootPart.Position}) end)
								pcall(function() useDrill:InvokeServer({}) end)
								release()
								lastShot = tick()
								acted = true
								break
							end
						end
					end
				end
				task.wait(acted and 0.05 or 0.15)
			until not Session.Active
		end,

		ghost_catcher = function(Session)
			KitCollection(Session, 'ghost', function() return range(14, 30) end, function(ghost)
				if Legit.Enabled and not isHoldingItem({'vacuum'}) then return end
				local id = ghost:GetAttribute('Id') or ghost:GetAttribute('id') or ghost:GetAttribute('CollectableId') or tonumber(ghost.Name:match('%d+'))
				local remote = getNet('CollectCollectableEntity')
				if id and remote then
					remote:FireServer({id = id})
					task.wait(0.1)
				end
			end)
		end,

		rebellion_leader = function(Session)
			repeat
				local hum = entitylib.isAlive and entitylib.character.Humanoid
				if hum and hum.MaxHealth > 0 and hum.Health / hum.MaxHealth <= 0.5 then
					useAbility('rebellion_shield')
					if lplr:GetAttribute('LeaderAuraType') ~= 'healing' then
						useAbility('rebellion_aura_swap')
					end
				end
				task.wait(0.1)
			until not Session.Active
		end,

		miner = function(Session)
			KitCollection(Session, 'petrified-player', function() return range(6, 10) end, function(rock)
				local id = rock:GetAttribute('PetrifyId') or rock:GetAttribute('petrifyId')
				if id then
					bedwars.Client:Get(remotes.DestroyPetrifiedPlayer):SendToServer({petrifyId = id})
				end
			end)
		end,

		dragon_sword = function(Session)
			repeat
				local ent = findTarget(range(14, 18))
				local remote = getNet('DragonSwordFire')
				if ent and ent.Character and remote then
					pcall(function() remote:FireServer({target = ent.Character}) end)
					task.wait(0.5)
				end
				task.wait(0.1)
			until not Session.Active
		end,

		ice_queen = function(Session)
			repeat
				if entitylib.isAlive then
					local here = entitylib.character.RootPart.Position
					for _, ent in entitylib.List do
						local allowed = ent.Player and Targets.Players.Enabled or not ent.Player and Targets.NPCs.Enabled
						if allowed and ent.Targetable and ent.Character and ent.RootPart and (ent.RootPart.Position - here).Magnitude <= range(14, 60) and (ent.Character:GetAttribute('IceQueenStacks') or 0) >= 4 then
							if not Targets.Walls.Enabled or not entitylib.Wallcheck(here, ent.RootPart.Position, true, ent) then
								useAbility('ice_queen')
								task.wait(0.5)
								break
							end
						end
					end
				end
				task.wait(0.1)
			until not Session.Active
		end,

		styx = function(Session)
			local entrance, exit = nil, ''
			local function enemyClose()
				if not entitylib.isAlive then return false end
				local here = entitylib.character.RootPart.Position
				for _, ent in entitylib.List do
					if ent.Targetable and ent.RootPart and (ent.RootPart.Position - here).Magnitude <= 10 then
						return true
					end
				end
				return false
			end
			Session:Clean(bedwars.Client:Get(remotes.StyxSpawnEntrancePortal):Connect(function(data)
				if data.entrancePortalData.player == lplr then
					entrance = data.entrancePortalData
				end
			end))
			Session:Clean(bedwars.Client:Get(remotes.StyxSpawnExitPortal):Connect(function(data)
				exit = data.exitPortalData.uuid
				task.spawn(function()
					repeat task.wait(0.1) until not Session.Active or enemyClose()
					if Session.Active and exit ~= '' then
						pcall(function() getNet('StyxTryOpenExitPortalFromClient'):InvokeServer(exit) end)
					end
				end)
			end))
			Session:Clean(bedwars.Client:Get(remotes.StyxExitPortal):Connect(function()
				if entrance then
					task.wait(0.1)
					bedwars.Client:Get(remotes.StyxPortal):SendToServer({entrancePortalData = entrance})
				end
			end))
		end,

		sorcerer = function(Session)
			KitCollection(Session, 'alchemy_crystal', function() return 10 end, function(crystal)
				local id = crystal:GetAttribute('Id') or crystal:GetAttribute('id') or crystal:GetAttribute('CollectableId') or tonumber(crystal.Name:match('%d+'))
				local remote = getNet('CollectCollectableEntity')
				if id and remote then
					pcall(function() bedwars.GameAnimationUtil:playAnimation(lplr.Character, bedwars.AnimationType.PUNCH) end)
					pcall(function() bedwars.ViewmodelController:playAnimation(bedwars.AnimationType.FP_USE_ITEM) end)
					remote:FireServer({id = id, collectableName = 'AlchemyCrystal'})
					task.wait(0.1)
				end
			end)
		end,

		hatter = function(Session)
			local app = lplr.PlayerGui:WaitForChild('NotificationApp', 10)
			if not app or not Session.Active then return end
			Session:Clean(app.DescendantAdded:Connect(function(obj)
				if obj:IsA('TextLabel') and obj.Text:lower():find('teleport') then
					task.spawn(function()
						task.wait(0.05)
						for _ = 1, 10 do
							if not Session.Active then break end
							if bedwars.AbilityController:canUseAbility('HATTER_TELEPORT') then
								bedwars.AbilityController:useAbility('HATTER_TELEPORT')
								break
							end
							task.wait(0.05)
						end
					end)
				end
			end))
		end,

		necromancer = function(Session)
			KitCollection(Session, 'Gravestone', function() return range(12, 40) end, function(grave)
				local secret = grave:GetAttribute('GravestoneSecret')
				if not secret then return end
				local result = bedwars.Client:Get(remotes.ActivateGravestone).instance:InvokeServer({
					skeletonData = {
						armorType = grave:GetAttribute('ArmorType'),
						weaponType = grave:GetAttribute('SwordType'),
						associatedPlayerUserId = grave:GetAttribute('GravestonePlayerUserId')
					},
					secret = secret,
					position = grave:GetAttribute('GravestonePosition')
				})
				if type(result) == 'table' and result.success then
					local controller = bedwars.Knit.Controllers.NecromancerController
					if controller then
						pcall(function() controller:useGravestone(lplr, grave) end)
					end
				end
				task.wait(0.1)
			end)
		end,

		midnight = function(Session)
			repeat
				if bedwars.AbilityController:canUseAbility('midnight') and findTarget(range(14, 40)) then
					pcall(function() bedwars.AbilityController:useAbility('midnight') end)
					task.wait(0.5)
				end
				task.wait(0.1)
			until not Session.Active
		end,

		defender = function(Session)
			repeat
				local controller = entitylib.isAlive and bedwars.Knit.Controllers.DefenderKitController
				if controller and controller.currentSchematic then
					for blockPos, blockType in controller.currentSchematic do
						if not Session.Active or not entitylib.isAlive then break end
						pcall(function()
							local mode = bedwars.Store:getState().Kit.defenderScannerMode
							if mode == 'upgrade' then
								controller:requestScannerAction(blockPos, 'upgrade', blockType)
							elseif mode == 'refund' then
								controller:requestScannerAction(blockPos, 'refund')
							else
								controller:requestPlaceDefenderBlock(blockPos)
							end
						end)
						task.wait(0.05)
					end
				end
				task.wait(0.1)
			until not Session.Active
		end,

		block_kicker = function(Session)
			repeat
				if entitylib.isAlive then
					local blocks = (lplr.Character and lplr.Character:GetAttribute('BlockKickerKit_BlockCount')) or lplr:GetAttribute('BlockKickerKit_BlockCount') or 0
					if blocks <= 0 and bedwars.AbilityController:canUseAbility('BLOCK_STOMP') then
						pcall(function() bedwars.AbilityController:useAbility('BLOCK_STOMP') end)
						task.wait(0.8)
					end
				end
				task.wait(0.1)
			until not Session.Active
		end,

		jailor = function(Session)
			KitCollection(Session, 'jailor_soul', function() return range(14, 40) end, function(soul)
				bedwars.JailorController:collectEntity(lplr, soul, 'JailorSoul')
				task.wait(0.1)
			end)
		end,

		grim_reaper = function(Session)
			repeat
				local controller = bedwars.GrimReaperController
				local char = entitylib.isAlive and lplr.Character
				local health, maxHealth = char and char:GetAttribute('Health'), char and char:GetAttribute('MaxHealth')
				if controller and controller.soulsByPosition and health and maxHealth and health <= maxHealth / 4 and not char:GetAttribute('GrimReaperChannel') then
					local here = entitylib.character.RootPart.Position
					for _, soul in controller.soulsByPosition do
						if not Session.Active then break end
						local part = typeof(soul) == 'Instance' and (soul:IsA('BasePart') and soul or soul.PrimaryPart)
						local secret = part and soul:GetAttribute('GrimReaperSoulSecret')
						if secret and (here - part.Position).Magnitude <= range(14, 150) then
							pcall(function() bedwars.Client:Get(remotes.ConsumeSoul):CallServer({secret = secret}) end)
							task.wait(0.1)
						end
					end
				end
				task.wait(0.1)
			until not Session.Active
		end,

		gun_blade = function(Session)
			repeat
				local ent = findTarget(range(10, 40))
				local remote = getNet('HandGunFireRequest')
				if ent and ent.RootPart and remote then
					local dir = (ent.RootPart.Position - entitylib.character.RootPart.Position).Unit
					pcall(function() remote:InvokeServer({lookVector = dir}) end)
					useAbility('hand_gun')
				end
				task.wait()
			until not Session.Active
		end,

		sheep_herder = function(Session)
			local tame = bedwars.Client:GetNamespace('SheepHerder'):Get('TameSheep')
			repeat
				local model = workspace:FindFirstChild('SheepModel')
				if entitylib.isAlive and model then
					local here = entitylib.character.RootPart.Position
					for _, sheep in model:GetChildren() do
						if not Session.Active then break end
						if sheep.PrimaryPart and (not Legit.Enabled or (here - sheep.PrimaryPart.Position).Magnitude <= 14) then
							task.wait(0.1)
							tame:SendToServer(sheep.SheepData.Value)
						end
					end
				end
				task.wait(0.1)
			until not Session.Active
		end,
		santa = function(Session)
			local backoff = {}
			local function mine(chimney)
				return chimney:GetAttribute('IsClaimed') == true and chimney:GetAttribute('ClaimPlayerId') == lplr.UserId
			end
			local function call(name, id)
				local ok, res = pcall(function()
					return bedwars.Client:Get(name):CallServer(id)
				end)
				if not ok then
					local remote = getNet(name)
					ok, res = pcall(function()
						return remote:InvokeServer(id)
					end)
				end
				return ok and type(res) == 'table' and res.isSuccess == true
			end
			repeat
				if entitylib.isAlive then
					local here = entitylib.character.RootPart.Position
					local limit = range(10, math.huge)
					local list, owned = {}, 0
					for _, chimney in collectionService:GetTagged('SantaChimney') do
						if chimney.Parent and chimney:IsA('BasePart') then
							table.insert(list, chimney)
							if mine(chimney) then owned += 1 end
						end
					end
					table.sort(list, function(a, b)
						local function rank(chimney)
							if not chimney:GetAttribute('IsClaimed') then return 0 end
							return chimney:GetAttribute('Effect') == 'Defend' and 1 or 2
						end
						local ra, rb = rank(a), rank(b)
						if ra ~= rb then return ra < rb end
						return (a.Position - here).Magnitude < (b.Position - here).Magnitude
					end)
					for _, chimney in list do
						if not Session.Active then break end
						local id, present = chimney:GetAttribute('ChimneyID'), chimney:GetAttribute('ClaimPresent')
						if id and (backoff[id] or 0) <= os.clock() and present and getItem(present) and (chimney.Position - here).Magnitude <= limit then
							if not chimney:GetAttribute('IsClaimed') then
								if owned < 3 then
									local success = call('ClaimChimney', id)
									backoff[id] = os.clock() + (success and 0.4 or 3)
									if success then owned += 1 end
								end
							elseif mine(chimney) then
								local success = call('UpgradeChimney', id)
								backoff[id] = os.clock() + (success and 0.4 or 5)
							end
						end
					end
				end
				task.wait(0.15)
			until not Session.Active
		end
	}

	local Tooltips = {
		santa = 'legit = claims and upgrades chimneys within 10 studs, off = from anywhere, only with the right present',
		jellyfish = 'legit = shocks enemies 14 studs from ur jelly, off = 18 studs',
		tinker = 'repairs ur shield at 50%, legit = just repairs, off = also lets u attack while repairing',
		soul_broker = 'legit = links enemies within 14 studs, off = 60 studs',
		warrior = 'legit = strikes enemies within 14 studs, off = 40 studs',
		dragon_slayer = 'legit = punches within 14 studs with a delay and normal slow, off = 18 studs, no delay, no slow',
		spirit_gardener = 'legit = waters flowers within 14 studs with normal slow, off = 20 studs with no slow',
		hannah = 'legit = executes within 28 studs, off = 30 studs and skips anyone over the void',
		mimic = 'legit = pickpockets within 14 studs, off = 18 studs',
		spirit_assassin = 'legit = uses spirits within 14 studs, off = 150 studs',
		void_dragon = 'legit = breathes on enemies within 14 studs with normal flying, off = 60 studs with fast fly',
		cactus = 'legit = shoots enemies within 14 studs, off = 40 studs',
		mage = 'legit = learns tomes within 14 studs, off = 30 studs',
		warlock = 'legit = links enemies within 10 studs, off = 20 studs',
		drill = 'legit = ur drill shoots enemies within 14 studs, off = 18 studs',
		ghost_catcher = 'legit = catches ghosts within 14 studs with ur vacuum out, off = 30 studs any time',
		miner = 'legit = frees petrified players within 6 studs, off = 10 studs',
		dragon_sword = 'legit = fires at enemies within 14 studs, off = 18 studs',
		ice_queen = 'legit = freezes enemies within 14 studs, off = 60 studs',
		necromancer = 'legit = raises gravestones within 12 studs, off = 40 studs',
		midnight = 'legit = uses nyx with enemies within 14 studs, off = 40 studs',
		jailor = 'legit = grabs souls within 14 studs, off = 40 studs',
		grim_reaper = 'legit = eats souls within 14 studs, off = 150 studs',
		gun_blade = 'legit = shoots enemies within 10 studs, off = 40 studs',
		sheep_herder = 'legit = tames sheep within 14 studs, off = any distance'
	}

	local function StopKits()
		for Kit, Session in Running do
			Running[Kit] = nil
			Session:Stop()
		end
	end

	local function EquippedKits()
		if type(store.equippedKits) == 'table' and #store.equippedKits > 0 then
			return store.equippedKits
		end
		return {store.equippedKit}
	end

	local function SyncKits()
		local Kits = EquippedKits()
		for Kit, Session in Running do
			if not table.find(Kits, Kit) or not Toggles[Kit].Enabled then
				Running[Kit] = nil
				Session:Stop()
			end
		end
		for _, Kit in Kits do
			if AutoKitFunctions[Kit] and Toggles[Kit] and Toggles[Kit].Enabled and not Running[Kit] then
				local Session = NewSession()
				Running[Kit] = Session
				Session.Thread = task.spawn(function()
					local ok, err = pcall(AutoKitFunctions[Kit], Session)
					if not ok then
						warn('autokit ' .. Kit .. ': ' .. tostring(err))
						task.wait(5)
						if Running[Kit] == Session then
							Running[Kit] = nil
							Session.Thread = nil
							Session:Stop()
						end
					end
				end)
			end
		end
	end

	AutoKit = vape.Categories.Kits:CreateModule({
		Name = 'AutoKit',
		Function = function(Callback)
			local aeroAlive = newRun(AutoKit)
			if Callback then
				AutoKit:Clean(StopKits)
				repeat
					if store.matchState ~= 0 then
						SyncKits()
					end
					task.wait(0.5)
				until not aeroAlive()
			else
				StopKits()
			end
		end,
		Tooltip = 'uses ur kit for u, works for every kit below when u have it equipped'
	})
	Legit = AutoKit:CreateToggle({
		Name = 'Legit',
		Default = true,
	})
	Targets = AutoKit:CreateTargets({
		Players = true,
		NPCs = true
	})

	local function KitName(Kit)
		local Meta = bedwars.BedwarsKitMeta[Kit]
		return Meta and Meta.name or Kit
	end

	local SortTable = {}
	for Kit in AutoKitFunctions do
		table.insert(SortTable, Kit)
	end
	table.sort(SortTable, function(A, B)
		return KitName(A) < KitName(B)
	end)
	for _, Kit in SortTable do
		Toggles[Kit] = AutoKit:CreateToggle({
			Name = KitName(Kit),
			Default = true,
			Tooltip = Tooltips[Kit],
			Function = function()
				if AutoKit.Enabled then
					SyncKits()
				end
			end
		})
	end
end)

run(function()
    local Mode
    local Expand
    local AutoToggle
    local Visible
    local VisibleColor
    local Targets
    local objects = {}
    local set = false
    local swingPatchFn, swingPatchIndex, swingPatchOriginal, swingApplied

    local function applySwingExpand(expand)
        local controller = bedwars.SwordController
        local fn = controller and controller.swingSwordInRegion
        if type(fn) ~= 'function'
            or not debug.getconstants or not debug.setconstant then
            return false
        end

        if swingPatchFn ~= fn or not swingPatchIndex then
            local ok, constants = pcall(debug.getconstants, fn)
            if not ok or type(constants) ~= 'table' then return false end
            swingPatchFn, swingPatchIndex, swingPatchOriginal, swingApplied = nil, nil, nil, nil
            for index, constant in constants do
                if type(constant) == 'number' and math.abs(constant - 3.8) < 0.00001 then
                    swingPatchFn = fn
                    swingPatchIndex = index
                    swingPatchOriginal = constant
                    break
                end
            end
        end

        if not swingPatchIndex then return false end
        local newConstant = expand / 3
        local ok = pcall(debug.setconstant, fn, swingPatchIndex, newConstant)
        if ok then swingApplied = newConstant end
        return ok
    end

    local function restoreSwingExpand()
        if swingPatchFn and swingPatchIndex and swingPatchOriginal then
            local canRestore = true
            if debug.getconstant and swingApplied then
                local ok, current = pcall(debug.getconstant, swingPatchFn, swingPatchIndex)
                canRestore = ok and type(current) == 'number'
                    and math.abs(current - swingApplied) < 0.00001
            end
            if canRestore then
                pcall(debug.setconstant, swingPatchFn, swingPatchIndex, swingPatchOriginal)
            end
        end
        swingPatchFn, swingPatchIndex, swingPatchOriginal, swingApplied = nil, nil, nil, nil
    end
    local hitboxesActive = false
    local autoToggleConnection = nil
    local autoToggleFrameCounter = 0

    local vector3new = Vector3.new
    local vector3one = Vector3.one

    local colorList = {
        Red = Color3.fromRGB(255, 0, 0),
        Blue = Color3.fromRGB(0, 100, 255),
        Green = Color3.fromRGB(0, 255, 0),
        Yellow = Color3.fromRGB(255, 255, 0),
        Orange = Color3.fromRGB(255, 140, 0),
        Purple = Color3.fromRGB(180, 0, 255),
        White = Color3.fromRGB(255, 255, 255),
        Cyan = Color3.fromRGB(0, 255, 255),
        Pink = Color3.fromRGB(255, 50, 150),
        Black = Color3.fromRGB(0, 0, 0)
    }

    local function shouldCreateHitbox(ent)
        if not ent.Targetable then return false end
        if ent.Player and Targets and Targets.Players and Targets.Players.Enabled then return true end
        if not ent.Player and Targets and Targets.NPCs and Targets.NPCs.Enabled then return true end
        return false
    end

    local _wallRayParams = RaycastParams.new()
    _wallRayParams.FilterType = Enum.RaycastFilterType.Exclude
    local function isTargetBehindWall(ent)
        if not Targets or not Targets.Walls or not Targets.Walls.Enabled then return false end
        if not ent.RootPart then return false end
        if not entitylib.isAlive or not entitylib.character or not entitylib.character.RootPart then return false end
        local origin = entitylib.character.RootPart.Position
        local target = ent.RootPart.Position
        local direction = target - origin
        _wallRayParams.FilterDescendantsInstances = {entitylib.character, ent.Character}
        local result = workspace:Raycast(origin, direction, _wallRayParams)
        if result then
            local hitDist = (result.Position - origin).Magnitude
            local targetDist = direction.Magnitude
            if hitDist < targetDist - 0.5 then return true end
        end
        return false
    end

    local cachedExpandSize = vector3new(3, 6, 3)
    local lastExpandValue = 0
    local function updateExpandSize(val)
        if val ~= lastExpandValue then
            lastExpandValue = val
            cachedExpandSize = vector3new(3, 6, 3) + vector3one * (val / 5)
        end
    end

    local function createHitbox(ent)
        if not shouldCreateHitbox(ent) then return end
        if isTargetBehindWall(ent) then return end
        if objects[ent] then return end
        for _, old in ent.Character:GetChildren() do
            if old.Name == 'AeroHitbox' then old:Destroy() end
        end
        local hitbox = Instance.new('Part')
        hitbox.Name = 'AeroHitbox'
        hitbox.Archivable = false
        hitbox.Size = cachedExpandSize
        hitbox.CFrame = ent.RootPart.CFrame
        hitbox.CanCollide = false
        hitbox.CanTouch = false
        hitbox.Massless = true
        hitbox.Transparency = Visible and Visible.Enabled and 0.5 or 1
        hitbox.LocalTransparencyModifier = Visible and Visible.Enabled and 0 or 1
        if Visible and Visible.Enabled and VisibleColor then
            hitbox.Color = colorList[VisibleColor.Value] or colorList.Red
        end
        hitbox.Parent = ent.Character
        local weld = Instance.new('WeldConstraint')
        weld.Part0 = ent.RootPart
        weld.Part1 = hitbox
        weld.Parent = hitbox
        local ev = Instance.new('ObjectValue')
        ev.Name = 'EntityValue'
        ev.Value = ent.Character
        ev.Parent = hitbox
        game:GetService('CollectionService'):AddTag(hitbox, 'Hitbox')
        hitbox:GetPropertyChangedSignal('Transparency'):Connect(function()
            local want = Visible and Visible.Enabled and 0.5 or 1
            if hitbox.Transparency ~= want then
                hitbox.Transparency = want
            end
        end)
        hitbox:GetPropertyChangedSignal('LocalTransparencyModifier'):Connect(function()
            local want = Visible and Visible.Enabled and 0 or 1
            if hitbox.LocalTransparencyModifier ~= want then
                hitbox.LocalTransparencyModifier = want
            end
        end)
        objects[ent] = hitbox
    end

    local function clearHitboxes()
        for _, part in pairs(objects) do part:Destroy() end
        table.clear(objects)
        for _, plr in playersService:GetPlayers() do
            local char = plr.Character
            if char then
                for _, old in char:GetChildren() do
                    if old.Name == 'AeroHitbox' then old:Destroy() end
                end
            end
        end
        for _, ent in entitylib.List do
            local char = ent.Character
            if char then
                for _, old in char:GetChildren() do
                    if old.Name == 'AeroHitbox' then old:Destroy() end
                end
            end
        end
    end

    local function refreshAllHitboxes()
        clearHitboxes()
        local entityList = entitylib.List
        for i = 1, #entityList do
            createHitbox(entityList[i])
        end
    end

    local function handleAutoToggle()
        if not AutoToggle or not AutoToggle.Enabled then return end
        if not HitBoxes.Enabled or Mode.Value ~= 'Player' then return end
        local holdingSword = isSword()
        if holdingSword and not hitboxesActive then
            hitboxesActive = true
            refreshAllHitboxes()
        elseif not holdingSword and hitboxesActive then
            hitboxesActive = false
            clearHitboxes()
        end
    end

    HitBoxes = vape.Categories.Combat:CreateModule({
        Name = 'HitBoxes',
        Function = function(callback)
            if callback then
                updateExpandSize(Expand.Value)
                if Mode.Value == 'Sword' then
                    set = applySwingExpand(Expand.Value)
                    if not set then
                        notif('HitBoxes', 'couldnt find the sword hitbox value so sword mode wont work rn gng', 6, 'alert')
                    end
                else
                    HitBoxes:Clean(entitylib.Events.EntityAdded:Connect(function(ent)
                        if AutoToggle and AutoToggle.Enabled then
                            if hitboxesActive then createHitbox(ent) end
                        else
                            createHitbox(ent)
                        end
                    end))
                    HitBoxes:Clean(entitylib.Events.EntityRemoving:Connect(function(ent)
                        local obj = objects[ent]
                        if obj then obj:Destroy() objects[ent] = nil end
                    end))
                    if AutoToggle and AutoToggle.Enabled then
                        handleAutoToggle()
                        if not autoToggleConnection or not autoToggleConnection.Connected then
                            autoToggleFrameCounter = 0
                            autoToggleConnection = runService.Heartbeat:Connect(function()
                                autoToggleFrameCounter = autoToggleFrameCounter + 1
                                if autoToggleFrameCounter % 5 == 0 then
                                    handleAutoToggle()
                                end
                            end)
                            HitBoxes:Clean(autoToggleConnection)
                        end
                    else
                        refreshAllHitboxes()
                    end
                    local hitboxThrottleCounter = 0
                    HitBoxes:Clean(runService.Heartbeat:Connect(function()
                        if not Targets or not Targets.Walls or not Targets.Walls.Enabled then return end
                        hitboxThrottleCounter = hitboxThrottleCounter + 1
                        if hitboxThrottleCounter % 20 ~= 0 then return end
                        for ent, part in pairs(objects) do
                            if isTargetBehindWall(ent) then
                                part:Destroy()
                                objects[ent] = nil
                            end
                        end
                        local entityList = entitylib.List
                        for i = 1, #entityList do
                            local ent = entityList[i]
                            if not objects[ent] then
                                if AutoToggle and AutoToggle.Enabled then
                                    if hitboxesActive then createHitbox(ent) end
                                else
                                    createHitbox(ent)
                                end
                            end
                        end
                    end))
                end
            else
                hitboxesActive = false
                if set then
                    restoreSwingExpand()
                    set = false
                end
                clearHitboxes()
            end
        end,
        Tooltip = 'increases attack hitbox'
    })

    HitBoxes.ExtraText = function()
        return Expand and tostring(Expand.Value) or ''
    end

    Targets = HitBoxes:CreateTargets({
        Players = true,
        Walls = false,
        NPCs = false,
        Function = function()
            if HitBoxes.Enabled and Mode.Value == 'Player' then
                if AutoToggle and AutoToggle.Enabled then
                    if hitboxesActive then refreshAllHitboxes() end
                else
                    refreshAllHitboxes()
                end
            end
        end
    })

    Mode = HitBoxes:CreateDropdown({
        Name = 'Mode',
        List = {'Sword', 'Player'},
        Function = function(val)
            local isPlayer = val == 'Player'
            if AutoToggle then AutoToggle.Object.Visible = isPlayer end
            if Visible then Visible.Object.Visible = isPlayer end
            if VisibleColor then VisibleColor.Object.Visible = isPlayer and Visible.Enabled end
            if HitBoxes.Enabled then HitBoxes:Toggle() HitBoxes:Toggle() end
        end,
    })

    Expand = HitBoxes:CreateSlider({
        Name = 'Expand amount',
        Min = 0,
        Max = 30,
        Default = 14.4,
        Decimal = 10,
        Function = function(val)
            updateExpandSize(val)
            pcall(function() vape:UpdateTextGUI() end)
            if HitBoxes.Enabled then
                if Mode.Value == 'Sword' then
                    set = applySwingExpand(val) or set
                else
                    for _, part in pairs(objects) do part.Size = cachedExpandSize end
                end
            end
        end,
        Suffix = function(val)
            return val == 1 and 'stud' or 'studs'
        end
    })

    AutoToggle = HitBoxes:CreateToggle({
        Name = 'Auto Toggle',
        Default = false,
        Tooltip = 'enables hitbox when holding sword, disable when not',
        Function = function(callback)
            if callback then
                if autoToggleConnection then autoToggleConnection:Disconnect() end
                hitboxesActive = false
                autoToggleFrameCounter = 0
                autoToggleConnection = runService.Heartbeat:Connect(function()
                    autoToggleFrameCounter = autoToggleFrameCounter + 1
                    if autoToggleFrameCounter % 5 == 0 then
                        handleAutoToggle()
                    end
                end)
                HitBoxes:Clean(autoToggleConnection)
                handleAutoToggle()
            else
                if autoToggleConnection then
                    autoToggleConnection:Disconnect()
                    autoToggleConnection = nil
                end
                hitboxesActive = false
                if HitBoxes.Enabled and Mode.Value == 'Player' then
                    refreshAllHitboxes()
                end
            end
        end
    })

    Visible = HitBoxes:CreateToggle({
        Name = 'Visible',
        Default = false,
        Function = function(callback)
            if VisibleColor then VisibleColor.Object.Visible = callback end
            if HitBoxes.Enabled and Mode.Value == 'Player' then
                local transparency = callback and 0.5 or 1
                local col = callback and VisibleColor and (colorList[VisibleColor.Value] or colorList.Red) or nil
                for _, part in pairs(objects) do
                    part.LocalTransparencyModifier = callback and 0 or 1
                    part.Transparency = transparency
                    if col then part.Color = col end
                end
            end
        end
    })

    VisibleColor = HitBoxes:CreateDropdown({
        Name = 'Hitbox Color',
        List = {'Red', 'Blue', 'Green', 'Yellow', 'Orange', 'Purple', 'White', 'Cyan', 'Pink', 'Black'},
        Default = 'Red',
        Visible = false,
        Function = function(val)
            if HitBoxes.Enabled and Mode.Value == 'Player' and Visible.Enabled then
                local col = colorList[val] or colorList.Red
                for _, part in pairs(objects) do part.Color = col end
            end
        end
    })

    task.spawn(function()
        repeat task.wait() until Mode and Mode.Value
        local isPlayer = Mode.Value == 'Player'
        AutoToggle.Object.Visible = isPlayer
        Visible.Object.Visible = isPlayer
    end)

    task.defer(function()
        if VisibleColor and VisibleColor.Object then
            VisibleColor.Object.Visible = false
        end
    end)
end)

run(function()
	local DeviceSpoofer
	local Device
	local inputController, originalGetter, wrappedGetter, previousType
	local generation = 0

	local function controller()
		if bedwars.UserInputController then
			return bedwars.UserInputController
		end
		local knit = bedwars.Knit
		return knit and knit.Controllers and knit.Controllers.UserInputController
	end

	local function reportDevice(deviceType)
		if not deviceType or not bedwars.Client then return end
		local ok, remote = pcall(function()
			return bedwars.Client:Get('SendUserInputType')
		end)
		if ok and remote then
			pcall(function()
				remote:SendToServer({userInputType = deviceType})
			end)
		end
	end

	local function restore()
		generation += 1
		if inputController and wrappedGetter and inputController.getUserInputType == wrappedGetter then
			inputController.getUserInputType = originalGetter
		end
		if previousType then
			reportDevice(previousType)
		end
		inputController, originalGetter, wrappedGetter, previousType = nil, nil, nil, nil
	end

	DeviceSpoofer = vape.Categories.Utility:CreateModule({
		Name = 'DeviceSpoofer',
		Function = function(enabled)
			if not enabled then
				restore()
				return
			end

			restore()
			local current = controller()
			if not current or type(current.getUserInputType) ~= 'function' then
				notif('DeviceSpoofer', 'couldnt find the input controller so this cant run rn gng', 6, 'alert')
				task.defer(function()
					if DeviceSpoofer.Enabled then
						DeviceSpoofer:Toggle()
					end
				end)
				return
			end

			inputController = current
			originalGetter = current.getUserInputType
			local ok, deviceType = pcall(originalGetter, current)
			previousType = ok and type(deviceType) == 'string' and deviceType or nil

			local token = generation
			wrappedGetter = function(self, ...)
				if generation ~= token or not DeviceSpoofer.Enabled then
					return originalGetter(self, ...)
				end
				return string.upper(Device.Value)
			end

			current.getUserInputType = wrappedGetter
			reportDevice(string.upper(Device.Value))
		end,
		ExtraText = function()
			return Device and Device.Value or ''
		end,
		Tooltip = 'changes what device the game thinks ur on, mobile pc or gamepad'
	})

	Device = DeviceSpoofer:CreateDropdown({
		Name = 'Device',
		List = {'Mobile', 'PC', 'Gamepad'},
		Default = 'PC',
		Function = function(value)
			if DeviceSpoofer.Enabled then
				reportDevice(string.upper(value))
			end
		end
	})

	vape:Clean(restore)
end)

run(function()
	local InfKrystal
	local KIT = 'glacial_skater'
	local SEND_GAP = 0.125
	local MINUTE_CAP = 600
	local sent = {}
	local head = 1
	local tail = 0
	local hookedController = nil

	local function usingKrystal()
		if store.equippedKit == KIT then return true end
		local kits = store.equippedKits
		return type(kits) == 'table' and table.find(kits, KIT) ~= nil
	end

	local function hasBudget(now)
		while head <= tail and now - sent[head] > 60 do
			sent[head] = nil
			head += 1
		end
		return tail - head + 1 < MINUTE_CAP
	end

	local function noteSend(now)
		tail += 1
		sent[tail] = now
	end

	local function unhook()
		if hookedController then
			rawset(hookedController, 'updateMomentum', nil)
			hookedController = nil
		end
	end

	local function hook()
		local controller = bedwars.GlacialSkaterController
		if not controller or hookedController == controller then return end
		unhook()
		local original = controller.updateMomentum
		if type(original) ~= 'function' then return end
		rawset(controller, 'updateMomentum', function(self, value, mode)
			if InfKrystal.Enabled and usingKrystal() then
				return original(self, 100, 'newValue')
			end
			return original(self, value, mode)
		end)
		hookedController = controller
	end

	InfKrystal = vape.Categories.Kits:CreateModule({
		Name = 'InfKrystal',
		Function = function(callback)
			local aeroAlive = newRun(InfKrystal)
			if callback then
				table.clear(sent)
				head, tail = 1, 0
				repeat
					pcall(function()
						if not (entitylib.isAlive and store.matchState ~= 0 and usingKrystal()) then
							return
						end
						hook()
						local controller = hookedController
						if controller and controller.momentum ~= 100 then
							controller:updateMomentum(100, 'newValue')
						end
						local now = os.clock()
						if hasBudget(now) then
							noteSend(now)
							bedwars.Client:Get('MomentumUpdate'):SendToServer({momentumValue = 100})
						end
					end)
					task.wait(SEND_GAP)
				until not aeroAlive()
				local controller = hookedController
				unhook()
				if controller then
					pcall(controller.updateMomentum, controller, 0, 'newValue')
				end
			end
		end,
		Tooltip = 'keeps ur krystal momentum maxed, only works with the krystal kit'
	})
end)

run(function()
	local KnockbackDisplace
	local KnockbackDisplaceMode
	local KnockbackChance
	local UpPower
	local originalApplyKnockback
	local hookedUtil
	local installedHook
	local hooked = false

	local _cachedKnockbackUtil = nil
	local function findKnockbackUtil()
		if _cachedKnockbackUtil and rawget(_cachedKnockbackUtil, 'applyKnockback') then
			return _cachedKnockbackUtil
		end
		for _, v in getgc(true) do
			if type(v) == 'table' and rawget(v, 'applyKnockback') and rawget(v, 'getDirection') and rawget(v, 'applyKnockbackDirection') then
				_cachedKnockbackUtil = v
				return v
			end
		end
	end

	local function unhookKnockback()
		if hookedUtil and originalApplyKnockback then
			pcall(function()
				if rawget(hookedUtil, 'applyKnockback') == installedHook then
					hookedUtil.applyKnockback = originalApplyKnockback
				end
			end)
		end
		hookedUtil = nil
		installedHook = nil
		originalApplyKnockback = nil
		hooked = false
	end

	KnockbackDisplace = vape.Categories.Combat:CreateModule({
		Name = 'KnockbackDisplace',
		Function = function(callback)
			if callback then
				if hooked then return end
				local util = findKnockbackUtil()
				if not util then
					notif('KnockbackDisplace', 'Failed to hook knockback!', 3)
					KnockbackDisplace:Toggle()
					return
				end
				originalApplyKnockback = util.applyKnockback
				local capturedOriginal = originalApplyKnockback
				local hookFn = function(hrp, mass, sourcePos, modifier)
					if not capturedOriginal then return end
					if not KnockbackDisplace.Enabled then
						return capturedOriginal(hrp, mass, sourcePos, modifier)
					end
					if math.random(1, 100) > KnockbackChance.Value then
						return capturedOriginal(hrp, mass, sourcePos, modifier)
					end
					local dir = KnockbackDisplaceMode.Value
					if dir == 'Void' then
						hrp:ApplyImpulse(Vector3.new(0, -mass * 60, 0))
						return
					elseif dir == 'Up' then
						hrp:ApplyImpulse(Vector3.new(0, mass * UpPower.Value, 0))
						return
					else
						local hrpPos = hrp.Position
						local cf = hrp.CFrame
						local fakeSource
						if dir == 'Left' then
							fakeSource = hrpPos + cf.RightVector * 10
						elseif dir == 'Right' then
							fakeSource = hrpPos - cf.RightVector * 10
						elseif dir == 'Reverse' then
							if sourcePos then
								fakeSource = Vector3.new(2 * hrpPos.X - sourcePos.X, sourcePos.Y, 2 * hrpPos.Z - sourcePos.Z)
							end
						end
						return capturedOriginal(hrp, mass, fakeSource or sourcePos, modifier)
					end
				end
				util.applyKnockback = hookFn
				hookedUtil = util
				installedHook = hookFn
				hooked = true
			else
				unhookKnockback()
			end
		end,
		Tooltip = 'changes your knockback direction'
	})

	vape:Clean(unhookKnockback)

	KnockbackDisplaceMode = KnockbackDisplace:CreateDropdown({
		Name = 'KnockbackDisplace',
		List = {'Up', 'Left', 'Right', 'Reverse'},
		Default = 'Reverse',
		Tooltip = 'pick where ur knockback sends u gng',
		Function = function(val)
			if UpPower and UpPower.Object then UpPower.Object.Visible = val == 'Up' end
		end
	})
	UpPower = KnockbackDisplace:CreateSlider({
		Name = 'up power',
		Min = 10,
		Max = 120,
		Default = 48,
		Visible = false,
		Tooltip = 'how hard u get launched up, higher means u go higher'
	})
	KnockbackChance = KnockbackDisplace:CreateSlider({
		Name = 'chance',
		Min = 0,
		Max = 100,
		Default = 100,
		Suffix = '%',
		Tooltip = 'how often it actually changes ur knockback, 100 means every hit'
	})
	task.defer(function()
		if UpPower and UpPower.Object then UpPower.Object.Visible = KnockbackDisplaceMode.Value == 'Up' end
	end)
end)

run(function()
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
		pcall(writefile, choice_file, httpService:JSONEncode(choices))
	end

	local function loadLibrary()
		local path = 'aerov4/libraries/kitskins.lua'
		if not isfile(path) then
			local commit = 'main'
			pcall(function()
				local saved = readfile('aerov4/profiles/commit.txt')
				if #saved == 40 then commit = saved end
			end)
			local ok, body = pcall(function()
				return game:HttpGet('https://raw.githubusercontent.com/wrealaero/aerov4/' .. commit .. '/libraries/kitskins.lua', true)
			end)
			if ok and type(body) == 'string' and body ~= '404: Not Found' then
				pcall(writefile, path, '--This watermark is used to delete the file if its cached, remove it to make the file persist after vape updates.\n' .. body)
			end
		end
		if isfile(path) then
			local ok, lib = pcall(function()
				return loadstring(readfile(path), 'kitskins')()
			end)
			if ok and type(lib) == 'table' then
				return lib
			end
		end
		return nil
	end

	local function whatKit()
		return skins.currentKit(store.equippedKit)
	end

	local function setAttribute(char, id)
		if not oldAttr then
			oldAttr = {char = char, value = char:GetAttribute('KitSkin')}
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
		if not id or not KitSkinChanger.Enabled then return end
		task.spawn(function()
			local spec, err = skins.fetch(kitNow, id)
			if mine ~= token or not KitSkinChanger.Enabled then return end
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

	local function rebuild()
		kitNow = whatKit()
		table.clear(ids)
		table.clear(labelOf)
		local labels = {'none'}
		if kitNow then
			for _, entry in skins.list(kitNow) do
				ids[entry.label] = entry.id
				labelOf[entry.id] = entry.label
				table.insert(labels, entry.label)
			end
		end
		loading = true
		Skin:Change(labels)
		Skin:SetValue(kitNow and labelOf[choices[kitNow]] or 'none')
		loading = false
		refresh()
	end

	local function onChange(_, byUser)
		if loading or not byUser or not Skin then return end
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
						if KitSkinChanger.Enabled then KitSkinChanger:Toggle() end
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
				repeat
					if whatKit() ~= kitNow then
						rebuild()
					elseif kitNow then
						local want = labelOf[choices[kitNow]] or 'none'
						if Skin.Value ~= want then
							loading = true
							Skin:SetValue(want)
							loading = false
						end
					end
					task.wait(1)
				until not KitSkinChanger.Enabled or loopId ~= myLoop
			else
				token += 1
				if skins then
					skins.restore()
				end
				clearAttribute()
			end
		end,
		Tooltip = 'wears the skins of the kit ur playing, only u can see it, remembers ur pick for each kit'
	})
	Skin = KitSkinChanger:CreateDropdown({
		Name = 'Skin',
		List = {'none'},
		Function = onChange,
		Tooltip = 'only shows skins for ur current kit, variants included'
	})
end)

run(function()
	local PearlChase
	local Range
	local FastPearl
	local LegitSwitch
	local SwitchBack
	local Highlight
	local PEARL = 'telepearl'
	local BOX = Vector3.new(1, 1, 1)
	local STEP = 0.05
	local MAX_FLIGHT = 6
	local GROUND_DROP = 7
	local MAX_TRIES = 2
	local HOLD_COLOR = Color3.fromRGB(255, 214, 0)
	local THROWN_COLOR = Color3.fromRGB(255, 60, 60)
	local cast = RaycastParams.new()
	cast.FilterType = Enum.RaycastFilterType.Include
	cast.IgnoreWater = true
	local gen = 0
	local loopGen = 0
	local busy = false
	local pending = nil
	local readyAt = 0
	local airUntil = 0
	local lockUntil = 0
	local rejects = 0
	local seen = {}
	local flying = {}
	local marks = {}
	local folder

	local function mapFilter()
		local map = workspace:FindFirstChild('Map')
		if not map then return false end
		cast.FilterDescendantsInstances = {map}
		return true
	end

	local function ownRoot()
		local ent = entitylib.character
		if entitylib.isAlive and ent and ent.RootPart and ent.RootPart.Parent then
			return ent.RootPart
		end
	end

	local function oneWay()
		local lag = prediction and prediction.getrawlag and prediction.getrawlag()
		if type(lag) == 'number' and lag >= 0 then
			return math.clamp(lag, 0, 0.5)
		end
		return 0.05
	end

	local function pearlMeta()
		return bedwars.ProjectileMeta and bedwars.ProjectileMeta[PEARL]
	end

	local function pearlSource()
		local meta = bedwars.ItemMeta and bedwars.ItemMeta[PEARL]
		return meta and meta.projectileSource
	end

	local function gameCooldown(src)
		local cd = tonumber(src and src.fireDelaySec) or 0.15
		pcall(function()
			local ev = bedwars.ClientSyncEvents.ProjectileCooldownModifierCheck:fire(cd)
			if ev and type(ev.cooldown) == 'number' then
				cd = ev.cooldown
			end
		end)
		return cd
	end

	local function cooldownId(src)
		return (src and src.cooldownId) or (PEARL .. '-proj-source')
	end

	local function gameCooling(src)
		local left = 0
		pcall(function()
			local controller = bedwars.CooldownController
			local id = cooldownId(src)
			if controller and controller:isOnCooldown(id) then
				left = tonumber(controller:getRemainingCooldown(id)) or 0
			end
		end)
		return left
	end

	local function effectOn(char, name)
		local value = char and char:GetAttribute('StatusEffect_' .. name)
		if type(value) == 'number' then
			return value > workspace:GetServerTimeNow() + 0.05
		end
		return value == true
	end

	local function cantThrow()
		if lplr:GetAttribute('FlagHolder') == true then return true end
		local char = lplr.Character
		return effectOn(char, 'grounded') or effectOn(char, 'frosted') or effectOn(char, 'silence')
	end

	local function findPearl()
		for _, item in invItems() do
			if item.itemType == PEARL and item.tool and item.tool.Parent and (tonumber(item.amount) or 1) > 0 then
				return item
			end
		end
	end

	local function handValue()
		local hand = lplr.Character and lplr.Character:FindFirstChild('HandInvItem')
		return hand and hand.Value
	end

	local function shooterChar(shooter)
		if typeof(shooter) == 'Instance' then
			if shooter:IsA('Player') then return shooter.Character end
			return shooter
		elseif type(shooter) == 'number' then
			local plr = playersService:GetPlayerByUserId(shooter)
			return plr and plr.Character
		end
	end

	local function enemyEntity(char)
		if not char or char == lplr.Character then return nil end
		for _, ent in entitylib.List do
			if ent.Character == char then
				if ent.Targetable and ent.RootPart and ent.RootPart.Parent and (ent.Health == nil or ent.Health > 0) then
					return ent
				end
				return nil
			end
		end
	end

	local function pointAt(origin, velocity, gravity, t)
		return origin + velocity * t - Vector3.new(0, 0.5 * gravity * t * t, 0)
	end

	local function nonBlocking(part)
		return part:GetAttribute('IgnoreProjectileCollision') == true or collectionService:HasTag(part, 'ProjectilesIgnore')
	end

	local function castBlock(from, segment)
		local total = segment.Magnitude
		local dir = segment / total
		local travelled = 0
		for _ = 1, 8 do
			local hit = workspace:Blockcast(CFrame.new(from + dir * travelled), BOX, dir * (total - travelled), cast)
			if not hit then return nil end
			if not nonBlocking(hit.Instance) then
				return hit, travelled + hit.Distance
			end
			travelled = travelled + hit.Distance + 0.3
			if travelled >= total then return nil end
		end
	end

	local function groundBelow(from)
		local origin = from
		local left = GROUND_DROP
		for _ = 1, 4 do
			local hit = workspace:Raycast(origin, Vector3.new(0, -left, 0), cast)
			if not hit then return false end
			if not nonBlocking(hit.Instance) then return true end
			left = left - (origin.Y - hit.Position.Y) - 0.1
			if left <= 0 then return false end
			origin = Vector3.new(hit.Position.X, hit.Position.Y - 0.1, hit.Position.Z)
		end
		return false
	end

	local function predictLanding(origin, velocity, gravity)
		if not mapFilter() then return nil end
		local previous = origin
		for step = 1, math.floor(MAX_FLIGHT / STEP) do
			local point = pointAt(origin, velocity, gravity, step * STEP)
			local segment = point - previous
			if segment.Magnitude > 0.001 then
				local hit, distance = castBlock(previous, segment)
				if hit then
					local landing = previous + segment.Unit * distance
					if not groundBelow(landing + Vector3.new(0, 1, 0)) then
						return nil
					end
					return landing, (step - 1) * STEP + STEP * math.clamp(distance / segment.Magnitude, 0, 1)
				end
			end
			previous = point
		end
		return nil
	end

	local function firstBlock(origin, velocity, gravity, duration, destination)
		if not mapFilter() then return origin end
		local previous = origin
		local steps = math.clamp(math.ceil(duration / 0.06), 8, 70)
		for step = 1, steps do
			local point = pointAt(origin, velocity, gravity, duration * step / steps)
			local segment = point - previous
			if segment.Magnitude > 0.001 then
				local hit = castBlock(previous, segment)
				if hit and (hit.Position - destination).Magnitude > 4 then
					return hit.Position
				end
			end
			previous = point
		end
	end

	local function aimAt(origin, destination, boost)
		local meta = pearlMeta()
		local speed = (tonumber(meta and meta.launchVelocity) or 120) * boost
		local gravity = tonumber(meta and meta.gravitationalAcceleration) or 70
		if speed <= 0 or gravity <= 0 then return nil end
		local delta = destination - origin
		local flat = Vector3.new(delta.X, 0, delta.Z)
		local range = flat.Magnitude
		if range < 1 then return nil end
		local disc = speed ^ 4 - gravity * (gravity * range ^ 2 + 2 * delta.Y * speed ^ 2)
		if disc < 0 then return nil end
		local best
		for _, sign in {-1, 1} do
			local angle = math.atan((speed ^ 2 + sign * math.sqrt(disc)) / (gravity * range))
			local flatSpeed = math.cos(angle) * speed
			if flatSpeed > 0.001 then
				local duration = range / flatSpeed
				local velocity = flat.Unit * flatSpeed + Vector3.new(0, math.sin(angle) * speed, 0)
				if duration <= MAX_FLIGHT then
					local block = firstBlock(origin, velocity, gravity, duration, destination)
					if not block then
						return velocity, duration
					end
					local miss = (block - destination).Magnitude
					if not best or miss < best.miss then
						best = {velocity = velocity, duration = duration, miss = miss}
					end
				end
			end
		end
		return nil, nil, best
	end

	local function solve(origin, destination, preferBoost)
		local best
		for _, boost in (preferBoost and {2, 1} or {1, 2}) do
			local velocity, duration, blocked = aimAt(origin, destination, boost)
			if velocity then return velocity, duration, boost > 1 end
			if blocked and (not best or blocked.miss < best.miss) then
				best = blocked
				best.boosted = boost > 1
			end
		end
		if best then
			return best.velocity, best.duration, best.boosted
		end
	end

	local function newId()
		return httpService:GenerateGUID(false):sub(1, 8):upper()
	end

	local function sendPearl(pearl, origin, selfPos, velocity)
		local source = pearlSource()
		if not source then return false end
		local shotId = newId()
		local launch = {shotId = newId(), drawDurationSec = math.max(1, tonumber(source.maxStrengthChargeSec) or 0)}
		local localProj
		pcall(function()
			localProj = bedwars.ProjectileController:createLocalProjectile(source, PEARL, PEARL, origin, shotId, velocity, launch, nil, nil, pearl.tool)
		end)
		local done, accepted = false, false
		task.spawn(function()
			local ok, res = pcall(function()
				local name = type(remotes.FireProjectile) == 'string' and remotes.FireProjectile ~= '' and remotes.FireProjectile or 'ProjectileFire'
				return bedwars.Client:Get(name):CallServer(pearl.tool, PEARL, PEARL, origin, selfPos, velocity, shotId, launch, workspace:GetServerTimeNow() - 0.045)
			end)
			if ok and type(res) == 'table' and res.accepted == true then
				accepted = true
				if typeof(res.model) == 'Instance' then
					pcall(function()
						res.model.Parent = replicatedStorage
					end)
				end
			end
			done = true
		end)
		local limit = os.clock() + 1.5
		while not done and os.clock() < limit do
			task.wait()
		end
		if not accepted and localProj and typeof(localProj) == 'Instance' and localProj.Parent then
			pcall(function()
				localProj:Destroy()
			end)
		end
		return accepted
	end

	local function equipPearl(tool)
		local hand = lplr.Character and lplr.Character:FindFirstChild('HandInvItem')
		if not hand then return false end
		if hand.Value == tool then return true end
		if LegitSwitch.Enabled then
			local slot = getHotbar(tool)
			if slot then
				hotbarSwitch(slot)
				local limit = os.clock() + 0.35
				while hand.Value ~= tool and os.clock() < limit do
					task.wait()
				end
			end
		end
		if hand.Value ~= tool then
			switchItem(tool, 0)
		end
		if hand.Value ~= tool then return false end
		task.wait(math.clamp(oneWay() + 0.03, 0.05, 0.25))
		return hand.Value == tool
	end

	local function restoreHand(tool, before, beforeSlot)
		local now = handValue()
		if now ~= nil and now ~= tool then return end
		if not (before and before.Parent) then return end
		if LegitSwitch.Enabled and beforeSlot ~= nil then
			hotbarSwitch(beforeSlot)
		end
		if handValue() ~= before then
			switchItem(before, 0)
		end
	end

	local function targetAlive(c)
		return enemyEntity(c.char) ~= nil and os.clock() <= c.expires
	end

	local function chase(c, myGen)
		local src = pearlSource()
		if not src then return end
		local function live()
			return PearlChase.Enabled and myGen == gen and ownRoot() ~= nil
		end
		local function refresh()
			local newer = pending
			if newer and newer ~= c then
				pending = nil
				if targetAlive(newer) then
					c = newer
				end
			end
		end
		while live() do
			refresh()
			if not targetAlive(c) then return end
			local left = math.max(readyAt - os.clock(), gameCooling(src))
			if left <= 0.004 then break end
			task.wait(math.min(left, 0.1))
		end
		if not live() then return end
		refresh()
		if not targetAlive(c) or cantThrow() or os.clock() < airUntil then return end
		local pearl = findPearl()
		if not pearl then return end

		local before = handValue()
		local beforeSlot = store.inventory and store.inventory.hotbarSlot
		local moved = before ~= pearl.tool
		local rootNow = ownRoot()
		if not rootNow then return end
		local firstVelocity = solve(rootNow.Position + Vector3.new(0, 1.5, 0), c.landing, FastPearl.Enabled)
		if not firstVelocity then return end
		local flight, tried = nil, false
		lockUntil = math.huge
		pcall(function()
			if moved and not equipPearl(pearl.tool) then return end
			for attempt = 1, MAX_TRIES do
				if not (live() and targetAlive(c)) or cantThrow() then return end
				if handValue() ~= pearl.tool and not equipPearl(pearl.tool) then return end
				local root = ownRoot()
				if not root then return end
				local origin = root.Position + Vector3.new(0, 1.5, 0)
				local velocity, duration, boosted = solve(origin, c.landing, FastPearl.Enabled and attempt == 1)
				if not velocity then return end
				tried = true
				if sendPearl(pearl, origin, root.Position, velocity) then
					flight = duration
					return
				end
				if boosted then
					local slow, slowDuration = aimAt(origin, c.landing, 1)
					if slow and sendPearl(pearl, origin, root.Position, slow) then
						flight = slowDuration
						return
					end
				end
				task.wait(0.12)
			end
		end)
		if moved and (not LegitSwitch.Enabled or SwitchBack.Enabled) then
			pcall(restoreHand, pearl.tool, before, beforeSlot)
		end
		lockUntil = os.clock() + 0.3
		if flight then
			rejects = 0
			local cd = gameCooldown(src)
			readyAt = os.clock() + cd + 0.03
			airUntil = os.clock() + flight + 0.5
			pcall(function()
				bedwars.CooldownController:setOnCooldown(cooldownId(src), cd, {})
			end)
		elseif tried then
			rejects = rejects + 1
			readyAt = os.clock() + math.min(0.25 * 2 ^ (rejects - 1), 2)
		end
	end

	local function drain(myGen)
		while PearlChase.Enabled and myGen == gen do
			local c = pending
			pending = nil
			if not c then break end
			if os.clock() <= c.expires then
				pcall(chase, c, myGen)
			end
		end
		if myGen == gen then
			busy = false
		end
	end

	local function submit(c)
		pending = c
		if busy then return end
		busy = true
		task.spawn(drain, gen)
	end

	local function handle(char, origin, velocity)
		local meta = pearlMeta()
		local gravity = tonumber(meta and meta.gravitationalAcceleration) or 70
		local landing, landTime = predictLanding(origin, velocity, gravity)
		local now = os.clock()
		if char == lplr.Character then
			airUntil = math.max(airUntil, now + (landTime or 2) + 0.4)
			return
		end
		if not enemyEntity(char) then return end
		for key, f in flying do
			if now > f.till then
				flying[key] = nil
			end
		end
		flying[char] = {till = now + (landTime or MAX_FLIGHT) + 0.5}
		local root = ownRoot()
		if not (root and landing) then return end
		if (origin - root.Position).Magnitude > Range.Value then return end
		submit({char = char, landing = landing, expires = now + landTime + 2})
	end

	local function onLaunch(data)
		if not PearlChase.Enabled or type(data) ~= 'table' or data.projectileType ~= PEARL then return end
		local origin, velocity = data.origin, data.launchVelocity
		if typeof(origin) ~= 'Vector3' or typeof(velocity) ~= 'Vector3' then return end
		local char = shooterChar(data.shooter)
		if not char then return end
		local key = data.projectile or (tostring(origin) .. tostring(velocity))
		local now = os.clock()
		if seen[key] then return end
		seen[key] = now
		for k, t in seen do
			if now - t > 6 then
				seen[k] = nil
			end
		end
		task.spawn(pcall, handle, char, origin, velocity)
	end

	local function onDestroy(data)
		if type(data) ~= 'table' or data.projectileType ~= PEARL then return end
		local proj = data.projectile
		local uid = typeof(proj) == 'Instance' and proj:GetAttribute('ProjectileShooter') or nil
		if type(uid) ~= 'number' then return end
		if uid == lplr.UserId then
			airUntil = 0
			return
		end
		local plr = playersService:GetPlayerByUserId(uid)
		local char = plr and plr.Character
		if char then
			flying[char] = nil
		end
	end

	local function onStart(data)
		if type(data) == 'table' and data.projectileType == PEARL and os.clock() < lockUntil then
			pcall(function()
				data:setCancelled(true)
			end)
		end
	end

	local function holdsPearl(char)
		local held = char:FindFirstChild('PublicHandInvItem')
		if held and held:IsA('ObjectValue') and held.Value and held.Value.Name == PEARL then
			return true
		end
		return char:FindFirstChild(PEARL) ~= nil
	end

	local function clearMarks()
		for char, mark in marks do
			mark:Destroy()
			marks[char] = nil
		end
	end

	local function paint(char, color)
		local mark = marks[char]
		if not color then
			if mark then
				mark:Destroy()
				marks[char] = nil
			end
			return
		end
		if not mark or not mark.Parent then
			mark = Instance.new('Highlight')
			mark.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			mark.FillTransparency = 0.55
			mark.OutlineTransparency = 0
			mark.Adornee = char
			if not folder or not folder.Parent then
				folder = Instance.new('Folder')
				folder.Name = 'PearlChaseHighlights'
				folder.Parent = vape.gui
			end
			mark.Parent = folder
			marks[char] = mark
		end
		if mark.Adornee ~= char then
			mark.Adornee = char
		end
		mark.FillColor = color
		mark.OutlineColor = color
	end

	local function highlightLoop(myLoop)
		while PearlChase.Enabled and Highlight.Enabled and myLoop == loopGen do
			local now = os.clock()
			local present = {}
			for _, ent in entitylib.List do
				local char = ent.Character
				if ent.Player and ent.Targetable and char and char.Parent and char ~= lplr.Character then
					present[char] = true
					local f = flying[char]
					if f and now > f.till then
						flying[char] = nil
						f = nil
					end
					if f then
						paint(char, THROWN_COLOR)
					elseif holdsPearl(char) then
						paint(char, HOLD_COLOR)
					else
						paint(char, nil)
					end
				end
			end
			for char in marks do
				if not present[char] then
					paint(char, nil)
				end
			end
			task.wait(0.2)
		end
		if myLoop == loopGen then
			clearMarks()
		end
	end

	local function startHighlight()
		if PearlChase.Enabled and Highlight.Enabled then
			loopGen = loopGen + 1
			task.spawn(highlightLoop, loopGen)
		end
	end

	local function keep(conn)
		PearlChase:Clean(function()
			pcall(function()
				if conn.Disconnect then
					conn:Disconnect()
				elseif conn.Destroy then
					conn:Destroy()
				end
			end)
		end)
	end

	PearlChase = vape.Categories.Utility:CreateModule({
		Name = 'PearlChase',
		Function = function(callback)
			gen = gen + 1
			loopGen = loopGen + 1
			busy = false
			pending = nil
			lockUntil = 0
			table.clear(seen)
			table.clear(flying)
			if not callback then
				clearMarks()
				return
			end
			readyAt, airUntil, rejects = 0, 0, 0
			startHighlight()
			local events = bedwars.ClientSyncEvents
			local hooked = false
			for name, handler in {ProjectileLaunched = onLaunch, ProjectileDestroy = onDestroy, StartLaunchProjectile = onStart} do
				local signal = events and events[name]
				if signal then
					local ok, conn = pcall(function()
						return signal:connect(handler)
					end)
					if ok and conn then
						keep(conn)
						if name == 'ProjectileLaunched' then
							hooked = true
						end
					end
				end
			end
			if not hooked then
				notif('PearlChase', 'couldnt hook pearl throws, try turning it off and on gng', 6, 'alert')
			end
		end,
		Tooltip = 'when an enemy in range throws a pearl, throws yours to the same landing spot'
	})
	Range = PearlChase:CreateSlider({
		Name = 'Range',
		Min = 10,
		Max = 200,
		Default = 120,
		Suffix = 'studs',
	})
	FastPearl = PearlChase:CreateToggle({
		Name = 'Fast pearl',
		Default = true,
		Tooltip = 'throws ur pearl at double speed so it lands before theirs'
	})
	LegitSwitch = PearlChase:CreateToggle({
		Name = 'Legit switch',
		Default = true,
		Tooltip = 'switches slots like a real player instead of snapping to the pearl',
		Function = function(enabled)
			if SwitchBack and SwitchBack.Object then
				SwitchBack.Object.Visible = enabled
			end
		end,
	})
	SwitchBack = PearlChase:CreateToggle({
		Name = 'Switch back',
		Default = true,
		Darker = true,
		Visible = LegitSwitch.Enabled,
		Tooltip = 'goes back to what u were holding after the throw'
	})
	Highlight = PearlChase:CreateToggle({
		Name = 'Highlight',
		Tooltip = 'enemies holding a pearl glow yellow, ones with a pearl in the air glow red',
		Function = function(enabled)
			if enabled then
				startHighlight()
			else
				loopGen = loopGen + 1
				clearMarks()
			end
		end
	})
end)

run(function()
	local AutoShoot
	local Targets
	local Mode
	local Range
	local KillauraTarget
	local session = 0
	local busy = false
	local held = false
	local hit = {ent = nil, at = 0}
	local cache = {item = nil, source = nil, id = nil, at = 0}
	local cdSeen = 0
	local touchHeld = false

	local function useTouch()
		return isMobile or inputService:GetLastInputType() == Enum.UserInputType.Touch
	end

	local function aimPoint()
		local last = inputService:GetLastInputType()
		if useTouch() or last.Name:sub(1, 7) == 'Gamepad' then
			return gameCamera.ViewportSize / 2
		end
		return inputService:GetMouseLocation()
	end

	local function sendInput(down)
		local point = aimPoint()
		if down then
			touchHeld = useTouch()
		end
		if touchHeld then
			VirtualInputManager:SendTouchEvent(7, down and 0 or 2, point.X, point.Y)
		else
			VirtualInputManager:SendMouseButtonEvent(point.X, point.Y, 0, down, game, 0)
		end
	end

	local function userHolding()
		if inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then return true end
		for _, pad in inputService:GetConnectedGamepads() do
			if inputService:IsGamepadButtonDown(pad, Enum.KeyCode.ButtonR2) then return true end
		end
		return false
	end

	local function releaseNow()
		if held then
			held = false
			pcall(sendInput, false)
		end
	end

	local function findCrossbow()
		local best, bestSource, bestDamage = nil, nil, -1
		for _, item in invItems() do
			if item.tool and item.itemType:lower():find('crossbow') and getHotbar(item.tool) ~= nil then
				local meta = bedwars.ItemMeta[item.itemType]
				local source = meta and meta.projectileSource
				if source then
					local damage = 0
					pcall(function()
						damage = bedwars.ProjectileMeta[source.projectileType('arrow')].combat.damage or 0
					end)
					if damage > bestDamage then
						best, bestSource, bestDamage = item, source, damage
					end
				end
			end
		end
		return best, bestSource
	end

	local function refreshCrossbow()
		if os.clock() - cache.at < 0.5 then return end
		cache.at = os.clock()
		cache.item, cache.source = findCrossbow()
		cache.id = cache.item and (cache.source.cooldownId or (cache.item.itemType .. '-proj-source')) or nil
	end

	local function onCooldown(id)
		return bedwars.CooldownController:isOnCooldown(id)
	end

	local function validTarget(ent)
		if not (ent and ent.RootPart and ent.Character and ent.Character.Parent) then return false end
		local hum = ent.Character:FindFirstChildOfClass('Humanoid')
		return hum ~= nil and hum.Health > 0
	end

	local function eligible(ent)
		if not validTarget(ent) or not ent.Targetable then return false end
		if ent.Player then
			if not Targets.Players.Enabled then return false end
		elseif ent.NPC then
			if not Targets.NPCs.Enabled then return false end
		else
			return false
		end
		if not entitylib.isAlive or not entitylib.isVulnerable(ent) then return false end
		local origin = entitylib.character.HumanoidRootPart.Position
		if (ent.RootPart.Position - origin).Magnitude > Range.Value then return false end
		if Targets.Walls.Enabled and entitylib.Wallcheck(origin, ent.RootPart.Position, true, ent) then return false end
		return true
	end

	local function getTarget()
		if KillauraTarget.Enabled then
			local ent = store.KillauraTarget
			return validTarget(ent) and ent or nil
		end
		local ent = hit.ent
		if not validTarget(ent) then
			hit.ent = nil
			return nil
		end
		local origin = entitylib.character.HumanoidRootPart.Position
		if (ent.RootPart.Position - origin).Magnitude > Range.Value then
			hit.ent = nil
			return nil
		end
		return eligible(ent) and ent or nil
	end

	local function aimedAt(ent)
		local point = aimPoint()
		local ray = gameCamera:ViewportPointToRay(point.X, point.Y)
		local toTarget = ent.RootPart.Position - ray.Origin
		if toTarget.Magnitude < 0.1 then return true end
		return math.deg(math.acos(math.clamp(ray.Direction:Dot(toTarget.Unit), -1, 1))) <= 10
	end

	local function kaBusy()
		return store.kaFast ~= nil and store.kaFast.busy == true
	end

	local function shoot(mine, ent, item, source, id)
		local legit = Mode.Value == 'legit'
		local tool = item.tool
		local before = store.inventory.hotbarSlot
		local switched = false

		local function holding()
			return store.hand ~= nil and store.hand.tool == tool
		end

		local function good()
			return AutoShoot.Enabled and session == mine and entitylib.isAlive and not guiBlocked() and holding()
		end

		local function restore()
			if switched and before ~= nil and holding() then
				hotbarSwitch(before)
			end
		end

		if not holding() then
			local slot = getHotbar(tool)
			if slot == nil then return end
			switched = hotbarSwitch(slot)
			local limit = os.clock() + 0.4
			while not holding() and os.clock() < limit do
				task.wait()
			end
			if not holding() then
				restore()
				return
			end
		end

		task.wait(switched and (legit and (0.1 + math.random(0, 3) / 100) or 0.1) or (legit and (0.02 + math.random(0, 3) / 100) or 0.02))

		if not good() or onCooldown(id) or not validTarget(ent) then
			restore()
			return
		end

		for attempt = 1, 3 do
			if not good() or onCooldown(id) then break end
			held = true
			sendInput(true)
			local hold = (source.maxStrengthChargeSec or 0) + (legit and math.random(1, 4) / 100 or 0)
			hold = math.max(hold, isMobile and 0.35 or 0.05)
			local finish = os.clock() + hold
			repeat
				task.wait()
			until os.clock() >= finish or not good()
			releaseNow()
			local check = os.clock() + 0.25
			repeat
				task.wait()
			until onCooldown(id) or os.clock() >= check
			if onCooldown(id) then break end
			task.wait(0.08 * attempt)
		end

		task.wait(0.03)
		restore()
	end

	local function step(mine)
		refreshCrossbow()
		local item, source, id = cache.item, cache.source, cache.id
		if not item then return end
		if onCooldown(id) then
			cdSeen = os.clock()
			return
		end
		if busy or os.clock() - cdSeen < 0.2 then return end
		if not entitylib.isAlive then
			hit.ent = nil
			return
		end
		if guiBlocked() or kaBusy() then return end
		if inputService:GetFocusedTextBox() then return end
		if userHolding() then return end
		if not getItem('arrow') then return end
		local ent = getTarget()
		if not ent then return end
		if Mode.Value == 'legit' and not aimedAt(ent) then return end
		busy = true
		pcall(shoot, mine, ent, item, source, id)
		releaseNow()
		busy = false
	end

	AutoShoot = vape.Categories.Combat:CreateModule({
		Name = 'AutoShoot',
		Function = function(callback)
			session = session + 1
			if callback then
				local mine = session
				hit.ent = nil
				hit.at = 0
				cdSeen = os.clock()
				AutoShoot:Clean(vapeEvents.EntityDamageEvent.Event:Connect(function(damageTable)
					if damageTable.damageType ~= 0 then return end
					local from = damageTable.fromEntity
					if from ~= lplr.Character and from ~= lplr then return end
					local victim = damageTable.entityInstance
					if typeof(victim) ~= 'Instance' then return end
					local ent = entitylib.getEntity(victim)
					if ent then
						hit.ent = ent
						hit.at = os.clock()
					end
				end))
				task.spawn(function()
					while AutoShoot.Enabled and session == mine do
						pcall(step, mine)
						task.wait(0.03)
					end
				end)
			else
				releaseNow()
			end
		end,
		Tooltip = 'hit someone once and it keeps shooting them with ur crossbow till they get away gng'
	})

	Targets = AutoShoot:CreateTargets({
		Players = true,
		NPCs = true,
		Walls = true
	})

	Mode = AutoShoot:CreateDropdown({
		Name = 'mode',
		List = {'legit', 'semi blatant'},
		Default = 'legit',
		Tooltip = 'legit only shoots when ur aiming at them, semi blatant shoots even if ur not'
	})

	Range = AutoShoot:CreateSlider({
		Name = 'range',
		Min = 5,
		Max = 60,
		Default = 30,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
		Tooltip = 'how far they can be and still get shot'
	})

	KillauraTarget = AutoShoot:CreateToggle({
		Name = 'use killaura target',
		Tooltip = 'only shoots whoever killaura is on and hides the range slider',
		Function = function(callback)
			if Range and Range.Object then
				Range.Object.Visible = not callback
			end
		end
	})

	task.defer(function()
		if Range and Range.Object and KillauraTarget then
			Range.Object.Visible = not KillauraTarget.Enabled
		end
	end)
end)

run(function()
	local AutoDavey
	local AutoJump
	local AutoLaunch
	local AutoBreak
	local PickaxeCheck
	local AutoSwitch
	local LaunchDelay
	local BreakDelay
	local isLaunching = false
	local didAutoLaunch = false
	local originals = {}
	local hooks = {}

	local function cannonPos(cannon)
		return cannon:GetPivot().Position
	end

	local function jump()
		if AutoJump.Enabled and entitylib.isAlive then
			entitylib.character.Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end

	local function getCannonSlot()
		for i, v in store.inventory.hotbar do
			if v.item and tostring(v.item.itemType):lower():find('cannon') then
				return i - 1
			end
		end
		return nil
	end

	local function onlyWoodPickaxe()
		local tier = 0
		for _, slot in store.inventory.hotbar do
			if slot.item then
				local name = tostring(slot.item.itemType):lower()
				if name == 'wood_pickaxe' then
					tier = math.max(tier, 1)
				elseif name:find('pickaxe') or name:find('drill') then
					tier = 2
				end
			end
		end
		return tier == 1
	end

	local function getNearestCannon()
		if not entitylib.isAlive then return nil end
		local root = entitylib.character.RootPart.Position
		local nearest, nearestDist = nil, 30
		for _, cannon in bedwars.CannonController:getCannons() do
			local ok, dist = pcall(function()
				return (cannonPos(cannon) - root).Magnitude
			end)
			if ok and dist < nearestDist then
				nearest, nearestDist = cannon, dist
			end
		end
		return nearest
	end

	local function findCannonBlock(pos)
		local closest, closestDist = nil, 8
		for _, obj in store.blocks do
			if obj:IsA('BasePart') and obj.Name == 'cannon' then
				local dist = (obj.Position - pos).Magnitude
				if dist < closestDist then
					closest, closestDist = obj, dist
				end
			end
		end
		return closest
	end

	local function hideHealthbar() end

	local function breakCannon(cannon)
		if not entitylib.isAlive or not cannon or not cannon.Parent then return end
		local pos = cannonPos(cannon)
		local block = getPlacedBlock(pos)
		if not (block and block.Name == 'cannon' and (entitylib.character.RootPart.Position - block.Position).Magnitude < 30) then
			block = findCannonBlock(pos)
		end
		if block and block.Parent then
			pcall(bedwars.breakBlock, block, false, nil, hideHealthbar)
		end
	end

	local function launchAndBreak(cannon, launch)
		if not entitylib.isAlive then
			isLaunching = false
			return launch()
		end
		local cannonSlot
		if AutoSwitch.Enabled and not isHoldingPickaxe() then
			local pickaxeSlot = getPickaxeSlot()
			if not pickaxeSlot then
				notif('AutoDavey', 'u got no pickaxe in ur hotbar gng', 3, 'alert')
				jump()
				isLaunching = false
				return launch()
			end
			cannonSlot = getCannonSlot()
			if hotbarSwitch(pickaxeSlot) then
				task.wait(0.05)
			end
		end

		if PickaxeCheck.Enabled and not isHoldingPickaxe() then
			notif('AutoDavey', 'hold a pickaxe to break the cannon gng', 3, 'alert')
			jump()
			isLaunching = false
			return launch()
		end

		if BreakDelay.Value > 0 then
			task.wait(BreakDelay.Value)
		end

		jump()
		launch()
		isLaunching = false

		task.spawn(function()
			task.wait(0.05)
			breakCannon(cannon)
			task.wait(0.35)
			if cannon.Parent then
				breakCannon(cannon)
			end
			if AutoSwitch.Enabled and cannonSlot then
				task.wait(0.05)
				hotbarSwitch(cannonSlot)
			end
		end)
	end

	local function hook(controller, name, wrapper)
		originals[name] = controller[name]
		hooks[name] = {controller = controller, wrapper = wrapper}
		controller[name] = wrapper
	end

	local function unhookAll()
		for name, info in hooks do
			if info.controller[name] == info.wrapper then
				info.controller[name] = originals[name]
			end
		end
		table.clear(hooks)
		table.clear(originals)
	end

	AutoDavey = vape.Categories.Kits:CreateModule({
		Name = 'AutoDavey',
		Function = function(callback)
			if callback then
				local hand, cannons = bedwars.CannonHandController, bedwars.CannonController
				if not (hand and cannons) then
					notif('AutoDavey', 'cannon controllers didnt load gng', 5, 'alert')
					AutoDavey:Toggle()
					return
				end
				isLaunching, didAutoLaunch = false, false
				local aimed

				hook(hand, 'launchSelf', function(self, ...)
					local original = originals.launchSelf
					if isLaunching then
						isLaunching = false
						return original(self, ...)
					end
					isLaunching = true
					if LaunchDelay.Value > 0 then
						task.wait(LaunchDelay.Value)
					end
					local args = table.pack(...)
					local cannon = AutoBreak.Enabled and getNearestCannon()
					if cannon then
						launchAndBreak(cannon, function()
							return original(self, table.unpack(args, 1, args.n))
						end)
						return
					end
					jump()
					local result = original(self, table.unpack(args, 1, args.n))
					isLaunching = false
					return result
				end)

				hook(cannons, 'startAiming', function(self, ...)
					didAutoLaunch, isLaunching = false, false
					local result = originals.startAiming(self, ...)
					aimed = getNearestCannon()
					return result
				end)

				hook(cannons, 'stopAiming', function(self, ...)
					local cannon = aimed or getNearestCannon()
					local result = originals.stopAiming(self, ...)
					aimed, isLaunching = nil, false
					if AutoLaunch.Enabled and not didAutoLaunch then
						didAutoLaunch = true
						if AutoBreak.Enabled and PickaxeCheck.Enabled and not AutoSwitch.Enabled and not isHoldingPickaxe() then
							notif('AutoDavey', 'hold a pickaxe to auto break gng', 3, 'alert')
							return result
						end
						if cannon then
							task.spawn(pcall, hand.launchSelf, hand, cannon)
						end
					end
					return result
				end)

				local seen = {}
				AutoDavey:Clean(workspace.DescendantAdded:Connect(function(obj)
					if not (obj:IsA('BasePart') and obj.Name == 'cannon') or seen[obj] then return end
					seen[obj] = true
					task.delay(0.5, function()
						seen[obj] = nil
						if not (AutoBreak.Enabled and obj.Parent and entitylib.isAlive and onlyWoodPickaxe()) then return end
						if (entitylib.character.RootPart.Position - obj.Position).Magnitude < 20 then
							breakCannon(obj)
						end
					end)
				end))
			else
				unhookAll()
				isLaunching, didAutoLaunch = false, false
			end
		end,
		Tooltip = 'launches u off ur cannon and breaks it for u'
	})
	LaunchDelay = AutoDavey:CreateSlider({
		Name = 'Launch Delay',
		Min = 0,
		Max = 2,
		Default = 0,
		Decimal = 10,
		Suffix = 's'
	})
	BreakDelay = AutoDavey:CreateSlider({
		Name = 'Break Delay',
		Min = 0,
		Max = 2,
		Default = 0,
		Decimal = 10,
		Suffix = 's'
	})
	AutoJump = AutoDavey:CreateToggle({
		Name = 'Auto Jump',
		Default = true,
		Tooltip = 'jumps right when u launch'
	})
	AutoLaunch = AutoDavey:CreateToggle({
		Name = 'Auto Launch',
		Default = true,
		Tooltip = 'launches u as soon as ur done aiming'
	})
	AutoBreak = AutoDavey:CreateToggle({
		Name = 'Auto Break',
		Default = true,
		Tooltip = 'breaks the cannon right after u launch'
	})
	PickaxeCheck = AutoDavey:CreateToggle({
		Name = 'Pickaxe Check',
		Default = true,
		Tooltip = 'only breaks the cannon while ur holdin a pickaxe'
	})
	AutoSwitch = AutoDavey:CreateToggle({
		Name = 'AutoSwitch Pickaxe',
		Tooltip = 'swaps to ur pickaxe to break the cannon then swaps back to the cannon'
	})
end)

run(function()
	local BedAlarm
	local Types
	local Distance
	local SoundVolume
	local HighlightEnemies
	local PearlAlert
	local ShowAlarm
	local highlights = {}
	local ownsModel = false
	local lastModel, lastSound = 0, 0
	local nearState = {active = false, at = 0}
	local pearlState = {active = false, at = 0}
	local REPEAT = 10
	local MODEL_EVERY = 3

	local function identity(fn)
		local old
		if vape.ThreadFix and getthreadidentity and setthreadidentity then
			old = getthreadidentity()
			setthreadidentity(8)
		end
		local ok, res = pcall(fn)
		if old then setthreadidentity(old) end
		return ok, res
	end

	local function teamId()
		local ok, team = pcall(function()
			return bedwars.TeamController:getPlayerTeam(lplr)
		end)
		if ok and team and team.id then return team.id end
		return tonumber(lplr:GetAttribute('Team'))
	end

	local function getBed()
		local myTeam = lplr:GetAttribute('Team')
		if not myTeam then return nil end
		for _, bed in collectionService:GetTagged('bed') do
			if bed.Parent then
				local bedTeam = bed:GetAttribute('TeamID') or bed:GetAttribute('Team') or bed:GetAttribute('TeamId')
				if bed:GetAttribute('Team' .. myTeam .. 'NoBreak') or (bedTeam and tonumber(bedTeam) == tonumber(myTeam)) then
					return bed
				end
			end
		end
		return nil
	end

	local function modelMap()
		local controller = bedwars.BedAlarmController
		return controller and controller.bedAlarmModelMap
	end

	local function modelOn()
		return ShowAlarm.Enabled and Types.Value == 'Bedwars'
	end

	local function showModel(bedPos)
		local controller, map, team = bedwars.BedAlarmController, modelMap(), teamId()
		if not (controller and map and team) then return end
		if map[team] then return end
		local ok = identity(function()
			controller:getOrCreateBedAlarmModel(team, bedPos)
		end)
		ownsModel = ok and map[team] ~= nil
	end

	local function triggerModel(bedPos)
		local controller, team = bedwars.BedAlarmController, teamId()
		if not (controller and team) then return end
		pcall(function()
			controller:triggerBedAlarmModel({bedPosition = bedPos, teamId = team})
		end)
	end

	local function hideModel()
		local map, team = modelMap(), teamId()
		if ownsModel and map and team and map[team] then
			map[team]:Destroy()
			map[team] = nil
		end
		ownsModel = false
	end

	local function setHighlight(ent)
		local char = ent.Character
		local current = highlights[ent]
		if current and current.Parent == char then return end
		if current then current:Destroy() end
		if not char then return end
		local highlight = Instance.new('Highlight')
		highlight.Name = 'BedAlarmHighlight'
		highlight.Adornee = char
		highlight.FillColor = Color3.fromRGB(255, 80, 80)
		highlight.OutlineColor = Color3.fromRGB(255, 100, 100)
		highlight.FillTransparency = 0.6
		highlight.OutlineTransparency = 0
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Parent = char
		highlights[ent] = highlight
	end

	local function clearHighlights(keep)
		for ent, highlight in highlights do
			if not (keep and keep[ent]) then
				highlight:Destroy()
				highlights[ent] = nil
			end
		end
	end

	local function holdsPearl(char)
		local held = char:FindFirstChild('PublicHandInvItem')
		if held and held:IsA('ObjectValue') and held.Value and held.Value.Name == 'telepearl' then
			return true
		end
		return char:FindFirstChild('telepearl') ~= nil
	end

	local function notify(text)
		if Types.Value == 'Vape' then
			notif('BedAlarm', text, 5, 'alert')
		else
			pcall(function()
				bedwars.NotificationController:sendInfoNotification({message = '[Bed Alarm]: ' .. text})
			end)
		end
	end

	local function track(state, present, now, first, again)
		if not present then
			state.active = false
			return
		end
		if not state.active then
			state.active = true
			state.at = now
			notify(first)
		elseif now - state.at >= REPEAT then
			state.at = now
			notify(again)
		end
	end

	local function ring(bedPos, now)
		if now >= lastModel then
			lastModel = now + MODEL_EVERY
			if modelOn() then triggerModel(bedPos) end
		end
		if now >= lastSound then
			lastSound = now + 1.2
			local away = entitylib.isAlive and (entitylib.character.RootPart.Position - bedPos).Magnitude or 0
			local sound = away >= 30 and bedwars.SoundList.BED_ALARM_TRIGGERED_FAR or bedwars.SoundList.BED_ALARM
			if not pcall(bedwars.SoundManager.playSound, bedwars.SoundManager, sound, {volumeMultiplier = SoundVolume.Value}) then
				pcall(bedwars.SoundManager.playSound, bedwars.SoundManager, sound)
			end
		end
	end

	BedAlarm = vape.Categories.Utility:CreateModule({
		Name = 'BedAlarm',
		Function = function(callback)
			local alive = newRun(BedAlarm)
			if callback then
				lastModel, lastSound = 0, 0
				nearState.active, pearlState.active = false, false
				task.spawn(function()
					local bed
					while alive() do
						if not (bed and bed.Parent) then
							bed = getBed()
						end
						if bed and entitylib.isAlive then
							local bedPos = bed:GetPivot().Position
							if modelOn() then showModel(bedPos) end
							local found = entitylib.AllPosition({Origin = bedPos, Range = Distance.Value, Part = 'RootPart', Players = true})
							local now = os.clock()
							local pearls = false
							if PearlAlert.Enabled then
								for _, ent in found do
									if ent.Character and holdsPearl(ent.Character) then
										pearls = true
										break
									end
								end
							end
							track(nearState, #found > 0, now, 'someone is at ur bed gng', 'theyre still at ur bed gng')
							track(pearlState, pearls, now, 'someone is holding a pearl near ur bed gng', 'theyre still holding a pearl near ur bed gng')
							if #found > 0 then
								ring(bedPos, now)
							end
							if HighlightEnemies.Enabled then
								local keep = {}
								for _, ent in found do
									keep[ent] = true
									setHighlight(ent)
								end
								clearHighlights(keep)
							else
								clearHighlights()
							end
						else
							nearState.active, pearlState.active = false, false
							clearHighlights()
						end
						task.wait(0.2)
					end
				end)
			else
				clearHighlights()
				hideModel()
			end
		end,
		Tooltip = 'tells u when someone gets close to ur bed'
	})
	Types = BedAlarm:CreateDropdown({
		Name = 'Notification Type',
		List = {'Vape', 'Bedwars'},
		Default = 'Bedwars',
		Function = function()
			if ShowAlarm and ShowAlarm.Object then
				ShowAlarm.Object.Visible = Types.Value == 'Bedwars'
			end
			if BedAlarm.Enabled then
				if modelOn() then
					local bed = getBed()
					if bed then showModel(bed:GetPivot().Position) end
				else
					hideModel()
				end
			end
		end
	})
	Distance = BedAlarm:CreateSlider({
		Name = 'Distance',
		Min = 10,
		Max = 100,
		Default = 64,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	SoundVolume = BedAlarm:CreateSlider({
		Name = 'Volume',
		Min = 0.1,
		Max = 3,
		Decimal = 10,
		Default = 1.5
	})
	HighlightEnemies = BedAlarm:CreateToggle({
		Name = 'Highlight Enemies',
		Default = true,
		Tooltip = 'outlines everyone thats close to ur bed',
		Function = function(callback)
			if not callback then clearHighlights() end
		end
	})
	PearlAlert = BedAlarm:CreateToggle({
		Name = 'Pearl Alert',
		Default = true,
		Tooltip = 'tells u when someone holds a pearl near ur bed'
	})
	ShowAlarm = BedAlarm:CreateToggle({
		Name = 'Show Alarm',
		Tooltip = 'shows the spinning alarm over ur bed',
		Function = function(callback)
			if not BedAlarm.Enabled then return end
			if callback and modelOn() then
				local bed = getBed()
				if bed then showModel(bed:GetPivot().Position) end
			else
				hideModel()
			end
		end
	})

	task.defer(function()
		if ShowAlarm and ShowAlarm.Object then
			ShowAlarm.Object.Visible = Types.Value == 'Bedwars'
		end
	end)
end)

run(function()
	local PearlTrajectory
	local Color
	local LineStyle
	local IgnoreTeammates
	local PEARL = 'telepearl'
	local STEP = 0.05
	local MAX_FLIGHT = 6
	local THICKNESS = 0.16
	local RING_RADIUS = 1.5
	local RING_SIDES = 28
	local CHUNK = 3
	local BOX = Vector3.new(1, 0.5, 1)
	local cast = RaycastParams.new()
	cast.IgnoreWater = true
	local active = {}

	local function setFilter()
		local map = workspace:FindFirstChild('Map')
		if map then
			cast.FilterType = Enum.RaycastFilterType.Include
			cast.FilterDescendantsInstances = {map}
		else
			cast.FilterType = Enum.RaycastFilterType.Exclude
			cast.FilterDescendantsInstances = {lplr.Character, gameCamera}
		end
	end

	local function shooterChar(shooter)
		if typeof(shooter) == 'Instance' then
			if shooter:IsA('Player') then return shooter.Character end
			return shooter
		elseif type(shooter) == 'number' then
			local plr = playersService:GetPlayerByUserId(shooter)
			return plr and plr.Character
		end
	end

	local function isTeammate(char)
		if char == lplr.Character then return true end
		local plr = playersService:GetPlayerFromCharacter(char)
		local team = plr and plr:GetAttribute('Team')
		return team ~= nil and team == lplr:GetAttribute('Team')
	end

	local function nonBlocking(part)
		return part:GetAttribute('IgnoreProjectileCollision') == true or collectionService:HasTag(part, 'ProjectilesIgnore')
	end

	local function castBlock(from, segment)
		local total = segment.Magnitude
		local dir = segment / total
		local travelled = 0
		for _ = 1, 8 do
			local hit = workspace:Blockcast(CFrame.new(from + dir * travelled), BOX, dir * (total - travelled), cast)
			if not hit then return nil end
			if not nonBlocking(hit.Instance) then
				return hit, travelled + hit.Distance
			end
			travelled = travelled + hit.Distance + 0.3
			if travelled >= total then return nil end
		end
	end

	local function trace(origin, velocity, gravity)
		local points, previous = {origin}, origin
		for step = 1, math.floor(MAX_FLIGHT / STEP) do
			local t = step * STEP
			local point = origin + velocity * t - Vector3.new(0, 0.5 * gravity * t * t, 0)
			local segment = point - previous
			if segment.Magnitude > 0.001 then
				local hit, distance = castBlock(previous, segment)
				if hit then
					local landing = previous + segment.Unit * distance
					local fraction = math.clamp(distance / segment.Magnitude, 0, 1)
					table.insert(points, landing)
					return points, landing, hit, (step - 1) * STEP + STEP * fraction
				end
			end
			table.insert(points, point)
			previous = point
		end
		return points, nil, nil, MAX_FLIGHT
	end

	local function simplify(points)
		local out, last = {points[1]}, points[1]
		for i = 2, #points - 1 do
			if (points[i] - last).Magnitude >= CHUNK then
				table.insert(out, points[i])
				last = points[i]
			end
		end
		table.insert(out, points[#points])
		return out
	end

	local function addBox(part, cframe, size, color, zindex)
		local adorn = Instance.new('BoxHandleAdornment')
		adorn.Size = size
		adorn.CFrame = cframe
		adorn.Color3 = color
		adorn.AlwaysOnTop = true
		adorn.ZIndex = zindex
		adorn.Transparency = 0.15
		adorn.Adornee = part
		adorn.Parent = part
	end

	local function addLine(part, from, to, color)
		local length = (to - from).Magnitude
		if length < 0.01 then return end
		addBox(part, CFrame.lookAt((from + to) / 2, to), Vector3.new(THICKNESS, THICKNESS, length + THICKNESS), color, 1)
	end

	local function addRing(part, position, normal, color)
		local axis = math.abs(normal.Y) < 0.99 and Vector3.yAxis or Vector3.xAxis
		local u = axis:Cross(normal).Unit
		local w = normal:Cross(u)
		local chord = 2 * RING_RADIUS * math.sin(math.pi / RING_SIDES) * 1.15
		local center = position + normal * 0.06
		for i = 0, RING_SIDES - 1 do
			local angle = (i / RING_SIDES) * math.pi * 2
			local radial = u * math.cos(angle) + w * math.sin(angle)
			local tangent = (w * math.cos(angle) - u * math.sin(angle)).Unit
			local cframe = CFrame.fromMatrix(center + radial * RING_RADIUS, tangent, normal)
			addBox(part, cframe, Vector3.new(chord, 0.06, 0.22), color, 2)
		end
	end

	local function remove(key)
		local entry = active[key]
		if not entry then return end
		active[key] = nil
		entry.part:Destroy()
	end

	local function show(key, origin, velocity)
		local meta = bedwars.ProjectileMeta and bedwars.ProjectileMeta[PEARL]
		local gravity = tonumber(meta and meta.gravitationalAcceleration) or 70
		setFilter()
		local points, landing, hit, flight = trace(origin, velocity, gravity)
		local color = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
		local part = Instance.new('Part')
		part.Anchored = true
		part.CanQuery = false
		part.CanCollide = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.one
		part.CFrame = CFrame.new()
		part.Parent = gameCamera
		if LineStyle.Value == 'Straight' then
			addLine(part, origin, points[#points], color)
		else
			local path = simplify(points)
			for i = 2, #path do
				addLine(part, path[i - 1], path[i], color)
			end
		end
		if landing and hit then
			addRing(part, hit.Position, hit.Normal, color)
		end
		active[key] = {part = part, till = os.clock() + flight + 0.4}
	end

	local function onLaunch(data)
		if not PearlTrajectory.Enabled or type(data) ~= 'table' or data.projectileType ~= PEARL then return end
		local origin, velocity = data.origin, data.launchVelocity
		if typeof(origin) ~= 'Vector3' or typeof(velocity) ~= 'Vector3' then return end
		local char = shooterChar(data.shooter)
		if not char then return end
		if IgnoreTeammates.Enabled and isTeammate(char) then return end
		local key = data.projectile or (tostring(origin) .. tostring(velocity))
		if active[key] then return end
		pcall(show, key, origin, velocity)
	end

	local function onDestroy(data)
		if type(data) == 'table' and data.projectileType == PEARL and data.projectile then
			remove(data.projectile)
		end
	end

	local function keep(conn)
		PearlTrajectory:Clean(function()
			pcall(function()
				if conn.Disconnect then
					conn:Disconnect()
				elseif conn.Destroy then
					conn:Destroy()
				end
			end)
		end)
	end

	PearlTrajectory = vape.Categories.Render:CreateModule({
		Name = 'PearlTrajectory',
		Function = function(callback)
			local alive = newRun(PearlTrajectory)
			if callback then
				local events = bedwars.ClientSyncEvents
				local hooked = false
				for name, handler in {ProjectileLaunched = onLaunch, ProjectileDestroy = onDestroy} do
					local signal = events and events[name]
					if signal then
						local ok, conn = pcall(function()
							return signal:connect(handler)
						end)
						if ok and conn then
							keep(conn)
							if name == 'ProjectileLaunched' then
								hooked = true
							end
						end
					end
				end
				if not hooked then
					notif('PearlTrajectory', 'couldnt hook pearl throws, try turning it off and on gng', 6, 'alert')
				end
				task.spawn(function()
					while alive() do
						local now = os.clock()
						for key, entry in active do
							if now > entry.till then
								remove(key)
							end
						end
						task.wait(0.1)
					end
				end)
			else
				for key in active do
					remove(key)
				end
			end
		end,
		Tooltip = 'draws a line from where a pearl got thrown to where its gonna land'
	})
	LineStyle = PearlTrajectory:CreateDropdown({
		Name = 'Line',
		List = {'Arc', 'Straight'},
		Tooltip = 'arc follows the real path of the pearl, straight is a line from the thrower to the landing spot'
	})
	Color = PearlTrajectory:CreateColorSlider({
		Name = 'Color',
		DefaultHue = 0.55
	})
	IgnoreTeammates = PearlTrajectory:CreateToggle({
		Name = 'Ignore Teammates',
		Default = true,
		Tooltip = 'wont show ur pearls or ur teammates pearls, turn it off to test it urself'
	})
end)

run(function()
	local AutoSanta
	local AutoClaim
	local ClaimRange
	local AutoUpgrade
	local UpgradeRange
	local InfiniteRange
	local ChimneyESP
	local TAG = 'SantaChimney'
	local MAX_OWNED = 3
	local DEFEND_GOAL = 7
	local HAVE_COLOR = Color3.fromRGB(95, 255, 125)
	local MISSING_COLOR = Color3.fromRGB(190, 190, 190)
	local LEVEL_COLOR = Color3.fromRGB(255, 214, 10)
	local backoff = {}
	local guis = {}
	local folder
	local spent = {}

	local function hasPresent(itemType)
		if itemType == nil or os.clock() < (spent[itemType] or 0) then return false end
		local item = getItem(itemType)
		return item ~= nil and (tonumber(item.amount) or 1) > 0
	end

	local function mine(chimney)
		return chimney:GetAttribute('IsClaimed') == true and chimney:GetAttribute('ClaimPlayerId') == lplr.UserId
	end

	local function updateSliders()
		if not (AutoClaim and AutoUpgrade and InfiniteRange) then return end
		local far = InfiniteRange.Enabled
		if ClaimRange and ClaimRange.Object then
			ClaimRange.Object.Visible = AutoClaim.Enabled and not far
		end
		if UpgradeRange and UpgradeRange.Object then
			UpgradeRange.Object.Visible = AutoUpgrade.Enabled and not far
		end
	end

	local function call(name, id)
		local ok, res = pcall(function()
			return bedwars.Client:Get(name):CallServer(id)
		end)
		if not ok then
			ok, res = pcall(function()
				return getNetManaged():FindFirstChild(name):InvokeServer(id)
			end)
		end
		return ok and type(res) == 'table' and res.isSuccess == true
	end

	local function inRange(chimney, here, range)
		return InfiniteRange.Enabled or (chimney.Position - here).Magnitude <= range
	end

	local function sweep()
		local here = entitylib.character.RootPart.Position
		local list, owned, defend = {}, 0, 0
		for _, chimney in collectionService:GetTagged(TAG) do
			if chimney.Parent and chimney:IsA('BasePart') then
				table.insert(list, chimney)
				if mine(chimney) then
					owned += 1
					if chimney:GetAttribute('Effect') == 'Defend' then
						defend += chimney:GetAttribute('EffectTier') or 1
					end
				end
			end
		end

		local function rank(chimney)
			if not chimney:GetAttribute('IsClaimed') then return 0 end
			if chimney:GetAttribute('Effect') == 'Defend' and defend < DEFEND_GOAL then return 1 end
			return 2
		end
		table.sort(list, function(a, b)
			local ra, rb = rank(a), rank(b)
			if ra ~= rb then return ra < rb end
			return (a.Position - here).Magnitude < (b.Position - here).Magnitude
		end)

		for _, chimney in list do
			local id, present = chimney:GetAttribute('ChimneyID'), chimney:GetAttribute('ClaimPresent')
			local now = os.clock()
			if id and (backoff[id] or 0) <= now and hasPresent(present) then
				if not chimney:GetAttribute('IsClaimed') then
					if AutoClaim.Enabled and owned < MAX_OWNED and inRange(chimney, here, ClaimRange.Value) then
						local success = call('ClaimChimney', id)
						backoff[id] = os.clock() + (success and 0.4 or 3)
						if success then
							owned += 1
							spent[present] = os.clock() + 1.5
						end
					end
				elseif mine(chimney) and AutoUpgrade.Enabled and inRange(chimney, here, UpgradeRange.Value) then
					local success = call('UpgradeChimney', id)
					backoff[id] = os.clock() + (success and 0.4 or 5)
					if success then
						spent[present] = os.clock() + 1.5
					end
				end
			end
		end
	end

	local function buildGui(chimney)
		local billboard = Instance.new('BillboardGui')
		billboard.Name = 'SantaChimneyESP'
		billboard.Adornee = chimney
		billboard.AlwaysOnTop = true
		billboard.ClipsDescendants = false
		billboard.Size = UDim2.fromOffset(60, 52)
		billboard.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
		billboard.Parent = folder

		local frame = Instance.new('Frame')
		frame.Name = 'Box'
		frame.AnchorPoint = Vector2.new(0.5, 0)
		frame.Position = UDim2.fromScale(0.5, 0)
		frame.Size = UDim2.fromOffset(32, 32)
		frame.BackgroundColor3 = Color3.new(0, 0, 0)
		frame.BackgroundTransparency = 0.35
		frame.BorderSizePixel = 0
		frame.Parent = billboard
		local corner = Instance.new('UICorner')
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = frame
		local stroke = Instance.new('UIStroke')
		stroke.Name = 'Stroke'
		stroke.Thickness = 2
		stroke.Parent = frame

		local icon = Instance.new('ImageLabel')
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromScale(0.82, 0.82)
		icon.BackgroundTransparency = 1
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Image = bedwars.getIcon({itemType = chimney:GetAttribute('ClaimPresent')}, true)
		icon.Parent = frame

		local level = Instance.new('TextLabel')
		level.Name = 'Level'
		level.AnchorPoint = Vector2.new(0.5, 0)
		level.Position = UDim2.new(0.5, 0, 0, 34)
		level.Size = UDim2.new(1, 0, 0, 14)
		level.BackgroundTransparency = 1
		level.Font = Enum.Font.GothamBold
		level.TextSize = 12
		level.TextColor3 = LEVEL_COLOR
		level.TextStrokeTransparency = 0.4
		level.Text = ''
		level.Parent = billboard

		guis[chimney] = billboard
		return billboard
	end

	local function refreshGui(chimney)
		local billboard = guis[chimney] or buildGui(chimney)
		local color = hasPresent(chimney:GetAttribute('ClaimPresent')) and HAVE_COLOR or MISSING_COLOR
		billboard.Box.Stroke.Color = color
		if chimney:GetAttribute('IsClaimed') then
			billboard.Level.Text = 'lvl ' .. tostring(chimney:GetAttribute('EffectTier') or 1)
		else
			billboard.Level.Text = ''
		end
	end

	local function clearGuis()
		for chimney, billboard in guis do
			billboard:Destroy()
			guis[chimney] = nil
		end
	end

	local function updateESP()
		local seen = {}
		for _, chimney in collectionService:GetTagged(TAG) do
			if chimney.Parent and chimney:IsA('BasePart') and (not chimney:GetAttribute('IsClaimed') or mine(chimney)) then
				seen[chimney] = true
				refreshGui(chimney)
			end
		end
		for chimney, billboard in guis do
			if not seen[chimney] then
				billboard:Destroy()
				guis[chimney] = nil
			end
		end
	end

	AutoSanta = vape.Categories.Kits:CreateModule({
		Name = 'AutoSanta',
		Function = function(callback)
			local alive = newRun(AutoSanta)
			if callback then
				folder = Instance.new('Folder')
				folder.Name = 'AutoSantaESP'
				folder.Parent = vape.gui
				table.clear(backoff)
				table.clear(spent)
				AutoSanta:Clean(function()
					clearGuis()
					if folder then
						folder:Destroy()
						folder = nil
					end
				end)
				task.spawn(function()
					while alive() do
						if entitylib.isAlive and (AutoClaim.Enabled or AutoUpgrade.Enabled) then
							pcall(sweep)
						end
						task.wait(0.15)
					end
				end)
				task.spawn(function()
					while alive() do
						if ChimneyESP.Enabled then
							pcall(updateESP)
						elseif next(guis) then
							clearGuis()
						end
						task.wait(0.25)
					end
				end)
			end
		end,
		Tooltip = 'claims and upgrades santa chimneys for u and shows them'
	})
	AutoClaim = AutoSanta:CreateToggle({
		Name = 'Auto Claim',
		Default = true,
		Tooltip = 'claims chimneys when u got the right present',
		Function = updateSliders
	})
	ClaimRange = AutoSanta:CreateSlider({
		Name = 'Claim Range',
		Min = 5,
		Max = 22,
		Default = 10,
		Darker = true,
		Suffix = 'studs'
	})
	AutoUpgrade = AutoSanta:CreateToggle({
		Name = 'Auto Upgrade',
		Default = true,
		Tooltip = 'upgrades ur chimneys when u got the right present, defend ones go first till u hit the explosive present tier',
		Function = updateSliders
	})
	UpgradeRange = AutoSanta:CreateSlider({
		Name = 'Upgrade Range',
		Min = 5,
		Max = 22,
		Default = 10,
		Darker = true,
		Suffix = 'studs'
	})
	InfiniteRange = AutoSanta:CreateToggle({
		Name = 'Infinite Range',
		Tooltip = 'tries from anywhere on the map, the ranges go away',
		Function = updateSliders
	})
	ChimneyESP = AutoSanta:CreateToggle({
		Name = 'Chimney ESP',
		Default = true,
		Tooltip = 'shows unclaimed chimneys and ur own, green when u got the present for it and gray when u dont'
	})

	task.defer(updateSliders)
end)

run(function()
	local SpectateAnyone
	local controller
	local original
	local prior

	local function widened(self, ...)
		local mode = self.mode
		if mode == 1 then
			self.mode = 0
		end
		local ok, res = pcall(original, self, ...)
		self.mode = mode
		if not ok then
			error(res, 0)
		end
		return res
	end

	SpectateAnyone = vape.Categories.Utility:CreateModule({
		Name = 'SpectateAnyone',
		Function = function(callback)
			if callback then
				controller = bedwars.SpectateController
				if not (controller and controller.getSpectateTargets) then
					notif('SpectateAnyone', 'couldnt find the spectate controller gng', 5, 'alert')
					return
				end
				prior = rawget(controller, 'getSpectateTargets')
				original = controller.getSpectateTargets
				controller.getSpectateTargets = widened
				SpectateAnyone:Clean(function()
					if controller.getSpectateTargets == widened then
						controller.getSpectateTargets = prior
					end
				end)
			end
		end,
		Tooltip = 'the normal spectator can switch to any player, not just ur team'
	})
end)

run(function()
	local Fly
	local Value
	local VerticalValue
	local WallCheck
	local PopBalloons
	local TP
	local MobileButtons
	local ProgressBar
	local BarColor
	local rayCheck = RaycastParams.new()
	rayCheck.RespectCanCollide = true
	local MAX_FLY_TIME = 2.5
	local TP_AFTER = 2
	local up, down = 0, 0
	local oldDeflate
	local mobileGui
	local barFrame
	local balloons, matchState = 0, 0
	local lastGroundAt = tick()
	local barColor = Color3.fromHSV(vape.GUIColor.Hue, vape.GUIColor.Sat, vape.GUIColor.Value)

	local function makeButton(name, position, icon)
		local button = Instance.new('TextButton')
		button.Name = name
		button.Size = UDim2.new(0, 60, 0, 60)
		button.Position = position
		button.BackgroundTransparency = 0.2
		button.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		button.BorderSizePixel = 0
		button.Text = icon
		button.TextScaled = true
		button.TextColor3 = Color3.fromRGB(255, 255, 255)
		button.Font = Enum.Font.SourceSansBold
		local corner = Instance.new('UICorner')
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = button
		return button
	end

	local function clearMobile()
		if mobileGui then
			mobileGui:Destroy()
			mobileGui = nil
		end
	end

	local function buildBar()
		if barFrame then return end
		barFrame = Instance.new('Frame')
		barFrame.Name = 'FlyBar'
		barFrame.AnchorPoint = Vector2.new(0.5, 0)
		barFrame.Position = UDim2.new(0.5, 0, 1, -200)
		barFrame.Size = UDim2.new(0.2, 0, 0, 20)
		barFrame.BackgroundTransparency = 0.5
		barFrame.BorderSizePixel = 0
		barFrame.BackgroundColor3 = Color3.new(0, 0, 0)
		barFrame.Visible = false
		barFrame.Parent = vape.gui

		local fill = Instance.new('Frame')
		fill.Name = 'Fill'
		fill.Size = UDim2.new(1, 0, 1, 0)
		fill.BorderSizePixel = 0
		fill.BackgroundColor3 = barColor
		fill.Parent = barFrame

		local label = Instance.new('TextLabel')
		label.Name = 'Label'
		label.Text = string.format('%.1fs', MAX_FLY_TIME)
		label.Font = Enum.Font.Gotham
		label.TextStrokeTransparency = 0
		label.TextColor3 = Color3.new(0.9, 0.9, 0.9)
		label.TextSize = 20
		label.Size = UDim2.new(1, 0, 1, 0)
		label.BackgroundTransparency = 1
		label.Parent = barFrame
	end

	local function clearBar()
		if barFrame then
			barFrame:Destroy()
			barFrame = nil
		end
	end

	local function updateBar()
		if not ProgressBar.Enabled or not Fly.Enabled or not entitylib.isAlive then
			if barFrame then
				barFrame.Visible = false
			end
			return
		end
		if not barFrame then
			buildBar()
		end
		local fill, label = barFrame.Fill, barFrame.Label
		if balloons > 0 or matchState == 2 then
			fill.Size = UDim2.new(1, 0, 1, 0)
			label.Text = 'inf'
		else
			local limit = TP.Enabled and TP_AFTER or MAX_FLY_TIME
			local left = math.clamp(limit - (tick() - lastGroundAt), 0, limit)
			fill.Size = UDim2.new(left / limit, 0, 1, 0)
			label.Text = string.format('%.1fs', left)
		end
		barFrame.Visible = true
	end

	Fly = vape.Categories.Blatant:CreateModule({
		Name = 'Fly',
		Function = function(callback)
			frictionTable.Fly = callback or nil
			updateVelocity()
			if callback then
				up, down = 0, 0
				oldDeflate = bedwars.BalloonController.deflateBalloon
				bedwars.BalloonController.deflateBalloon = function() end

				local char = lplr.Character
				balloons = char and char:GetAttribute('InflatedBalloons') or 0
				matchState = store.matchState
				if balloons == 0 and getItem('balloon') then
					bedwars.BalloonController:inflateBalloon()
				end

				Fly:Clean(vapeEvents.AttributeChanged.Event:Connect(function(changed)
					if changed ~= 'InflatedBalloons' then return end
					local current = lplr.Character
					if not current then return end
					balloons = current:GetAttribute('InflatedBalloons') or 0
					if balloons == 0 and getItem('balloon') then
						bedwars.BalloonController:inflateBalloon()
					end
				end))

				Fly:Clean(runService.RenderStepped:Connect(updateBar))

				local tpTick, tpReady, tpHeight = tick(), true, nil
				lastGroundAt = tick()
				local lastWall = 0
				local frame = 0
				Fly:Clean(runService.PreSimulation:Connect(function(dt)
					if not (entitylib.isAlive and isnetworkowner(entitylib.character.RootPart)) then return end
					frame += 1
					local now = tick()
					if frame % 12 == 0 then
						local current = lplr.Character
						balloons = current and current:GetAttribute('InflatedBalloons') or 0
						matchState = store.matchState
					end

					local humanoid = entitylib.character.Humanoid
					if humanoid.FloorMaterial ~= Enum.Material.Air then
						lastGroundAt = now
					end
					local airTime = now - lastGroundAt
					local allowed = balloons > 0 or matchState == 2
					local wave = (now % 0.4 < 0.2) and -1 or 1
					local mass = (1.95 + (allowed and 6 or 0) * wave) + ((up + down) * VerticalValue.Value)

					local root = entitylib.character.RootPart
					local moveDirection = humanoid.MoveDirection
					local velo = getSpeed()
					local destination = moveDirection * math.max(Value.Value - velo, 0) * dt

					if WallCheck.Enabled and now - lastWall > 0.05 then
						lastWall = now
						rayCheck.FilterDescendantsInstances = {lplr.Character, gameCamera}
						rayCheck.CollisionGroup = root.CollisionGroup
						if destination.Magnitude > 0.001 then
							local ray = workspace:Raycast(root.Position, destination, rayCheck)
							if ray then
								destination = (ray.Position + ray.Normal) - root.Position
							end
						end
					end

					if not allowed then
						if tpReady then
							if airTime > TP_AFTER and not tpHeight and TP.Enabled then
								rayCheck.FilterDescendantsInstances = {lplr.Character, gameCamera}
								rayCheck.CollisionGroup = root.CollisionGroup
								local ray = workspace:Raycast(root.Position, Vector3.new(0, -1000, 0), rayCheck)
								if ray then
									tpReady = false
									tpHeight = root.Position.Y
									tpTick = now + 0.11
									root.CFrame = CFrame.lookAlong(Vector3.new(root.Position.X, ray.Position.Y + humanoid.HipHeight, root.Position.Z), root.CFrame.LookVector)
								end
							end
						elseif tpHeight then
							if tpTick < now then
								root.CFrame = CFrame.lookAlong(Vector3.new(root.Position.X, tpHeight, root.Position.Z), root.CFrame.LookVector)
								tpReady = true
								tpHeight = nil
							else
								mass = 0
							end
						end
					end

					root.CFrame += destination
					root.AssemblyLinearVelocity = (moveDirection * velo) + Vector3.new(0, mass, 0)
				end))

				if MobileButtons.Enabled or (inputService.TouchEnabled and not inputService.KeyboardEnabled and not inputService.MouseEnabled) then
					mobileGui = Instance.new('ScreenGui')
					mobileGui.Name = 'FlyControls'
					mobileGui.ResetOnSpawn = false
					mobileGui.Parent = lplr.PlayerGui

					local upButton = makeButton('UpButton', UDim2.new(0.9, -70, 0.7, -140), '↑')
					local downButton = makeButton('DownButton', UDim2.new(0.9, -70, 0.7, -70), '↓')
					upButton.Parent = mobileGui
					downButton.Parent = mobileGui

					Fly:Clean(upButton.MouseButton1Down:Connect(function() up = 1 end))
					Fly:Clean(upButton.MouseButton1Up:Connect(function() up = 0 end))
					Fly:Clean(downButton.MouseButton1Down:Connect(function() down = -1 end))
					Fly:Clean(downButton.MouseButton1Up:Connect(function() down = 0 end))
				end

				Fly:Clean(inputService.InputBegan:Connect(function(input)
					if inputService:GetFocusedTextBox() then return end
					if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
						up = 1
					elseif input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.ButtonL2 then
						down = -1
					end
				end))
				Fly:Clean(inputService.InputEnded:Connect(function(input)
					if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
						up = 0
					elseif input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.ButtonL2 then
						down = 0
					end
				end))

				if inputService.TouchEnabled and not mobileGui then
					pcall(function()
						local jump = lplr.PlayerGui.TouchGui.TouchControlFrame.JumpButton
						Fly:Clean(jump:GetPropertyChangedSignal('ImageRectOffset'):Connect(function()
							up = jump.ImageRectOffset.X == 146 and 1 or 0
						end))
					end)
				end
			else
				if barFrame then barFrame.Visible = false end
				bedwars.BalloonController.deflateBalloon = oldDeflate
				if PopBalloons.Enabled and entitylib.isAlive and (lplr.Character:GetAttribute('InflatedBalloons') or 0) > 0 then
					for _ = 1, 3 do
						bedwars.BalloonController:deflateBalloon()
					end
				end
				clearMobile()
				balloons, matchState = 0, 0
			end
		end,
		ExtraText = function()
			return 'Heatseeker'
		end,
		Tooltip = 'makes u zoom gng'
	})
	Value = Fly:CreateSlider({
		Name = 'Speed',
		Min = 1,
		Max = 23,
		Default = 23,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	VerticalValue = Fly:CreateSlider({
		Name = 'Vertical Speed',
		Min = 1,
		Max = 150,
		Default = 50,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end
	})
	WallCheck = Fly:CreateToggle({
		Name = 'Wall Check',
		Default = true,
		Tooltip = 'stops u from flyin thru walls'
	})
	PopBalloons = Fly:CreateToggle({
		Name = 'Pop Balloons',
		Default = true,
		Tooltip = 'pops ur balloons when u turn fly off'
	})
	TP = Fly:CreateToggle({
		Name = 'TP Down',
		Default = true,
		Tooltip = 'drops u back to the ground when ur out of fly time'
	})
	ProgressBar = Fly:CreateToggle({
		Name = 'Progress Bar',
		Default = true,
		Tooltip = 'shows how much fly time u got left before it tps u down or runs out',
		Function = function(callback)
			if BarColor and BarColor.Object then
				BarColor.Object.Visible = callback
			end
			if callback then
				buildBar()
			else
				clearBar()
			end
		end
	})
	BarColor = Fly:CreateColorSlider({
		Name = 'Bar Color',
		Darker = true,
		Visible = false,
		Function = function(hue, sat, val, opacity)
			barColor = Color3.fromHSV(hue, sat, val)
			if barFrame then
				barFrame.Fill.BackgroundColor3 = barColor
				barFrame.Fill.BackgroundTransparency = 1 - opacity
			end
		end
	})
	MobileButtons = Fly:CreateToggle({
		Name = 'Mobile Buttons',
		Visible = false,
		Tooltip = 'puts up n down buttons on ur screen gng',
		Function = function()
			if Fly.Enabled then
				Fly:Toggle()
				Fly:Toggle()
			end
		end
	})

	task.defer(function()
		if BarColor and BarColor.Object then
			BarColor.Object.Visible = ProgressBar.Enabled
		end
		if MobileButtons and MobileButtons.Object then
			MobileButtons.Object.Visible = inputService.TouchEnabled
		end
	end)
end)

