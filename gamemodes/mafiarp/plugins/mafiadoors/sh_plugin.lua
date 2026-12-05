--[[
	Properties: groups of map doors that a faction owns, and can share with other factions or
	sell to them. Looking at a door shows its owner to those allowed to know.

	  sv_doors.lua    SERVER  properties, who owns and shares them, saving, access, what each player is told
	  sv_tool.lua     SERVER  the admin physgun tool and admin commands
	  sv_actions.lua  SERVER  the C menu lines for faction heads: share, stop sharing, sell
	  sv_keypad.lua   SERVER  door codes: admins allow a door one, heads set it, everyone else types it
	  cl_doors.lua    CLIENT  the door label, the tool's glow and hint, the property window

	Setting up (admins, physgun out): R on each door to select it, Shift+R to open the property
	window, name it, pick the owning faction, Save. Shift+R on a door of an existing property
	(with nothing selected) opens that property to rename it, change its owner, add or drop
	doors (R), or delete it. /DoorSetFaction <faction> on a door still works as a shortcut.

	Who sees what (decided on the server; a client is only ever sent what it may see):
	  - members of the owning faction, and of factions it shares the property with
	  - everyone, for factions with FACTION.publicDoors = true (the police)
	  - nobody else

	Heads: a faction's top rank, or a character an admin made head with /FactionSetHead (families
	have no ranks, so they need this). In the C menu a head can let another faction use a
	property, stop that, or sell the property to another faction for a price: an online head of
	that faction gets an accept / decline card, and the money moves from their cash to the
	seller's. A new owner starts with nothing shared.

	Members of the owning faction and of shared factions count as having access to the doors
	(Helix's CanPlayerAccessDoor), for whatever lock or key system asks. There are no keys here.

	Door codes: /DoorKeypad (admins) lets a door take one; the owning faction's head sets it from
	the C menu on the door. It locks itself; members walk in, others type the code, inside opens.
]]

PLUGIN.name = "MafiaRP Properties"
PLUGIN.author = "atreides42"
PLUGIN.description = "Faction-owned properties made of map doors: setup, sharing, selling and door labels."

ix.util.Include("sv_doors.lua")
ix.util.Include("sv_tool.lua")
ix.util.Include("sv_actions.lua")
ix.util.Include("sv_keypad.lua")
ix.util.Include("cl_doors.lua")
