--[[
	Faction doors: look at a door and see which faction it belongs to, if you're allowed to know.

	  sv_doors.lua  SERVER  who owns which door, saving, access, and what each player is told
	  cl_doors.lua  CLIENT  a quiet label under the crosshair, from what the server sent

	Who sees what (decided on the server; a client is only ever sent the doors it may see):
	  - members of a faction see their own faction's doors
	  - doors of a faction with FACTION.publicDoors = true (the police, a government faction when
	    there is one) are shown to everyone
	  - everyone else sees nothing on that door

	Setup: look at a door and /DoorSetFaction <faction>, or /DoorSetFaction with no name to clear it.
	This replaces Helix's own command of that name, because Helix tells every player every faction
	door. Doors set with Helix's version before this plugin are taken over on the next start.
	Members of the owning faction count as having access to the door (Helix's CanPlayerAccessDoor),
	for whatever lock or key system asks. There are no keys here.
]]

PLUGIN.name = "MafiaRP Faction Doors"
PLUGIN.author = "atreides42"
PLUGIN.description = "Shows faction door ownership to the people allowed to see it."

ix.util.Include("sv_doors.lua")
ix.util.Include("cl_doors.lua")
