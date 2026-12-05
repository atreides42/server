-- Bandage. Needed to get someone who's down back on their feet (C menu on them, plugins/mafiawounds):
-- one is used up when the patching finishes. On yourself it closes up a few scrapes.
ITEM.name = "Bandage"
ITEM.description = "A roll of gauze and some tape. Keeps the blood on the inside."
ITEM.model = "models/props_junk/garbage_newspaper001a.mdl" -- placeholder model
ITEM.category = "Medical"
ITEM.width = 1
ITEM.height = 1
ITEM.price = 25
ITEM.health = 15

ITEM.functions.Apply = {
	name = "Patch yourself up",
	icon = "icon16/heart.png",
	OnCanRun = function(item)
		local client = item.player

		return !IsValid(item.entity) and IsValid(client) and client:Health() < client:GetMaxHealth()
	end,
	OnRun = function(item)
		local client = item.player

		client:SetHealth(math.min(client:Health() + item.health, client:GetMaxHealth()))
		client:EmitSound("items/medshot4.wav", 60)

		return true
	end
}
