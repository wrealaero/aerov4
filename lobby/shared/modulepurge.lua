local ctx = ...
local vape = ctx.vape

for _, v in
	{
		'AntiRagdoll',
		'TriggerBot',
		'SilentAim',
		'AutoRejoin',
		'Rejoin',
		'Disabler',
		'Timer',
		'ServerHop',
		'MouseTP',
		'MurderMystery',
		'NameTags',
		'Killaura',
		'AimAssist',
		'AutoClicker',
		'Reach',
		'AntiFall',
		'Fly',
		'HitBoxes',
		'LongJump',
		'Speed',
		'Swim',
		'PlayerModel',
		'Search',
		'Waypoints',
		'Blink',
		'StaffDetector',
	}

do
	vape:Remove(v)
end
