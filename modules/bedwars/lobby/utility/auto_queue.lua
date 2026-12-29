local ctx = ...
local lplr = ctx.lplr
local replicatedStorage = ctx.replicatedStorage
local vape = ctx.vape
local AutoQueue
local QueueType
local Leave
local queueIds = {}
local queueList = {}
local loopId = 0

local function lobbyEvent(name)
	return replicatedStorage['events-@easy-games/lobby:shared/event/lobby-events@getEvents.Events'][name]
end

AutoQueue = vape.Categories.Utility:CreateModule({
	Name = 'Auto Queue',
	Function = function(callback)
		loopId += 1
		if not callback then
			lobbyEvent('leaveQueue'):FireServer()
			return
		end

		local myId = loopId
		local function step()
			local party = ctx.bedwars.Store:getState().Party
			if party.leader.userId == lplr.UserId then
				local wanted = queueIds[QueueType.Value]
				if party.queueState == 2 and party.queueData and party.queueData.queueType ~= wanted then
					lobbyEvent('leaveQueue'):FireServer()
					task.wait(1)
				elseif party.queueState < 2 then
					lobbyEvent('joinQueue'):FireServer({ queueType = wanted })
					task.wait(1)
				end
			elseif Leave.Enabled then
				lobbyEvent('leaveParty'):FireServer()
				task.wait(1)
			end
		end
		task.spawn(function()
			repeat
				local ok, err = pcall(step)
				if not ok then
					ctx.core.diagnostics:report('module', 'autoqueue', tostring(err))
					task.wait(1)
				end
				task.wait(0.1)
			until not AutoQueue.Enabled or myId ~= loopId
		end)
	end,
	Tooltip = 'queues for the mode u pick and swaps queue if u change it',
})

for queueType, meta in ctx.bedwars.QueueMeta or {} do
	if not meta.disabled then
		queueIds[meta.title] = queueType
		table.insert(queueList, meta.title)
	end
end
table.sort(queueList)

QueueType = AutoQueue:CreateDropdown({
	Name = 'Queue Type',
	List = queueList,
	Default = 'Duels (2v2)',
})
Leave = AutoQueue:CreateToggle({
	Name = 'Leave Party',
	Default = true,
})
