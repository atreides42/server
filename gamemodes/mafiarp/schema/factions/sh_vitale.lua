-- Crime family (guess on the name). Joined only by invitation from a member with "invite".
-- Members are paid out of the family treasury, so an empty treasury means nobody gets paid.
FACTION.name = "Vitale Family"
FACTION.description = "An old Sicilian family that runs the docks and the numbers."
FACTION.color = Color(150, 60, 55)
FACTION.isDefault = false
FACTION.isFamily = true
FACTION.startingTreasury = 2500

FACTION.ranks = {
	{name = "Associate", pay = 20},
	{name = "Soldier", pay = 45},
	{name = "Caporegime", pay = 70, perms = {invite = true}},
	{name = "Consigliere", pay = 100, perms = {invite = true, kick = true, promote = true}},
	{name = "Underboss", pay = 130, perms = {invite = true, kick = true, promote = true, treasury = true}},
	{name = "Don", pay = 175}
}

FACTION_VITALE = FACTION.index
