--[[
	SERVER ONLY. Joining, leaving, promotions and removals.
	Every entry point checks the acting character's rank and permissions again, whether the
	request came from a chat command or from a button in the menu.
	Offline characters (not loaded on the server) are changed straight in the database.
]]

local PLUGIN = PLUGIN

ix.org.invites = ix.org.invites or {} -- [character id] = {faction, inviter name, expires}

ix.log.AddType("mafiaOrg", function(client, text)
	return string.format("%s %s", IsValid(client) and client:Name() or "The server", text)
end)

local function DefaultFaction()
	return ix.faction.indices[FACTION_CITIZEN]
end

-- Faction changed by anything (us, /PlyTransfer, plugins): start at the bottom rank.
function PLUGIN:CharacterVarChanged(character, key, oldValue, value)
	if (key == "faction" and oldValue != value) then
		character:SetRank(1)
		ix.org.invites[character:GetID()] = nil
		character:SetData("mafiaMade", nil) -- made in one family means nothing to the next

		-- New family members need the balance for the HUD and menu straight away.
		local client = character:GetPlayer()
		local faction = ix.faction.indices[value]

		if (IsValid(client) and faction and faction.isFamily and ix.org.SendBalanceTo) then
			ix.org.SendBalanceTo(client, faction.uniqueID)
		end
	end
end

-- Messages starting with "@" are language keys.
function ix.org.Reply(client, message)
	if (!message or !IsValid(client)) then
		return
	end

	if (message:sub(1, 1) == "@") then
		client:NotifyLocalized(message:sub(2))
	else
		client:Notify(message)
	end
end

local function NotifyOrg(factionIndex, text, except)
	for _, client in player.Iterator() do
		local character = client:GetCharacter()

		if (client != except and character and character:GetFaction() == factionIndex) then
			client:Notify(text)
		end
	end
end

ix.org.NotifyOrg = NotifyOrg

-- Returns an error string if actor can't do `perm` to someone of targetRank in targetFaction.
local function CheckAuthority(actor, targetFaction, targetRank, perm)
	if (!ix.org.IsOrg(actor:GetFaction())) then
		return "@mafiaNoOrg"
	end

	if (actor:GetFaction() != targetFaction) then
		return "They aren't in your organisation."
	end

	if (!ix.org.HasPerm(actor, perm)) then
		return "@mafiaNoPerm"
	end

	local _, actorRank = ix.org.GetRankInfo(actor)

	if (targetRank >= actorRank) then
		return "You can only manage people below your rank."
	end
end

--[[ Invitations ]]

function ix.org.Invite(client, target)
	local actor, character = client:GetCharacter(), target:GetCharacter()

	if (!actor or !character) then
		return "That player has no character loaded."
	end

	if (client == target) then
		return "You can't invite yourself."
	end

	local faction = ix.faction.indices[actor:GetFaction()]

	if (!ix.org.IsOrg(actor:GetFaction())) then
		return "@mafiaNoOrg"
	end

	if (!ix.org.HasPerm(actor, "invite")) then
		return "@mafiaNoPerm"
	end

	if (character:GetFaction() != FACTION_CITIZEN) then
		return target:Name() .. " has to be a civilian first."
	end

	if (character:GetData("mafiaOrgCooldown", 0) > os.time()) then
		return target:Name() .. " left an organisation recently and can't join yet."
	end

	if (client:GetPos():DistToSqr(target:GetPos()) > 300 * 300) then
		return "@mafiaTooFar"
	end

	local seconds = ix.config.Get("mafiaInviteTime", 60)

	ix.org.invites[character:GetID()] = {
		faction = faction.index,
		inviter = actor:GetName(),
		expires = CurTime() + seconds
	}

	net.Start("ixMafiaInvite")
		net.WriteBool(true)
		net.WriteUInt(faction.index, 8)
		net.WriteString(actor:GetName())
		net.WriteUInt(seconds, 16)
	net.Send(target)

	return "You invited " .. character:GetName() .. " to the " .. faction.name .. "."
end

local function HideInvite(client)
	net.Start("ixMafiaInvite")
		net.WriteBool(false)
	net.Send(client)
