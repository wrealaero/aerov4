local ctx = ...
local cloneref = ctx.cloneref
local notif = ctx.notif
local vape = ctx.vape
local PromptButtonHoldBegan = nil
local ProximityPromptService = cloneref(game:GetService('ProximityPromptService'))

local InstantPP
InstantPP = vape.Categories.Utility:CreateModule({
	Name = 'InstantPP',
	Function = function(callback)
		if callback then
			if fireproximityprompt then
				PromptButtonHoldBegan = ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
					fireproximityprompt(prompt)
				end)
			else
				notif('InstantPP', 'your executor does not support fireproximityprompt', 6, 'alert')
				task.defer(function()
					if InstantPP.Enabled then
						InstantPP:Toggle()
					end
				end)
			end
		else
			if PromptButtonHoldBegan ~= nil then
				PromptButtonHoldBegan:Disconnect()
				PromptButtonHoldBegan = nil
			end
		end
	end,
	Tooltip = 'Instantly activates proximity prompts.',
})
