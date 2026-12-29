local ctx = ...
local lplr = ctx.lplr
local store = ctx.store
local vape = ctx.vape
local vapeEvents = ctx.vapeEvents
local AutoPlay
local Random

local function isEveryoneDead()
	return #ctx.bedwars.Store:getState().Party.members <= 0
end

local function joinQueue()
	if
		not ctx.bedwars.Store:getState().Game.customMatch
		and ctx.bedwars.Store:getState().Party.leader.userId == lplr.UserId
		and ctx.bedwars.Store:getState().Party.queueState == 0
	then
		if Random.Enabled then
			local listofmodes = {}
			for i, v in ctx.bedwars.QueueMeta do
				if not v.disabled and not v.voiceChatOnly and not v.rankCategory then
					table.insert(listofmodes, i)
				end
			end
			ctx.bedwars.QueueController:joinQueue(listofmodes[math.random(1, #listofmodes)])
		else
			ctx.bedwars.QueueController:joinQueue(store.queueType)
		end
	end
end

AutoPlay = vape.Categories.Utility:CreateModule({
	Name = 'AutoPlay',
	Function = function(callback)
		if callback then
			AutoPlay:Clean(vapeEvents.EntityDeathEvent.Event:Connect(function(deathTable)
				if deathTable.finalKill and deathTable.entityInstance == lplr.Character and isEveryoneDead() and store.matchState ~= 2 then
					joinQueue()
				end
			end))
			AutoPlay:Clean(vapeEvents.MatchEndEvent.Event:Connect(function()
				task.wait(1)
				joinQueue()
			end))
		end
	end,
	Tooltip = 'auto queues after the match ends.',
})
Random = AutoPlay:CreateToggle({
	Name = 'Random',
})
