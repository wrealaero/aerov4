local ctx = ...
local collectionService = ctx.collectionService
local entitylib = ctx.entitylib
local getShieldAttribute = ctx.getShieldAttribute
local isFriend = ctx.isFriend
local isTarget = ctx.isTarget
local lplr = ctx.lplr
local playersService = ctx.playersService
local store = ctx.store
local updateVelocity = ctx.updateVelocity
local vape = ctx.vape
local vapeEvents = ctx.vapeEvents
local waitForChildOfType = ctx.waitForChildOfType

local inventorySlots = { 'ArmorInvItem_0', 'ArmorInvItem_1', 'ArmorInvItem_2', 'HandInvItem' }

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
	if playersService:GetPlayerFromCharacter(ent) then
		return
	end
	if ent.Parent and collectionService:HasTag(ent.Parent, 'entity') then
		return
	end
	if collectionService:HasTag(ent, 'Drone') then
		return
	end
	entitylib.addEntity(ent, nil, npcTeamCheck)
end

local function addDesertPot(pot)
	if pot:IsA('Model') then
		entitylib.addEntity(pot, nil, function()
			return true
		end)
	end
end

local function droneTeamCheck(self)
	local id = self.Character:GetAttribute('PlayerUserId')
	if id == lplr.UserId then
		return false
	end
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
	local alive = true
	local pending = false
	local lastKey = nil

	local function syncInventory(force)
		if not alive or not ctx.bedwars.getInventory then
			return
		end
		local inv = ctx.bedwars.getInventory(plr)
		if not inv then
			return
		end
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
			table.insert(
				conns,
				value:GetPropertyChangedSignal('Value'):Connect(function()
					if pending then
						return
					end
					pending = true
					task.delay(0.1, function()
						pending = false
						syncInventory(true)
					end)
				end)
			)
		end
	end

	table.insert(
		conns,
		hum.StateChanged:Connect(function(_, new)
			if new == Enum.HumanoidStateType.Jumping then
				entity.JumpTick = tick()
				entity.Jumps += 1
				entity.LandTick = tick() + 1
				entity.Jumping = entity.Jumps > 1
			elseif
				new == Enum.HumanoidStateType.Landed
				or new == Enum.HumanoidStateType.Running
				or new == Enum.HumanoidStateType.Freefall
			then
				entity.Jumping = false
			end
		end)
	)

	local poll = task.spawn(function()
		local waitTime = 0.3
		while alive and plr.Parent and char.Parent do
			local synced, syncErr = pcall(syncInventory, false)
			if not synced then
				ctx.core.diagnostics:report('Loop', 'EntityInventory', syncErr, 'inventory poll')
			end
			task.wait(waitTime)
			waitTime = math.min(1.2, waitTime + 0.15)
		end
	end)

	table.insert(conns, {
		Disconnect = function()
			alive = false
			pcall(task.cancel, poll)
		end,
	})
end

