--[[
	SHARED command, server-side text. /Guide prints what someone in your position can do.
]]

local COMMON = {
	"Off the books: /Rob someone tied up or downed, /Bribe <amount> a cop, /Roll <bet> at a dice table,",
	"  /Numbers <three digits> [bet] at a shopkeeper, /Contract <name> <amount>, /Paper <ad>,",
	"  payphones (E) for tips to the police or calls to your family. Rope ties people up; lockpicks open",
	"  doors, cuffs, cells and other families' stashes. Carry gloves on a job; pick up your casings.",
}

-- Everyone, police included.
local LEGIT = {
	"Legit work: buy a property at its deed sign (E) and hand out keys there. Owners and key holders",
	"  buy ingredients from suppliers (E) and cook at the property's stove (E). Sell the food however",
	"  you like. Cooking gets better with practice; /Cooking shows your skill, /Properties your places.",
}

local ROLES = {
	family = {
		"Family: lean on shopkeepers (E) for protection money and collect the till in person.",
		"  Take turf by standing in it with your crew; it pays the family fund and runs its dice tables.",
		"  Buy business fronts with the fund and wash marked bills there. Order drugs from a dealer (E):",
		"  they're dropped off ten minutes later, and you sell them to people on the street. Buyers",
		"  won't deal with the family. Your stash (E) holds what you don't want on you.",
		"  Anyone in the family can use the fund (Family tab). Someone who /Talks to the police costs you.",
	},
	police = {
		"Police: /Frisk, /Confiscate, /Cuff, /Escort, /Jail <minutes> [reason], /Wanted <name> <reason>.",
		"  Bag shell casings (E) and /Dust for prints; enough evidence names a suspect (/Evidence).",
		"  /Interrogate a cuffed family member for a deal. Informants and solved cases get warrants:",
		"  then raid a family's stash (E) or /Wiretap a payphone. Take statements from shopkeepers and",
		"  look into business fronts (E). /r talks on the radio. /TakeBribe if you dare.",
	},
	civilian = {
		"Civilian: families and the police are whitelisted. Ask staff if you want in.",
		"  Open a bank account with a banker to keep your money off the street.",
		"  Buy drugs off a family and sell them to the right buyer for a profit. Ask around who wants what.",
	}
}

ix.command.Add("Guide", {
	description = "What someone in your position can do around here.",
	OnRun = function(self, client)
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

		return Schema.PrintLines(client, table.concat(lines, "\n"))
	end
})
