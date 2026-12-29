local ctx = ...
local formatNumber = ctx.formatNumber
local replicatedStorage = ctx.replicatedStorage
local tryRequire = ctx.tryRequire

local rankList = {}

local rankByName = {}

do
	pcall(function()
		local meta = require(replicatedStorage.TS.rank['rank-meta']).RankMeta
		for i = 0, 24 do
			local m = meta[i]
			if m and m.name then
				local pretty = m.name:sub(1, 1) .. m.name:sub(2):lower()
				rankList[#rankList + 1] = pretty
				rankByName[pretty] = {
					name = pretty,
					shown = m.name,
					image = m.image,
					color = m.color,
					noLimit = m.noRPLimit == true,
				}
			end
		end
	end)
	if #rankList == 0 then
		rankList[1] = 'Nightmare'
		rankByName.Nightmare = { name = 'Nightmare', shown = 'NIGHTMARE', color = Color3.fromRGB(87, 0, 173), noLimit = true }
	end
end

local placement = { count = 0, saved = nil }

local function placementOff(on)
	local util = tryRequire(function()
		return require(replicatedStorage.TS.rank['rank-util']).RankUtil
	end)
	if not util then
		return
	end
	if on then
		placement.count += 1
		if placement.count == 1 then
			placement.saved = util.NUM_PROVISIONAL_MATCHES
			pcall(function()
				util.NUM_PROVISIONAL_MATCHES = 0
			end)
		end
	else
		placement.count = math.max(0, placement.count - 1)
		if placement.count == 0 and placement.saved ~= nil then
			local saved = placement.saved
			placement.saved = nil
			pcall(function()
				util.NUM_PROVISIONAL_MATCHES = saved
			end)
		end
	end
end

local function leaderboardText(real, value)
	value = math.floor(value)
	local shown = value > 0 and formatNumber(value) or 'Not on leaderboard'
	local out, count = real:gsub('(<font color="[^"]*">)[^<]*(</font>)', '%1' .. shown .. '%2', 1)
	if count == 0 then
		out = 'Leaderboard Rank: ' .. shown
	end
	return out
end

local function rankProps(key, entry, rp)
	if key == 'image' then
		return entry.image and { Image = entry.image } or nil
	elseif key == 'name' then
		return { Text = entry.shown }
	elseif key == 'rp' then
		if entry.noLimit then
			return { Visible = true, Text = '<b><font color="#ffffff">' .. rp .. ' RP</font></b>' }
		end
		return { Visible = true, Text = '<b><font color="#ffffff">' .. rp .. ' RP</font></b> / 100' }
	elseif key == 'holder' then
		return { Visible = not entry.noLimit }
	elseif key == 'bar' then
		return { Size = UDim2.new(math.clamp(rp / 100, 0, 1), 0, 1, 0), BackgroundColor3 = entry.color }
	end
	return nil
end

local spoofWatch = {
	image = { 'Image' },
	name = { 'Text' },
	lb = { 'Text' },
	rp = { 'Text', 'Visible' },
	holder = { 'Visible' },
	bar = { 'Size', 'BackgroundColor3' },
	level = { 'Text' },
	wins = { 'Text' },
	beds = { 'Text' },
	kills = { 'Text' },
}

local function newHooks(compute)
	local hooked = setmetatable({}, { __mode = 'k' })
	local api = {}

	local function apply(obj)
		local data = hooked[obj]
		if not data or not obj.Parent then
			return
		end
		local props = compute(data.key, data.real)
		for prop, real in data.real do
			local want = props and props[prop]
			if want == nil then
				want = real
			end
			data.mine[prop] = want
			if obj[prop] ~= want then
				pcall(function()
					obj[prop] = want
				end)
			end
		end
	end

	function api.add(obj, key)
		if hooked[obj] or not spoofWatch[key] then
			return
		end
		local data = { key = key, real = {}, mine = {}, conns = {} }
		hooked[obj] = data
		for _, prop in spoofWatch[key] do
			data.real[prop] = obj[prop]
			table.insert(
				data.conns,
				obj:GetPropertyChangedSignal(prop):Connect(function()
					local current = obj[prop]
					if current == data.mine[prop] then
						return
					end
					data.real[prop] = current
					apply(obj)
				end)
			)
		end
		apply(obj)
	end

	function api.refresh()
		for obj in hooked do
			apply(obj)
		end
	end

	function api.clear()
		for obj, data in hooked do
			for _, conn in data.conns do
				conn:Disconnect()
			end
			hooked[obj] = nil
			if obj.Parent then
				for prop, real in data.real do
					pcall(function()
						obj[prop] = real
					end)
				end
			end
		end
	end

	return api
end

ctx.leaderboardText = leaderboardText
ctx.newHooks = newHooks
ctx.placementOff = placementOff
ctx.rankByName = rankByName
ctx.rankList = rankList
ctx.rankProps = rankProps
