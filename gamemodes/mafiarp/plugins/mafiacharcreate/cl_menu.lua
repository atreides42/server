--[[
	CLIENT ONLY. Quick checks the custom menu (derma/cl_charmenu.lua) runs before sending,
	so players see mistakes on the form instead of after a round trip.
]]

-- These only catch blanks and one-word names. The real checks (allowed options, limits)
-- are done by the server in sv_validation.lua.

for _, info in ipairs(ix.mafiaChar.choiceFields) do
	ix.char.vars[info.key].OnValidate = function(self, value, payload, client)
		if (!isstring(value) or value == "") then
			return false, "invalid", info.label
		end
	end
end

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
