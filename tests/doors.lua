-- Properties (plugins/mafiadoors): the admin physgun tool, who is told which faction owns a
-- door, sharing and selling between factions, and loading old saves.
local F = {}
for i, f in ipairs(ix.faction.indices) do F[f.uniqueID] = i end
local function P(name) for _, p in ipairs(player.list) do if p:Name() == name then return p, p:GetCharacter() end end end
local admin = P("Admin")
local cop = P("Cop")
local don, donC = P("Don")
local goon, goonC = P("Goon")
local civ, civC = P("Civ")
local function reset() for _, p in ipairs(player.list) do p.__notes = {} if ix.interact.IsAsking(p) then ix.interact.Cancel(p) end end Advance(2) end

local function Door(mapID)
	local door = NewEntityPublic("prop_door_rotating")
	door.__door, door.__mapID = true, mapID
	return door
end
-- What the last property list sent to this player says: [entity index] = {faction index, name, shared}.
local function Seen(client)
	for i = #NETLOG, 1, -1 do
		local sent = NETLOG[i]
		if sent.name == "ixMafiaDoorOwners" and sent.to == client then
			local seen, data, n = {}, sent.data, 2
			for _ = 1, data[1] do
				local info = {data[n], data[n + 1], data[n + 2]}
				local count = data[n + 3]
				for k = 1, count do seen[data[n + 3 + k]] = info end
				n = n + 4 + count
			end
			eq(#data, n - 1, "message length")
			return seen
		end
	end
	return {}
end
local function Owner(client, door) local info = Seen(client)[door:EntIndex()] return info and info[1] end
local physgun = {GetClass = function() return "weapon_physgun" end}
local function Key(client, shift) client.__keys = {[IN_SPEED] = shift} client.ixMafiaNextPropKey = nil hook.Run("KeyPress", client, IN_RELOAD) client.__keys = nil end
local function Save(client, request) client.ixMafiaNextPropSave = nil SimNet("ixMafiaPropEditorSave", client, {request}) end

local police, front, back, child, rivals, spawned
local pizzeria

T("doors: admin groups doors into a property with the physgun and gives it to a faction", function()
	reset()
	police, front, back, child, rivals = Door(901), Door(902), Door(905), Door(903), Door(904)
	spawned = NewEntityPublic("prop_door_rotating") spawned.__door = true
	-- A Helix double door: 903 opens with 902.
	front.ixChildren = {[903] = true}
	child.ixParent = front

	-- Not an admin, or no physgun: R does nothing.
	Look(front) Key(civ) eq(civ.ixMafiaPropSel, nil, "not for players")
	Key(admin) eq(admin.ixMafiaPropSel, nil, "needs the physgun")
	admin.__weapon = physgun

	Key(admin, true) ok(Has(admin, "Select some doors first"), Notes(admin))
	Look(child) Key(admin) -- through the child half: the parent is what's saved
	ok(admin.ixMafiaPropSel[902], "selected")
	Look(back) Key(admin)
	Look(spawned) Key(admin) ok(Has(admin, "isn't part of the map"), Notes(admin))
	local glow = LastNet("ixMafiaPropSelection")
	eq(glow.to, admin) eq(glow.data[1], 3, "both halves of the double door and the back door glow")
	Look(back) Key(admin) Key(admin) -- out and back in
	eq(table.Count(admin.ixMafiaPropSel), 2)

	Look(nil) Key(admin, true)
	local editor = LastNet("ixMafiaPropEditor")
	eq(editor.to, admin) eq(editor.data[1].existing, false) eq(editor.data[1].doors, 2)
	Save(admin, {action = "save", name = "", faction = "family"})
	ok(Has(admin, "Give the property a name"), Notes(admin))
	Key(admin, true)
	Save(admin, {action = "save", name = "Vito's Pizzeria", faction = "nonsense"})
	ok(Has(admin, "@invalidFaction"), Notes(admin))
	Key(admin, true)
	Save(admin, {action = "save", name = "Vito's Pizzeria", faction = "family"})
	ok(Has(admin, "Vito's Pizzeria saved: 2 doors, owned by The Family"), Notes(admin))
	pizzeria = ix.mafiaDoors.ForDoor(child)
	ok(pizzeria and pizzeria.faction == "family", "property made")
	eq(table.Count(admin.ixMafiaPropSel), 0, "selection cleared")
	-- The window can't be replayed once used.
	Save(admin, {action = "save", name = "Again", faction = "rivals"})
	eq(pizzeria.name, "Vito's Pizzeria")
	-- Players can't send it at all.
	civ.ixMafiaPropEditing = 0 Save(civ, {action = "delete"}) civ.ixMafiaPropEditing = nil
	ok(ix.mafiaDoors.Get(pizzeria.id), "still there")

	-- The typed shortcut still works for a lone door.
	Look(police) ok(Cmd(admin, "DoorSetFaction", "police"):find("Police Department"), "set police")
	Look(civ) eq(Cmd(admin, "DoorSetFaction", "police"), "Look at a door.")
	Look(police) eq(Cmd(admin, "DoorSetFaction", "nobody"), "@invalidFaction")
	Look(spawned) ok(Cmd(admin, "DoorSetFaction", "police"):find("isn't part of the map"))
	Look(nil)
end)

T("doors: each player only hears about the properties they may see", function()
	reset()
	eq(Owner(civ, police), F.police, "everyone sees police doors")
	eq(Owner(civ, front), nil, "civilians don't see family doors")
	eq(Owner(don, front), F.family, "members see their own doors")
	eq(Owner(don, child), F.family, "both halves of a double door")
	eq(Seen(don)[back:EntIndex()][2], "Vito's Pizzeria", "and the place's name")
	eq(Owner(goon, front), nil, "other families see nothing")
	eq(Owner(cop, front), nil, "police aren't told either")
	eq(hook.Run("CanPlayerAccessDoor", don, back, 1), true, "members have access")
	eq(hook.Run("CanPlayerAccessDoor", goon, back, 1), nil, "outsiders don't")
	-- Joining tells you straight away, leaving forgets.
	local old = civC:GetFaction()
	civC:SetFaction(F.family)
	eq(Owner(civ, front), F.family, "new member told")
	civC:SetFaction(old)
	eq(Owner(civ, front), nil, "ex-member forgets")
	-- Helix's DoorBuy refuses property doors.
	local bought
	ix.command.Add("DoorBuy", {OnRun = function() bought = true return "bought" end})
	ix.plugin.Get("mafiadoors"):InitializedPlugins()
	Look(back) eq(Cmd(civ, "DoorBuy"), "@dNotAllowedToOwn") ok(not bought, "not bought")
	Look(rivals) eq(Cmd(civ, "DoorBuy"), "bought", "other doors still sell")
	ix.command.list.doorbuy = nil
	Look(nil)
end)

T("doors: heads share a property with another faction and take it back", function()
	reset()
	eq(Act(don, "propertyShare"), "NOTLISTED", "families need a head")
	eq(Act(don, "propertyList") ~= "NOTLISTED", true, "members can list their places")
	ok(Has(don, "Vito's Pizzeria, 2 doors."), Notes(don))
	ok(Cmd(admin, "FactionSetHead", donC):find("now runs"), "admin makes a head")
	Act(don, "propertyShare", pizzeria.id, "family")
	ok(Has(don, "Pick another faction") or Has(don, "isn't on the list"), Notes(don))
	eq(Act(don, "propertyShare", pizzeria.id, "rivals"), "Rivals can use Vito's Pizzeria's doors now.")
	eq(Owner(goon, back), F.family, "guests are told")
	eq(Seen(goon)[back:EntIndex()][3], true, "as guests")
	eq(hook.Run("CanPlayerAccessDoor", goon, back, 1), true, "and get in")
	eq(Act(don, "propertyShare", pizzeria.id, "rivals"), "Rivals can already use Vito's Pizzeria.")
	Act(goon, "propertyList") ok(Has(goon, "lent to you by The Family"), Notes(goon))
	eq(Act(goon, "propertyUnshare"), "NOTLISTED", "guests can't unshare")
	eq(Act(don, "propertyUnshare", pizzeria.id .. ":rivals"), "Rivals can't use Vito's Pizzeria any more.")
	eq(Owner(goon, back), nil, "forgotten")
	eq(Act(don, "propertyUnshare"), "NOTLISTED", "nothing left to unshare")
end)

T("doors: a head sells a property to another faction's head", function()
	reset()
	ix.mafiaDoors.SetShared(pizzeria, ix.faction.teams.police, true)
	-- No head online for the rivals: they aren't offered.
	local line = Listed(don, "propertySell")
	for _, c in ipairs(line.fields[2].choices) do ok(c.value ~= "rivals", "rivals have no head") end
	Cmd(admin, "FactionSetHead", goonC)
	donC:SetMoney(0) goonC:SetMoney(500)
	eq(Act(don, "propertySell", pizzeria.id, "rivals", 400), "You offered Vito's Pizzeria to Rivals for $400.")
	ok(ix.interact.IsAsking(goon), "the buyer gets a card")
	eq(Act(don, "propertySell", pizzeria.id, "rivals", 1), "You're already offering Vito's Pizzeria to someone.")
	eq(Answer(goon, false), nil)
	ok(Has(don, "won't buy"), Notes(don))
	eq(pizzeria.faction, "family", "still theirs")
	-- Too poor when it comes to it.
	Act(don, "propertySell", pizzeria.id, "rivals", 900)
	eq(Answer(goon, true), "You need $900 on you.")
	eq(pizzeria.faction, "family")
	-- The real deal.
	Act(don, "propertySell", pizzeria.id, "rivals", 400)
	eq(Answer(goon, true), "Vito's Pizzeria belongs to Rivals now.")
	eq(goonC:GetMoney(), 100) eq(donC:GetMoney(), 400)
	eq(pizzeria.faction, "rivals")
	ok(table.IsEmpty(pizzeria.shared), "a new owner starts with nothing shared")
	eq(Owner(goon, front), F.rivals) eq(Owner(don, front), nil, "sellers forget it")
	eq(Act(don, "propertySell"), "NOTLISTED", "nothing left to sell")
	-- The seller lost the right to sell while the buyer was thinking.
	Act(goon, "propertySell", pizzeria.id, "family", 0)
	Cmd(admin, "FactionSetHead", goonC)
	eq(Answer(don, true), "The deal fell through.")
	eq(pizzeria.faction, "rivals")
	Cmd(admin, "FactionSetHead", goonC)
end)

T("doors: editing an existing property; deleting it", function()
	reset()
	admin.__weapon = physgun
	Look(back) Key(admin, true) -- nothing selected: opens the property and selects its doors
	local editor = LastNet("ixMafiaPropEditor").data[1]
	eq(editor.existing, true) eq(editor.name, "Vito's Pizzeria") eq(editor.faction, "rivals")
	eq(table.Count(admin.ixMafiaPropSel), 2)
	Look(back) Key(admin) Look(police) Key(admin) -- drop the back door, take the police door
	Look(nil) Key(admin, true)
	Save(admin, {action = "save", name = "Vito's", faction = "rivals"})
	eq(pizzeria.name, "Vito's")
	eq(ix.mafiaDoors.ForDoor(back), nil, "dropped door belongs to nobody")
	eq(ix.mafiaDoors.ForDoor(police), pizzeria, "door moved over")
	local count = 0 for _ in pairs(ix.mafiaDoors.All()) do count = count + 1 end
	eq(count, 1, "the police door's old property was empty, so it's gone")
	Cmd(admin, "PropertyList") ok(Has(admin, "Vito's: Rivals, 2 doors"), Notes(admin))
	Look(front) Key(admin, true)
	Save(admin, {action = "delete"})
	eq(ix.mafiaDoors.ForDoor(front), nil, "deleted")
	eq(Owner(goon, front), nil)
	admin.__weapon = nil Look(nil)
end)

T("doors: old saves and Helix's networked faction doors become properties; restarts keep them", function()
	reset()
	DATA.mafiadoors = {{id = 905, faction = "police"}, {id = 999, faction = "gone"}}
	rivals:SetNetVar("faction", F.rivals)
	rivals.ixFactionID = "rivals"
	hook.Run("LoadData")
	Advance(1)
	eq(ix.mafiaDoors.GetOwner(back).uniqueID, "police", "old per-door save")
	eq(rivals:GetNetVar("faction"), nil, "Helix's variable cleared, so nobody else receives it")
	eq(rivals.ixFactionID, nil)
	eq(ix.mafiaDoors.GetOwner(rivals).uniqueID, "rivals", "taken over")
	eq(Owner(goon, rivals), F.rivals) eq(Owner(don, rivals), nil)
	-- Share, save, reload.
	local property = ix.mafiaDoors.ForDoor(rivals)
	ix.mafiaDoors.SetShared(property, ix.faction.teams.family, true)
	hook.Run("LoadData") Advance(1)
	property = ix.mafiaDoors.ForDoor(rivals)
	ok(property and property.shared.family, "sharing survives a restart")
	eq(Owner(don, rivals), F.rivals)
	for _, p in pairs(table.Copy(ix.mafiaDoors.All())) do ix.mafiaDoors.Remove(ix.mafiaDoors.Get(p.id)) end
	Cmd(admin, "FactionSetHead", donC)
end)
