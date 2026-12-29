local ctx = ...
local VirtualInputManager = ctx.VirtualInputManager
local entitylib = ctx.entitylib
local getHotbar = ctx.getHotbar
local getItem = ctx.getItem
local guiBlocked = ctx.guiBlocked
local hotbarSwitch = ctx.hotbarSwitch
local inputService = ctx.inputService
local invItems = ctx.invItems
local isMobile = ctx.isMobile
local lplr = ctx.lplr
local store = ctx.store
local vape = ctx.vape
local vapeEvents = ctx.vapeEvents
local AutoShoot
local Targets
local Mode
local Range
local KillauraTarget
local session = 0
local busy = false
local held = false
local hit = { ent = nil, at = 0 }
local cache = { item = nil, source = nil, id = nil, at = 0 }
local cdSeen = 0
local touchHeld = false

local function useTouch()
	return isMobile or inputService:GetLastInputType() == Enum.UserInputType.Touch
end

local function aimPoint()
	local last = inputService:GetLastInputType()
	if useTouch() or last.Name:sub(1, 7) == 'Gamepad' then
		return ctx.gameCamera.ViewportSize / 2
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
	if inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		return true
	end
	for _, pad in inputService:GetConnectedGamepads() do
		if inputService:IsGamepadButtonDown(pad, Enum.KeyCode.ButtonR2) then
			return true
		end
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
	local best = nil
	local bestSource = nil
	local bestDamage = -1
	for _, item in invItems() do
		if item.tool and item.itemType:lower():find('crossbow') and getHotbar(item.tool) ~= nil then
			local meta = ctx.bedwars.ItemMeta[item.itemType]
			local source = meta and meta.projectileSource
			if source then
				local damage = 0
				pcall(function()
					damage = ctx.bedwars.ProjectileMeta[source.projectileType('arrow')].combat.damage or 0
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
	if os.clock() - cache.at < 0.5 then
		return
	end
	cache.at = os.clock()
	cache.item, cache.source = findCrossbow()
	cache.id = cache.item and (cache.source.cooldownId or (cache.item.itemType .. '-proj-source')) or nil
end

local function onCooldown(id)
	return ctx.bedwars.CooldownController:isOnCooldown(id)
end

local function validTarget(ent)
	if not (ent and ent.RootPart and ent.Character and ent.Character.Parent) then
		return false
	end
	local hum = ent.Character:FindFirstChildOfClass('Humanoid')
	return hum ~= nil and hum.Health > 0
end

local function eligible(ent)
	if not validTarget(ent) or not ent.Targetable then
		return false
	end
	if ent.Player then
		if not Targets.Players.Enabled then
			return false
		end
	elseif ent.NPC then
		if not Targets.NPCs.Enabled then
			return false
		end
	else
		return false
	end
	if not entitylib.isAlive or not entitylib.isVulnerable(ent) then
		return false
	end
	local origin = entitylib.character.HumanoidRootPart.Position
	if (ent.RootPart.Position - origin).Magnitude > Range.Value then
		return false
	end
	if Targets.Walls.Enabled and entitylib.Wallcheck(origin, ent.RootPart.Position, true, ent) then
		return false
	end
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
	local ray = ctx.gameCamera:ViewportPointToRay(point.X, point.Y)
	local toTarget = ent.RootPart.Position - ray.Origin
	if toTarget.Magnitude < 0.1 then
		return true
	end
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
		if slot == nil then
			return
		end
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
		if not good() or onCooldown(id) then
			break
		end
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
		if onCooldown(id) then
			break
		end
		task.wait(0.08 * attempt)
	end

	task.wait(0.03)
	restore()
end

local function step(mine)
	refreshCrossbow()
	local item, source, id = cache.item, cache.source, cache.id
	if not item then
		return
	end
	if onCooldown(id) then
		cdSeen = os.clock()
		return
	end
	if busy or os.clock() - cdSeen < 0.2 then
		return
	end
	if not entitylib.isAlive then
		hit.ent = nil
		return
	end
	if guiBlocked() or kaBusy() then
		return
	end
	if inputService:GetFocusedTextBox() then
		return
	end
	if userHolding() then
		return
	end
	if not getItem('arrow') then
		return
	end
	local ent = getTarget()
	if not ent then
		return
	end
	if Mode.Value == 'legit' and not aimedAt(ent) then
		return
	end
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
				if damageTable.damageType ~= 0 then
					return
				end
				local from = damageTable.fromEntity
				if from ~= lplr.Character and from ~= lplr then
					return
				end
				local victim = damageTable.entityInstance
				if typeof(victim) ~= 'Instance' then
					return
				end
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
	Tooltip = 'hit someone once and it keeps shooting them with ur crossbow till they get away gng',
})

Targets = AutoShoot:CreateTargets({
	Players = true,
	NPCs = true,
	Walls = true,
})

Mode = AutoShoot:CreateDropdown({
	Name = 'mode',
	List = { 'legit', 'semi blatant' },
	Default = 'legit',
	Tooltip = 'legit only shoots when ur aiming at them, semi blatant shoots even if ur not',
})

Range = AutoShoot:CreateSlider({
	Name = 'range',
	Min = 5,
	Max = 60,
	Default = 30,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
	Tooltip = 'how far they can be and still get shot',
})

KillauraTarget = AutoShoot:CreateToggle({
	Name = 'use killaura target',
	Tooltip = 'only shoots whoever killaura is on and hides the range slider',
	Function = function(callback)
		if Range and Range.Object then
			Range.Object.Visible = not callback
		end
	end,
})

task.defer(function()
	if Range and Range.Object and KillauraTarget then
		Range.Object.Visible = not KillauraTarget.Enabled
	end
end)
