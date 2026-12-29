local ctx = ...
local lplr = ctx.lplr
local notif = ctx.notif
local vape = ctx.vape
local connections = {}
local AntiAFK

AntiAFK = vape.Categories.World:CreateModule({
	Name = 'AntiAFK',
	Function = function(callback)
		if callback then
			if not getconnections then
				notif('AntiAFK', 'your executor does not support getconnections', 6, 'alert')
				task.defer(function()
					if AntiAFK.Enabled then
						AntiAFK:Toggle()
					end
				end)
				return
			end
			for _, v in getconnections(lplr.Idled) do
				table.insert(connections, v)
				v:Disable()
			end
		else
			for _, v in connections do
				v:Enable()
			end
			table.clear(connections)
		end
	end,
	Tooltip = 'Lets you stay ingame without getting kicked',
})
