local ctx = ...
local vape = ctx.vape
if not setfpscap then
	return
end
local FPSUncap
local oldCap = 60

FPSUncap = vape.Categories.Utility:CreateModule({
	Name = 'FPSUncap',
	Function = function(callback)
		if callback then
			if getfpscap then
				local ok, cap = pcall(getfpscap)
				if ok and type(cap) == 'number' and cap > 0 and cap < 9999 then
					oldCap = cap
				end
			end
			pcall(setfpscap, 9999)
		else
			pcall(setfpscap, oldCap)
		end
	end,
	Tooltip = 'removes the fps cap, turning it off puts it back',
})
