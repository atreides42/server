--[[
	Cooked food. Made at a stove; everything happens on the server when it's eaten.
	  ITEM.health   health restored, times the meal's quality
	  ITEM.stamina  stamina restored, times the meal's quality (needs Helix's stamina plugin)
	  ITEM.uses     bites or portions before it's gone
	  ITEM.hunger   how much of an empty stomach (0-100) each portion fills, times the meal's quality
	Item data set by the stove: quality (index into ix.food.grades), cook (the cook's name).
	Eating anything keeps you "well fed" for mafiaFedMinutes: slow health regeneration.
]]

ITEM.name = "Meal"
ITEM.description = "Something to eat."
ITEM.category = "Food"
ITEM.model = "models/props_junk/garbage_takeoutcarton001a.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.health = 10
ITEM.stamina = 0
ITEM.uses = 1
ITEM.hunger = 25
ITEM.useSound = "npc/barnacle/barnacle_crunch2.wav"

local function Grade(item)
	return ix.food and ix.food.grades[item:GetData("quality", 2)] or nil
end

function ITEM:GetName()
	local grade = Grade(self)

	-- "Plain" meals keep their plain name.
	if (grade and grade[1] != "Plain") then
		return grade[1] .. " " .. self.name
	end

	return self.name
end

function ITEM:GetDescription()
	local text = self.description
	local cook = self:GetData("cook")

	if (cook) then
		text = text .. "\nMade by " .. cook .. "."
	end

	local uses = self:GetData("uses", self.uses)

	if (self.uses > 1) then
		text = text .. "\n" .. uses .. " of " .. self.uses .. " left."
	end

	return text
end

ITEM.functions.Eat = {
	name = "Eat",
	icon = "icon16/cake.png",
	OnRun = function(item)
		local client = item.player
		local grade = Grade(item)
		local multiplier = grade and grade[3] or 1

		if (item.health > 0) then
			client:SetHealth(math.min(client:Health() + math.Round(item.health * multiplier), client:GetMaxHealth()))
		end

		if (item.stamina > 0 and client.RestoreStamina) then
			client:RestoreStamina(math.Round(item.stamina * multiplier))
		end

		if (ix.food and ix.food.Feed) then
			ix.food.Feed(client)
			ix.food.Eat(client, math.Round(item.hunger * multiplier))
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
