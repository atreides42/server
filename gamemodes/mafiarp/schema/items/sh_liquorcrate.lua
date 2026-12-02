--[[
	A crate of bootleg liquor from a liquor run (plugins/mafiabootleg). Addressed to one
	speakeasy: "Deliver" there to get paid. Whoever holds it gets the money, so it's worth
	stealing, and police seize it as contraband.
]]
ITEM.name = "Crate of Liquor"
ITEM.description = "A dozen bottles packed in straw, stencilled \"MACHINE PARTS\"."
ITEM.model = "models/props_junk/wood_crate001a.mdl"
ITEM.category = "Contraband"
ITEM.width = 2
ITEM.height = 2
ITEM.contraband = true
ITEM.loot = true -- robbers take it (plugins/mafiastreet)

function ITEM:GetDescription()
	return self.description .. "\nGoes to " .. self:GetData("dropName", "a speakeasy") .. "."
end

function ITEM:GetSeizureValue()
	return ix.config.Get("mafiaRunPayout", 1000)
end

ITEM.functions.Deliver = {
	name = "Deliver",
	icon = "icon16/lorry.png",
	OnCanRun = function(item)
		return !IsValid(item.entity) and IsValid(item.player)
	end,
	OnRun = function(item)
		if (!ix.bootleg or !ix.bootleg.Deliver) then
			return false
		end

		return ix.bootleg.Deliver(item.player, item) == true
	end
}
