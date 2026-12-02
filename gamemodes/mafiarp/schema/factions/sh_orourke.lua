-- Crime family (guess on the name). Joined only by invitation from a member with "invite".
-- Members are paid out of the family treasury, so an empty treasury means nobody gets paid.
FACTION.name = "O'Rourke Outfit"
FACTION.description = "Irish crew out of the north side. Bootleggers first, everything else second."
FACTION.color = Color(70, 125, 85)
FACTION.isDefault = false
FACTION.isFamily = true
FACTION.startingTreasury = 2500

FACTION.ranks = {
	{name = "Runner", pay = 20},
	{name = "Hand", pay = 45},
	{name = "Crew Chief", pay = 70, perms = {invite = true}},
	{name = "Lieutenant", pay = 100, perms = {invite = true, kick = true, promote = true}},
	{name = "Right Hand", pay = 130, perms = {invite = true, kick = true, promote = true, treasury = true}},
	{name = "Boss", pay = 175}
}

FACTION_OROURKE = FACTION.index
