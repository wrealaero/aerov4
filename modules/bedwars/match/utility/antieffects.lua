local ctx = ...
local lplr = ctx.lplr
local runService = ctx.runService
local scanDescendants = ctx.scanDescendants
local vape = ctx.vape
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
	if dizzyActive == enabled then
		return
	end
	dizzyActive = enabled

	local controller = ctx.bedwars.ForestEnvironmentCollectibleEntityController
	if not controller then
		return
	end

	if enabled then
		if not originalPickup then
			originalPickup = controller.canPickupEntity
		end

		if not originalPickup then
			return
		end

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

	local controller = ctx.bedwars.SprintController
	if not controller then
		return
	end

	local modifier = controller:getMovementStatusModifier()
	if not modifier then
		return
	end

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
	if not character then
		return
	end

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
	if not AntiEffects.Enabled or not AntiTrap.Enabled then
		return
	end

	local character = lplr.Character
	if not character then
		return
	end

	if character:GetAttribute('SnapTrapMarked') then
		character:SetAttribute('SnapTrapMarked', nil)
	end

	local humanoid = character:FindFirstChildOfClass('Humanoid')
	if not humanoid then
		return
	end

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
	if fearActive == enabled then
		return
	end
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
	if not magmaActive then
		return
	end

	local part = object:IsA('BasePart') and object or object.Parent

	if not part or not part:IsA('BasePart') then
		return
	end
	if not part.Name:lower():find('magma', 1, true) then
		return
	end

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
	if magmaActive == enabled then
		return
	end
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
	if not AntiEffects then
		return
	end

	local enabled = AntiEffects.Enabled

	setDizzy(enabled and AntiDizzy and AntiDizzy.Enabled or false)
	setFear(enabled and AntiFear and AntiFear.Enabled or false)
	setMagna(enabled and AntiMagna and AntiMagna.Enabled or false)

	if enabled then
		if not heartbeat then
			heartbeat = runService.Heartbeat:Connect(function(dt)
				elapsed += dt
				if elapsed < 0.1 then
					return
				end
				elapsed = 0

				local ok, err = pcall(function()
					if AntiSleep.Enabled then
						updateSleep()
					end

					if AntiTrap.Enabled then
						updateTrap()
					end
				end)
				if not ok then
					ctx.core.diagnostics:report('module', 'AntiEffects', tostring(err))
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
	Function = refresh,
})

AntiDizzy = AntiEffects:CreateToggle({
	Name = 'Dizzy',
	Default = true,
	Tooltip = 'blocks dizzy mushrooms n toads',
	Function = refresh,
})

AntiSleep = AntiEffects:CreateToggle({
	Name = 'Sleep',
	Default = true,
	Tooltip = 'blocks sleep effects',
	Function = refresh,
})

AntiTrap = AntiEffects:CreateToggle({
	Name = 'Trap',
	Default = true,
	Tooltip = 'helps u move when trapped',
	Function = refresh,
})

AntiFear = AntiEffects:CreateToggle({
	Name = 'Fear',
	Default = true,
	Tooltip = 'blocks werewolf fear movement',
	Function = refresh,
})

AntiMagna = AntiEffects:CreateToggle({
	Name = 'Magma',
	Default = true,
	Tooltip = 'blocks magma touches so u dont die cuh',
	Function = refresh,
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