end

function ix.org.AnswerInvite(client, bAccept)
	local character = client:GetCharacter()
	local invite = character and ix.org.invites[character:GetID()]

	if (!invite or invite.expires < CurTime()) then
		if (character) then
			ix.org.invites[character:GetID()] = nil
		end

		HideInvite(client)
		return "You have no invitation waiting."
	end

	ix.org.invites[character:GetID()] = nil
	HideInvite(client)

	local faction = ix.faction.indices[invite.faction]

	if (!bAccept) then
		NotifyOrg(invite.faction, character:GetName() .. " turned down the invitation.")
		return "You turned down the " .. faction.name .. "."
	end

	if (character:GetFaction() != FACTION_CITIZEN) then
		return "You have to be a civilian to join."
	end

	character:SetFaction(faction.index)
	character:SetRank(1)
	character:Save()

	ix.log.Add(client, "mafiaOrg", "joined the " .. faction.name .. " (invited by " .. invite.inviter .. ").")
	NotifyOrg(faction.index, character:GetName() .. " joined as " .. faction.ranks[1].name .. ".", client)

	return "Welcome to the " .. faction.name .. "."
end

function ix.org.Leave(client)
	local character = client:GetCharacter()

	if (!character or !ix.org.IsOrg(character:GetFaction())) then
		return "@mafiaNoOrg"
	end

	if (ix.org.IsLeader(character)) then
		return "The leader can't walk away. An admin has to hand the position over first."
	end

	local faction = ix.faction.indices[character:GetFaction()]

	character:SetFaction(DefaultFaction().index)
	character:SetData("mafiaOrgCooldown", os.time() + ix.config.Get("mafiaLeaveCooldown", 900))
	character:Save()

	ix.log.Add(client, "mafiaOrg", "left the " .. faction.name .. ".")
	NotifyOrg(faction.index, character:GetName() .. " left.")

	return "You left the " .. faction.name .. "."
end

--[[ Rank changes and removals. Work on any character ID, online or not. ]]

-- Calls back with {faction = index, rank, name, character = loaded char or nil} or nil.
local function GetCharInfo(id, callback)
	local character = ix.char.loaded[id]

	if (character) then
		callback({faction = character:GetFaction(), rank = character:GetRank(), name = character:GetName(), character = character})
		return
	end

	local query = mysql:Select("ix_characters")
		query:Select("faction")
		query:Select("mafia_rank")
		query:Select("name")
		query:Where("id", id)
		query:Where("schema", Schema.folder)
		query:Limit(1)
		query:Callback(function(result)
			local row = istable(result) and result[1]
			local faction = row and ix.faction.teams[row.faction]

			if (!faction) then
				callback(nil)
				return
			end

			callback({faction = faction.index, rank = tonumber(row.mafia_rank) or 1, name = row.name})
		end)
	query:Execute()
end

local function IsActive(character)
	local client = character and character:GetPlayer()
	return IsValid(client) and client:GetCharacter() == character
end

local function WriteOffline(id, fields)
	local query = mysql:Update("ix_characters")

	for key, value in pairs(fields) do
		query:Update(key, value)
	end

	query:Where("id", id)
	query:Where("schema", Schema.folder)
	query:Execute()
end

