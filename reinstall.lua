if shared.vape then
	pcall(function()
		shared.vape:Uninject()
	end)
	task.wait(1)
end

local function removeFile(path)
	if delfile then
		pcall(delfile, path)
	end
	if isfile(path) then
		pcall(writefile, path, '')
	end
end

local function wipe(path)
	local listed, items = pcall(listfiles, path)
	for _, item in listed and items or {} do
		local name = item:gsub('\\', '/'):match('([^/]+)/?$')
		local child = path .. '/' .. name
		if isfolder(child) then
			wipe(child)
		else
			removeFile(child)
		end
	end
	if delfolder then
		pcall(delfolder, path)
	end
end

if isfolder('aerov4') then
	wipe('aerov4')
end

shared.vape = nil

pcall(function()
	game:GetService('StarterGui'):SetCore('SendNotification', {
		Title = 'aerov4',
		Text = 'deleted aerov4, reinjecting now',
		Duration = 4,
	})
end)

task.wait(0.5)

local source = game:HttpGet('https://raw.githubusercontent.com/wrealaero/aerov4/main/downloader.lua', true)
loadstring(source, 'downloader')()
