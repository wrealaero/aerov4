local ctx = ...
local collectionService = ctx.collectionService
local runService = ctx.runService
local vape = ctx.vape
task.spawn(function()
	local STORE_GUARD = true

	local alive = true
	local running = false
	local cleanup = {}
	local jobs = {}
	local heartbeatConnection
	local tracks = setmetatable({}, { __mode = 'k' })
	local sourceCache = setmetatable({}, { __mode = 'k' })
	local warned = {}
	local caps = { toggle = false, connected = false, source = false }

	local function note(text)
		local core = ctx.core
		if core and core.runlog then
			core.runlog:note('optimizer', text)
		end
	end

	local function logOnce(key, err)
		if warned[key] then
			return
		end
		warned[key] = true
		local core = ctx.core
		if core and core.diagnostics then
			core.diagnostics:report('optimizer', key, err)
		else
			warn('optimizer ' .. key .. ': ' .. tostring(err))
		end
	end

	local function collect(dispose)
		table.insert(cleanup, dispose)
		return dispose
	end

	local function connect(signal, fn)
		local c = signal:Connect(fn)
		collect(function()
			if c.Connected then
				c:Disconnect()
			end
		end)
		return c
	end

	local function schedule(seconds, fn, onFailure)
		local job = { interval = seconds, accumulator = 0, callback = fn, fallback = onFailure, active = true }
		table.insert(jobs, job)
		return function()
			job.active = false
		end
	end

	local function tickJobs(dt)
		if not running then
			return
		end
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
						if job.fallback then
							pcall(job.fallback)
						end
					elseif result == false then
						job.active = false
						if job.fallback then
							pcall(job.fallback)
						end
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
		if type(fn) ~= 'function' then
			return ''
		end
		local old = sourceCache[fn]
		if old then
			return old
		end
		local source = ''
		if debug and type(debug.info) == 'function' then
			local ok, value = pcall(debug.info, fn, 's')
			if ok and type(value) == 'string' then
				source = value:lower()
			end
		end
		sourceCache[fn] = source
		return source
	end

	local function constantsContain(fn, token)
		if not token then
			return true
		end
		if not debug or type(debug.getconstants) ~= 'function' then
			return false
		end
		local ok, constants = pcall(debug.getconstants, fn)
		return ok and type(constants) == 'table' and table.find(constants, token) ~= nil
	end

	local function upvalue(fn, index)
		if not debug or type(debug.getupvalue) ~= 'function' then
			return nil
		end
		local ok, value = pcall(debug.getupvalue, fn, index)
		return ok and value or nil
	end

	local function upvalues(fn)
		if not debug or type(debug.getupvalues) ~= 'function' then
			return {}
		end
		local ok, value = pcall(debug.getupvalues, fn)
		return ok and type(value) == 'table' and value or {}
	end

	local function connectionList(signal)
		if not caps.toggle or not caps.source then
			return {}
		end
		local ok, list = pcall(getconnections, signal)
		return ok and type(list) == 'table' and list or {}
	end

	local function findConnections(signal, marker, constant)
		local matches = {}
		for _, connection in connectionList(signal) do
			local fn = connection.Function
			if
				type(fn) == 'function'
				and type(connection.Disable) == 'function'
				and type(connection.Enable) == 'function'
				and functionSource(fn):find(marker, 1, true)
				and constantsContain(fn, constant)
			then
				table.insert(matches, connection)
			end
		end
		return matches
	end

	local function trackConnection(connection)
		local record = tracks[connection]
		if record then
			return record
		end
		if connection.Connected == false or connection.Enabled == false then
			return nil
		end
		record = { connection = connection, disabled = false }
		tracks[connection] = record
		return record
	end

	local function setConnectionActive(record, enabled)
		if not running or not record then
			return
		end
		local connection = record.connection
		if connection.Connected == false then
			return
		end
		if enabled and record.disabled then
			local ok = pcall(connection.Enable, connection)
			if ok then
				record.disabled = false
			end
		elseif not enabled and not record.disabled then
			local ok = pcall(connection.Disable, connection)
			if ok then
				record.disabled = true
			end
		end
	end

	local function tableWithEntries(container)
		return type(container) == 'table' and next(container) ~= nil
	end

	local function getState()
		local ok, rodux = pcall(function()
			return ctx.bedwars.Store
		end)
		if not ok or type(rodux) ~= 'table' or type(rodux.getState) ~= 'function' then
			return nil
		end
		local suc, state = pcall(rodux.getState, rodux)
		return suc and state or nil
	end

	local function probe()
		if type(getconnections) ~= 'function' then
			return
		end
		local be = Instance.new('BindableEvent')
		local hits = 0
		local real = be.Event:Connect(function()
			hits += 1
		end)
		local ok = pcall(function()
			local list = getconnections(be.Event)
			local wrapper = list and list[1]
			if not wrapper or type(wrapper.Disable) ~= 'function' or type(wrapper.Enable) ~= 'function' then
				return
			end
			be:Fire()
			task.wait()
			if hits ~= 1 then
				return
			end
			wrapper:Disable()
			be:Fire()
			task.wait()
			local stayedOff = hits == 1
			wrapper:Enable()
			be:Fire()
			task.wait()
			caps.toggle = stayedOff and hits == 2
			local suc, value = pcall(function()
				return debug.info(ctx.bedwars.Store.flush, 's')
			end)
			caps.source = suc and type(value) == 'string' and value:lower():find('rodux', 1, true) ~= nil
			real:Disconnect()
			task.wait()
			caps.connected = wrapper.Connected == false
		end)
		if real.Connected then
			real:Disconnect()
		end
		be:Destroy()
		if not ok then
			caps.toggle, caps.connected, caps.source = false, false, false
		end
	end

	local function rateLimitNative(connection, seconds)
		if not caps.connected then
			return
		end
		local record = trackConnection(connection)
		if not record then
			return
		end
		setConnectionActive(record, false)
		schedule(seconds, function(dt)
			if connection.Connected == false then
				return false
			end
			connection.Function(dt)
		end, function()
			setConnectionActive(record, true)
		end)
	end

	local idleGates = {
		{ 'Stepped', 'dodo-bird-sitting-controller', 'dodo-bird-mount', 'dodo-bird-mount' },
		{ 'Heartbeat', 'dodo-bird-animation-controller', 'dodo-bird', 'dodo-bird' },
		{ 'Heartbeat', 'bee-wander-controller', 'bee', 'bee' },
		{ 'Heartbeat', 'launch-pad-controller', 'SearchRadius', 'launch-pad' },
		{ 'RenderStepped', 'ballista-controller', 'ballista', 'Ballista' },
		{ 'Heartbeat', 'ballista-controller', 'ballistaDriverMap', 'Ballista' },
	}

	local function installIdleGates()
		for _, spec in idleGates do
			local signalName, source, constant, tag = unpack(spec)
			local matches = findConnections(runService[signalName], source, constant)
			if #matches == 0 then
				continue
			end
			local records = {}
			for _, c in matches do
				local record = trackConnection(c)
				if record then
					table.insert(records, record)
				end
			end
			local revision = 0
			local function sync()
				local present = #collectionService:GetTagged(tag) > 0
				for _, record in records do
					setConnectionActive(record, present)
				end
			end
			connect(collectionService:GetInstanceAddedSignal(tag), function()
				revision += 1
				sync()
			end)
			connect(collectionService:GetInstanceRemovedSignal(tag), function()
				revision += 1
				local current = revision
				task.delay(0.1, function()
					if running and current == revision then
						sync()
					end
				end)
			end)
			sync()
		end
	end

	local modeSpecs = {
		{ 'Heartbeat', 'gun-game-controller', 'rayMap', 'gun' },
		{ 'Heartbeat', 'flag-capture-controller', 'rayMap', 'flag' },
		{ 'Heartbeat', 'turret-camera-controller', 'selectedTurret', 'turret' },
		{ 'RenderStepped', 'turret-camera-controller', 'selectedTurret', 'turret' },
	}

	local function installModeGates(rodux)
		local gates = {}
		for _, spec in modeSpecs do
			local signalName, source, constant, mode = unpack(spec)
			for _, c in findConnections(runService[signalName], source, constant) do
				local record = trackConnection(c)
				if record then
					table.insert(gates, { record = record, mode = mode })
				end
			end
		end
		if #gates == 0 then
			return
		end
		local function sync(state)
			state = state or getState()
			if not state then
				return
			end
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
			local ok, handle = pcall(rodux.changed.connect, rodux.changed, function(newState)
				sync(newState)
			end)
			if ok and type(handle) == 'table' and type(handle.disconnect) == 'function' then
				collect(function()
					pcall(handle.disconnect)
				end)
			end
		end
		schedule(0.5, function()
			sync()
		end)
	end

	local function installTrainingRoom()
		if not caps.toggle then
			return
		end
		local seen = setmetatable({}, { __mode = 'k' })
		local function trainingActive()
			local state = getState()
			local queue = tostring(state and (state.Game or {}).queueType or ''):lower()
			return queue:find('training', 1, true) ~= nil or #collectionService:GetTagged('trainingRoomDummy') > 0
		end
		local function scan()
			if not trainingActive() then
				return
			end
			for _, connection in findConnections(runService.Heartbeat, 'training-room-') do
				local fn = connection.Function
				if seen[fn] then
					continue
				end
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
									if type(connection.Disconnect) == 'function' then
										pcall(connection.Disconnect, connection)
									end
									return 'retire'
								end
								if not root or not root.Parent then
									root = dummy:FindFirstChild('HumanoidRootPart')
									if not root then
										return
									end
								end
								local nextTrack = root.AssemblyLinearVelocity.Magnitude > 1 and animTracks.walk or animTracks.idle
								if nextTrack ~= active then
									if active then
										pcall(active.Stop, active)
									end
									if nextTrack then
										pcall(nextTrack.Play, nextTrack)
									end
									active = nextTrack
								end
							end, function()
								setConnectionActive(record, true)
							end)
						end
					end
				elseif origin:find('training-room-hud-side', 1, true) or origin:find('training-room-entity-dps-billboard', 1, true) then
					seen[fn] = true
					rateLimitNative(connection, 0.1)
				end
			end
		end
		scan()
		schedule(4, function()
			scan()
		end)
		connect(collectionService:GetInstanceAddedSignal('trainingRoomDummy'), function()
			task.delay(0.4, function()
				if running then
					scan()
				end
			end)
		end)
	end

	local supplementary = {
		{ source = 'afk-controller', period = 0.25 },
		{ source = 'ice-queen-bar-controller', period = 0.5 },
		{ source = 'player-vacuum-controller', period = 0.25, field = 'activeVacuumingEffects' },
		{ source = 'world.world-controller', period = 0.1, constant = 'getWorldFromPosition' },
		{ source = 'ability-controller', field = 'enabledAbilities', constant = 'isAbilityBlocked', gate = true, poll = 0.05 },
		{ source = 'mount-controller', period = 0.5, field = 'activeMounts' },
		{ source = 'owl-visual-controller', field = 'userOwlMap', gate = true },
		{ source = 'stopwatch-controller', field = 'stopwatchAbilities', gate = true },
		{ source = 'life-steal-controller', field = 'hitTimeMap', gate = true },
		{ source = 'mage-nature-controller', field = 'hitTimeMap', gate = true },
		{ source = 'cloud-enchant-controller', field = 'cloudMap', gate = true },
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
		if not caps.toggle or not caps.source then
			return
		end
		local seen = setmetatable({}, { __mode = 'k' })
		local function scan()
			for _, connection in connectionList(runService.Heartbeat) do
				local fn = connection.Function
				if type(fn) ~= 'function' or seen[fn] then
					continue
				end
				local source = functionSource(fn)
				if source:find('training-room', 1, true) then
					continue
				end
				for _, spec in supplementary do
					if not source:find(spec.source, 1, true) then
						continue
					end
					if type(connection.Disable) ~= 'function' or type(connection.Enable) ~= 'function' then
						break
					end
					if not spec.gate and not caps.connected then
						break
					end
					if spec.constant and not constantsContain(fn, spec.constant) then
						continue
					end
					local owner = spec.field and findOwner(fn, spec.field)
					if spec.field and not owner then
						continue
					end
					local function hasWork()
						return not owner or tableWithEntries(rawget(owner, spec.field))
					end
					local record = trackConnection(connection)
					if record then
						seen[fn] = true
						if spec.gate then
							setConnectionActive(record, hasWork())
							schedule(spec.poll or 0.1, function()
								if connection.Connected == false then
									return false
								end
								setConnectionActive(record, hasWork())
							end, function()
								setConnectionActive(record, true)
							end)
						else
							setConnectionActive(record, false)
							schedule(spec.period, function(dt)
								if connection.Connected == false then
									return false
								end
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
		schedule(8, function()
			scan()
		end)
	end

	local function equivalent(a, b, maxDepth)
		if a == b then
			return true
		end
		if maxDepth < 1 or type(a) ~= 'table' or type(b) ~= 'table' then
			return false
		end
		for key, value in a do
			if not equivalent(value, b[key], maxDepth - 1) then
				return false
			end
		end
		for key in b do
			if a[key] == nil then
				return false
			end
		end
		return true
	end

	local function installStoreGuard(rodux)
		if not STORE_GUARD or type(rodux) ~= 'table' then
			return
		end
		local baseReducer = rawget(rodux, '_reducer')
		local baseFlush = rodux.flush
		if type(baseReducer) ~= 'function' or type(baseFlush) ~= 'function' then
			return
		end
		local ownFlush = rawget(rodux, 'flush')

		local function reducer(previous, action)
			local nextState = baseReducer(previous, action)
			if nextState ~= previous and (type(action) ~= 'table' or action.type ~= 'SetDraft') and equivalent(nextState, previous, 6) then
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
			if rawget(rodux, '_reducer') == reducer then
				rodux._reducer = baseReducer
			end
			if rawget(rodux, 'flush') == flush then
				rodux.flush = ownFlush
			end
		end)
	end

	local function installHandSkip(rodux)
		if type(rodux) ~= 'table' or type(islclosure) ~= 'function' then
			return
		end
		if not caps.source or not debug or type(debug.getupvalue) ~= 'function' then
			return
		end
		local changed = rodux.changed
		if type(changed) ~= 'table' or type(changed._listeners) ~= 'table' or type(changed.fire) ~= 'function' then
			return
		end
		local ownFire = rawget(changed, 'fire')
		local owners = setmetatable({}, { __mode = 'k' })
		local lastNew
		local lastOld
		local lastSame
		local lastTool

		local function getHand(state)
			local inventory = type(state) == 'table' and state.Inventory or nil
			local observed = type(inventory) == 'table' and inventory.observedInventory or nil
			local inner = type(observed) == 'table' and observed.inventory or nil
			return type(inner) == 'table' and inner.hand or nil
		end

		local function resolveOwner(listener)
			local known = owners[listener]
			if known ~= nil then
				return known
			end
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
			if not lastSame then
				return false
			end
			local owner = resolveOwner(listener)
			if not owner then
				return false
			end
			if not owner.enabled then
				return true
			end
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

		changed.fire = fire
		collect(function()
			lastNew, lastOld = nil, nil
			if rawget(changed, 'fire') == fire then
				changed.fire = ownFire
			end
		end)
	end

	local function restoreAll()
		running = false
		if heartbeatConnection then
			heartbeatConnection:Disconnect()
			heartbeatConnection = nil
		end
		for _, job in jobs do
			job.active = false
		end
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
			if not ok then
				logOnce('cleanup', err)
			end
		end
		table.clear(cleanup)
	end

	local function start()
		running = true
		heartbeatConnection = runService.Heartbeat:Connect(tickJobs)
		local okStore, rodux = pcall(function()
			return ctx.bedwars.Store
		end)
		if not okStore then
			rodux = nil
		end
		local steps = {
			{
				'store guard',
				function()
					installStoreGuard(rodux)
				end,
			},
			{ 'idle gates', installIdleGates },
			{
				'mode gates',
				function()
					installModeGates(rodux)
				end,
			},
			{ 'training room', installTrainingRoom },
			{ 'supplementary', installSupplementary },
			{
				'hand skip',
				function()
					installHandSkip(rodux)
				end,
			},
		}
		for _, step in steps do
			local ok, err = pcall(step[2])
			if not ok then
				logOnce(step[1], err)
				restoreAll()
				note('stopped and restored after ' .. step[1] .. ' failed')
				return
			end
		end
		note('running')
	end

	local previous = shared.Aerov4AutomaticOptimizer
	if type(previous) == 'table' and type(previous.Stop) == 'function' then
		pcall(previous.Stop)
	end
	local handle = {
		Stop = function()
			alive = false
			restoreAll()
		end,
	}
	shared.Aerov4AutomaticOptimizer = handle
	vape:Clean(function()
		handle.Stop()
		if shared.Aerov4AutomaticOptimizer == handle then
			shared.Aerov4AutomaticOptimizer = nil
		end
	end)

	task.spawn(function()
		local core = ctx.core
		if core and core.args and core.args.SafeMode == true then
			note('not started because safe mode is on')
			return
		end
		local ok, err = pcall(probe)
		if not ok then
			logOnce('probe', err)
		end
		note(
			string.format(
				'connection toggle %s, source info %s, disconnect check %s',
				tostring(caps.toggle),
				tostring(caps.source),
				tostring(caps.connected)
			)
		)
		if not alive then
			return
		end
		start()
	end)
end)
