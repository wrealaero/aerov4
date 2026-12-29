local ctx = ...
local vape = ctx.vape
local interface = ctx.core.loader:require('libraries/interface.lua', 'interface')
local targeting = ctx.core.loader:require('libraries/targeting.lua', 'targeting')
local addBlur = interface.addBlur
local getTableSize = interface.getTableSize
local notif = interface.notif
local removeTags = interface.removeTags
local isFriend = targeting.isFriend
local isTarget = targeting.isTarget

ctx.tween = vape.Libraries.tween

local targetinfo = vape.Libraries.targetinfo

local getfontsize = vape.Libraries.getfontsize

local getcustomasset = vape.Libraries.getcustomasset

ctx.addBlur = addBlur
ctx.getTableSize = getTableSize
ctx.getcustomasset = getcustomasset
ctx.getfontsize = getfontsize
ctx.isFriend = isFriend
ctx.isTarget = isTarget
ctx.notif = notif
ctx.removeTags = removeTags
ctx.targetinfo = targetinfo
