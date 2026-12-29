local ctx = ...
local cloneref = ctx.cloneref
local lplr = ctx.lplr
local store = ctx.store
local vape = ctx.vape

store.ping = store.ping or { total = 0.1, raw = 0.1 }

local statsService = cloneref(game:GetService('Stats'))

local function readPing()
	local ok, ping = pcall(lplr.GetNetworkPing, lplr)
	if ok and type(ping) == 'number' and ping >= 0 then
		return ping
	end
	local ok2, dataPing = pcall(function()
		return statsService.Network.ServerStatsItem['Data Ping']:GetValue()
	end)
	if ok2 and type(dataPing) == 'number' and dataPing > 0 then
		return dataPing / 2000
	end
	return nil
end

task.spawn(function()
	repeat
		local ping = readPing()
		if ping then
			ping = math.clamp(ping, 0.005, 1)
			store.ping.raw = ping
			store.ping.total = store.ping.total * 0.7 + ping * 0.3
		end
		task.wait(0.5)
	until vape.Loaded == nil
end)
