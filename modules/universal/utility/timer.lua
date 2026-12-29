local ctx = ...
local runService = ctx.runService
local vape = ctx.vape
local Timer
local Value

Timer = vape.Categories.Blatant:CreateModule({
	Name = 'Timer',
	Function = function(callback)
		if callback then
			if setfflag then
				pcall(setfflag, 'SimEnableStepPhysics', 'True')
				pcall(setfflag, 'SimEnableStepPhysicsSelective', 'True')
			end
			Timer:Clean(runService.RenderStepped:Connect(function(dt)
				if Value.Value <= 1 or not ctx.entitylib.isAlive then
					return
				end
				local root = ctx.entitylib.character and ctx.entitylib.character.RootPart
				if not root then
					return
				end
				runService:Pause()
				local ok, err = pcall(workspace.StepPhysics, workspace, dt * (Value.Value - 1), { root })
				runService:Run()
				if not ok then
					ctx.core.diagnostics:report('Loop', 'Timer', err, 'step physics')
				end
			end))
		end
	end,
	Tooltip = 'Change the game speed.',
})
Value = Timer:CreateSlider({
	Name = 'Value',
	Min = 1,
	Max = 3,
	Decimal = 10,
})
