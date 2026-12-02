--[[
	MafiaRP Turf. Built on Helix's bundled "area" plugin, so turf is drawn with its editor:
	type /AreaEdit, draw the box, and pick the type "Turf". The "income" property is what
	the turf pays its owner's treasury every income cycle.

	Capturing: enough members of one family stand in a turf nobody else is holding for long
	enough. Any defender, any rival family, or (if enabled) any police officer in the turf
	pauses the capture. Walking away lets the progress fade.

	  sv_turf.lua   SERVER  presence counting, capture, payouts, saving, networking
	  cl_turf.lua   CLIENT  keeps the networked state and feeds the HUD line
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Turf"
PLUGIN.author = "atreides42"
PLUGIN.description = "Families capture and hold turf for income."

ix.turf = ix.turf or {}
ix.turf.state = ix.turf.state or {} -- [area name] = {owner, attacker, progress, contested}

local category = "MafiaRP Turf"

ix.config.Add("mafiaTurfCaptureTime", 90, "Seconds of uncontested presence to capture a turf.", nil, {
	data = {min = 10, max = 1800},
	category = category
})

ix.config.Add("mafiaTurfMinMembers", 2, "Family members needed in a turf to start capturing it.", nil, {
	data = {min = 1, max = 16},
	category = category
})

ix.config.Add("mafiaTurfIncomeInterval", 600, "Seconds between turf payouts to the owning family's treasury.", function(_, newValue)
	if (SERVER and timer.Exists("ixMafiaTurfIncome")) then
		timer.Adjust("ixMafiaTurfIncome", math.max(newValue, 60), 0)
	end
end, {
	data = {min = 60, max = 7200},
	category = category
})

ix.config.Add("mafiaTurfPoliceBlocks", true, "Police in a turf pause any capture there.", nil, {
	category = category
})

function PLUGIN:SetupAreaProperties()
	ix.area.AddType("turf", "Turf")
	ix.area.AddProperty("income", ix.type.number, 150)
end

function ix.turf.IsTurf(name)
	local area = ix.area and ix.area.stored[name]
	return area != nil and area.type == "turf"
end

-- Name of the turf containing a position, or nil.
function ix.turf.FindAt(position)
	if (!ix.area) then
		return
	end

	for name, area in pairs(ix.area.stored) do
		if (area.type == "turf") then
			-- The client keeps the corners in the order they were drawn, so sort them here.
			local a, b = area.startPosition, area.endPosition

			if (position.x >= math.min(a.x, b.x) and position.x <= math.max(a.x, b.x)
				and position.y >= math.min(a.y, b.y) and position.y <= math.max(a.y, b.y)
				and position.z >= math.min(a.z, b.z) and position.z <= math.max(a.z, b.z)) then
				return name
			end
		end
	end
end

function ix.turf.GetOwner(name)
	local state = ix.turf.state[name]
	return state and state.owner or nil
end

ix.command.Add("TurfSetOwner", {
	description = "Give a turf to a family, or \"none\" to clear it.",
	adminOnly = true,
	arguments = {ix.type.string, ix.type.string},
	OnRun = function(self, client, turf, familyName)
		if (!ix.turf.IsTurf(turf)) then
			return "No turf called \"" .. turf .. "\". Names are case-sensitive."
		end

		local faction

		if (familyName:lower() != "none") then
			for _, v in ipairs(ix.faction.indices) do
				if (v.isFamily and (v.uniqueID == familyName:lower() or ix.util.StringMatches(v.name, familyName))) then
					faction = v
					break
				end
			end

			if (!faction) then
				return "No family called \"" .. familyName .. "\"."
			end
		end

		ix.turf.SetOwner(turf, faction and faction.index or nil)
		return turf .. " now belongs to " .. (faction and ("the " .. faction.name) or "nobody") .. "."
	end
})

ix.command.Add("TurfList", {
	description = "List every turf and who holds it.",
	OnRun = function(self, client)
		local lines = {}

		for name, area in SortedPairs(ix.area and ix.area.stored or {}) do
			if (area.type == "turf") then
				local owner = ix.faction.indices[ix.turf.GetOwner(name) or 0]
				lines[#lines + 1] = name .. ": " .. (owner and owner.name or "unclaimed") ..
					" (" .. ix.currency.Get(area.properties.income or 0) .. ")"
			end
		end

		return Schema.PrintLines(client, #lines > 0 and table.concat(lines, "\n") or "There's no turf on this map yet.")
	end
})

if (SERVER) then
	util.AddNetworkString("ixMafiaTurfSync")
	util.AddNetworkString("ixMafiaTurfUpdate")
end

ix.util.Include("sv_turf.lua")
ix.util.Include("cl_turf.lua")
