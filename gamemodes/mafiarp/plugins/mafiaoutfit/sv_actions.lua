--[[
	SERVER ONLY. Clothes in the C menu (see schema/sh_interact.lua). Helix's inventory also has
	Wear / Take off on each item; both go through ix.outfit.Wear and TakeOff.
]]

local function Clothes(client, bWorn)
	local character = client:GetCharacter()
	local list = {}

	if (!character or !ix.outfit.GetHead(character)) then
		return list
	end

	for _, item in pairs(character:GetInventory():GetItems()) do
		if (item.isMafiaClothing and (item:GetData("equip") == true) == bWorn
			and (bWorn or ix.outfit.Fits(character, item) == true)) then
			local slot = ix.outfit.slotIndex[item.outfitSlot]

			list[#list + 1] = {value = tostring(item:GetID()), label = item:GetName() .. (slot and ("  ·  " .. slot.label) or ""), order = slot and slot.order or 99}
		end
	end

	table.sort(list, function(a, b)
		if (a.order != b.order) then
			return a.order < b.order
		end

		return a.label < b.label
	end)

	for _, entry in ipairs(list) do
		entry.order = nil
	end

	return list
end

local function ItemFrom(client, value, bWorn)
	local item = ix.item.instances[tonumber(value) or -1]
	local character = client:GetCharacter()

	if (!item or !character or !item.isMafiaClothing or item.invID != character:GetInventory():GetID()
		or (item:GetData("equip") == true) != bWorn) then
		return nil
	end

	return item
end

ix.interact.Add("outfitWear", {
	target = "self",
	section = "Clothes",
	order = 10,
	label = "Put something on",
	fields = {{key = "item", type = "choice", label = "What", choices = function(client) return Clothes(client, false) end}},
	Show = function(client)
		return !client:IsRestricted() and #Clothes(client, false) > 0
	end,
	Run = function(client, _, values)
		local item = ItemFrom(client, values.item, false)

		if (!item) then
			return "You don't have that any more."
		end

		if (ix.outfit.Wear(client, item)) then
			return "You put on the " .. item:GetName() .. "."
		end
	end
})

ix.interact.Add("outfitTakeOff", {
	target = "self",
	section = "Clothes",
	order = 20,
	label = "Take something off",
	fields = {{key = "item", type = "choice", label = "What", choices = function(client) return Clothes(client, true) end}},
	Show = function(client)
		return !client:IsRestricted() and #Clothes(client, true) > 0
	end,
	Run = function(client, _, values)
		local item = ItemFrom(client, values.item, true)

		if (!item) then
			return "You're not wearing that."
		end

		ix.outfit.TakeOff(client, item)

		return "You take off the " .. item:GetName() .. "."
	end
})
