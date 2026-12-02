--[[
	Base for every clothing item. Items themselves are made by ix.outfit.RegisterClothing
	(see sh_registry.lua), usually from a file tools/outfit generated.

	Wear and Take off run on the server (Helix runs item functions there and checks OnCanRun
	again); the server re-checks ownership and fit in ix.outfit.Wear / TakeOff.
	Worn items can't be moved to another inventory; dropping one takes it off first.
]]

ITEM.name = "Clothing"
ITEM.description = "Something to wear."
ITEM.category = "Clothing"
ITEM.model = "models/props_junk/cardboard_box004a.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.price = 0
ITEM.isMafiaClothing = true
ITEM.outfitSlot = "accessory"
ITEM.outfitHides = {}

if (CLIENT) then
	-- A small mark on worn items in the inventory grid.
	function ITEM:PaintOver(item, w, h)
		if (item:GetData("equip")) then
			local accent = ix.mafiaUI and ix.mafiaUI.colors.accent or Color(176, 150, 104)

			surface.SetDrawColor(accent)
			surface.DrawRect(w - 10, h - 10, 6, 6)
		end
	end
end

function ITEM:GetDescription()
	local slot = ix.outfit.slotIndex[self.outfitSlot]

	return self.description .. (slot and ("\n" .. slot.label) or "")
end

ITEM.functions.Wear = {
	name = "Wear",
	tip = "Put this on.",
	icon = "icon16/user_suit.png",
	OnRun = function(item)
		if (SERVER) then
			ix.outfit.Wear(item.player, item)
		end

		return false
	end,
	OnCanRun = function(item)
		local client = item.player
		local character = IsValid(client) and client:GetCharacter()

		return !IsValid(item.entity) and !item:GetData("equip") and character != nil
			and item.invID == character:GetInventory():GetID() and ix.outfit.Fits(character, item) == true
	end
}

ITEM.functions.TakeOff = {
	name = "Take off",
	tip = "Take this off.",
	icon = "icon16/cross.png",
	OnRun = function(item)
		if (SERVER) then
			ix.outfit.TakeOff(item.player, item)
		end

		return false
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity) and item:GetData("equip") == true
	end
}

-- Dropping a worn item takes it off first (the transfer below would refuse otherwise).
ITEM:Hook("drop", function(item)
	if (item:GetData("equip")) then
		ix.outfit.TakeOff(item.player, item, true)
	end
end)

function ITEM:CanTransfer(oldInventory, newInventory)
	if (newInventory and self:GetData("equip")) then
		return false
	end

	return true
end

-- Removed while worn (confiscated, deleted by an admin): sv_outfit.lua redraws the owner
-- from Helix's InventoryItemRemoved hook.
