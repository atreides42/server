-- A portable still. Placing it spawns the brewing entity from plugins/mafiabootleg.
ITEM.name = "Copper Still"
ITEM.description = "Pot, coil and a burner. Set it up somewhere quiet."
ITEM.model = "models/props_c17/furnitureboiler001a.mdl"
ITEM.category = "Bootlegging"
ITEM.width = 2
ITEM.height = 2
ITEM.price = 800
ITEM.contraband = true

ITEM.functions.Place = {
	name = "Set up",
	icon = "icon16/arrow_down.png",
	OnCanRun = function(item)
		return !IsValid(item.entity) and IsValid(item.player) and !item.player:InVehicle()
	end,
	OnRun = function(item)
		local client = item.player
		local plugin = ix.plugin.Get("mafiabootleg")

		if (!plugin) then
			client:Notify("Bootlegging is turned off on this server.")
			return false
		end

		return plugin:PlaceStill(client) == true
	end
}
