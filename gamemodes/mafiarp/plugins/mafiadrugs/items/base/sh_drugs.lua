--[[
	Base for drug items (plugins/mafiadrugs). Each file in items/drugs/ is one drug; one item
	is one unit. Placeholder prices:
	  ITEM.dealerPrice  what a dealer charges the family per unit
	  ITEM.streetPrice  what that drug's buyer NPC pays per unit (also its seizure value)
	  ITEM.drugName     the short name buyers and menus use ("coke")
	Contraband (police seize it) and loot (robbers take it).
]]
ITEM.name = "Drugs"
ITEM.description = "Something you shouldn't be carrying."
ITEM.model = "models/props_junk/garbage_bag001a.mdl" -- placeholder model
ITEM.category = "Drugs"
ITEM.width = 1
ITEM.height = 1
ITEM.contraband = true
ITEM.loot = true -- robbers take it (plugins/mafiastreet)
ITEM.drugName = "drugs"
ITEM.dealerPrice = 50
ITEM.streetPrice = 100

function ITEM:GetSeizureValue()
	return self.streetPrice
end
