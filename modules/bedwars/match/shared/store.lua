local ctx = ...

getgenv().aeroTeamColors = {
	[1] = { name = 'blue', color = Color3.fromRGB(85, 150, 255) },
	[2] = { name = 'orange', color = Color3.fromRGB(255, 150, 50) },
	[3] = { name = 'pink', color = Color3.fromRGB(255, 100, 200) },
	[4] = { name = 'yellow', color = Color3.fromRGB(255, 255, 50) },
	[5] = { name = 'brown', color = Color3.fromRGB(139, 69, 19) },
	[6] = { name = 'white', color = Color3.fromRGB(255, 255, 255) },
	[7] = { name = 'cyan', color = Color3.fromRGB(120, 255, 255) },
	[8] = { name = 'purple', color = Color3.fromRGB(180, 90, 255) },
}

local store = {
	attackReach = 0,
	attackReachUpdate = tick(),
	hand = {},
	inventory = {
		inventory = {
			items = {},
			armor = {},
		},
		hotbar = {},
	},
	inventories = setmetatable({}, { __mode = 'k' }),
	matchState = 0,
	queueType = 'bedwars_test',
	tools = {},
	lastToolUpdate = 0,
	lastKrystalUpdateCheck = 0,
	BedAlarmNotifyTick = 0,
	BedAlarmIsTrigged = false,
	BedAlarmHighlightedEnimes = {},
	BedAlarm = {},
	BedAlarmSoundTick = 0,
	silasAbilityTime = 0,
	terraStompTime = 0,
	terraKickTime = 0,
}

getgenv().store = store

ctx.Reach = {}

ctx.HitBoxes = {}

ctx.TrapSnap, ctx.TrapMine, ctx.TrapTeleport, ctx.TrapPortal = {}, {}, {}, {}

ctx.bedwars, ctx.remotes, ctx.oldinvrender = {}, {}, nil

ctx.store = store
