--[[
	SHARED, read-only helpers. Everything here only looks things up, so the client can use it
	to label the HUD and menus. Nothing here changes a character.

	A faction becomes an organisation by giving it FACTION.ranks (lowest rank first):
	  {name = "Soldier", pay = 60, perms = {invite = true}}
	Permissions: invite, kick, promote, treasury (withdraw), frisk, raid, arrest (cuff, jail, wanted).
	The top rank always has every permission.

	Families (FACTION.isFamily) have no ranks: they're whitelisted factions an admin adds people
	to. Every member can use the family fund, and nobody can invite, promote or kick.
]]

ix.org = ix.org or {}

ix.org.permissions = {"invite", "kick", "promote", "treasury", "frisk", "raid", "arrest"}

function ix.org.GetFaction(index)
	return ix.faction.indices[index]
end

function ix.org.IsOrg(index)
	local faction = ix.faction.indices[index]
	return faction != nil and istable(faction.ranks) and #faction.ranks > 0
end

function ix.org.IsFamily(index)
	local faction = ix.faction.indices[index]
	return faction != nil and faction.isFamily == true
end

function ix.org.IsPolice(index)
	local faction = ix.faction.indices[index]
	return faction != nil and faction.isPolice == true
end

-- Clamps a stored rank number to the faction's rank list.
function ix.org.ClampRank(index, rank)
	local faction = ix.faction.indices[index]

	if (!faction or !faction.ranks) then
		return 1
	end

	return math.Clamp(math.floor(tonumber(rank) or 1), 1, #faction.ranks)
end

function ix.org.GetRankInfo(character)
	if (!character) then
		return
	end

	local faction = ix.faction.indices[character:GetFaction()]

	if (!faction or !faction.ranks) then
		return
	end

	local rank = ix.org.ClampRank(faction.index, character:GetRank())
	return faction.ranks[rank], rank, faction
end

function ix.org.GetRankName(character)
	local info = ix.org.GetRankInfo(character)
	return info and info.name or nil
end

function ix.org.HasPerm(character, perm)
	local info, rank, faction = ix.org.GetRankInfo(character)

	if (!info) then
		-- Flat families: every member shares the fund, nothing else.
		return perm == "treasury" and character != nil and ix.org.IsFamily(character:GetFaction())
	end

	if (rank == #faction.ranks) then
		return true
	end

	return info.perms != nil and info.perms[perm] == true
end

function ix.org.IsLeader(character)
	local _, rank, faction = ix.org.GetRankInfo(character)
	return faction != nil and rank == #faction.ranks
end

-- Rank within the character's faction (1 = lowest). Networked to everyone so name tags and
-- the scoreboard can show it. Players can't set it at creation: bNoDisplay without OnValidate
-- makes Helix drop it from the creation payload. Column is "mafia_rank" because RANK is a
-- reserved word in MySQL 8.
ix.char.RegisterVar("rank", {
	field = "mafia_rank",
	fieldType = ix.type.number,
	default = 1,
	bNoDisplay = true
})
