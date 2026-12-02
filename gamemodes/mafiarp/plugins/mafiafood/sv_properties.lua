--[[
	SERVER ONLY. Properties: a deed sign and the stoves inside.
	  Setup:   an admin places a deed sign (/PropertyCreate <price> <name>), then each stove
	           (/StoveCreate), which links to the nearest deed sign.
	  Buying:  E on the deed sign. One character owns it, paid from cash on hand. Up to
	           mafiaPropertyLimit per character. Selling gives back mafiaPropertySellPercent.
	           Only the owner cooks at its stoves and buys from suppliers. There are no keys or
	           door locks here; a lock system can ask ix.food.IsOwner later.
	  Upkeep:  none. An owner who doesn't play that character for mafiaPropertyInactiveDays loses
	           the property back to the city (no refund), so nobody sits on one forever.
	Properties save in this plugin's data by character ID, so they survive restarts and the owner
	being offline.
]]

local PLUGIN = PLUGIN
local DAY = 86400
local USE_DISTANCE = 128 * 128

PLUGIN.properties = PLUGIN.properties or {} -- [id] = {name, price, deed = {pos, ang}, stoves = {{pos, ang}}, owner, ownerName, lastSeen}
PLUGIN.nextPropertyID = PLUGIN.nextPropertyID or 1

local function Save()
	PLUGIN:SaveData()
end

function ix.food.GetProperty(id)
	return PLUGIN.properties[id]
end

function ix.food.IsOwner(character, property)
	return character != nil and property != nil and property.owner == character:GetID()
end

function ix.food.CanUse(character, property)
	return ix.food.IsOwner(character, property)
end

-- Does this character own any property? Suppliers ask this.
function ix.food.HasAnyProperty(character)
	for _, property in pairs(PLUGIN.properties) do
		if (ix.food.CanUse(character, property)) then
			return true
		end
	end

	return false
end

local function CountOwned(character)
	local count = 0

	for _, property in pairs(PLUGIN.properties) do
		if (property.owner == character:GetID()) then
			count = count + 1
		end
	end

	return count
end

local function FindDeed(id)
	for _, deed in ipairs(ents.FindByClass("ix_mafia_deed")) do
		if (deed:GetPropertyID() == id) then
			return deed
		end
	end
end

-- Pushes a property's owner and price onto its sign.
local function RefreshDeed(id)
	local property = PLUGIN.properties[id]
	local deed = FindDeed(id)

	if (property and IsValid(deed)) then
		deed:SetPropertyName(property.name)
		deed:SetPrice(property.price)
		deed:SetOwnerName(property.owner and (property.ownerName or "Someone") or "")
	end
end

local function SetOwner(id, character)
	local property = PLUGIN.properties[id]

	property.owner = character and character:GetID() or nil
	property.ownerName = character and character:GetName() or nil
	property.lastSeen = os.time()

	RefreshDeed(id)
	Save()
end

--[[ Placement (admins) ]]

local function AimPlacement(client)
	local trace = client:GetEyeTraceNoCursor()

	if (!trace.Hit or trace.HitPos:DistToSqr(client:GetShootPos()) > 300 * 300) then
		return nil
	end

	return trace.HitPos, Angle(0, client:EyeAngles().y + 180, 0)
end

ix.food.AimPlacement = AimPlacement

function ix.food.NearestProperty(position)
	local best, bestDistance
	local range = ix.config.Get("mafiaPropertyLinkRange", 1500)

	for id, property in pairs(PLUGIN.properties) do
		local distance = property.deed.pos:DistToSqr(position)

		if (distance <= range * range and (!bestDistance or distance < bestDistance)) then
			best, bestDistance = id, distance
		end
	end

	return best
end

local function SpawnDeed(id)
	local property = PLUGIN.properties[id]
	local entity = ents.Create("ix_mafia_deed")
	entity:SetPos(property.deed.pos)
	entity:SetAngles(property.deed.ang)
	entity:Spawn()
	entity:SetPropertyID(id)
	RefreshDeed(id)

	return entity
end

function ix.food.SpawnStove(id, info)
	local entity = ents.Create("ix_mafia_stove")
	entity:SetPos(info.pos)
	entity:SetAngles(info.ang)
	entity:Spawn()
	entity:SetPropertyID(id)

	return entity
end

function ix.food.CreateProperty(client, price, name)
	local position, angles = AimPlacement(client)

	if (!position) then
		return "Look at a spot closer to you."
	end

	price = math.max(math.floor(price), 0)
	name = string.Trim(name)

	if (name == "") then
		return "Give the property a name."
	end

	local id = PLUGIN.nextPropertyID
	PLUGIN.nextPropertyID = id + 1

	PLUGIN.properties[id] = {
		name = name,
		price = price,
		deed = {pos = position, ang = angles},
		stoves = {},
		lastSeen = os.time()
	}

	SpawnDeed(id)
	Save()

	return "Placed the deed for " .. name .. ". Now /StoveCreate for its kitchen."
