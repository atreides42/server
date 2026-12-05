--[[
	Food, drink and smokes. Everything runs on the server when the item is used:
	  ITEM.health   health restored (capped at max health)
	  ITEM.stamina  stamina restored (needs Helix's stamina plugin)
	  ITEM.drunk    seconds of the "drunk" screen effect (client only draws it)
	  ITEM.uses     how many times it can be used before it's gone
	  ITEM.hunger   how much of an empty stomach (0-100) each use fills (needs the food plugin)
]]

ITEM.name = "Consumable"
ITEM.description = "Something to eat or drink."
ITEM.category = "Consumables"
ITEM.model = "models/props_junk/garbage_glassbottle003a.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.health = 0
ITEM.stamina = 0
ITEM.drunk = 0
ITEM.uses = 1
ITEM.hunger = 0
ITEM.verb = "Consume"
ITEM.useSound = "npc/barnacle/barnacle_gulp1.wav"

function ITEM:GetDescription()
	local uses = self:GetData("uses", self.uses)

	if (self.uses > 1) then
		return self.description .. "\n" .. uses .. " of " .. self.uses .. " left."
	end

	return self.description
end

ITEM.functions.Consume = {
	name = "Use",
	icon = "icon16/cup.png",
	OnRun = function(item)
		local client = item.player

		if (item.health > 0) then
			client:SetHealth(math.min(client:Health() + item.health, client:GetMaxHealth()))
		end

		if (item.stamina > 0 and client.RestoreStamina) then
			client:RestoreStamina(item.stamina)
		end

		if (item.hunger > 0 and ix.food and ix.food.Eat) then
			ix.food.Eat(client, item.hunger)
		end

		if (item.drunk > 0) then
			local now = CurTime()
			local untilTime = math.max(client:GetLocalVar("mafiaDrunk", 0), now) + item.drunk

			-- Cap it so nobody stacks ten minutes of blur.
			client:SetLocalVar("mafiaDrunk", math.min(untilTime, now + 180))
		end

		client:EmitSound(item.useSound, 60)

		local uses = item:GetData("uses", item.uses) - 1

		if (uses > 0) then
			item:SetData("uses", uses)
			return false
		end

		return true
	end
}
