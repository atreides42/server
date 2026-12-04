-- The C menu and accept / decline cards (schema/sv_interact.lua), and the lines plugins add.
local F = {}
for i, f in ipairs(ix.faction.indices) do F[f.uniqueID] = i end
local function P(name) for _, p in ipairs(player.list) do if p:Name() == name then return p, p:GetCharacter() end end end
local cop, copC = P("Cop")
local don, donC = P("Don")
local goon, goonC = P("Goon")
local civ, civC = P("Civ")
local function reset() for _, p in ipairs(player.list) do p.__notes = {} if not p:Alive() then p:Spawn() end p.ixMafiaBusy = nil end Advance(2) end
local function ids(client)
	local menu = Menu(client)
	local set = {}
	for _, line in ipairs(menu.lines) do set[line.id] = true end
	return set, menu
end

T("menus: what C lists depends on who and what you look at", function()
	reset()
	if ix.law.IsJailed(civ) then ix.law.Unjail(civ, "test") end
	ix.law.Release(civ)
	cop.__pos = Vector(0, 0, 0) civ.__pos = Vector(40, 0, 0) goon.__pos = Vector(60, 0, 0)
	Look(civ)
	local set, menu = ids(cop)
	ok(set.lawFrisk and set.lawCuff and set.lawWanted and set.lawRecord, "police lines on a person")
	ok(not set.lawJail and not set.lawUncuff, "jail and uncuff wait for cuffs")
	eq(menu.title, "Civ") eq(menu.kicker, "PERSON")
	set = ids(goon)
	ok(not set.lawFrisk and not set.lawCuff, "no police lines for a gangster")
	ok(not set.streetRob, "can't rob someone standing up")
	ok(set.cashHand, "anyone with cash can hand some over")
	-- Nothing to do with this person (no cash to hand over): you get your own lines instead.
	local cash = goonC:GetMoney()
	goonC.vars.money = 0
	set, menu = ids(goon)
	goonC.vars.money = cash
	eq(menu.kicker, "YOU") ok(set.guide and set.newsRead, "own lines")
	ok(not set.familyDeposit and not set.familyWithdraw, "no family fund lines")
	-- Too far for a person's lines.
	civ.__pos = Vector(400, 0, 0)
	set, menu = ids(cop)
	eq(menu.kicker, "YOU", "fell back to yourself")
	ok(set.lawRecordAny and set.lawWantedAny and set.evidenceCases, "police self lines")
	ok(not set.contractBoard, "no contract board for police")
	civ.__pos = Vector(40, 0, 0)
end)

T("menus: a line runs only from a menu you were sent, with valid fields", function()
	reset()
	cop.__pos = Vector(0, 0, 0) civ.__pos = Vector(40, 0, 0)
	Look(civ)
	Menu(cop)
	-- Lines that weren't in the menu (not police: the cuff line wasn't offered) are refused.
	Menu(goon)
	eq(ix.interact.Run(goon, "lawCuff", {}), "That menu's out of date. Open it again.")
	-- The person walked off between opening and picking.
	Menu(cop)
	civ.__pos = Vector(900, 0, 0)
	eq(ix.interact.Run(cop, "lawFrisk", {}), "@mafiaTooFar")
	civ.__pos = Vector(40, 0, 0)
	-- Stale after two minutes.
	Menu(cop) Advance(200)
	eq(ix.interact.Run(cop, "lawFrisk", {}), "That menu's out of date. Open it again.")
	-- Fields: required, numbers, choices.
	Look(nil)
	eq(Act(cop, "lawWantedAny", civ:UserID(), ""), "Fill in reason.")
	eq(Act(cop, "lawWantedAny", 99999, "theft"), "That choice isn't on the list any more.")
	ok(not ix.law.IsWanted(civC))
end)

