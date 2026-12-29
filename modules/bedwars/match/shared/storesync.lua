local ctx = ...
local fireInventoryChanged = ctx.fireInventoryChanged
local getSword = ctx.getSword
local getTool = ctx.getTool
local playersService = ctx.playersService
local store = ctx.store
local vape = ctx.vape
local vapeEvents = ctx.vapeEvents

local toolTypes = { 'stone', 'wood', 'wool' }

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
	if new.Inventory == old.Inventory then
		return
	end

	local newinv = new.Inventory and new.Inventory.observedInventory or { inventory = {} }
	local oldinv = old.Inventory and old.Inventory.observedInventory or { inventory = {} }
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
		local currentHand = newinv.inventory.hand
		local toolType = ''
		if currentHand then
			local handData = ctx.bedwars.ItemMeta[currentHand.itemType]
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
			toolType = toolType,
		}
	end
end

local function safeUpdateStore(new, old)
	local ok, err = pcall(updateStore, new, old)
	if not ok then
		ctx.core.diagnostics:report('runtime', 'store', err, 'store update')
	end
end

local storeChanged = ctx.bedwars.Store.changed:connect(safeUpdateStore)

safeUpdateStore(ctx.bedwars.Store:getState(), {})

for _, event in { 'MatchEndEvent', 'BedwarsBedBreak', 'BalloonPopped', 'AngelProgress', 'GrapplingHookFunctions' } do
	ctx.bedwars.Client
		:WaitFor(event)
		:andThen(function(connection)
			vape:Clean(connection:Connect(function(...)
				vapeEvents[event]:Fire(...)
			end))
		end)
		:catch(function(err)
			ctx.core.diagnostics:report('Startup', 'bedwars.' .. event, err, 'event wait')
		end)
end

local function connectZap(label, connect)
	local ok, err = pcall(connect)
	if not ok then
		ctx.core.diagnostics:report('Startup', 'bedwars.' .. label, err, 'zap connection')
	end
end

connectZap('EntityDamageEventZap', function()
	vape:Clean(ctx.bedwars.ZapNetworking.EntityDamageEventZap.On(function(...)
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
			disableDamageHighlight = args[13],
		})
	end))
end)

pcall(function()
	local deathZap = ctx.bedwars.ZapNetworking and ctx.bedwars.ZapNetworking.EntityDeathEventZap
	if deathZap and deathZap.On then
		vape:Clean(deathZap.On(function(data)
			if type(data) == 'table' then
				vapeEvents.EntityDeathEvent:Fire(data)
			else
				local args = table.pack(data, select(2, data))
				vapeEvents.EntityDeathEvent:Fire({ entityInstance = args[1], fromEntity = args[2], finalKill = args[3] })
			end
		end))
	end
end)

vape:Clean(playersService.PlayerRemoving:Connect(function(plr)
	store.inventories[plr] = nil
end))

for _, event in { 'PlaceBlockEvent', 'BreakBlockEvent' } do
	connectZap(event .. 'Zap', function()
		vape:Clean(ctx.bedwars.ZapNetworking[event .. 'Zap'].On(function(...)
			vapeEvents[event]:Fire({ blockRef = { blockPosition = (...) }, player = select(5, ...) })
		end))
	end)
end

ctx.storeChanged = storeChanged
