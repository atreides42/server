--[[
	Character vars. Helix needs these registered on both server and client so that
	character:GetGender() etc. work everywhere. Only names, defaults and menu order live here.
	All checks are in sv_validation.lua and all drawing is in derma/cl_charmenu.lua.
]]

-- Dropdown fields, in menu order (two columns, left to right).
-- key creates character:Get<Key>(). Don't rename a key once characters exist.
-- The choices for each one are in sv_options.lua.
ix.mafiaChar.choiceFields = {
	{key = "gender", label = "Gender"},
	{key = "race", label = "Race"},
	{key = "nationality", label = "Nationality"},
	{key = "build", label = "Build"},
	{key = "eyes", label = "Eye Color"},
	{key = "hair", label = "Hair Color"},
	{key = "height", label = "Height"}
}

-- Order the stat sliders appear in. Any other Helix attributes you add show after these.
ix.mafiaChar.statOrder = {"spd", "stm", "end", "str"}

ix.char.RegisterVar("age", {
	field = "age",
	fieldType = ix.type.number,
	default = 30,
	index = 2.1,
	category = "description",
	bNoDisplay = true -- drawn by the custom menu, not Helix's
})

for i, info in ipairs(ix.mafiaChar.choiceFields) do
	ix.char.RegisterVar(info.key, {
		field = info.key,
		fieldType = ix.type.string,
		default = "",
		index = 2.2 + i * 0.01,
		category = "description",
		bNoDisplay = true -- drawn by the custom menu, not Helix's
	})
end
