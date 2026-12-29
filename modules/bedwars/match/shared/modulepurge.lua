local ctx = ...
local vape = ctx.vape

for _, v in
	{
		'AntiRagdoll',
		'TriggerBot',
		'Gravity',
		'SafeWalk',
		'Arrows',
		'Invisible',
		'Phase',
		'Spider',
		'SpinBot',
		'TargetStrafe',
		'GamingChair',
		'MotionBlur',
		'Tracers',
		'ChatSpammer',
		'InfiniteJump',
		'InfiniteZoom',
		'Parkour',
		'WaterAmbient',
		'Xray',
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
		'PromptTime',
	}

do
	vape:Remove(v)
end