entitylib.start = function()
	if entitylib.Running then
		entitylib.stop()
	end
	local conns = entitylib.Connections

	table.insert(
		conns,
		playersService.PlayerAdded:Connect(function(plr)
			entitylib.addPlayer(plr)
		end)
	)
	table.insert(
		conns,
		playersService.PlayerRemoving:Connect(function(plr)
			entitylib.removePlayer(plr)
		end)
	)
	for _, plr in playersService:GetPlayers() do
		entitylib.addPlayer(plr)
	end

	for _, ent in collectionService:GetTagged('entity') do
		addTaggedEntity(ent)
	end
	table.insert(conns, collectionService:GetInstanceAddedSignal('entity'):Connect(addTaggedEntity))
	table.insert(
		conns,
		collectionService:GetInstanceRemovedSignal('entity'):Connect(function(ent)
			entitylib.removeEntity(ent)
		end)
	)

	for _, pot in collectionService:GetTagged('desert_pot') do
		addDesertPot(pot)
	end
	table.insert(conns, collectionService:GetInstanceAddedSignal('desert_pot'):Connect(addDesertPot))
	table.insert(
		conns,
		collectionService:GetInstanceRemovedSignal('desert_pot'):Connect(function(pot)
			entitylib.removeEntity(pot)
		end)
	)

	for _, drone in collectionService:GetTagged('Drone') do
		addDrone(drone)
	end
	table.insert(conns, collectionService:GetInstanceAddedSignal('Drone'):Connect(addDrone))
	table.insert(
		conns,
		collectionService:GetInstanceRemovedSignal('Drone'):Connect(function(drone)
			entitylib.removeEntity(drone)
		end)
	)

	table.insert(
		conns,
		workspace:GetPropertyChangedSignal('CurrentCamera'):Connect(function()
			ctx.gameCamera = workspace.CurrentCamera or workspace:FindFirstChildWhichIsA('Camera')
		end)
	)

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
		if teamPending then
			return
		end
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
		plr:GetPropertyChangedSignal('Team'):Connect(teamChanged),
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
	if not char then
		return
	end
	entitylib.EntityThreads[char] = task.spawn(function()
		local hum
		local root
		local head
		if plr then
			hum = waitForChildOfType(char, 'Humanoid', 10)
			root = hum and waitForChildOfType(hum, 'RootPart', workspace.StreamingEnabled and 9e9 or 10, true)
			head = char:WaitForChild('Head', 10) or root
		else
			hum = { HipHeight = 0.5 }
			root = waitForChildOfType(char, 'PrimaryPart', 10, true)
			head = root
		end
		entitylib.EntityThreads[char] = nil
		if not hum or not root then
			return
		end
		if plr and not plr.Parent then
			return
		end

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
			TeamCheck = teamfunc,
		}
		local conns = entity.Connections

		if plr == lplr then
			entity.AirTime = tick()
			entitylib.character = entity
			entitylib.isAlive = true
			entitylib.Events.LocalAdded:Fire(entity)
			table.insert(
				conns,
				char.AttributeChanged:Connect(function(attr)
					vapeEvents.AttributeChanged:Fire(attr)
				end)
			)
		else
			if entitylib.getEntity(char) then
				return
			end
			local stale = plr and entitylib.getEntity(plr)
			if stale then
				entitylib.removeEntity(stale.Character)
			end

			entity.Targetable = entitylib.targetCheck(entity)
			if not plr then
				table.insert(
					conns,
					char:GetAttributeChangedSignal('Team'):Connect(function()
						entity.Targetable = entitylib.targetCheck(entity)
						entitylib.Events.EntityUpdated:Fire(entity)
					end)
				)
			end

			for _, signal in entitylib.getUpdateConnections(entity) do
				table.insert(
					conns,
					signal:Connect(function()
						entity.Health = readHealth(char)
						entity.MaxHealth = char:GetAttribute('MaxHealth') or 100
						entitylib.Events.EntityUpdated:Fire(entity)
					end)
				)
			end

			if plr then
				trackPlayer(entity, char, plr, hum, conns)
			end
			table.insert(entitylib.List, entity)
			entitylib.Events.EntityAdded:Fire(entity)
		end

		table.insert(
			conns,
			char.ChildRemoved:Connect(function(part)
				if part == root or part == hum or part == head then
					if part == root and hum.RootPart then
						root = hum.RootPart
						entity.RootPart = root
						entity.HumanoidRootPart = root
						return
					end
					entitylib.removeEntity(char, plr == lplr)
				end
			end)
		)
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
			end,
		},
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
	if char and char:HasTag('petrified-player') then
		return false
	end
	if ent.TeamCheck then
		return ent:TeamCheck()
	end
	if ent.NPC then
		local npcTeam = char and char:GetAttribute('Team')
		return not npcTeam or lplr:GetAttribute('Team') ~= npcTeam
	end
	if isFriend(ent.Player) then
		return false
	end
	return lplr:GetAttribute('Team') ~= ent.Player:GetAttribute('Team')
end

vape:Clean(entitylib.Events.LocalAdded:Connect(updateVelocity))

entitylib.start()
