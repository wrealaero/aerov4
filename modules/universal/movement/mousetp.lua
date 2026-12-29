local ctx = ...
local loopId = 0
local cloneref = ctx.cloneref
local inputService = ctx.inputService
local lplr = ctx.lplr
local motorMove = ctx.motorMove
local notif = ctx.notif
local runService = ctx.runService
local vape = ctx.vape
local MouseTP
local Mode
local MovementMode
local Length
local Delay
local rayCheck = RaycastParams.new()
rayCheck.RespectCanCollide = true

local function getWaypointInMouse()
	local returned = nil
	local distance = math.huge
	local mouseLocation = inputService:GetMouseLocation()
	for _, v in ctx.WaypointFolder:GetChildren() do
		local position, vis = ctx.gameCamera:WorldToViewportPoint(v.StudsOffsetWorldSpace)
		if not vis then
			continue
		end
		local mag = (mouseLocation - Vector2.new(position.x, position.y)).Magnitude
		if mag < distance then
			returned, distance = v, mag
		end
	end
	return returned
end

MouseTP = vape.Categories.Blatant:CreateModule({
	Name = 'MouseTP',
	Function = function(callback)
		loopId += 1
		local myLoop = loopId
		if callback then
			local position
			if Mode.Value == 'Mouse' then
				local ray = cloneref(lplr:GetMouse()).UnitRay
				rayCheck.FilterDescendantsInstances = { lplr.Character, ctx.gameCamera }
				ray = workspace:Raycast(ray.Origin, ray.Direction * 10000, rayCheck)
				position = ray and ray.Position + Vector3.new(0, ctx.entitylib.character.HipHeight or 2, 0)
			elseif Mode.Value == 'Waypoint' then
				local waypoint = getWaypointInMouse()
				position = waypoint and waypoint.StudsOffsetWorldSpace
			else
				local ent = ctx.entitylib.EntityMouse({
					Range = math.huge,
					Part = 'RootPart',
					Players = true,
				})
				position = ent and ent.RootPart.Position
			end

			if not position then
				notif('MouseTP', 'No position found.', 5)
				MouseTP:Toggle()
				return
			end

			if MovementMode.Value ~= 'Lerp' then
				MouseTP:Toggle()
				if ctx.entitylib.isAlive then
					if MovementMode.Value == 'Motor' then
						motorMove(
							ctx.entitylib.character.RootPart,
							CFrame.lookAlong(position, ctx.entitylib.character.RootPart.CFrame.LookVector)
						)
					else
						ctx.entitylib.character.RootPart.CFrame =
							CFrame.lookAlong(position, ctx.entitylib.character.RootPart.CFrame.LookVector)
					end
				end
			else
				MouseTP:Clean(runService.Heartbeat:Connect(function()
					if ctx.entitylib.isAlive then
						ctx.entitylib.character.RootPart.Velocity = Vector3.zero
					end
				end))

				repeat
					if ctx.entitylib.isAlive then
						local direction = CFrame.lookAt(ctx.entitylib.character.RootPart.Position, position).LookVector
							* math.min((ctx.entitylib.character.RootPart.Position - position).Magnitude, Length.Value)
						ctx.entitylib.character.RootPart.CFrame += direction
						if (ctx.entitylib.character.RootPart.Position - position).Magnitude < 3 and MouseTP.Enabled then
							MouseTP:Toggle()
						end
					elseif MouseTP.Enabled then
						MouseTP:Toggle()
						notif('MouseTP', 'Character missing', 5, 'warning')
					end

					task.wait(Delay.Value)
				until not MouseTP.Enabled or myLoop ~= loopId
			end
		end
	end,
	Tooltip = 'Teleports to a selected position.',
})
Mode = MouseTP:CreateDropdown({
	Name = 'Mode',
	List = { 'Mouse', 'Player', 'Waypoint' },
})
MovementMode = MouseTP:CreateDropdown({
	Name = 'Movement',
	List = { 'CFrame', 'Motor', 'Lerp' },
	Function = function(val)
		Length.Object.Visible = val == 'Lerp'
		Delay.Object.Visible = val == 'Lerp'
	end,
})
Length = MouseTP:CreateSlider({
	Name = 'Length',
	Min = 0,
	Max = 150,
	Darker = true,
	Visible = false,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
})
Delay = MouseTP:CreateSlider({
	Name = 'Delay',
	Min = 0,
	Max = 1,
	Decimal = 100,
	Darker = true,
	Visible = false,
	Suffix = function(val)
		return val == 1 and 'second' or 'seconds'
	end,
})
