local ctx = ...
local Client = ctx.Client
local OldGet = ctx.OldGet
local entitylib = ctx.entitylib
local store = ctx.store
local storeChanged = ctx.storeChanged
local vape = ctx.vape
local vapeEvents = ctx.vapeEvents

vape:Clean(function()
	Client.Get = OldGet
	pcall(function()
		storeChanged:disconnect()
	end)
	pcall(function()
		store.blockPlacer:disable()
	end)
	for _, v in vapeEvents do
		v:Destroy()
	end
	table.clear(vapeEvents)
	pcall(entitylib.stop)
	if store.blockPlacer then
		table.clear(store.blockPlacer)
	end
	table.clear(ctx.bedwars)
	table.clear(store)
	table.clear(ctx.remotes)
end)
