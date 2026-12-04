--[[
	"What can I do here?" in the C menu: what someone in your position can do around here.
	Press C looking at nothing for your own lines, at a person for theirs, at an object for its.
]]

local COMMON = {
	"Off the books (C menu): rob someone tied up, hold out an envelope to a cop, roll at a",
	"  dice table, play the numbers at a shopkeeper, put out a contract, place an ad in the paper,",
	"  payphones (E) for tips to the police or calls to your family. Zip ties tie people up; a bandage gets",
	"  someone who's down back on their feet; lockpicks open",
	"  doors, cuffs, cells and other families' stashes. Carry gloves on a job; pick up your casings.",
}

-- Everyone, police included.
local LEGIT = {
	"Legit work: if your faction owns a place with a kitchen, buy ingredients from suppliers (E) and",
	"  cook at its stove (E). Sell the food however you like. Cooking gets better with practice;",
	"  the C menu shows your skill and your faction's places.",
}

local ROLES = {
	family = {
		"Family: lean on shopkeepers (E) for protection money and collect the till in person.",
		"  Take turf by standing in it with your crew; it pays whoever's online and runs its dice tables.",
		"  Buy business fronts with your own money and wash marked bills there. Order drugs from a dealer (E):",
		"  they're dropped off ten minutes later, and you sell them to people on the street. Buyers",
		"  won't deal with the family. Your stash (E) holds what you don't want on you.",
		"  Someone who talks to the police costs you.",
	},
	police = {
		"Police: press C on someone to frisk, cuff, lead, book into jail or put on the wanted list.",
		"  Bag shell casings (E) and dust things for prints (C); enough evidence names a suspect (case files).",
		"  Offer a cuffed family member a deal to talk. Informants and solved cases get warrants:",
		"  then raid a family's stash (E) or tap a payphone (C). Take statements from shopkeepers and",
		"  look into business fronts (E). /r talks on the radio. Take an envelope if you dare.",
	},
	civilian = {
		"Civilian: families and the police are whitelisted. Ask staff if you want in.",
		"  Open a bank account with a banker to keep your money off the street.",
		"  Buy drugs off a family and sell them to the right buyer for a profit. Ask around who wants what.",
	}
}

ix.interact.Add("guide", {
	target = "self",
	section = "Notes",
	order = 10,
	label = "What can I do here?",
	Show = function() return true end,
	Run = function(client)
		local character = client:GetCharacter()
		local faction = character and ix.faction.indices[character:GetFaction()]
		local role = faction and (faction.isFamily and "family" or faction.isPolice and "police") or "civilian"
		local lines = {}

		for _, line in ipairs(ROLES[role]) do
			lines[#lines + 1] = line
		end

		if (role != "police") then
			for _, line in ipairs(COMMON) do
				lines[#lines + 1] = line
			end
		end

		for _, line in ipairs(LEGIT) do
			lines[#lines + 1] = line
		end

		return table.concat(lines, "\n")
	end
})
