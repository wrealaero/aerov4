local ctx = ...
local getTableSize = ctx.getTableSize
local lplr = ctx.lplr

ctx.Spider = { Enabled = false }

ctx.Phase = { Enabled = false }

local function calculateMoveVector(vec)
	local c
	local s
	local _, _, _, R00, R01, R02, _, _, R12, _, _, R22 = ctx.gameCamera.CFrame:GetComponents()
	if R12 < 1 and R12 > -1 then
		c = R22
		s = R02
	else
		c = R00
		s = -R01 * math.sign(R12)
	end
	vec = Vector3.new((c * vec.X + s * vec.Z), 0, (c * vec.Z - s * vec.X)) / math.sqrt(c * c + s * s)
	return vec.Unit == vec.Unit and vec.Unit or Vector3.zero
end

ctx.frictionTable, ctx.oldfrict = {}, {}

local function updateVelocity()
	if getTableSize(ctx.frictionTable) > 0 then
		if ctx.entitylib.isAlive then
			for _, v in ctx.entitylib.character.Character:GetChildren() do
				if v:IsA('BasePart') and v.Name ~= 'HumanoidRootPart' and not ctx.oldfrict[v] then
					ctx.oldfrict[v] = v.CustomPhysicalProperties or 'none'
					v.CustomPhysicalProperties = PhysicalProperties.new(0.0001, 0.2, 0.5, 1, 1)
				end
			end
		end
	else
		for i, v in ctx.oldfrict do
			i.CustomPhysicalProperties = v ~= 'none' and v or nil
		end
		table.clear(ctx.oldfrict)
	end
end

local function motorMove(target, cf)
	local part = Instance.new('Part')
	part.Anchored = true
	part.Parent = workspace
	local motor = Instance.new('Motor6D')
	motor.Part0 = target
	motor.Part1 = part
	motor.C1 = cf
	motor.Parent = part
	task.delay(0, part.Destroy, part)
end

local SpeedMethodList = { 'Velocity' }

ctx.SpeedMethods = {
	Velocity = function(options, moveDirection)
		local root = ctx.entitylib.character.RootPart
		root.AssemblyLinearVelocity = (moveDirection * options.Value.Value) + Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
	end,
	Impulse = function(options, moveDirection)
		local root = ctx.entitylib.character.RootPart
		local diff = ((moveDirection * options.Value.Value) - root.AssemblyLinearVelocity) * Vector3.new(1, 0, 1)
		if diff.Magnitude > (moveDirection == Vector3.zero and 10 or 2) then
			root:ApplyImpulse(diff * root.AssemblyMass)
		end
	end,
	CFrame = function(options, moveDirection, dt)
		local root = ctx.entitylib.character.RootPart
		local dest = (moveDirection * math.max(options.Value.Value - ctx.entitylib.character.Humanoid.WalkSpeed, 0) * dt)
		if options.WallCheck.Enabled then
			options.rayCheck.FilterDescendantsInstances = { lplr.Character, ctx.gameCamera }
			options.rayCheck.CollisionGroup = root.CollisionGroup
			local ray = workspace:Raycast(root.Position, dest, options.rayCheck)
			if ray then
				dest = ((ray.Position + ray.Normal) - root.Position)
			end
		end
		root.CFrame += dest
	end,
	TP = function(options, moveDirection)
		if options.TPTiming < tick() then
			options.TPTiming = tick() + options.TPFrequency.Value
			ctx.SpeedMethods.CFrame(options, moveDirection, 1)
		end
	end,
	WalkSpeed = function(options)
		if not options.WalkSpeed then
			options.WalkSpeed = ctx.entitylib.character.Humanoid.WalkSpeed
		end
		ctx.entitylib.character.Humanoid.WalkSpeed = options.Value.Value
	end,
	Pulse = function(options, moveDirection)
		local root = ctx.entitylib.character.RootPart
		local dt = math.max(options.Value.Value - ctx.entitylib.character.Humanoid.WalkSpeed, 0)
		dt = dt * (1 - math.min((tick() % (options.PulseLength.Value + options.PulseDelay.Value)) / options.PulseLength.Value, 1))
		root.AssemblyLinearVelocity = (moveDirection * (ctx.entitylib.character.Humanoid.WalkSpeed + dt))
			+ Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
	end,
}

for name in ctx.SpeedMethods do
	if not table.find(SpeedMethodList, name) then
		table.insert(SpeedMethodList, name)
	end
end

ctx.SpeedMethodList = SpeedMethodList
ctx.calculateMoveVector = calculateMoveVector
ctx.motorMove = motorMove
ctx.updateVelocity = updateVelocity
