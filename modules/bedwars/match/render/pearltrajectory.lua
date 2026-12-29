local ctx = ...
local collectionService = ctx.collectionService
local lplr = ctx.lplr
local newRun = ctx.newRun
local notif = ctx.notif
local playersService = ctx.playersService
local vape = ctx.vape
local PearlTrajectory
local Color
local LineStyle
local IgnoreTeammates
local PEARL = 'telepearl'
local STEP = 0.05
local MAX_FLIGHT = 6
local THICKNESS = 0.16
local RING_RADIUS = 1.5
local RING_SIDES = 28
local CHUNK = 3
local BOX = Vector3.new(1, 0.5, 1)
local cast = RaycastParams.new()
cast.IgnoreWater = true
local active = {}

local function setFilter()
	local map = workspace:FindFirstChild('Map')
	if map then
		cast.FilterType = Enum.RaycastFilterType.Include
		cast.FilterDescendantsInstances = { map }
	else
		cast.FilterType = Enum.RaycastFilterType.Exclude
		cast.FilterDescendantsInstances = { lplr.Character, ctx.gameCamera }
	end
end

local function shooterChar(shooter)
	if typeof(shooter) == 'Instance' then
		if shooter:IsA('Player') then
			return shooter.Character
		end
		return shooter
	elseif type(shooter) == 'number' then
		local plr = playersService:GetPlayerByUserId(shooter)
		return plr and plr.Character
	end
end

local function isTeammate(char)
	if char == lplr.Character then
		return true
	end
	local plr = playersService:GetPlayerFromCharacter(char)
	local team = plr and plr:GetAttribute('Team')
	return team ~= nil and team == lplr:GetAttribute('Team')
end

local function nonBlocking(part)
	return part:GetAttribute('IgnoreProjectileCollision') == true or collectionService:HasTag(part, 'ProjectilesIgnore')
end

local function castBlock(from, segment)
	local total = segment.Magnitude
	local dir = segment / total
	local travelled = 0
	for _ = 1, 8 do
		local hit = workspace:Blockcast(CFrame.new(from + dir * travelled), BOX, dir * (total - travelled), cast)
		if not hit then
			return nil
		end
		if not nonBlocking(hit.Instance) then
			return hit, travelled + hit.Distance
		end
		travelled = travelled + hit.Distance + 0.3
		if travelled >= total then
			return nil
		end
	end
end

local function trace(origin, velocity, gravity)
	local points = { origin }
	local previous = origin
	for step = 1, math.floor(MAX_FLIGHT / STEP) do
		local t = step * STEP
		local point = origin + velocity * t - Vector3.new(0, 0.5 * gravity * t * t, 0)
		local segment = point - previous
		if segment.Magnitude > 0.001 then
			local hit, distance = castBlock(previous, segment)
			if hit then
				local landing = previous + segment.Unit * distance
				local fraction = math.clamp(distance / segment.Magnitude, 0, 1)
				table.insert(points, landing)
				return points, landing, hit, (step - 1) * STEP + STEP * fraction
			end
		end
		table.insert(points, point)
		previous = point
	end
	return points, nil, nil, MAX_FLIGHT
end

