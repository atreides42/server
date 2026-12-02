--[[
	SERVER ONLY. Every check on a new character happens here, so a modified client can't
	skip a dropdown, pick an option that isn't on the list, or spend extra stat points.
	If a check fails, Helix shows the player the error message and nothing is created.
]]

local PLUGIN = PLUGIN

-- Age
ix.char.vars.age.OnValidate = function(self, value, payload, client)
	local minAge, maxAge = ix.config.Get("mafiaAgeMin", 18), ix.config.Get("mafiaAgeMax", 75)
	value = tonumber(value)

	if (!value or value < minAge or value > maxAge) then
		return false, "mafiaInvalidAge", minAge, maxAge
	end

	return math.Round(value)
end

-- Dropdowns: the value must be one of the choices in sv_options.lua.
for _, info in ipairs(ix.mafiaChar.choiceFields) do
	ix.char.vars[info.key].OnValidate = function(self, value, payload, client)
		local lookup = ix.mafiaChar.choiceLookup[info.key]

		if (!isstring(value) or !lookup or !lookup[value]) then
			return false, "invalid", info.label
		end

		return value
	end
end

-- Name: Helix's own checks first, then require "First Last" if the config is on.
do
	local nameVar = ix.char.vars.name
	local baseValidate = nameVar.OnValidate

	nameVar.OnValidate = function(self, value, payload, client)
		local results = {baseValidate(self, value, payload, client)}

		if (results[1] == false) then
			return unpack(results)
		end

		local name = isstring(results[1]) and results[1] or tostring(value or "")

		if (ix.config.Get("mafiaRequireFullName", true) and !name:find("%S+%s+%S+")) then
			return false, "mafiaNeedFullName"
		end

		return unpack(results)
	end
end

-- Stats: every value must be a whole number, within the slider max, and the total within the pool.
local function GetSliderMax(attribute)
	return math.min(attribute.maxValue or math.huge, ix.config.Get("mafiaStatSliderMax", 10))
end

ix.char.vars.attributes.OnValidate = function(self, value, payload, client)
	if (value == nil) then
		return
	end

	if (!istable(value)) then
		return false, "unknownError"
	end

	local pool = hook.Run("GetDefaultAttributePoints", client, payload) or 10
	local total = 0

	for key, amount in pairs(value) do
		local attribute = ix.attributes.list[key]

		if (!attribute or !isnumber(amount) or amount < 0 or amount != math.floor(amount)
			or amount > GetSliderMax(attribute) or (attribute.noStartBonus and amount > 0)) then
			return false, "mafiaInvalidStats"
		end

		total = total + amount
	end

	if (total > pool) then
		return false, "mafiaTooManyPoints", pool
	end

	return value
end

-- Write the new character's fields to the database right away instead of on the next autosave.
function PLUGIN:OnCharacterCreated(client, character)
	if (character) then
		character:Save()
	end
end
