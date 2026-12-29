local ctx = ...
local vape = ctx.vape
local PromptTime
local Duration
local current = 1
local prompts = setmetatable({}, { __mode = 'k' })

local function setPrompt(prompt)
	prompts[prompt] = true
	prompt.HoldDuration = current
end

PromptTime = vape.Categories.Utility:CreateModule({
	Name = 'PromptTime',
	Function = function(callback)
		if callback then
			PromptTime:Clean(workspace.DescendantAdded:Connect(function(obj)
				if obj:IsA('ProximityPrompt') then
					setPrompt(obj)
				end
			end))
			ctx.scanDescendants(workspace, function(obj)
				if obj:IsA('ProximityPrompt') then
					setPrompt(obj)
				end
			end, PromptTime)
		else
			table.clear(prompts)
		end
	end,
	Tooltip = 'changes how long you hold proximity prompts',
})

Duration = PromptTime:CreateSlider({
	Name = 'Duration',
	Min = 0,
	Max = 10,
	Default = 1,
	Decimal = 100,
	Suffix = 's',
	Function = function(val)
		current = val
		if PromptTime.Enabled then
			for prompt in prompts do
				if prompt.Parent then
					prompt.HoldDuration = val
				else
					prompts[prompt] = nil
				end
			end
		end
	end,
})
