-- Default starting faction. Everyone begins here. Families are whitelist only (see sh_family.lua).
-- Keep the file name: the faction's ID ("citizen") is saved on every character.
FACTION.name = "Civilian"
FACTION.description = "An ordinary resident of the city."
FACTION.color = Color(150, 140, 125)
FACTION.isDefault = true
FACTION.basePay = 25 -- paid by the city every payroll cycle

FACTION_CITIZEN = FACTION.index
