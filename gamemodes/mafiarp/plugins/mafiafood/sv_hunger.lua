--[[
	SERVER ONLY. Hunger: the reason anyone buys a plate from the cooks.

	A character's appetite is char data "mafiaHunger", 100 (full) down to 0 (starving). It empties
	over mafiaHungerMinutes of play and fills back up as they eat: each portion of a meal gives
	ITEM.hunger (times its quality), store-bought consumables give their own ITEM.hunger.
	Starving characters lose mafiaStarveDamage health a minute, never below mafiaStarveFloor, so
	hunger wears you down but never kills. mafiaHungerMinutes 0 turns it all off.
	The client only gets a rounded number (local var "mafiaHunger") to show "Hungry" / "Starving".
]]


local TICK = 60

function ix.food.GetHunger(character)
	return character and character:GetData("mafiaHunger", 100) or 100
end

local function Sync(client, value)
	client:SetLocalVar("mafiaHunger", math.Round(value))
end

function ix.food.SetHunger(client, value)
	local character = client:GetCharacter()

	if (!character) then
		return
	end

	value = math.Clamp(value, 0, 100)
	character:SetData("mafiaHunger", value)
	Sync(client, value)
end

-- Called by meals and consumables when eaten.
function ix.food.Eat(client, amount)
	if (amount and amount > 0 and ix.config.Get("mafiaHungerMinutes", 120) > 0) then
		local character = client:GetCharacter()

		ix.food.SetHunger(client, ix.food.GetHunger(character) + amount)
	end
end

function ix.food.SyncHunger(client)
	local character = client:GetCharacter()

	if (!character) then
		return
	end

	if (ix.config.Get("mafiaHungerMinutes", 120) > 0) then
		Sync(client, ix.food.GetHunger(character))
	else
		client:SetLocalVar("mafiaHunger", nil)
	end
end

timer.Create("ixMafiaHunger", TICK, 0, function()
	local minutes = ix.config.Get("mafiaHungerMinutes", 120)

	if (minutes <= 0) then
		return
	end

	local drain = 100 / minutes * (TICK / 60)
	local damage = ix.config.Get("mafiaStarveDamage", 2)
	local floor = ix.config.Get("mafiaStarveFloor", 30)

	for _, client in player.Iterator() do
		local character = client:GetCharacter()

		-- Nobody gets hungrier while dead, in jail or bleeding out.
		if (!character or !client:Alive() or (ix.law and ix.law.IsJailed(client))
			or (ix.wounds and ix.wounds.IsDowned(client))) then
			continue
		end

		local value = math.max(ix.food.GetHunger(character) - drain, 0)

		ix.food.SetHunger(client, value)

		if (value <= 0 and damage > 0 and client:Health() > floor) then
			client:SetHealth(math.max(client:Health() - damage, floor))

			if (!client.ixMafiaStarveNoted) then
				client.ixMafiaStarveNoted = true
				client:Notify("You're starving. Get something to eat.")
			end
		elseif (value > 0) then
			client.ixMafiaStarveNoted = nil
		end
	end
end)
