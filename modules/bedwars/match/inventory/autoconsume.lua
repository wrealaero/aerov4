local ctx = ...
local entitylib = ctx.entitylib
local getItem = ctx.getItem
local getNetRemote = ctx.getNetRemote
local lplr = ctx.lplr
local newRun = ctx.newRun
local replicatedStorage = ctx.replicatedStorage
local vape = ctx.vape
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
local busySince = 0
local BUSY_LIMIT = 10
local retryAt = {}
local status = { started = 0, finished = 0, lastError = nil, currentItem = nil }
getgenv().aeroConsumeStatus = status

local furyUtil
local furyType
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
	if not char then
		return false
	end
	if furyUtil and furyType then
		local ok, active = pcall(function()
			return furyUtil:isActive(char, furyType)
		end)
		if ok then
			return active == true
		end
	end
	return effectActive('StatusEffect_fury_potion')
end

local function inventoryItem(name)
	local item = getItem(name)
	if item and item.tool and item.tool.Parent then
		return item
	end
	local gui = lplr:FindFirstChild('PlayerGui')
	local inventory = gui and gui:FindFirstChild('PrivateInventory')
	local folder = inventory and inventory:FindFirstChild(lplr.Name)
	local tool = folder and folder:FindFirstChild(name)
	return tool and { itemType = name, tool = tool } or nil
end

