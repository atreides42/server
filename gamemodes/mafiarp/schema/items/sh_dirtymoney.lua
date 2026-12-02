--[[
	Marked bills from heists (plugins/mafiacrime). Can't be spent: wash them at a business front.
	Contraband: police seize them, and the officer's cut is based on the amount.
	Drag one stack onto another to combine them.
]]
ITEM.name = "Marked Bills"
ITEM.description = "A bundle of bank-banded notes. The serial numbers are on a list somewhere."
ITEM.model = "models/props_lab/box01a.mdl" -- placeholder model
ITEM.category = "Contraband"
ITEM.width = 1
ITEM.height = 1
ITEM.contraband = true
ITEM.loot = true -- robbers take it (plugins/mafiastreet)

function ITEM:GetDescription()
	return self.description .. "\n" .. ix.currency.Get(self:GetData("amount", 0)) .. " in marked bills."
end

function ITEM:GetSeizureValue()
	return self:GetData("amount", 0)
end

if (CLIENT) then
	function ITEM:PaintOver(item, w, h)
		draw.SimpleText(ix.currency.Get(item:GetData("amount", 0)), "DermaDefault", w - 5, h - 5, color_white,
			TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM, 1, color_black)
	end
end

ITEM.functions.combine = {
	OnRun = function(item, data)
		local other = ix.item.instances[data and data[1]]
		local client = item.player

		-- Both stacks must be this player's, and different stacks.
		if (!other or other == item or other.uniqueID != "dirtymoney" or
			other:GetOwner() != client or item:GetOwner() != client) then
			return false
		end

		item:SetData("amount", item:GetData("amount", 0) + other:GetData("amount", 0))
		other:Remove()

		return false
	end,
	OnCanRun = function(item, data)
		return !IsValid(item.entity)
	end
}