local function simplify(points)
	local out = { points[1] }
	local last = points[1]
	for i = 2, #points - 1 do
		if (points[i] - last).Magnitude >= CHUNK then
			table.insert(out, points[i])
			last = points[i]
		end
	end
	table.insert(out, points[#points])
	return out
end

local function addBox(part, cframe, size, color, zindex)
	local adorn = Instance.new('BoxHandleAdornment')
	adorn.Size = size
	adorn.CFrame = cframe
	adorn.Color3 = color
	adorn.AlwaysOnTop = true
	adorn.ZIndex = zindex
	adorn.Transparency = 0.15
	adorn.Adornee = part
	adorn.Parent = part
end

local function addLine(part, from, to, color)
	local length = (to - from).Magnitude
	if length < 0.01 then
		return
	end
	addBox(part, CFrame.lookAt((from + to) / 2, to), Vector3.new(THICKNESS, THICKNESS, length + THICKNESS), color, 1)
end

local function addRing(part, position, normal, color)
	local axis = math.abs(normal.Y) < 0.99 and Vector3.yAxis or Vector3.xAxis
	local u = axis:Cross(normal).Unit
	local w = normal:Cross(u)
	local chord = 2 * RING_RADIUS * math.sin(math.pi / RING_SIDES) * 1.15
	local center = position + normal * 0.06
	for i = 0, RING_SIDES - 1 do
		local angle = (i / RING_SIDES) * math.pi * 2
		local radial = u * math.cos(angle) + w * math.sin(angle)
		local tangent = (w * math.cos(angle) - u * math.sin(angle)).Unit
		local cframe = CFrame.fromMatrix(center + radial * RING_RADIUS, tangent, normal)
		addBox(part, cframe, Vector3.new(chord, 0.06, 0.22), color, 2)
	end
end

local function remove(key)
	local entry = active[key]
	if not entry then
		return
	end
	active[key] = nil
	entry.part:Destroy()
end

local function show(key, origin, velocity)
	local meta = ctx.bedwars.ProjectileMeta and ctx.bedwars.ProjectileMeta[PEARL]
	local gravity = tonumber(meta and meta.gravitationalAcceleration) or 70
	setFilter()
	local points, landing, hit, flight = trace(origin, velocity, gravity)
	local color = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
	local part = Instance.new('Part')
	part.Anchored = true
	part.CanQuery = false
	part.CanCollide = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.CFrame = CFrame.new()
	part.Parent = ctx.gameCamera
	local built, err = pcall(function()
		if LineStyle.Value == 'Straight' then
			addLine(part, origin, points[#points], color)
		else
			local path = simplify(points)
			for i = 2, #path do
				addLine(part, path[i - 1], path[i], color)
			end
		end
		if landing and hit then
			addRing(part, hit.Position, hit.Normal, color)
		end
	end)
	if not built then
		part:Destroy()
		error(err, 0)
	end
	active[key] = { part = part, till = os.clock() + flight + 0.4 }
end

local function onLaunch(data)
	if not PearlTrajectory.Enabled or type(data) ~= 'table' or data.projectileType ~= PEARL then
		return
	end
	local origin, velocity = data.origin, data.launchVelocity
	if typeof(origin) ~= 'Vector3' or typeof(velocity) ~= 'Vector3' then
		return
	end
	local char = shooterChar(data.shooter)
	if not char then
		return
	end
	if IgnoreTeammates.Enabled and isTeammate(char) then
		return
	end
	local key = data.projectile or (tostring(origin) .. tostring(velocity))
	if active[key] then
		return
	end
	local shown, err = pcall(show, key, origin, velocity)
	if not shown then
		ctx.core.diagnostics:report('module', 'PearlTrajectory', tostring(err))
	end
end

local function onDestroy(data)
	if type(data) == 'table' and data.projectileType == PEARL and data.projectile then
		remove(data.projectile)
	end
end

local function keep(conn)
	PearlTrajectory:Clean(function()
		pcall(function()
			if conn.Disconnect then
				conn:Disconnect()
			elseif conn.Destroy then
				conn:Destroy()
			end
		end)
	end)
end

PearlTrajectory = vape.Categories.Render:CreateModule({
	Name = 'PearlTrajectory',
	Function = function(callback)
		local alive = newRun(PearlTrajectory)
		if callback then
			local events = ctx.bedwars.ClientSyncEvents
			local hooked = false
			for name, handler in { ProjectileLaunched = onLaunch, ProjectileDestroy = onDestroy } do
				local signal = events and events[name]
				if signal then
					local ok, conn = pcall(function()
						return signal:connect(handler)
					end)
					if ok and conn then
						keep(conn)
						if name == 'ProjectileLaunched' then
							hooked = true
						end
					end
				end
			end
			if not hooked then
				notif('PearlTrajectory', 'couldnt hook pearl throws, try turning it off and on gng', 6, 'alert')
			end
			task.spawn(function()
				while alive() do
					local ok, err = pcall(function()
						local now = os.clock()
						for key, entry in active do
							if now > entry.till then
								remove(key)
							end
						end
					end)
					if ok then
						task.wait(0.1)
					else
						ctx.core.diagnostics:report('module', 'PearlTrajectory', tostring(err))
						task.wait(1)
					end
				end
			end)
		else
			for key in active do
				remove(key)
			end
		end
	end,
	Tooltip = 'draws a line from where a pearl got thrown to where its gonna land',
})
LineStyle = PearlTrajectory:CreateDropdown({
	Name = 'Line',
	List = { 'Arc', 'Straight' },
	Tooltip = 'arc follows the real path of the pearl, straight is a line from the thrower to the landing spot',
})
Color = PearlTrajectory:CreateColorSlider({
	Name = 'Color',
	DefaultHue = 0.55,
})
IgnoreTeammates = PearlTrajectory:CreateToggle({
	Name = 'Ignore Teammates',
	Default = true,
	Tooltip = 'wont show ur pearls or ur teammates pearls, turn it off to test it urself',
})
