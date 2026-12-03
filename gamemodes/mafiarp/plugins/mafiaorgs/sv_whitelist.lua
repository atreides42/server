--[[
	SERVER ONLY. Whitelists move characters, so nobody has to make a new one to join a faction.

	  - Whitelisted (/PlyWhitelist, or anything else that calls SetWhitelisted): the player's
	    active character moves into that faction straight away, at the bottom rank.
	  - Unwhitelisted: every character of theirs in that faction goes back to being a civilian,
	    whether it's in use, loaded in the character menu, or only in the database.
	  - A family character whose player lost the whitelist while offline is made a civilian
	    when it's loaded. Police are skipped there: the Chief can bring people in without one.
	  - /PlyTransfer is replaced (see sh_commands.lua) so it goes through the same steps.

	Everything goes through ix.org.Transfer, which also runs FACTION:OnTransferred(character)
	if a faction file defines it.
]]

local PLUGIN = PLUGIN

local function DefaultFaction()
	return ix.faction.indices[FACTION_CITIZEN]
end

-- Moves a character in use to factionIndex. Returns true if it moved, or false and a reason.
function ix.org.Transfer(character, factionIndex, admin)
	local faction = ix.faction.indices[factionIndex]
	local client = character and character:GetPlayer()

	if (!faction) then
		return false, "@invalidFaction"
	end

	if (!IsValid(client) or client:GetCharacter() != character) then
		return false, "That character isn't in use."
	end

	local oldIndex = character:GetFaction()

	if (oldIndex == faction.index) then
		return false, character:GetName() .. " is already in the " .. faction.name .. "."
	end

	-- The faction var's setter fires CharacterVarChanged, which resets the rank (sv_members.lua)
	-- and lets other plugins (doors, turf) catch up.
	character:SetFaction(faction.index)
	character:SetRank(1)

	if (faction.OnTransferred) then
		faction:OnTransferred(character)
	end

	character:Save()

	local old = ix.faction.indices[oldIndex]
	local by = IsValid(admin) and (" by " .. admin:Name()) or ""

	ix.log.Add(client, "mafiaOrg", "was moved from the " .. (old and old.name or "?") .. " to the " .. faction.name .. by .. ".")
	client:Notify("Your character is now in the " .. faction.name .. ".")

	if (!faction.isDefault) then
		ix.org.NotifyOrg(faction.index, character:GetName() .. " joined.", client)
	end

	if (old and !old.isDefault) then
		ix.org.NotifyOrg(old.index, character:GetName() .. " left.")
	end

	ix.org.RefreshMenus(faction.index)
	ix.org.RefreshMenus(oldIndex)

	return true
end

-- Every character of client's in factionIndex goes back to civilian: in use, loaded, or offline.
local function ReleaseAll(client, factionIndex)
	local faction = ix.faction.indices[factionIndex]
	local default = DefaultFaction()

	if (!faction or faction.isDefault or !default) then
		return
	end

	local active = client:GetCharacter()

	if (active and active:GetFaction() == factionIndex) then
		ix.org.Transfer(active, default.index)
	end

	-- Loaded in the character menu but not in use: the faction setter needs the player to be
	-- using it, so set the values directly, as ix.org.Remove does.
	for _, character in pairs(ix.char.loaded) do
		if (character != active and character:GetPlayer() == client and character:GetFaction() == factionIndex) then
			character.vars.faction = default.uniqueID
			character.vars.rank = 1
			character:Save()
		end
	end

	-- The rest live only in the database.
	if (mysql) then
		local query = mysql:Update("ix_characters")
			query:Update("faction", default.uniqueID)
			query:Update("mafia_rank", 1)
			query:Where("steamid", client:SteamID64())
			query:Where("faction", faction.uniqueID)
			query:Where("schema", Schema.folder)
		query:Execute()
	end
end

-- Helix has no hook for whitelist changes, so wrap the setter. The original is kept under its
-- own name so a reload doesn't wrap the wrapper.
local playerMeta = FindMetaTable("Player")

playerMeta.ixMafiaSetWhitelisted = playerMeta.ixMafiaSetWhitelisted or playerMeta.SetWhitelisted

function playerMeta:SetWhitelisted(factionIndex, bWhitelisted)
	local bChanged = self:ixMafiaSetWhitelisted(factionIndex, bWhitelisted)
	local faction = ix.faction.indices[factionIndex]

	if (!bChanged or !faction or faction.isDefault) then
		return bChanged
	end

	if (bWhitelisted) then
		local character = self:GetCharacter()

		if (character and character:GetFaction() != faction.index) then
			ix.org.Transfer(character, faction.index)
		end
	else
		ReleaseAll(self, faction.index)
	end

	return bChanged
end

-- Unwhitelisted while offline (/PlyUnwhitelist by SteamID): catch family characters on load.
function PLUGIN:PlayerLoadedCharacter(client, character)
	local faction = ix.faction.indices[character:GetFaction()]

	if (faction and faction.isFamily and !client:HasWhitelist(faction.index)) then
		ix.org.Transfer(character, FACTION_CITIZEN)
		client:Notify("You're no longer whitelisted for the " .. faction.name .. ".")
	end
end
