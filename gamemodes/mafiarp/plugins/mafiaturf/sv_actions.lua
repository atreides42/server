--[[
	SERVER ONLY. The turf line in the C menu (see schema/sh_interact.lua).
]]

ix.interact.Add("turfList", {
	target = "self",
	section = "Notes",
	order = 40,
	label = "Who holds which turf",
	Show = function() return true end,
	Run = function()
		local lines = {}

		for name, area in SortedPairs(ix.area and ix.area.stored or {}) do
			if (area.type == "turf") then
				local owner = ix.faction.indices[ix.turf.GetOwner(name) or 0]
				lines[#lines + 1] = name .. ": " .. (owner and owner.name or "unclaimed") ..
					" (" .. ix.currency.Get(area.properties.income or 0) .. ")"
			end
		end

		return #lines > 0 and table.concat(lines, "\n") or "There's no turf on this map yet."
	end
})
