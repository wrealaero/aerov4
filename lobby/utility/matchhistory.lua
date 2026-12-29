local ctx = ...
local lplr = ctx.lplr
local vape = ctx.vape
local ViewMatchHistory

ViewMatchHistory = vape.Categories.Utility:CreateModule({
	Name = 'MatchHistory',
	Function = function(callback)
		if callback then
			ViewMatchHistory:Toggle(false)
			local d = nil
			ctx.bedwars.MatchHistoryController:requestMatchHistory(lplr.Name):andThen(function(Data)
				if Data then
					ctx.bedwars.AppController:openApp({ app = ctx.bedwars.MatchHistoryApp, appId = 'MatchHistoryApp' }, Data)
				end
			end)
		else
			return
		end
	end,
})
