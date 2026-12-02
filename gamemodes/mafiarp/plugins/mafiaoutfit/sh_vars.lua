--[[
	The "head" character var and how it changes character creation.

	When heads are registered for a faction, the character menu shows heads instead of complete
	models. The server checks the head (it exists, the faction may use it, it matches the Gender
	dropdown) and sets the character's model to that head's rig. These checks are shared so
	the menu can flag a missing pick before sending, but the server's run is the one that counts.
]]

ix.char.RegisterVar("head", {
	field = "mafia_head",
	fieldType = ix.type.string,
	default = "",
	index = 2.9, -- checked before "model" (index 3), which uses it
	category = "description",
	bNoDisplay = true, -- drawn by the custom character menu
	OnValidate = function(self, value, payload, client)
		if (!ix.outfit.UsesHeads(payload.faction)) then
			return ""
		end

		local head = isstring(value) and ix.outfit.heads[value]

		if (!head) then
			return false, "mafiaNeedHead"
		end

		if (!ix.outfit.CanUseHead(head, payload.faction, payload.gender)) then
			return false, "mafiaBadHead"
		end

		return value
	end,
	OnAdjust = function(self, client, data, value, newData)
		local head = ix.outfit.heads[data.head or ""]
		local rig = head and ix.outfit.rigs[head.rig]

		if (rig) then
			newData.model = rig.model
		end
	end
})

-- Helix's model var wants an index into the faction's model list. Heads replace that list,
-- so skip its checks for factions that use heads; the head var above sets the model.
do
	local modelVar = ix.char.vars.model
	local baseValidate, baseAdjust = modelVar.OnValidate, modelVar.OnAdjust

	modelVar.OnValidate = function(self, value, payload, client)
		if (ix.outfit.UsesHeads(payload.faction)) then
			return
		end

		if (baseValidate) then
			return baseValidate(self, value, payload, client)
		end
	end

	modelVar.OnAdjust = function(self, client, data, value, newData)
		if (ix.outfit.UsesHeads(data.faction)) then
			return
		end

		if (baseAdjust) then
			return baseAdjust(self, client, data, value, newData)
		end
	end
end
