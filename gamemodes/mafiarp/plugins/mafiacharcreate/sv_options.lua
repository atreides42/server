--[[
	SERVER ONLY. Dropdown choices for the character creation menu.
	Players' clients never get this file; the server sends just the lists when they join.
	Choices marked "-- guess" are placeholder period options; change them freely.
	Keys must match ix.mafiaChar.choiceFields in sh_vars.lua.
]]

ix.mafiaChar.choices = {
	gender = {"Male", "Female"},
	race = {"White", "Black", "Hispanic", "Asian", "Native American", "Mixed"}, -- guess
	nationality = { -- guess: backgrounds you'd meet in 1990s New Jersey
		"American", "Italian", "Sicilian", "Irish", "Jewish-American", "Polish", "German", "Russian",
		"Albanian", "Greek", "Puerto Rican", "Dominican", "Cuban", "Colombian", "Mexican", "Jamaican",
		"Chinese", "Korean", "Vietnamese", "English", "Canadian"
	},
	build = {"Slim", "Average", "Athletic", "Stocky", "Heavyset"}, -- guess
	eyes = {"Brown", "Dark Brown", "Hazel", "Green", "Blue", "Grey", "Amber"},
	hair = {"Black", "Dark Brown", "Brown", "Light Brown", "Blonde", "Red", "Auburn", "Grey", "White", "Bald"},
	height = { -- guess
		"4'10\"", "4'11\"", "5'0\"", "5'1\"", "5'2\"", "5'3\"", "5'4\"", "5'5\"", "5'6\"", "5'7\"",
		"5'8\"", "5'9\"", "5'10\"", "5'11\"", "6'0\"", "6'1\"", "6'2\"", "6'3\"", "6'4\"", "6'5\"", "6'6\""
	}
}

-- Fast lookup for validation.
ix.mafiaChar.choiceLookup = {}

for key, options in pairs(ix.mafiaChar.choices) do
	local lookup = {}

	for _, option in ipairs(options) do
		lookup[option] = true
	end

	ix.mafiaChar.choiceLookup[key] = lookup
end

-- Helix syncs global net vars to every player as they join.
SetNetVar("mafiaChoices", ix.mafiaChar.choices)