-- delta is +1 (promote) or -1 (demote). Result message goes to `client`.
function ix.org.ChangeRank(client, id, delta)
	local actor = client:GetCharacter()

	if (!actor) then
		return
	end

	if (id == actor:GetID()) then
		client:Notify("You can't change your own rank.")
		return
	end

	GetCharInfo(id, function(info)
		-- The actor may have switched characters or disconnected while the query ran.
		if (!IsValid(client) or client:GetCharacter() != actor) then
			return
		end

		if (!info) then
			client:Notify("That character doesn't exist.")
			return
		end

		local err = CheckAuthority(actor, info.faction, info.rank, "promote")

		if (err) then
			ix.org.Reply(client, err)
			return
		end

		local faction = ix.faction.indices[info.faction]
		local _, actorRank = ix.org.GetRankInfo(actor)
		local newRank = info.rank + delta

		if (newRank < 1) then
			client:Notify(info.name .. " is already the lowest rank. Remove them instead.")
			return
		end

		if (newRank >= actorRank) then
			client:Notify("You can only promote people to below your own rank.")
			return
		end

		-- Families only promote an Associate who has made their bones (a rival killed or a
		-- contract finished), and only while they're around to be vouched for.
		if (delta > 0 and info.rank == 1 and faction.isFamily and ix.config.Get("mafiaMadeRequired", true)) then
			if (!IsActive(info.character)) then
				client:Notify(info.name .. " has to be around for that.")
				return
			end

			if (!info.character:GetData("mafiaMade")) then
				client:Notify(info.name .. " hasn't made their bones yet.")
				return
			end
		end

		if (info.character) then
			info.character:SetRank(newRank)
		end

		if (!IsActive(info.character)) then
			WriteOffline(id, {mafia_rank = newRank})
		end

		local verb = delta > 0 and "promoted" or "demoted"
		local rankName = faction.ranks[newRank].name

		ix.log.Add(client, "mafiaOrg", verb .. " " .. info.name .. " to " .. rankName .. " in the " .. faction.name .. ".")
		NotifyOrg(faction.index, actor:GetName() .. " " .. verb .. " " .. info.name .. " to " .. rankName .. ".")
		ix.org.RefreshMenus(faction.index)
	end)
end

-- Marks a family member as made: they can now be promoted past Associate. Other plugins call it.
function ix.org.MakeBones(character, how)
	local faction = ix.faction.indices[character:GetFaction()]

	if (!faction or !faction.isFamily or character:GetData("mafiaMade")) then
		return
	end

	character:SetData("mafiaMade", true)

	local client = character:GetPlayer()

	if (IsValid(client)) then
		client:Notify("You've made your bones. The family can bring you up now.")
	end

	NotifyOrg(faction.index, character:GetName() .. " made their bones (" .. how .. ").", client)
end

function ix.org.Remove(client, id)
	local actor = client:GetCharacter()

	if (!actor) then
		return
	end

	if (id == actor:GetID()) then
		client:Notify("Use /LeaveOrg to leave.")
		return
	end

	GetCharInfo(id, function(info)
		if (!IsValid(client) or client:GetCharacter() != actor) then
			return
		end

		if (!info) then
			client:Notify("That character doesn't exist.")
			return
		end

		local err = CheckAuthority(actor, info.faction, info.rank, "kick")

		if (err) then
			ix.org.Reply(client, err)
			return
		end

		local faction = ix.faction.indices[info.faction]
		local default = DefaultFaction()
		local cooldown = os.time() + ix.config.Get("mafiaLeaveCooldown", 900)

		if (IsActive(info.character)) then
			info.character:SetFaction(default.index)
			info.character:SetData("mafiaOrgCooldown", cooldown)
			info.character:GetPlayer():Notify("You were removed from the " .. faction.name .. ".")
		else
			if (info.character) then
				-- Loaded but not in use: the faction setter needs a player, so set the value directly.
				info.character.vars.faction = default.uniqueID
				info.character.vars.rank = 1
				info.character:SetData("mafiaOrgCooldown", cooldown)
				info.character:Save()
			else
				-- Offline: only the columns we own. The cooldown is skipped for characters that
				-- aren't loaded because it lives in the data blob.
				WriteOffline(id, {faction = default.uniqueID, mafia_rank = 1})
			end
		end

		ix.log.Add(client, "mafiaOrg", "removed " .. info.name .. " from the " .. faction.name .. ".")
		NotifyOrg(faction.index, actor:GetName() .. " removed " .. info.name .. ".")
		ix.org.RefreshMenus(faction.index)
	end)
end

-- Expired invites are cleaned up whenever someone answers; this catches the rest.
timer.Create("ixMafiaInviteCleanup", 60, 0, function()
	local now = CurTime()

	for id, invite in pairs(ix.org.invites) do
		if (invite.expires < now) then
			ix.org.invites[id] = nil
		end
	end
end)
