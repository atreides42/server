-- Whitelisted. /PlyWhitelist moves the player's current character in on the spot (and lets
-- them make police characters); Sergeants and up can also invite civilians from the C menu.
FACTION.name = "Police Department"
FACTION.description = "The city's police. Underpaid, outgunned and, sometimes, honest."
FACTION.color = Color(80, 105, 140)
FACTION.isDefault = false
FACTION.isPolice = true
FACTION.isGloballyRecognized = true -- everyone knows a cop: name and face on the scoreboard, name in chat
FACTION.paidByCity = true -- pay comes from the city
FACTION.publicDoors = true -- everyone sees which doors are police doors (plugins/mafiadoors)

FACTION.ranks = {
	{name = "Patrolman", pay = 60, perms = {frisk = true, raid = true, arrest = true}},
	{name = "Detective", pay = 80, perms = {frisk = true, raid = true, arrest = true}},
	{name = "Sergeant", pay = 100, perms = {frisk = true, raid = true, arrest = true, invite = true}},
	{name = "Lieutenant", pay = 130, perms = {frisk = true, raid = true, arrest = true, invite = true, kick = true, promote = true}},
	{name = "Chief", pay = 180}
}

FACTION_POLICE = FACTION.index
