--[[
	SERVER ONLY. Stoves and saving. Properties themselves are the mafiadoors plugin's: a group of
	map doors a faction owns. A stove belongs to the property with a door nearest to where it was
	placed (within mafiaPropertyLinkRange), and members of the faction that owns that property
	cook at it and buy from suppliers. Deleting a property takes its stoves with it.
]]

local PLUGIN = PLUGIN

PLUGIN.stoves = PLUGIN.stoves or {} -- {{pos, ang, property = id}}

function ix.food.GetProperty(id)
	return ix.mafiaDoors.Get(id)
end

-- In the faction that owns the property (sharing a property's doors doesn't share its kitchen).
function ix.food.CanUse(character, property)
	return ix.mafiaDoors.IsOwner(character, property)
end

-- Does this character's faction own any property? Suppliers ask this.
function ix.food.HasAnyProperty(character)
	return character != nil and ix.mafiaDoors.FactionOwnsAny(character:GetFaction())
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

function ix.food.SpawnStove(info)
	local entity = ents.Create("ix_mafia_stove")
	entity:SetPos(info.pos)
	entity:SetAngles(info.ang)
	entity:Spawn()
	entity:SetPropertyID(info.property)
	entity.ixStoveInfo = info

	return entity
end

function ix.food.CreateStove(client)
	local position, angles = AimPlacement(client)

	if (!position) then
		return "Look at a spot closer to you."
	end

	local property = ix.mafiaDoors.Nearest(position, ix.config.Get("mafiaPropertyLinkRange", 1500))

	if (!property) then
		return "No property's doors close enough. Set the property up first (physgun, R on its doors, Shift+R)."
	end

	local info = {pos = position, ang = angles, property = property.id}

	PLUGIN.stoves[#PLUGIN.stoves + 1] = info
	ix.food.SpawnStove(info)
	PLUGIN:SaveData()

	return "Placed a stove in " .. property.name .. "."
end

-- Looking at a stove or a supplier.
function ix.food.RemoveThing(client)
	local entity = client:GetEyeTraceNoCursor().Entity
	local class = IsValid(entity) and entity:GetClass()

	if (class == "ix_mafia_stove") then
		table.RemoveByValue(PLUGIN.stoves, entity.ixStoveInfo)
		entity:Remove()
		PLUGIN:SaveData()

		return "Removed the stove."
	elseif (class == "ix_mafia_supplier") then
		entity:Remove()
		PLUGIN:SaveData()

		return "Removed the supplier."
	end

	return "Look at a stove or supplier."
end

function PLUGIN:MafiaPropertyRemoved(id)
	for i = #self.stoves, 1, -1 do
		if (self.stoves[i].property == id) then
			table.remove(self.stoves, i)
		end
	end

	for _, stove in ipairs(ents.FindByClass("ix_mafia_stove")) do
		if (stove:GetPropertyID() == id) then
			stove:Remove()
		end
	end

	self:SaveData()
end

function PLUGIN:PlayerLoadedCharacter(client)
	client:SetLocalVar("mafiaFed", nil)
	client.ixMafiaStarveNoted = nil
	ix.food.SyncHunger(client)
end

--[[ Saving ]]

function PLUGIN:SaveData()
	local stoves = {}

	for _, info in ipairs(self.stoves) do
		stoves[#stoves + 1] = {pos = info.pos, ang = info.ang, property = info.property}
	end

	self:SetData({
		version = 2,
		stoves = stoves,
		suppliers = ix.food.SupplierData and ix.food.SupplierData() or {}
	})
end

function PLUGIN:LoadData()
	local data = self:GetData() or {}

	-- Before version 2 stoves hung off deed signs, which are gone; those stoves are dropped.
	self.stoves = {}

	if (data.version == 2) then
		for _, info in ipairs(data.stoves or {}) do
			if (info.pos and tonumber(info.property)) then
				local stove = {pos = info.pos, ang = info.ang or Angle(), property = tonumber(info.property)}

				self.stoves[#self.stoves + 1] = stove
				ix.food.SpawnStove(stove)
			end
		end
	end

	if (ix.food.LoadSuppliers) then
		ix.food.LoadSuppliers(data.suppliers or {})
	end
end
