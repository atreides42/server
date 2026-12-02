-- The Tab scoreboard (plugins/mafiascoreboard): who each viewer gets names and faces for.
local F = {}
for i, f in ipairs(ix.faction.indices) do F[f.uniqueID] = i end
local function P(name) for _, p in ipairs(player.list) do if p:Name() == name then return p, p:GetCharacter() end end end
local admin = P("Admin")
local cop = P("Cop")
local don, donC = P("Don")
local goon, goonC = P("Goon")
local civ, civC = P("Civ")

-- Helix's recognition plugin, as it decides: yourself, globally recognised factions, then the
-- "rgn" list of character ids. Only for these tests (the menus test expects no recognition).
local function Recognition()
	CHARMETA.DoesRecognize = function(self, other)
		local id = type(other) == "table" and other:GetID() or other
		if self.id == id then return true end
		local theirs = ix.char.loaded[id]
		local faction = theirs and ix.faction.indices[theirs:GetFaction()]
		if faction and faction.isGloballyRecognized then return true end
		return (self:GetData("rgn", "")):find("," .. id .. ",", 1, true) ~= nil
	end
end
local function Meet(a, b) a:SetData("rgn", a:GetData("rgn", "") .. "," .. b:GetID() .. ",") end

local function Board(viewer)
	viewer.ixMafiaScoreboardNext = nil
	SimNet("ixMafiaScoreboardRequest", viewer, {})
	local sent = LastNet("ixMafiaScoreboard")
	eq(sent.to, viewer, "sent only to the viewer")
	return sent.data[1]
end
local function Named(list, name) for _, row in ipairs(list.rows) do if row.name == name then return row end end end
local function Hidden(list) local n = 0 for _, row in ipairs(list.rows) do if not row.name then n = n + 1 end end return n end
local function Leaks(list, character)
	for _, row in ipairs(list.rows) do
		if not row.name then
			for k in pairs(row) do if k ~= "ping" then return true end end
		end
	end
	return Named(list, character:GetName()) ~= nil
end

T("scoreboard: strangers are Unknown, police and people you know are named", function()
	for _, p in ipairs(player.list) do p.Ping = p.Ping or function() return 40 end end
	Recognition()
	civC:SetData("rgn", "") donC:SetData("rgn", "")

	local list = Board(civ)
	ok(list.rows[1].you and list.rows[1].name == "Civ", "you first, by name")
	ok(Named(list, "Cop") and Named(list, "Cop").look, "police always named, with a face")
	eq(Named(list, "Cop").org.text, "Patrolman  ·  Police Department", "police org shown")
	ok(not Leaks(list, donC), "the don is a stranger: nothing but ping")
	ok(Hidden(list) >= 2, "strangers counted as Unknown")
	eq(list.total, #player.list)

	Meet(civC, donC)
	list = Board(civ)
	local row = Named(list, "Don")
	ok(row and row.look, "known once recognised")
	ok(not row.org, "knowing his name doesn't tell you his family")
	ok(Named(list, "Don") and list.rows[2].name ~= nil, "known people before strangers")

	-- A family member sees his own family's label on himself; a rival's is hidden.
	list = Board(don)
	ok(list.rows[1].org and list.rows[1].org.text:find("Family"), "own family label")
	ok(not Named(list, "Goon") and not Named(list, "Civ"), "recognition is one way: the don hasn't met Civ")

	-- Staff see everyone, marked when their character wouldn't know them.
	list = Board(admin)
	ok(Named(list, "Goon") and Named(list, "Goon").stranger, "admin sees strangers, marked")
	ok(not Named(list, "Cop").stranger, "police aren't strangers to anyone")

	-- Requests are rate limited.
	local before = #NETLOG
	civ.ixMafiaScoreboardNext = nil
	SimNet("ixMafiaScoreboardRequest", civ, {})
	SimNet("ixMafiaScoreboardRequest", civ, {})
	eq(#NETLOG, before + 1, "second request within the cooldown ignored")

	-- No recognition plugin at all: everyone but police and yourself is hidden.
	CHARMETA.DoesRecognize = nil
	list = Board(civ)
	ok(not Named(list, "Don") and Named(list, "Cop"), "without recognition only police are named")
	civC:SetData("rgn", nil)
end)
