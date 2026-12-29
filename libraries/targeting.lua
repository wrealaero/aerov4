local vape = shared.vape
local targeting = {}

function targeting.isFriend(plr, recolor)
	if vape.Categories.Friends.Options['Use friends'].Enabled then
		local friend = table.find(vape.Categories.Friends.ListEnabled, plr.Name) and true
		if recolor then
			friend = friend and vape.Categories.Friends.Options['Recolor visuals'].Enabled
		end
		return friend
	end
	return nil
end

function targeting.isTarget(plr)
	return table.find(vape.Categories.Targets.ListEnabled, plr.Name) and true
end

return targeting
