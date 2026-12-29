local ctx = ...
local lplr = ctx.lplr
local notif = ctx.notif
local vape = ctx.vape
local AutoGamble
local SpawnRemote = ctx.bedwars.Client:GetNamespace('RewardCrate'):Get('SpawnRewardCrate')
local OpenRemote = ctx.bedwars.Client:GetNamespace('RewardCrate'):Get('OpenRewardCrate')
local crateTypes = { 'level_up_crate', 'diamond_lucky_crate', 'afk_crate', 'murder_crate', 'kitskin_crate' }
local loopId = 0

local function getNextCrateId(skip)
	local active = ctx.bedwars.CrateAltarController and ctx.bedwars.CrateAltarController.activeCrates
	if type(active) ~= 'table' then
		return nil
	end
	for _, crateList in pairs(active) do
		if type(crateList) == 'table' then
			for _, crate in pairs(crateList) do
				if type(crate) == 'table' then
					local id = crate.attributes and crate.attributes.crateId
					if not id and crate.instance then
						local ok, a = pcall(function()
							return crate.instance:GetAttribute('crateId')
						end)
						if ok then
							id = a
						end
					end
					if id and not (skip and skip[id]) then
						return id
					end
				end
			end
		end
	end
	return nil
end

AutoGamble = vape.Categories.Minigames:CreateModule({
	Name = 'AutoGamble',
	Function = function(callback)
		loopId += 1
		if callback then
			pcall(function()
				AutoGamble:Clean(ctx.bedwars.Client:GetNamespace('RewardCrate'):Get('CrateOpened'):Connect(function(data)
					if data.openingPlayer == lplr then
						local tab = ctx.bedwars.CrateItemMeta and ctx.bedwars.CrateItemMeta[data.reward.itemType]
							or { displayName = data.reward.itemType or 'unknown' }
						notif('AutoGamble', 'Won ' .. tab.displayName, 5)
					end
				end))
			end)

			local myId = loopId
			task.spawn(function()
				local function alive()
					return AutoGamble.Enabled and myId == loopId
				end
				local opened = {}
				local spawnAltar = 1
				local knownType = nil
				local function step()
					local crateId = getNextCrateId(opened)
					if crateId then
						opened[crateId] = true
						OpenRemote:SendToServer({ crateId = crateId })
						task.wait(1)
					else
						local list = knownType and { knownType } or crateTypes
						local spawned = false
						for _, ct in ipairs(list) do
							if not alive() then
								break
							end
							SpawnRemote:SendToServer({ altarId = spawnAltar, crateType = ct, useAltarUpgrade = false })
							for _ = 1, 12 do
								if not alive() then
									break
								end
								if getNextCrateId(opened) then
									knownType = ct
									spawned = true
									break
								end
								task.wait(0.2)
							end
							if spawned then
								break
							end
						end
						spawnAltar = spawnAltar == 1 and 0 or 1
						if not spawned then
							knownType = nil
							task.wait(0.5)
						end
					end
				end
				repeat
					local ok, err = pcall(step)
					if not ok then
						ctx.core.diagnostics:report('module', 'AutoGamble', tostring(err))
						task.wait(1)
					end
				until not alive()
			end)
		end
	end,
	Tooltip = 'auto opens whatever crate u own on whatever altar is open',
})
