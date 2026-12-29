local ctx = ...
local isnetworkowner = ctx.isnetworkowner
local lplr = ctx.lplr
local notif = ctx.notif
local runService = ctx.runService
local vape = ctx.vape
local success
local Invisible
local clone
local oldroot
local hip
local valid
local animtrack
local proper = true

local function doClone()
	if ctx.entitylib.isAlive and ctx.entitylib.character.Humanoid.Health > 0 then
		hip = ctx.entitylib.character.Humanoid.HipHeight
		oldroot = ctx.entitylib.character.HumanoidRootPart
		if not lplr.Character.Parent then
			return false
		end

		lplr.Character.Parent = game
		clone = oldroot:Clone()
		clone.Parent = lplr.Character
		oldroot.Parent = ctx.gameCamera
		clone.CFrame = oldroot.CFrame

		lplr.Character.PrimaryPart = clone
		ctx.entitylib.character.HumanoidRootPart = clone
		ctx.entitylib.character.RootPart = clone
		lplr.Character.Parent = workspace

		for _, v in lplr.Character:GetDescendants() do
			if v:IsA('Weld') or v:IsA('Motor6D') then
				if v.Part0 == oldroot then
					v.Part0 = clone
				end
				if v.Part1 == oldroot then
					v.Part1 = clone
				end
			end
		end

		return true
	end

	return false
end

local function revertClone()
	if not oldroot or not oldroot:IsDescendantOf(workspace) or not ctx.entitylib.isAlive then
		return false
	end

	lplr.Character.Parent = game
	oldroot.Parent = lplr.Character
	lplr.Character.PrimaryPart = oldroot
	ctx.entitylib.character.HumanoidRootPart = oldroot
	ctx.entitylib.character.RootPart = oldroot
	lplr.Character.Parent = workspace
	oldroot.CanCollide = true

	for _, v in lplr.Character:GetDescendants() do
		if v:IsA('Weld') or v:IsA('Motor6D') then
			if v.Part0 == clone then
				v.Part0 = oldroot
			end
			if v.Part1 == clone then
				v.Part1 = oldroot
			end
		end
	end

	local oldpos = clone.CFrame
	if clone then
		clone:Destroy()
		clone = nil
	end

	oldroot.CFrame = oldpos
	oldroot = nil
	ctx.entitylib.character.Humanoid.HipHeight = hip or 2
end

local function animationTrickery()
	if ctx.entitylib.isAlive then
		local anim = Instance.new('Animation')
		anim.AnimationId = 'http://www.roblox.com/asset/?id=18537363391'
		animtrack = ctx.entitylib.character.Humanoid.Animator:LoadAnimation(anim)
		animtrack.Priority = Enum.AnimationPriority.Action4
		animtrack:Play(0, 1, 0)
		anim:Destroy()
		animtrack.Stopped:Connect(function()
			if Invisible.Enabled then
				animationTrickery()
			end
		end)

		task.delay(0, function()
			animtrack.TimePosition = 0.77
			task.delay(1, function()
				animtrack:AdjustSpeed(math.huge)
			end)
		end)
	end
end

Invisible = vape.Categories.Blatant:CreateModule({
	Name = 'Invisible',
	Function = function(callback)
		if callback then
			if not proper then
				notif('Invisible', 'Broken state detected', 3, 'alert')
				Invisible:Toggle()
				return
			end

			success = doClone()
			if not success then
				Invisible:Toggle()
				return
			end

			animationTrickery()
			Invisible:Clean(runService.PreSimulation:Connect(function(dt)
				if ctx.entitylib.isAlive and oldroot then
					local root = ctx.entitylib.character.RootPart
					local cf = root.CFrame - Vector3.new(0, ctx.entitylib.character.Humanoid.HipHeight + (root.Size.Y / 2) - 1, 0)

					if not isnetworkowner(oldroot) then
						root.CFrame = oldroot.CFrame
						root.Velocity = oldroot.Velocity
						return
					end

					oldroot.CFrame = cf * CFrame.Angles(math.rad(180), 0, 0)
					oldroot.Velocity = root.Velocity
					oldroot.CanCollide = false
				end
			end))

			Invisible:Clean(ctx.entitylib.Events.LocalAdded:Connect(function(char)
				local animator = char.Humanoid:WaitForChild('Animator', 1)
				if animator and Invisible.Enabled then
					oldroot = nil
					Invisible:Toggle()
					Invisible:Toggle()
				end
			end))
		else
			if animtrack then
				animtrack:Stop()
				animtrack:Destroy()
			end

			if success and clone and oldroot and proper then
				proper = true
				if oldroot and clone then
					revertClone()
				end
			end
		end
	end,
	Tooltip = 'Turns you invisible.',
})
