local Teleport = {}
Teleport.__index = Teleport

function Teleport.new(options)
	local self = setmetatable({}, Teleport)
	self.compat = options.compat
	self.diagnostics = options.diagnostics
	self.buildScript = options.buildScript
	self.save = options.save
	self.notify = options.notify
	self.onEvent = options.onEvent
	self.armed = false
	self.state = 'idle'
	self.queued = 0
	self.limitation = nil
	return self
end

function Teleport:event(text)
	if self.onEvent then
		pcall(self.onEvent, text)
	end
end

function Teleport:announce()
	if self.limitation and self.notify and not self.announced then
		local shown = self.notify(self.limitation)
		if shown ~= false then
			self.announced = true
		end
	end
end

function Teleport:queue()
	local compat = self.compat
	if not compat.canPersistTeleport then
		if not self.limitation then
			self.limitation = 'your executor cannot queue scripts for teleports, inject again after joining another server'
			self:event('not queued, the executor has no queue_on_teleport')
			self:announce()
		end
		return false
	end
	local script = self.buildScript()
	if not script then
		if compat.canClearTeleportQueue then
			pcall(compat.functions.clear_teleport_queue)
		end
		self:event('not queued, the start was marked independent')
		return false
	end
	if compat.canClearTeleportQueue then
		pcall(compat.functions.clear_teleport_queue)
	elseif self.queued > 0 then
		self:event('already queued once, this executor cannot clear its queue so it is not queued again')
		return false
	end
	local ok, err = pcall(compat.functions.queue_on_teleport, script)
	if not ok then
		if self.diagnostics then
			self.diagnostics:report('teleport', 'teleport', err)
		end
		self:event('queue_on_teleport failed: ' .. tostring(err))
		return false
	end
	self.queued += 1
	self:event(string.format('queued the start script (%d bytes), queue number %d', #script, self.queued))
	return true
end

function Teleport:arm(player, scope)
	if self.armed then
		return
	end
	self.armed = true
	self:queue()
	local connection = player.OnTeleport:Connect(function(teleportState)
		if teleportState == Enum.TeleportState.Failed then
			self.state = 'idle'
			return
		end
		if self.state == 'leaving' then
			return
		end
		self.state = 'leaving'
		self:event('leaving for another server, state ' .. tostring(teleportState))
		if self.save then
			local ok, err = pcall(self.save)
			if not ok and self.diagnostics then
				self.diagnostics:report('teleport', 'teleport', err)
			end
		end
		self:queue()
	end)
	scope:add(connection)
	scope:add(function()
		self.armed = false
		if self.compat.canClearTeleportQueue then
			pcall(self.compat.functions.clear_teleport_queue)
		end
	end)
end

return Teleport