end

function ix.food.CreateStove(client)
	local position, angles = AimPlacement(client)

	if (!position) then
		return "Look at a spot closer to you."
	end

	local id = ix.food.NearestProperty(position)

	if (!id) then
		return "No deed sign close enough. Place one with /PropertyCreate first."
	end

	local property = PLUGIN.properties[id]
	local info = {pos = position, ang = angles}

	property.stoves[#property.stoves + 1] = info
	ix.food.SpawnStove(id, info)
	Save()

	return "Placed a stove in " .. property.name .. "."
end

-- Looking at a deed (the whole property goes), a stove or a supplier.
function ix.food.RemoveThing(client)
	local entity = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(entity)) then
		return "Look at a deed sign, stove or supplier."
	end

	local class = entity:GetClass()

	if (class == "ix_mafia_deed") then
		local id = entity:GetPropertyID()
		local property = PLUGIN.properties[id]

		for _, stove in ipairs(ents.FindByClass("ix_mafia_stove")) do
			if (stove:GetPropertyID() == id) then
				stove:Remove()
			end
		end

		PLUGIN.properties[id] = nil
		entity:Remove()
		Save()

		return "Removed " .. (property and property.name or "the property") .. " and its stoves."
	elseif (class == "ix_mafia_stove") then
		local property = PLUGIN.properties[entity:GetPropertyID()]

		if (property) then
			for i = #property.stoves, 1, -1 do
				if (property.stoves[i].pos:DistToSqr(entity:GetPos()) < 4) then
					table.remove(property.stoves, i)
				end
			end
		end

		entity:Remove()
		Save()

		return "Removed the stove."
	elseif (class == "ix_mafia_supplier") then
		entity:Remove()
		Save()

		return "Removed the supplier."
	end

	return "Look at a deed sign, stove or supplier."
end

local function FindCharacterByName(name)
	for _, client in ipairs(player.GetAll()) do
		local character = client:GetCharacter()

		if (character and ix.util.StringMatches(character:GetName(), name)) then
			return character
		end
	end
end

function ix.food.AdminSetOwner(client, name)
	local deed = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(deed) or deed:GetClass() != "ix_mafia_deed") then
		return "Look at a deed sign."
	end

	local id = deed:GetPropertyID()
	local property = PLUGIN.properties[id]

	if (!property) then
		return "That sign has no property."
	end

	if (name:lower() == "none") then
		SetOwner(id, nil)
		ix.log.Add(client, "mafiaFood", "took " .. property.name .. " back for the city.")
		return property.name .. " is for sale again."
	end

	local character = FindCharacterByName(name)

	if (!character) then
		return "Nobody online by that name."
	end

	SetOwner(id, character)
	ix.log.Add(client, "mafiaFood", "gave " .. property.name .. " to " .. character:GetName() .. ".")

	return property.name .. " now belongs to " .. character:GetName() .. "."
end

