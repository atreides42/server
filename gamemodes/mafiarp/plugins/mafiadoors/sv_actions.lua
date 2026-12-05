--[[
	SERVER ONLY. Property lines in the C menu (see schema/sh_interact.lua).
	  Everyone in a faction that owns or shares a property: a list of them.
	  The faction's head (its top rank, or whoever an admin made head with /FactionSetHead):
	    - let another faction use a property's doors, or stop letting them
	    - sell a property to another faction: their head gets an accept / decline card, and on
	      accepting the price moves from the buyer's cash on hand to the seller's
]]

local SALE_SECONDS = 60

-- Runs the faction's properties: the top rank, or someone an admin made head.
function ix.mafiaDoors.IsHead(character)
	return character != nil and (character:GetData("mafiaHead", false) == true or ix.org.IsLeader(character))
end

local function Owned(client)
	local character = client:GetCharacter()

	return character and ix.mafiaDoors.OwnedBy(character:GetFaction()) or {}
end

local function IsRunningOwned(client)
	return ix.mafiaDoors.IsHead(client:GetCharacter()) and #Owned(client) > 0
end

local function PropertyChoices(client)
	local list = {}

	for _, property in ipairs(Owned(client)) do
		list[#list + 1] = {value = property.id, label = property.name}
	end

	return list
end

local function OtherFactions(client, filter)
	local mine = client:GetCharacter():GetFaction()
	local list = {}

	for _, faction in ipairs(ix.faction.indices) do
		if (faction.index != mine and (!filter or filter(faction))) then
			list[#list + 1] = {value = faction.uniqueID, label = faction.name}
		end
	end

	return list
end

-- A property of the client's faction, by the id from a choice field.
local function MyProperty(client, id)
	local property = ix.mafiaDoors.Get(id)

	if (!property or !ix.mafiaDoors.IsOwner(client:GetCharacter(), property)) then
		return nil, "That isn't your faction's any more."
	end

	return property
end

-- The heads of a faction who are online and not already deciding something.
local function OnlineHeads(faction, bFree)
	local list = {}

	for _, other in player.Iterator() do
		local character = other:GetCharacter()

		if (character and character:GetFaction() == faction.index and ix.mafiaDoors.IsHead(character)
			and (!bFree or !ix.interact.IsAsking(other))) then
			list[#list + 1] = other
		end
	end

	return list
end

ix.interact.Add("propertyList", {
	target = "self",
	section = "Property",
	order = 10,
	label = "Your faction's places",
	Show = function(client)
		local character = client:GetCharacter()

		for _, property in pairs(ix.mafiaDoors.All()) do
			if (ix.mafiaDoors.CanEnter(character, property)) then
				return true
			end
		end

		return false
	end,
	Run = function(client)
		local character = client:GetCharacter()
		local lines = {}

		for _, property in SortedPairs(ix.mafiaDoors.All()) do
			if (ix.mafiaDoors.IsOwner(character, property)) then
				local shared = {}

				for uniqueID in pairs(property.shared) do
					shared[#shared + 1] = ix.faction.teams[uniqueID].name
				end

				table.sort(shared)

				-- Door codes (sv_keypad.lua), for the owning faction's eyes only.
				local codes, seen = {}, {}

				for _, door in ipairs(ix.mafiaDoors.Entities(property)) do
					local code = ix.mafiaDoors.KeypadCode(door)

					if (code and !seen[code]) then
						seen[code] = true
						codes[#codes + 1] = code
					end
				end

				lines[#lines + 1] = property.name .. ", " .. Schema.Count(table.Count(property.doors), "door") ..
					(#shared > 0 and (". Shared with " .. table.concat(shared, ", ")) or "") ..
					(#codes > 0 and (". Door code " .. table.concat(codes, ", ")) or "") .. "."
			elseif (ix.mafiaDoors.IsGuest(character, property)) then
				lines[#lines + 1] = property.name .. ", lent to you by " .. ix.mafiaDoors.OwnerFaction(property).name .. "."
			end
		end

		return table.concat(lines, "\n")
	end
})

ix.interact.Add("propertyShare", {
	target = "self",
	section = "Property",
	order = 20,
	label = "Let another faction in",
	Show = IsRunningOwned,
	fields = {
		{key = "property", type = "choice", label = "Place", choices = PropertyChoices},
		{key = "faction", type = "choice", label = "Faction", choices = function(client) return OtherFactions(client) end}
	},
	Run = function(client, _, values)
		local property, err = MyProperty(client, values.property)
		local faction = ix.faction.teams[values.faction]

		if (!property) then
			return err
		end

		if (!faction or faction.index == client:GetCharacter():GetFaction()) then
			return "Pick another faction."
		end

		if (property.shared[faction.uniqueID]) then
			return faction.name .. " can already use " .. property.name .. "."
		end

		ix.mafiaDoors.SetShared(property, faction, true)
		ix.log.Add(client, "mafiaDoors", "shared " .. property.name .. " with " .. faction.name)

		return faction.name .. " can use " .. property.name .. "'s doors now."
	end
})

ix.interact.Add("propertyUnshare", {
	target = "self",
	section = "Property",
	order = 30,
	label = "Stop sharing a place",
	Show = function(client)
		if (!ix.mafiaDoors.IsHead(client:GetCharacter())) then
			return false
		end

		for _, property in ipairs(Owned(client)) do
			if (!table.IsEmpty(property.shared)) then
				return true
			end
		end

		return false
	end,
	fields = {
		{key = "pair", type = "choice", label = "Who and where", choices = function(client)
			local list = {}

			for _, property in ipairs(Owned(client)) do
				for uniqueID in SortedPairs(property.shared) do
					list[#list + 1] = {value = property.id .. ":" .. uniqueID,
						label = ix.faction.teams[uniqueID].name .. " at " .. property.name}
				end
			end

			return list
		end}
	},
	Run = function(client, _, values)
		local id, uniqueID = string.match(values.pair, "^(%d+):(.+)$")
		local property, err = MyProperty(client, id)
		local faction = ix.faction.teams[uniqueID or ""]

		if (!property) then
			return err
		end

		if (!faction or !property.shared[faction.uniqueID]) then
			return "They can't use it anyway."
		end

		ix.mafiaDoors.SetShared(property, faction, false)
		ix.log.Add(client, "mafiaDoors", "stopped sharing " .. property.name .. " with " .. faction.name)

		return faction.name .. " can't use " .. property.name .. " any more."
	end
})

ix.interact.Add("propertySell", {
	target = "self",
	section = "Property",
	order = 40,
	label = "Sell a place to another faction",
	Show = IsRunningOwned,
	fields = {
		{key = "property", type = "choice", label = "Place", choices = PropertyChoices},
		{key = "faction", type = "choice", label = "Buyer", choices = function(client)
			-- Only factions with a head online can be asked.
			return OtherFactions(client, function(faction) return #OnlineHeads(faction) > 0 end)
		end},
		{key = "price", type = "number", label = "Price", min = 0}
	},
	Run = function(client, _, values)
		local seller = client:GetCharacter()
		local property, err = MyProperty(client, values.property)
		local faction = ix.faction.teams[values.faction]
		local price = values.price

		if (!property) then
			return err
		end

		if (!faction or faction.index == seller:GetFaction()) then
			return "Pick another faction."
		end

		if (property.saleTo) then
			return "You're already offering " .. property.name .. " to someone."
		end

		local buyer = OnlineHeads(faction, true)[1]

		if (!buyer) then
			return #OnlineHeads(faction) > 0 and "Their head is busy. Try again in a moment." or
				("Nobody who runs " .. faction.name .. " is around.")
		end

		local buyerCharacter = buyer:GetCharacter()
		local sellerFaction = ix.faction.indices[seller:GetFaction()]

		local okay, reason = ix.interact.Ask(buyer, {
			title = "A property for sale",
			text = sellerFaction.name .. " are selling " .. property.name .. " (" ..
				Schema.Count(table.Count(property.doors), "door") .. ") to " .. faction.name .. " for " ..
				ix.currency.Get(price) .. ", cash from you.",
			accept = "Buy",
			decline = "No",
			seconds = SALE_SECONDS
		}, function(bAccepted, bTimedOut)
			property.saleTo = nil

			local sellerHere = IsValid(client) and client:GetCharacter() == seller

			if (!bAccepted) then
				if (sellerHere) then
					client:Notify(faction.name .. (bTimedOut and " didn't answer about " or " won't buy ") .. property.name .. ".")
				end

				return
			end

			-- Anything may have changed while they thought about it.
			if (!sellerHere or ix.mafiaDoors.Get(property.id) != property or property.faction != sellerFaction.uniqueID
				or !ix.mafiaDoors.IsHead(seller) or seller:GetFaction() != sellerFaction.index) then
				return "The deal fell through."
			end

			if (!IsValid(buyer) or buyer:GetCharacter() != buyerCharacter or buyerCharacter:GetFaction() != faction.index
				or !ix.mafiaDoors.IsHead(buyerCharacter)) then
				return "The deal fell through."
			end

			if (!buyerCharacter:HasMoney(price)) then
				client:Notify(faction.name .. " couldn't come up with the money for " .. property.name .. ".")
				return "You need " .. ix.currency.Get(price) .. " on you."
			end

			if (price > 0) then
				buyerCharacter:TakeMoney(price)
				seller:GiveMoney(price)
			end

			ix.mafiaDoors.SetFaction(property, faction)
			ix.log.Add(client, "mafiaDoors", "sold " .. property.name .. " to " .. faction.name .. " (" ..
				buyerCharacter:GetName() .. ") for " .. price)

			client:Notify("You sold " .. property.name .. " to " .. faction.name .. " for " .. ix.currency.Get(price) .. ".")

			return property.name .. " belongs to " .. faction.name .. " now."
		end)

		if (!okay) then
			return reason
		end

		property.saleTo = faction.uniqueID

		return "You offered " .. property.name .. " to " .. faction.name .. " for " .. ix.currency.Get(price) .. "."
	end
})