T("menus: department invite is a card the civilian accepts or declines", function()
	reset()
	cop.__pos = Vector(0, 0, 0) civ.__pos = Vector(40, 0, 0)
	copC:SetRank(1)
	Look(civ)
	ok(not ids(cop).orgInvite, "a patrolman can't invite")
	copC:SetRank(4)
	ok(ids(cop).orgInvite, "a lieutenant can")
	local r = Act(cop, "orgInvite")
	ok(r:find("You invited"), r)
	ok(ix.interact.IsAsking(civ), "civilian has a card")
	local card = LastNet("ixMafiaPrompt")
	eq(card.to, civ) eq(card.data[2], true) eq(card.data[3], "Invitation")
	-- A second offer while they're deciding is refused.
	eq(ix.interact.Ask(civ, {}, function() end), false)
	-- Decline.
	r = Answer(civ, false)
	ok(r:find("turned down"), tostring(r))
	eq(civC:GetFaction(), F.citizen)
	ok(Has(cop, "turned down the invitation"), Notes(cop))
	-- Timeout.
	Act(cop, "orgInvite")
	local id = ix.interact.prompts[civ].id
	RunTimer("ixMafiaPrompt." .. id)
	ok(not ix.interact.IsAsking(civ), "card gone")
	ok(Has(civ, "ran out"), Notes(civ))
	-- Accept.
	Act(cop, "orgInvite")
	r = Answer(civ, true)
	ok(r:find("Welcome"), tostring(r))
	eq(civC:GetFaction(), F.police)
	-- An old answer to a card that's gone does nothing.
	SimNet("ixMafiaPromptAnswer", civ, {id, true})
	-- Promote, demote, remove from the menu on them.
	local set = ids(cop)
	ok(set.orgPromote and set.orgRemove and not set.orgDemote, "rank 1: promote and remove only")
	Act(cop, "orgPromote")
	eq(civC:GetRank(), 2)
	ok(ids(cop).orgDemote)
	Act(cop, "orgDemote")
	eq(civC:GetRank(), 1)
	ok(not ids(civ).orgInvite, "a new patrolman can't invite the lieutenant")
	-- Leaving is a card to yourself.
	Look(nil)
	ok(ids(civ).orgLeave)
	Act(civ, "orgLeave")
	ok(ix.interact.IsAsking(civ))
	Answer(civ, false)
	eq(civC:GetFaction(), F.police, "stayed")
	Act(civ, "orgLeave")
	Answer(civ, true)
	eq(civC:GetFaction(), F.citizen, "left")
	copC:SetRank(1)
end)

T("menus: switching character withdraws a card", function()
	reset()
	cop.__pos = Vector(0, 0, 0) civ.__pos = Vector(40, 0, 0)
	civC:SetData("mafiaOrgCooldown", 0)
	copC:SetRank(4)
	Look(civ)
	Act(cop, "orgInvite")
	ok(ix.interact.IsAsking(civ))
	hook.Run("PlayerLoadedCharacter", civ, civC)
	ok(not ix.interact.IsAsking(civ), "withdrawn")
	copC:SetRank(1)
end)

T("menus: bail and records by name, from your own menu", function()
	reset()
	civ.__pos = Vector(30, 0, 0) cop.__pos = Vector(0, 0, 0)
	Look(civ)
	Act(cop, "lawCuff")
	Act(cop, "lawJail", 5, "")
	ok(ix.law.IsJailed(civ), "jailed with no charge given")
	Look(nil)
	goonC:SetMoney(5000)
	local desk = ix.law.jail.release
	goon.__pos = desk and (desk + Vector(10, 0, 0)) or Vector(0, 0, 0)
	local set, menu = ids(goon)
	ok(set.lawBail, "bail offered at the desk")
	local line for _, l in ipairs(menu.lines) do if l.id == "lawBail" then line = l end end
	eq(line.fields[1].choices[1].value, tostring(civ:UserID()))
	ok(line.fields[1].choices[1].label:find("%$"), "shows the bail")
	Act(goon, "lawBail", civ:UserID())
	ok(not ix.law.IsJailed(civ), "bailed")
	local r = Act(cop, "lawRecordAny", civ:UserID())
	ok(Has(cop, "chat:Civ"), "record printed: " .. Notes(cop))
end)
