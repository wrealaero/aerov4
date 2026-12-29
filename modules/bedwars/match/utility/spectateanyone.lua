local ctx = ...
local notif = ctx.notif
local vape = ctx.vape
local SpectateAnyone
local controller
local original
local prior

local function widened(self, ...)
	local mode = self.mode
	if mode == 1 then
		self.mode = 0
	end
	local ok, res = pcall(original, self, ...)
	self.mode = mode
	if not ok then
		error(res, 0)
	end
	return res
end

SpectateAnyone = vape.Categories.Utility:CreateModule({
	Name = 'SpectateAnyone',
	Function = function(callback)
		if callback then
			controller = ctx.bedwars.SpectateController
			if not (controller and controller.getSpectateTargets) then
				notif('SpectateAnyone', 'couldnt find the spectate controller gng', 5, 'alert')
				SpectateAnyone:Toggle()
				return
			end
			prior = rawget(controller, 'getSpectateTargets')
			original = controller.getSpectateTargets
			controller.getSpectateTargets = widened
			SpectateAnyone:Clean(function()
				if controller.getSpectateTargets == widened then
					controller.getSpectateTargets = prior
				end
			end)
		end
	end,
	Tooltip = 'the normal spectator can switch to any player, not just ur team',
})
