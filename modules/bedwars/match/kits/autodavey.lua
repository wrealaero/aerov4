local ctx = ...
local entitylib = ctx.entitylib
local getPickaxeSlot = ctx.getPickaxeSlot
local getPlacedBlock = ctx.getPlacedBlock
local hotbarSwitch = ctx.hotbarSwitch
local isHoldingPickaxe = ctx.isHoldingPickaxe
local notif = ctx.notif
local store = ctx.store
local vape = ctx.vape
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
	if not entitylib.isAlive then
		return nil
	end
	local root = entitylib.character.RootPart.Position
	local nearest = nil
	local nearestDist = 30
	for _, cannon in ctx.bedwars.CannonController:getCannons() do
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
	local closest = nil
	local closestDist = 8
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
	if not entitylib.isAlive or not cannon or not cannon.Parent then
		return
	end
	local pos = cannonPos(cannon)
	local block = getPlacedBlock(pos)
	if not (block and block.Name == 'cannon' and (entitylib.character.RootPart.Position - block.Position).Magnitude < 30) then
		block = findCannonBlock(pos)
	end
	if block and block.Parent then
		pcall(ctx.bedwars.breakBlock, block, false, nil, hideHealthbar)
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

local function hook(controller, name, build)
	local original = controller[name]
	local state = { active = true }
	local wrapper = build(original, state)
	hooks[name] = { controller = controller, wrapper = wrapper, original = original, state = state }
	controller[name] = wrapper
end

local function unhookAll()
	for name, info in hooks do
		info.state.active = false
		if info.controller[name] == info.wrapper then
			info.controller[name] = info.original
		end
	end
	table.clear(hooks)
end

AutoDavey = vape.Categories.Kits:CreateModule({
	Name = 'AutoDavey',
	Function = function(callback)
		if callback then
			local hand = ctx.bedwars.CannonHandController
			local cannons = ctx.bedwars.CannonController
			if not (hand and cannons) then
				notif('AutoDavey', 'cannon controllers didnt load gng', 5, 'alert')
				AutoDavey:Toggle()
				return
			end
			isLaunching, didAutoLaunch = false, false
			local aimed

			hook(hand, 'launchSelf', function(original, state)
				return function(self, ...)
					if not state.active then
						return original(self, ...)
					end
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
				end
			end)

			hook(cannons, 'startAiming', function(original, state)
				return function(self, ...)
					if not state.active then
						return original(self, ...)
					end
					didAutoLaunch, isLaunching = false, false
					local result = original(self, ...)
					aimed = getNearestCannon()
					return result
				end
			end)

			hook(cannons, 'stopAiming', function(original, state)
				return function(self, ...)
					if not state.active then
						return original(self, ...)
					end
					local cannon = aimed or getNearestCannon()
					local result = original(self, ...)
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
				end
			end)

			local seen = {}
			AutoDavey:Clean(workspace.DescendantAdded:Connect(function(obj)
				if not (obj:IsA('BasePart') and obj.Name == 'cannon') or seen[obj] then
					return
				end
				seen[obj] = true
				task.delay(0.5, function()
					seen[obj] = nil
					if not (AutoBreak.Enabled and obj.Parent and entitylib.isAlive and onlyWoodPickaxe()) then
						return
					end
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
	Tooltip = 'launches u off ur cannon and breaks it for u',
})
LaunchDelay = AutoDavey:CreateSlider({
	Name = 'Launch Delay',
	Min = 0,
	Max = 2,
	Default = 0,
	Decimal = 10,
	Suffix = 's',
})
BreakDelay = AutoDavey:CreateSlider({
	Name = 'Break Delay',
	Min = 0,
	Max = 2,
	Default = 0,
	Decimal = 10,
	Suffix = 's',
})
AutoJump = AutoDavey:CreateToggle({
	Name = 'Auto Jump',
	Default = true,
	Tooltip = 'jumps right when u launch',
})
AutoLaunch = AutoDavey:CreateToggle({
	Name = 'Auto Launch',
	Default = true,
	Tooltip = 'launches u as soon as ur done aiming',
})
AutoBreak = AutoDavey:CreateToggle({
	Name = 'Auto Break',
	Default = true,
	Tooltip = 'breaks the cannon right after u launch',
})
PickaxeCheck = AutoDavey:CreateToggle({
	Name = 'Pickaxe Check',
	Default = true,
	Tooltip = 'only breaks the cannon while ur holdin a pickaxe',
})
AutoSwitch = AutoDavey:CreateToggle({
	Name = 'AutoSwitch Pickaxe',
	Tooltip = 'swaps to ur pickaxe to break the cannon then swaps back to the cannon',
})