local function consumeTool(item)
	if busy or not AutoConsume or not AutoConsume.Enabled then
		return false
	end
	local tool = typeof(item) == 'Instance' and item or (item and item.tool)
	local itemType = typeof(item) == 'Instance' and item.Name or (item and item.itemType)
	if not tool or not tool.Parent or not itemType or tick() < (retryAt[itemType] or 0) then
		return false
	end
	local meta = ctx.bedwars.ItemMeta and ctx.bedwars.ItemMeta[itemType]
	if not meta or not meta.consumable then
		return false
	end
	local char = lplr.Character
	local hand = char and char:FindFirstChild('HandInvItem')
	local start = getNetRemote('StartConsume')
	local finish = getNetRemote('ConsumeItem')
	if not hand or not start or not finish then
		status.lastError = 'missing hand or consume remote'
		return false
	end
	busy = true
	busySince = os.clock()
	status.currentItem = itemType
	task.spawn(function()
		local previous = hand.Value
		local switched = not previous or previous.Name ~= itemType
		local ok, err = pcall(function()
			local controller = ctx.bedwars.ConsumeController
			if controller and type(controller.isConsumeDisabled) == 'function' then
				local checked, disabled = pcall(controller.isConsumeDisabled, controller, itemType, false)
				if checked and disabled then
					error('item consumption disabled')
				end
			end
			if switched then
				local equip = ctx.bedwars.Client:Get(ctx.remotes.EquipItem)
				if not equip then
					error('equip remote missing')
				end
				local promise = equip:CallServerAsync({ hand = tool })
				if promise and type(promise.timeout) == 'function' and type(promise.await) == 'function' then
					local success, value = promise:timeout(0.8):await()
					if not success or value == false then
						error('equip rejected')
					end
				else
					task.wait(0.12)
				end
			end
			local deadline = os.clock() + 0.35
			while hand.Parent and (not hand.Value or hand.Value.Name ~= itemType) and os.clock() < deadline do
				task.wait(0.03)
			end
			if not hand.Value or hand.Value.Name ~= itemType then
				error('item not equipped')
			end
			tool = hand.Value
			start:FireServer({ item = tool })
			status.started += 1
			local duration = tonumber(meta.consumable.consumeTime) or 1
			local modifier = ctx.bedwars.ClientSyncEvents and ctx.bedwars.ClientSyncEvents.ConsumableConsumeTimeModifierCheck
			if modifier and type(modifier.fire) == 'function' then
				local worked, event = pcall(function()
					return modifier:fire(duration)
				end)
				if worked and event and tonumber(event.consumeTime) then
					duration = tonumber(event.consumeTime)
				end
			end
			local remaining = math.max(duration, 0.05)
			local untilTime = os.clock() + remaining
			while os.clock() < untilTime do
				if not AutoConsume.Enabled or not tool.Parent or not hand.Parent then
					return
				end
				task.wait(math.min(0.07, math.max(untilTime - os.clock(), 0.01)))
			end
			if not AutoConsume.Enabled or hand.Value ~= tool then
				return
			end
			local response = finish:InvokeServer({ item = tool })
			status.finished += 1
			if response == false then
				error('server rejected consumption')
			end
		end)
		if switched and previous and previous.Parent and hand.Parent and hand.Value and hand.Value.Name == itemType then
			pcall(function()
				ctx.bedwars.Client:Get(ctx.remotes.EquipItem):CallServerAsync({ hand = previous })
			end)
		end
		retryAt[itemType] = tick()
			+ (
				itemType == 'fury_potion' and 8
				or (itemType == 'pie' or itemType == 'jump_potion' or itemType == 'serpents_touch_potion') and 10
				or 1.2
			)
		status.currentItem = nil
		busy = false
		if ok then
			status.lastError = nil
		else
			status.lastError = tostring(err)
		end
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
	if busy or not entitylib.isAlive or not lplr.Character then
		return
	end
	local char = lplr.Character
	local hum = char:FindFirstChildOfClass('Humanoid')
	local hp = tonumber(char:GetAttribute('Health')) or (hum and hum.Health)
	local maxHp = tonumber(char:GetAttribute('MaxHealth')) or (hum and hum.MaxHealth)
	local hpPercent = hp and maxHp and maxHp > 0 and hp / maxHp * 100 or 100

	if GoldenApple.Enabled and hpPercent <= GoldenAppleHealth.Value and tryItem('golden_apple') then
		return
	end
	if Apple.Enabled and hpPercent <= Health.Value then
		if tryItem('orange') or tryItem('apple') then
			return
		end
	end
	if ShieldPotion.Enabled and (tonumber(char:GetAttribute('Shield_POTION')) or 0) <= 0 then
		if tryItem('big_shield') or tryItem('mini_shield') then
			return
		end
	end
	if FuryPotion.Enabled and not furyActive() and tryItem('fury_potion') then
		return
	end
	if SpeedPotion.Enabled and not effectActive('StatusEffect_speed') and tryItem('speed_potion') then
		return
	end
	if SpeedPie.Enabled and not speedPieActive() and tryItem('pie') then
		return
	end
	if JumpPotion.Enabled and not effectActive('StatusEffect_jump') and tryItem('jump_potion') then
		return
	end
	if SerpentsTouch.Enabled and not effectActive('StatusEffect_serpents_touch') then
		tryItem('serpents_touch_potion')
	end
end

AutoConsume = vape.Categories.Inventory:CreateModule({
	Name = 'AutoConsume',
	Function = function(callback)
		local alive = newRun(AutoConsume)
		if not callback then
			return
		end
		task.spawn(function()
			local lastHeld
			local heldSince
			local heldStarted
			local function step()
				if busy and os.clock() - busySince > BUSY_LIMIT then
					busy = false
					status.currentItem = nil
					status.lastError = 'consume request did not finish in time'
					ctx.core.diagnostics:report('module', 'AutoConsume', status.lastError)
				end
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
			end
			while alive() do
				local ok, err = pcall(step)
				if ok then
					task.wait(0.2)
				else
					ctx.core.diagnostics:report('module', 'AutoConsume', tostring(err))
					task.wait(1)
				end
			end
		end)
	end,
	Tooltip = 'automatically consumes selected items',
})
SpeedPotion = AutoConsume:CreateToggle({ Name = 'Speed Potions', Default = true })
Apple = AutoConsume:CreateToggle({
	Name = 'Apple',
	Default = true,
	Function = function(state)
		if Health then
			Health.Object.Visible = state
		end
	end,
})
Health = AutoConsume:CreateSlider({ Name = 'Health Percent', Min = 1, Max = 99, Default = 70, Suffix = '%', Visible = false })
ShieldPotion = AutoConsume:CreateToggle({ Name = 'Shield Potions', Default = true })
GoldenApple = AutoConsume:CreateToggle({
	Name = 'Golden Apple',
	Default = false,
	Function = function(state)
		if GoldenAppleHealth then
			GoldenAppleHealth.Object.Visible = state
		end
	end,
})
GoldenAppleHealth = AutoConsume:CreateSlider({ Name = 'Eat At HP%', Min = 1, Max = 99, Default = 50, Suffix = '%', Visible = false })
SpeedPie = AutoConsume:CreateToggle({ Name = 'Speed Pie', Default = false })
SerpentsTouch = AutoConsume:CreateToggle({ Name = 'Serpents Potion', Default = true })
JumpPotion = AutoConsume:CreateToggle({ Name = 'Jump Potion', Default = true })
FuryPotion = AutoConsume:CreateToggle({ Name = 'Fury Potion', Default = false })
LimitToItem = AutoConsume:CreateToggle({
	Name = 'Limit To Item',
	Default = false,
	Function = function(state)
		if Delay then
			Delay.Object.Visible = state
		end
	end,
})
Delay = AutoConsume:CreateSlider({ Name = 'Delay', Min = 0, Max = 3, Default = 1, Suffix = 's', Visible = false })
