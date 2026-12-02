--[[
	SHARED command, server-side text. /Guide prints what someone in your position can do.
]]

local COMMON = {
	"Off the books: /Rob someone tied up or downed, /Bribe <amount> a cop, /Roll <bet> at a dice table,",
	"  /Numbers <three digits> [bet] at a shopkeeper, /Contract <name> <amount>, /Paper <ad>, /Families,",
	"  payphones (E) for tips to the police or calls to your family. Rope ties people up; lockpicks open",
	"  doors, cuffs, cells and other families' stashes. Carry gloves on a job; pick up your casings.",
}

local ROLES = {
	family = {
		"Family: lean on shopkeepers (E) for protection money and collect the till in person.",
		"  Take turf by standing in it with your crew; it pays the treasury and runs its dice tables.",
		"  Buy business fronts with the treasury and wash marked bills there. Run liquor from warehouses",
		"  (/PickupCrate) to speakeasies. Your stash (E) holds what you don't want on you.",
		"  Respect rises with all of it. Someone who /Talks to the police can cost you everything.",
	},
	police = {
		"Police: /Frisk, /Confiscate, /Cuff, /Escort, /Jail <minutes> [reason], /Wanted <name> <reason>.",
		"  Bag shell casings (E) and /Dust for prints; enough evidence names a suspect (/Evidence).",
		"  /Interrogate a cuffed family member for a deal. Informants and solved cases get warrants:",
		"  then raid a family's stash (E) or /Wiretap a payphone. Take statements from shopkeepers and",
		"  look into business fronts (E). /r talks on the radio. /TakeBribe if you dare.",
	},
	civilian = {
		"Civilian: nobody's asked you yet. Families recruit by /Invite; the police by whitelist.",
		"  Open a bank account with a banker to keep your money off the street.",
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

		return Schema.PrintLines(client, table.concat(lines, "\n"))
	end
})
