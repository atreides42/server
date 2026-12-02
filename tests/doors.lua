-- Faction doors (plugins/mafiadoors): who is told which faction owns a door.
local F = {}
for i, f in ipairs(ix.faction.indices) do F[f.uniqueID] = i end
local function P(name) for _, p in ipairs(player.list) do if p:Name() == name then return p, p:GetCharacter() end end end
local admin = P("Admin")
local cop = P("Cop")
local don = P("Don")
local goon = P("Goon")
local civ, civC = P("Civ")

local function Door(mapID)
	local door = NewEntityPublic("prop_door_rotating")
	door.__door, door.__mapID = true, mapID
	return door
end
-- What the last door list sent to this player says: [entity index] = faction index.
local function Seen(client)
	for i = #NETLOG, 1, -1 do
		local sent = NETLOG[i]
		if sent.name == "ixMafiaDoorOwners" and sent.to == client then
			local seen, data = {}, sent.data
			eq(#data, 1 + data[1] * 2, "message length")
			for n = 1, data[1] do seen[data[n * 2]] = data[n * 2 + 1] end
			return seen
		end
	end
	return {}
end

local police, family, child, rivals, prop

T("doors: admin gives doors to factions; each player only hears about the ones they may see", function()
	police, family, child, rivals, prop = Door(901), Door(902), Door(903), Door(904), NewEntityPublic("prop_door_rotating")
	prop.__door = true
	-- A Helix double door: 903 opens with 902.
	family.ixChildren = {[903] = true}
	child.ixParent = family
	Look(police) ok(Cmd(admin, "DoorSetFaction", "police"):find("Police Department"), "set police")
	Look(child) ok(Cmd(admin, "DoorSetFaction", "family"):find("belongs to"), "set family through the child door")
	Look(prop) ok(Cmd(admin, "DoorSetFaction", "police"):find("isn't part of the map"), "spawned doors refused")
	Look(civ) eq(Cmd(admin, "DoorSetFaction", "police"), "Look at a door.")
	Look(police) eq(Cmd(admin, "DoorSetFaction", "nobody"), "@invalidFaction")
	eq(ix.mafiaDoors.GetOwner(child).uniqueID, "family", "child shares the parent's owner")

	local seen = Seen(civ)
	eq(seen[police:EntIndex()], F.police, "everyone sees police doors")
	eq(seen[family:EntIndex()], nil, "civilians don't see family doors")
	seen = Seen(don)
	eq(seen[police:EntIndex()], F.police)
	eq(seen[family:EntIndex()], F.family, "members see their own door")
	eq(seen[child:EntIndex()], F.family, "and both halves of a double door")
	seen = Seen(goon)
	eq(seen[family:EntIndex()], nil, "other families see nothing")
	eq(Seen(cop)[family:EntIndex()], nil, "police aren't told either")
end)

T("doors: access, buying, faction changes, clearing", function()
	eq(hook.Run("CanPlayerAccessDoor", don, family, 1), true, "members have access")
	eq(hook.Run("CanPlayerAccessDoor", goon, family, 1), nil, "outsiders don't")

	-- Helix's DoorBuy is wrapped so faction doors can't be bought.
	local bought
	ix.command.Add("DoorBuy", {OnRun = function() bought = true return "bought" end})
	ix.plugin.Get("mafiadoors"):InitializedPlugins()
	Look(family) eq(Cmd(civ, "DoorBuy"), "@dNotAllowedToOwn") ok(not bought, "not bought")
	Look(rivals) eq(Cmd(civ, "DoorBuy"), "bought", "other doors still sell")
	ix.command.list.doorbuy = nil

	-- Joining the family tells you about its doors straight away, and leaving forgets them.
	local old = civC:GetFaction()
	civC:SetFaction(F.family)
	eq(Seen(civ)[family:EntIndex()], F.family, "new member told")
	civC:SetFaction(old)
	eq(Seen(civ)[family:EntIndex()], nil, "ex-member forgets")

	Look(family) ok(Cmd(admin, "DoorSetFaction"):find("no longer"), "cleared")
	eq(ix.mafiaDoors.GetOwner(child), nil)
	eq(Seen(don)[family:EntIndex()], nil, "cleared door sent to nobody")
end)

T("doors: Helix's networked faction doors are taken over and hidden; owners survive a restart", function()
	rivals:SetNetVar("faction", F.rivals)
	rivals.ixFactionID = "rivals"
	hook.Run("LoadData")
	Advance(1)
	eq(rivals:GetNetVar("faction"), nil, "Helix's variable cleared, so nobody else receives it")
	eq(rivals.ixFactionID, nil)
	eq(ix.mafiaDoors.GetOwner(rivals).uniqueID, "rivals", "taken over")
	eq(ix.mafiaDoors.GetOwner(police).uniqueID, "police", "saved owners reloaded")
	eq(Seen(goon)[rivals:EntIndex()], F.rivals)
	eq(Seen(don)[rivals:EntIndex()], nil)
	Look(rivals) Cmd(admin, "DoorSetFaction")
	Look(police) Cmd(admin, "DoorSetFaction")
end)
