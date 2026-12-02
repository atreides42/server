-- Run an item function as Helix does: returning anything but false removes the item.
function UseItem(item, fnName, client)
	item.player = client
	local fn = assert(item.functions[fnName], "no function " .. fnName)
	if fn.OnCanRun and fn.OnCanRun(item) == false then return "cantrun" end
	local r = fn.OnRun(item)
	if r ~= false then item:Remove() end
	item.player = nil
	return r
end
