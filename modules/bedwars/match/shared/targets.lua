local ctx = ...
local entitylib = ctx.entitylib
local inputService = ctx.inputService
local lplr = ctx.lplr
local store = ctx.store
local targeting = ctx.core.loader:require('libraries/targeting.lua', 'targeting')
local isFriend = targeting.isFriend
local isTarget = targeting.isTarget

local function getStrength(plr)
	if not plr or not plr.Player then
		return 0
	end
	local strength = 0
	local inv = store.inventories[plr.Player]
	for _, v in (inv and inv.items or {}) do
		local meta = ctx.bedwars.ItemMeta[v.itemType]
		if meta and meta.sword and (meta.sword.damage or 0) > strength then
			strength = meta.sword.damage
		end
	end
	return strength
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

local function HasSeed(character)
	if not character then
		return false
	end
	return character:FindFirstChild('Seed', true) ~= nil
end

local sortmethods = {
	Threat = function(a, b)
		if not a.Entity then
			return false
		end
		if not b.Entity then
			return true
		end
		return getStrength(a.Entity) > getStrength(b.Entity)
	end,
	Health = function(a, b)
		if not a.Entity then
			return false
		end
		if not b.Entity then
			return true
		end
		return a.Entity.Health < b.Entity.Health
	end,
	Angle = function(a, b)
		if not a.Entity or not a.Entity.RootPart then
			return false
		end
		if not b.Entity or not b.Entity.RootPart then
			return true
		end
		local selfrootpos = entitylib.character.RootPart.Position
		local rawFacing = ctx.gameCamera.CFrame.LookVector
		local flatFacing = Vector3.new(rawFacing.X, 0, rawFacing.Z)
		if flatFacing.Magnitude < 0.001 then
			return false
		end
		local localFacing = flatFacing.Unit
		local deltaA = Vector3.new(a.Entity.RootPart.Position.X - selfrootpos.X, 0, a.Entity.RootPart.Position.Z - selfrootpos.Z)
		local deltaB = Vector3.new(b.Entity.RootPart.Position.X - selfrootpos.X, 0, b.Entity.RootPart.Position.Z - selfrootpos.Z)
		if deltaA.Magnitude < 0.001 or deltaB.Magnitude < 0.001 then
			return deltaA.Magnitude < deltaB.Magnitude
		end
		local angle = math.acos(math.clamp(localFacing:Dot(deltaA.Unit), -1, 1))
		local angle2 = math.acos(math.clamp(localFacing:Dot(deltaB.Unit), -1, 1))
		return angle < angle2
	end,
	Distance = function(a, b)
		if not a.Entity or not a.Entity.RootPart then
			return false
		end
		if not b.Entity or not b.Entity.RootPart then
			return true
		end
		local selfpos = entitylib.character.RootPart.Position
		local distA = (a.Entity.RootPart.Position - selfpos).Magnitude
		local distB = (b.Entity.RootPart.Position - selfpos).Magnitude
		return distA < distB
	end,
	Cursor = function(a, b)
		if not a.Entity or not a.Entity.RootPart then
			return false
		end
		if not b.Entity or not b.Entity.RootPart then
			return true
		end
		local camera = ctx.gameCamera
		local mousePos = inputService:GetMouseLocation()
		local function screenDist(ent)
			local rootPart = ent.RootPart
			if not rootPart then
				return math.huge
			end
			local screenPos, onScreen = camera:WorldToScreenPoint(rootPart.Position)
			if not onScreen then
				return math.huge
			end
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
		if not a.Entity then
			return false
		end
		if not b.Entity then
			return true
		end
		local aHasSeed = HasSeed(a.Entity.Character)
		local bHasSeed = HasSeed(b.Entity.Character)
		if aHasSeed and not bHasSeed then
			return true
		end
		if not aHasSeed and bHasSeed then
			return false
		end
		if not a.Entity.RootPart then
			return false
		end
		if not b.Entity.RootPart then
			return true
		end
		local selfpos = entitylib.character.RootPart.Position
		local distA = (a.Entity.RootPart.Position - selfpos).Magnitude
		local distB = (b.Entity.RootPart.Position - selfpos).Magnitude
		return distA < distB
	end,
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

local function isFirstPerson()
	local head = lplr.Character and lplr.Character:FindFirstChild('Head')
	if not head then
		return false
	end
	return (head.Position - ctx.gameCamera.CFrame.Position).Magnitude < 2
end

local function isFrozen(entity, threshold)
	threshold = threshold or 10
	local char
	if type(entity) == 'table' and entity.Character then
		char = entity.Character
	elseif typeof(entity) == 'Instance' and entity:IsA('Model') then
		char = entity
	elseif entity == nil then
		if not entitylib.isAlive then
			return false
		end
		char = entitylib.character.Character
	else
		return false
	end

	local stacks = char:GetAttribute('ColdStacks')
		or char:GetAttribute('FrostStacks')
		or char:GetAttribute('FreezeStacks')
		or char:GetAttribute('FROZEN_STACKS')
	if type(stacks) == 'number' and stacks >= threshold then
		return true
	end

	if char:FindFirstChild('IceBlock') or char:FindFirstChild('FrozenBlock') or char:FindFirstChild('IceShell') then
		return true
	end

	local humanoid = char:FindFirstChildOfClass('Humanoid')
	return humanoid ~= nil and humanoid.WalkSpeed <= 2
end

local function isEnemy(ent)
	if not ent then
		return false
	end
	if ent.Character and ent.Character:HasTag('petrified-player') then
		return false
	end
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

ctx.getShieldAttribute = getShieldAttribute
ctx.getSortList = getSortList
ctx.isEnemy = isEnemy
ctx.isFirstPerson = isFirstPerson
ctx.isFriend = isFriend
ctx.isFrozen = isFrozen
ctx.isTarget = isTarget
ctx.sortmethods = sortmethods
