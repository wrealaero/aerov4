local vape = shared.vape
local getcustomasset = vape.Libraries.getcustomasset
local interface = {}

function interface.addBlur(parent)
	local blur = Instance.new('ImageLabel')
	blur.Name = 'Blur'
	blur.Size = UDim2.new(1, 89, 1, 52)
	blur.Position = UDim2.fromOffset(-48, -31)
	blur.BackgroundTransparency = 1
	blur.Image = getcustomasset('aerov4/assets/new/blur.png')
	blur.ScaleType = Enum.ScaleType.Slice
	blur.SliceCenter = Rect.new(52, 31, 261, 502)
	blur.Parent = parent
	return blur
end

function interface.getTableSize(tab)
	local ind = 0
	for _ in tab do
		ind += 1
	end
	return ind
end

function interface.notif(...)
	return vape:CreateNotification(...)
end

function interface.removeTags(str)
	str = str:gsub('<br%s*/>', '\n')
	return (str:gsub('<[^<>]->', ''))
end

return interface
