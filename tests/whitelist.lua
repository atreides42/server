-- Whitelists move characters (plugins/mafiaorgs/sv_whitelist.lua) and /PlyTransfer goes the same way.
local F = {}
for i, f in ipairs(ix.faction.indices) do F[f.uniqueID] = i end
local function P(name) for _, p in ipairs(player.list) do if p:Name() == name then return p, p:GetCharacter() end end end
local admin = P("Admin")

-- A player who starts with no whitelists at all.
local function Newcomer(name)
	local p, c = MakePlayer(name, F.citizen)
	p.__whitelist = {}
	hook.Run("PlayerLoadedCharacter", p, c)
	return p, c
end

T("whitelist: the active character joins the faction on the spot", function()
	local p, c = Newcomer("Hopeful")
	eq(c:GetFaction(), F.citizen, "starts civilian")

	ok(p:SetWhitelisted(F.family, true), "whitelisted")
	eq(c:GetFaction(), F.family, "moved into the family")
	eq(c:GetRank(), 1, "bottom rank")
	eq(p:Team(), F.family, "team follows")
	ok(Has(p, "now in the " .. ix.faction.indices[F.family].name), "told " .. Notes(p))

	-- Whitelisted again: nothing happens, nothing breaks.
	ok(p:SetWhitelisted(F.family, true), "again")
	eq(c:GetFaction(), F.family, "still in")

	-- A second whitelist moves them on (a cop who becomes a family member, or the other way).
	ok(p:SetWhitelisted(F.police, true), "police too")
	eq(c:GetFaction(), F.police, "moved to the police")
	ok(LastLog():find("Police Department"), "logged: " .. tostring(LastLog()))
end)

T("whitelist: OnTransferred runs on the faction", function()
	local p, c = Newcomer("Hooked")
	local family = ix.faction.indices[F.family]
	local seen
	family.OnTransferred = function(self, character) seen = character end
	p:SetWhitelisted(F.family, true)
	family.OnTransferred = nil
	eq(seen, c, "called with the character")
end)

T("unwhitelist: every character in the faction goes back to civilian", function()
	local p, c = Newcomer("Fired")
	p:SetWhitelisted(F.police, true)
	c:SetRank(3)
	eq(c:GetFaction(), F.police, "in")

	-- A second police character loaded in the menu, not in use.
	local spare = MakeCharacter("Fired Spare", F.police, p)
	spare.vars.rank = 2

	QUERIES = {}
	ok(p:SetWhitelisted(F.police, false), "unwhitelisted")
	eq(c:GetFaction(), F.citizen, "active one out")
	eq(c:GetRank(), 1, "rank reset")
	eq(spare:GetFaction(), F.citizen, "loaded one out")
	eq(spare.vars.rank, 1, "loaded rank reset")

	local q = QUERIES[#QUERIES]
	ok(q and q.kind == "update" and q.table == "ix_characters", "offline ones updated in the database")
	eq(q.sets.faction, "citizen", "to civilian")
	eq(q.wheres.faction, "police", "only police characters")
	eq(q.wheres.steamid, p:SteamID64(), "only theirs")
	ix.char.loaded[spare:GetID()] = nil
end)

T("unwhitelist: other factions' characters stay put", function()
	local p, c = Newcomer("Bystander")
	p:SetWhitelisted(F.family, true)
	p:SetWhitelisted(F.police, false)
	eq(c:GetFaction(), F.family, "still family")
	-- Civilian can't be whitelisted away from.
	p:SetWhitelisted(F.citizen, false)
	eq(c:GetFaction(), F.family, "still family")
end)

T("family character loaded without a whitelist becomes civilian", function()
	local p, c = MakePlayer("Exiled", F.family)
	p.__whitelist = {}
	hook.Run("PlayerLoadedCharacter", p, c)
	eq(c:GetFaction(), F.citizen, "made civilian")
	ok(Has(p, "no longer whitelisted"), "told " .. Notes(p))

	-- Police joined by invite have no whitelist and keep their place.
	local q, qc = MakePlayer("Recruited", F.police)
	q.__whitelist = {}
	hook.Run("PlayerLoadedCharacter", q, qc)
	eq(qc:GetFaction(), F.police, "invited cop stays")
end)

T("PlyTransfer: needs the whitelist, then moves and resets the rank", function()
	local p, c = Newcomer("Moved")
	ok(Cmd(admin, "PlyTransfer", c, "police"):find("isn't whitelisted"), "refused without one")
	eq(c:GetFaction(), F.citizen, "not moved")

	p.__whitelist[F.police] = true -- whitelisted some other way, without being moved
	c:SetRank(4)
	ok(Cmd(admin, "PlyTransfer", c, "police"):find("now in the Police Department"), "moved")
	eq(c:GetFaction(), F.police, "in")
	eq(c:GetRank(), 1, "bottom rank")
	ok(Cmd(admin, "PlyTransfer", c, "police"):find("already"), "already there")
	ok(Cmd(admin, "PlyTransfer", c, "civilian"):find("now in the Civilian"), "back out by name")
	eq(Cmd(admin, "PlyTransfer", c, "nobody"), "@invalidFaction", "bad faction")
	eq(Cmd(p, "PlyTransfer", c, "police"), "@noPerm", "admins only")
end)
