local ctx = ...
local httpService = ctx.httpService
local lplr = ctx.lplr
local notif = ctx.notif
local playersService = ctx.playersService
local queue_on_teleport = ctx.queue_on_teleport
local teleportService = ctx.teleportService
local vape = ctx.vape

ctx.visited, ctx.attempted, ctx.tpSwitch = {}, {}, false

ctx.serverPages = {}

local function serverHop(pointer, filter)
	ctx.visited = shared.vapeserverhoplist and shared.vapeserverhoplist:split('/') or {}
	if not table.find(ctx.visited, game.JobId) then
		table.insert(ctx.visited, game.JobId)
	end
	if not pointer then
		notif('Vape', 'Searching for an available server.', 2)
	end

	local pageKey = (filter == 'Ascending' and 'ascending' or 'descending') .. '|' .. (pointer or '')
	local page = ctx.serverPages[pageKey]
	local httpdata = page and page.expires > tick() and page.body or nil
	if not httpdata then
		local suc, body = pcall(function()
			return game:HttpGet(
				'https://games.roblox.com/v1/games/'
					.. game.PlaceId
					.. '/servers/Public?sortOrder='
					.. (filter == 'Ascending' and 1 or 2)
					.. '&excludeFullGames=true&limit=100'
					.. (pointer and '&cursor=' .. pointer or '')
			)
		end)
		httpdata = suc and body or nil
	end
	local data
	if type(httpdata) == 'string' then
		local decoded, value = pcall(function()
			return httpService:JSONDecode(httpdata)
		end)
		data = decoded and type(value) == 'table' and value or nil
	end
	if data and data.data then
		for _, v in data.data do
			if
				tonumber(v.playing) < playersService.MaxPlayers
				and not table.find(ctx.visited, v.id)
				and not table.find(ctx.attempted, v.id)
			then
				ctx.serverPages[pageKey] = { body = httpdata, expires = tick() + 60 }
				table.insert(ctx.attempted, v.id)

				notif('Vape', 'Found! Teleporting.', 5)
				teleportService:TeleportToPlaceInstance(game.PlaceId, v.id)
				return
			end
		end

		if data.nextPageCursor then
			serverHop(data.nextPageCursor, filter)
		else
			notif('Vape', 'Failed to find an available server.', 5, 'warning')
		end
	else
		local first = data and type(data.errors) == 'table' and data.errors[1] or nil
		notif('Vape', 'Failed to grab servers. (' .. (first and first.message or 'no data') .. ')', 5, 'warning')
	end
end

vape:Clean(lplr.OnTeleport:Connect(function()
	if not ctx.tpSwitch then
		ctx.tpSwitch = true
		queue_on_teleport(
			"shared.vapeserverhoplist = '" .. table.concat(ctx.visited, '/') .. "'\nshared.vapeserverhopprevious = '" .. game.JobId .. "'"
		)
	end
end))

ctx.serverHop = serverHop
