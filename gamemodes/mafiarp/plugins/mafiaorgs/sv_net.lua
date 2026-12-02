--[[
	SERVER ONLY. The family menu's data and buttons.
	The client asks for data, the server decides what to send. Button presses arrive as
	actions and go through exactly the same functions (and checks) as the chat commands.
]]

local REQUEST_COOLDOWN = 1
local ACTION_COOLDOWN = 0.4

local function Throttle(client, key, seconds)
	local now = CurTime()

	if ((client[key] or 0) > now) then
		return true
	end

	client[key] = now + seconds
end

-- Builds the menu data from the database (so offline members are listed) and sends it.
local function SendMenu(client)
	local character = client:GetCharacter()

	if (!character or !(ix.org.IsOrg(character:GetFaction()) or ix.org.IsFamily(character:GetFaction()))) then
		return
	end

	local faction = ix.faction.indices[character:GetFaction()]

	local query = mysql:Select("ix_characters")
		query:Select("id")
		query:Select("name")
		query:Select("mafia_rank")
		query:Select("last_join_time")
		query:Where("faction", faction.uniqueID)
		query:Where("schema", Schema.folder)
		query:Limit(200)
		query:Callback(function(result)
			if (!IsValid(client) or client:GetCharacter() != character) then
				return
			end

			local members = {}

			for _, row in ipairs(istable(result) and result or {}) do
				local id = tonumber(row.id)
				local loaded = ix.char.loaded[id]
				local owner = loaded and loaded:GetPlayer()
				local online = IsValid(owner) and owner:GetCharacter() == loaded

				members[#members + 1] = {
					id = id,
					name = online and loaded:GetName() or row.name,
					rank = ix.org.ClampRank(faction.index, online and loaded:GetRank() or row.mafia_rank),
					online = online,
					seen = tonumber(row.last_join_time) or 0
				}
			end

			local data = {
				faction = faction.index,
				members = members
			}

			if (faction.isFamily) then
				data.holdings = ix.org.GetHoldings(faction.index)
			end

			local compressed = util.Compress(util.TableToJSON(data))

			net.Start("ixMafiaOrgData")
				net.WriteUInt(#compressed, 32)
				net.WriteData(compressed, #compressed)
			net.Send(client)
		end)
	query:Execute()
end

-- What the family controls: turf, business fronts and shops paying protection. Each other
-- plugin is optional, so look each one up only if it's loaded.
function ix.org.GetHoldings(factionIndex)
	local holdings = {}

	for name, state in SortedPairs(ix.turf and ix.turf.state or {}) do
		if (state.owner == factionIndex) then
			holdings[#holdings + 1] = {"Turf", name}
		end
	end

	for _, front in ipairs(ents.FindByClass("ix_mafia_front")) do
		if (front:GetOwnerFaction() == factionIndex) then
			holdings[#holdings + 1] = {"Front", front:GetFrontName()}
		end
	end

	for _, shop in ipairs(ents.FindByClass("ix_mafia_shopkeeper")) do
		if (shop:GetProtector() == factionIndex) then
			holdings[#holdings + 1] = {"Protection", shop:GetShopName()}
		end
	end

	hook.Run("GetMafiaHoldings", factionIndex, holdings) -- other plugins add their own lines
	return holdings
end

-- Re-sends the menu to members who have it open (they told us when they opened it).
function ix.org.RefreshMenus(factionIndex)
	for _, client in player.Iterator() do
		local character = client:GetCharacter()

		if (client.ixMafiaMenuOpen and character and character:GetFaction() == factionIndex) then
			SendMenu(client)
		end
	end
end

net.Receive("ixMafiaOrgRequest", function(_, client)
	client.ixMafiaMenuOpen = net.ReadBool()

	if (client.ixMafiaMenuOpen and !Throttle(client, "ixMafiaNextRequest", REQUEST_COOLDOWN)) then
		SendMenu(client)
	end
end)

local actions = {
	promote = function(client, id) ix.org.ChangeRank(client, id, 1) end,
	demote = function(client, id) ix.org.ChangeRank(client, id, -1) end,
	remove = function(client, id) ix.org.Remove(client, id) end,
	leave = function(client) ix.org.Reply(client, ix.org.Leave(client)) end
}

net.Receive("ixMafiaOrgAction", function(_, client)
	local action = actions[net.ReadString()]
	local id = net.ReadUInt(32)

	if (!action or !client:GetCharacter()) then
		return
	end

	if (Throttle(client, "ixMafiaNextAction", ACTION_COOLDOWN)) then
		client:NotifyLocalized("mafiaSlowDown")
		return
	end

	action(client, id)
end)
