local ctx = ...
local lplr = ctx.lplr
local replicatedStorage = ctx.replicatedStorage
local runService = ctx.runService
local tweenService = ctx.tweenService
local vape = ctx.vape
local NightmareEmote
local effect
local anim
local trackConnection

local function stopEmote()
	if trackConnection then
		trackConnection:Disconnect()
		trackConnection = nil
	end
	if anim then
		anim:Stop()
		anim = nil
	end
	if effect then
		effect:Destroy()
		effect = nil
	end
end

NightmareEmote = vape.Categories.World:CreateModule({
	Name = 'NightmareEmote',
	Function = function(callback)
		if not callback then
			stopEmote()
			return
		end

		local character = lplr.Character
		local humanoid = character and (character:FindFirstChildOfClass('Humanoid') or character:WaitForChild('Humanoid', 5))
		local rootPart = character and (character.PrimaryPart or character:FindFirstChild('HumanoidRootPart'))
		if not (humanoid and rootPart) then
			NightmareEmote:Toggle()
			return
		end

		local queryUtil
		if shared.CheatEngineMode then
			queryUtil = { setQueryIgnored = function() end }
		else
			queryUtil = require(replicatedStorage['rbxts_include']['node_modules']['@easy-games']['game-core'].out).GameQueryUtil
		end

		local template = replicatedStorage
		for _, childName in { 'Assets', 'Effects', 'NightmareEmote' } do
			template = template and template:WaitForChild(childName, 5)
		end
		if not template then
			NightmareEmote:Toggle()
			return
		end
		effect = template:Clone()
		effect.Parent = workspace
		local model = effect

		for _, part in model:GetDescendants() do
			if part:IsA('BasePart') then
				queryUtil:setQueryIgnored(part, true)
				part.CanCollide = false
				part.Anchored = true
			end
		end

		local outer = model:FindFirstChild('Outer')
		if outer then
			tweenService
				:Create(outer, TweenInfo.new(1.5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), {
					Orientation = outer.Orientation + Vector3.new(0, 360, 0),
				})
				:Play()
		end

		local middle = model:FindFirstChild('Middle')
		if middle then
			tweenService
				:Create(middle, TweenInfo.new(12.5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), {
					Orientation = middle.Orientation + Vector3.new(0, -360, 0),
				})
				:Play()
		end

		local animation = Instance.new('Animation')
		animation.AnimationId = 'rbxassetid://9191822700'
		anim = humanoid:LoadAnimation(animation)
		anim:Play()

		local lastPosition = rootPart.Position
		local lastCheck = 0
		trackConnection = runService.RenderStepped:Connect(function()
			local now = tick()
			if now - lastCheck > 0.5 then
				lastCheck = now
				if not character.Parent or not rootPart.Parent or humanoid.Health <= 0 then
					NightmareEmote:Toggle()
					return
				end
			end

			local position = rootPart.Position
			if (position - lastPosition).Magnitude > 0.1 then
				NightmareEmote:Toggle()
				return
			end
			lastPosition = position

			model:SetPrimaryPartCFrame(rootPart.CFrame * CFrame.new(0, -3, 0))
		end)
		NightmareEmote:Clean(trackConnection)
	end,
	Tooltip = 'plays the nightmare emote, moving cancels it',
})
