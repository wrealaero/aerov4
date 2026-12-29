local ctx = ...
local loopId = 0
local lplr = ctx.lplr
local vape = ctx.vape
local Headless
local RemoveAccessories
local headlessLoop
local headAttachments = {
	HatAttachment = true,
	HairAttachment = true,
	FaceFrontAttachment = true,
	FaceCenterAttachment = true,
	FaceBackAttachment = true,
}

local function setHandle(handle, transparency)
	handle.Transparency = transparency
	for _, obj in handle:GetChildren() do
		if obj:IsA('Decal') or obj:IsA('Texture') then
			obj.Transparency = transparency
		end
	end
end

local function setAccessories(char, transparency, onlyHead)
	for _, acc in char:GetChildren() do
		local handle = acc:IsA('Accessory') and acc:FindFirstChild('Handle')
		if handle then
			local valid = not onlyHead
			if onlyHead then
				for _, obj in handle:GetChildren() do
					if obj:IsA('Attachment') and headAttachments[obj.Name] then
						valid = true
						break
					end
				end
			end
			if valid then
				setHandle(handle, transparency)
			end
		end
	end
end

local function setHead(char, transparency)
	local head = char:FindFirstChild('Head')
	if not head then
		return
	end
	head.Transparency = transparency
	local face = head:FindFirstChild('face')
	if face and face:IsA('Decal') then
		face.Transparency = transparency
	end
end

local function applyHeadless(char)
	if not char then
		return
	end
	setHead(char, 1)
	if RemoveAccessories.Enabled then
		setAccessories(char, 1, true)
	end
end

Headless = vape.Categories.Utility:CreateModule({
	PerformanceModeBlacklisted = true,
	Name = 'Headless',
	Function = function(callback)
		loopId += 1
		local myLoop = loopId
		if callback then
			Headless:Clean(lplr.CharacterAdded:Connect(applyHeadless))
			if headlessLoop then
				task.cancel(headlessLoop)
			end
			headlessLoop = task.spawn(function()
				while Headless.Enabled and myLoop == loopId do
					applyHeadless(lplr.Character)
					task.wait(0.1)
				end
			end)
		else
			if headlessLoop then
				task.cancel(headlessLoop)
				headlessLoop = nil
			end
			local char = lplr.Character
			if char then
				setHead(char, 0)
				setAccessories(char, 0, false)
			end
		end
	end,
	Tooltip = 'free headless 2026',
})

RemoveAccessories = Headless:CreateToggle({
	Name = 'Remove Accessories',
	Function = function(callback)
		if not Headless.Enabled then
			return
		end
		if callback then
			applyHeadless(lplr.Character)
		elseif lplr.Character then
			setAccessories(lplr.Character, 0, true)
		end
	end,
})
