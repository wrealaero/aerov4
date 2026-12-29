local ctx = ...
local entitylib = ctx.entitylib
local newRun = ctx.newRun
local store = ctx.store
local vape = ctx.vape
local InfKrystal
local KIT = 'glacial_skater'
local SEND_GAP = 0.125
local MINUTE_CAP = 600
local sent = {}
local head = 1
local tail = 0
local hookedController = nil

local function usingKrystal()
	if store.equippedKit == KIT then
		return true
	end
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
	local controller = ctx.bedwars.GlacialSkaterController
	if not controller or hookedController == controller then
		return
	end
	unhook()
	local original = controller.updateMomentum
	if type(original) ~= 'function' then
		return
	end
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
						ctx.bedwars.Client:Get('MomentumUpdate'):SendToServer({ momentumValue = 100 })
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
	Tooltip = 'keeps ur krystal momentum maxed, only works with the krystal kit',
})