function ix.food.ListProperties()
	local lines = {}

	for id, property in SortedPairs(PLUGIN.properties) do
		lines[#lines + 1] = string.format("#%d %s, %s: %s, %s", id, property.name, ix.currency.Get(property.price),
			property.owner and (property.ownerName or "?") or "for sale", Schema.Count(#property.stoves, "stove"))
	end

	return #lines > 0 and table.concat(lines, "\n") or "There are no properties. /PropertyCreate <price> <name> makes one."
end

function ix.food.MyProperties(client)
	local character = client:GetCharacter()
	local lines = {}

	if (!character) then
		return
	end

	for _, property in SortedPairs(PLUGIN.properties) do
		if (ix.food.IsOwner(character, property)) then
			lines[#lines + 1] = property.name .. ", " .. Schema.Count(#property.stoves, "stove") .. "."
		end
	end

	return #lines > 0 and table.concat(lines, "\n") or "You don't own anywhere."
end

--[[ The deed window ]]

function ix.food.OpenDeed(client, deed)
	local character = client:GetCharacter()
	local id = deed:GetPropertyID()
	local property = PLUGIN.properties[id]

	if (!character or !property or client:IsRestricted()) then
		return
	end

	client.ixMafiaDeed = deed

	net.Start("ixMafiaDeedOpen")
		net.WriteEntity(deed)
		net.WriteBool(ix.food.IsOwner(character, property))
		net.WriteUInt(math.floor(property.price * ix.config.Get("mafiaPropertySellPercent", 60) / 100), 32)
		net.WriteUInt(#property.stoves, 8)
	net.Send(client)
end

local actions = {}

function actions.buy(client, character, id, property)
	if (property.owner) then
		return "It isn't for sale."
	end

	if (CountOwned(character) >= ix.config.Get("mafiaPropertyLimit", 1)) then
		return "You can't own any more property."
	end

	if (!character:HasMoney(property.price)) then
		return "You need " .. ix.currency.Get(property.price) .. " on you."
	end

	character:TakeMoney(property.price)
	SetOwner(id, character)
	ix.log.Add(client, "mafiaFood", "bought " .. property.name .. " for " .. property.price .. ".")

	return property.name .. " is yours."
end

function actions.sell(client, character, id, property)
	if (!ix.food.IsOwner(character, property)) then
		return "It isn't yours to sell."
	end

	local value = math.floor(property.price * ix.config.Get("mafiaPropertySellPercent", 60) / 100)

	SetOwner(id, nil)

	if (value > 0) then
		character:GiveMoney(value)
	end

	ix.log.Add(client, "mafiaFood", "sold " .. property.name .. " back for " .. value .. ".")

	return "You sold " .. property.name .. " for " .. ix.currency.Get(value) .. "."
end

net.Receive("ixMafiaDeedAction", function(_, client)
	local action = actions[net.ReadString()]
	local character = client:GetCharacter()
	local deed = client.ixMafiaDeed

	if (!action or !character or client:IsRestricted()) then
		return
	end

	if ((client.ixMafiaNextDeed or 0) > CurTime()) then
		return
	end

	client.ixMafiaNextDeed = CurTime() + 0.5

	if (!IsValid(deed) or !client:Alive() or client:GetPos():DistToSqr(deed:GetPos()) > USE_DISTANCE) then
		client:NotifyLocalized("mafiaTooFar")
		return
	end

	local id = deed:GetPropertyID()
	local property = PLUGIN.properties[id]

	if (!property) then
		return
	end

	ix.org.Reply(client, action(client, character, id, property))

	if (IsValid(deed)) then
		ix.food.OpenDeed(client, deed) -- refresh the window
	end
end)

--[[ Activity and repossession ]]

local function MarkSeen(character)
	local changed = false

	for _, property in pairs(PLUGIN.properties) do
		if (property.owner == character:GetID()) then
			property.lastSeen = os.time()
			changed = true
		end
	end

	return changed
end

function PLUGIN:PlayerLoadedCharacter(client, character)
	client:SetLocalVar("mafiaFed", nil)

	if (MarkSeen(character)) then
		Schema.SaveSoon(self)
	end
end

function ix.food.Repossess()
	local days = ix.config.Get("mafiaPropertyInactiveDays", 14)

	if (days <= 0) then
		return
	end

	-- Owners playing right now are active, however long ago they loaded in.
	for _, client in ipairs(player.GetAll()) do
		if (client:GetCharacter()) then
			MarkSeen(client:GetCharacter())
		end
	end

	local cutoff = os.time() - days * DAY

	for id, property in pairs(PLUGIN.properties) do
		if (property.owner and (property.lastSeen or 0) < cutoff) then
			ix.log.AddRaw("The city took back " .. property.name .. " from " .. (property.ownerName or "?") .. " (inactive).")
			SetOwner(id, nil)
		end
	end
end

timer.Create("ixMafiaPropertyCheck", 3600, 0, function()
	ix.food.Repossess()
	PLUGIN:SaveData()
end)

--[[ Saving ]]

function PLUGIN:SaveData()
	local properties = {}

	for id, property in pairs(self.properties) do
		properties[#properties + 1] = {
			id = id,
			name = property.name,
			price = property.price,
			deed = property.deed,
			stoves = property.stoves,
			owner = property.owner,
			ownerName = property.ownerName,
			lastSeen = property.lastSeen
		}
	end

	self:SetData({
		properties = properties,
		nextID = self.nextPropertyID,
		suppliers = ix.food.SupplierData and ix.food.SupplierData() or {}
	})
end

function PLUGIN:LoadData()
	local data = self:GetData() or {}

	self.properties = {}
	self.nextPropertyID = tonumber(data.nextID) or 1

	for _, info in ipairs(data.properties or {}) do
		self.properties[info.id] = {
			name = info.name,
			price = info.price or 0,
			deed = info.deed,
			stoves = info.stoves or {},
			owner = info.owner,
			ownerName = info.ownerName,
			lastSeen = info.lastSeen or os.time()
		}

		self.nextPropertyID = math.max(self.nextPropertyID, info.id + 1)
	end

	for id, property in pairs(self.properties) do
		SpawnDeed(id)

		for _, stove in ipairs(property.stoves) do
			ix.food.SpawnStove(id, stove)
		end
	end

	if (ix.food.LoadSuppliers) then
		ix.food.LoadSuppliers(data.suppliers or {})
	end

	ix.food.Repossess()
end
