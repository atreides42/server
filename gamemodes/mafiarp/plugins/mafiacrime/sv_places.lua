--[[
	SERVER ONLY. Safes, vaults and fronts are placed by admins with commands and saved by this
	plugin (not Helix's persistence plugin, which wouldn't keep their names, owners or heat).
]]

local PLUGIN = PLUGIN

local function AimPlacement(client)
	local trace = client:GetEyeTraceNoCursor()

	if (!trace.Hit or trace.HitPos:DistToSqr(client:GetShootPos()) > 300 * 300) then
		return nil
	end

	return trace.HitPos, Angle(0, client:EyeAngles().y + 180, 0)
end

local function SpawnSafe(info)
	local entity = ents.Create("ix_mafia_safe")
	entity:SetPos(info.pos)
	entity:SetAngles(info.ang)
	entity:Spawn()
	entity:SetVault(info.vault == true)
	entity:SetSafeName(info.name or "")
	entity:ApplyKind() -- model and physics depend on safe vs vault

	return entity
end

local function SpawnFront(info)
	local entity = ents.Create("ix_mafia_front")
	entity:SetPos(info.pos)
	entity:SetAngles(info.ang)
	entity:Spawn()
	entity:SetFrontName(info.name or "Business")
	entity:SetPrice(info.price or 0)

	local faction = info.owner and ix.faction.teams[info.owner]
	entity:SetOwnerFaction(faction and faction.index or 0)
	entity.heat = tonumber(info.heat) or 0
	entity.washed = {} -- recent washes {time, amount} for the hourly capacity

	return entity
end

function PLUGIN:SaveData()
	local data = {safes = {}, fronts = {}}

	for _, entity in ipairs(ents.FindByClass("ix_mafia_safe")) do
		data.safes[#data.safes + 1] = {
			pos = entity:GetPos(),
			ang = entity:GetAngles(),
			vault = entity:GetVault(),
			name = entity:GetSafeName()
		}
	end

	for _, entity in ipairs(ents.FindByClass("ix_mafia_front")) do
		local faction = ix.faction.indices[entity:GetOwnerFaction()]

		data.fronts[#data.fronts + 1] = {
			pos = entity:GetPos(),
			ang = entity:GetAngles(),
			name = entity:GetFrontName(),
			price = entity:GetPrice(),
			owner = faction and faction.uniqueID,
			heat = math.Round(entity.heat or 0, 1)
		}
	end

	self:SetData(data)
end

function PLUGIN:LoadData()
	local data = self:GetData() or {}

	for _, info in ipairs(data.safes or {}) do
		SpawnSafe(info)
	end

	for _, info in ipairs(data.fronts or {}) do
		SpawnFront(info)
	end
end

function ix.crime.CreateSafe(client, kind, name)
	if (kind != "safe" and kind != "vault") then
		return "The kind is \"safe\" (shop safe) or \"vault\" (bank vault)."
	end

	local position, angles = AimPlacement(client)

	if (!position) then
		return "Look at a spot on the floor close by."
	end

	local safe = SpawnSafe({pos = position, ang = angles, vault = kind == "vault", name = name})
	safe:DropToFloor()
	PLUGIN:SaveData()

	return "Placed a " .. kind .. (name and name != "" and (" called " .. name) or "") .. "."
end

function ix.crime.CreateFront(client, price, name)
	local position, angles = AimPlacement(client)

	if (!position) then
		return "Look at a counter or the floor close by."
	end

	price = math.max(math.floor(price), 0)
	name = string.sub(string.Trim(name or ""), 1, 40)

	if (name == "") then
		return "Give the front a name."
	end

	SpawnFront({pos = position + Vector(0, 0, 2), ang = angles, name = name, price = price})
	PLUGIN:SaveData()

	return "Placed " .. name .. ", for sale at " .. ix.currency.Get(price) .. "."
end

function ix.crime.RemovePlace(client)
	local entity = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(entity) or (entity:GetClass() != "ix_mafia_safe" and entity:GetClass() != "ix_mafia_front")) then
		return "Look at a safe, vault or front."
	end

	entity:Remove()
	PLUGIN:SaveData()

	return "Removed."
end

function ix.crime.AdminSetFrontOwner(client, familyName)
	local entity = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(entity) or entity:GetClass() != "ix_mafia_front") then
		return "Look at a front."
	end

	local faction

	if (familyName:lower() != "none") then
		for _, v in ipairs(ix.faction.indices) do
			if (v.isFamily and (v.uniqueID == familyName:lower() or ix.util.StringMatches(v.name, familyName))) then
				faction = v
				break
			end
		end

		if (!faction) then
			return "No family called \"" .. familyName .. "\"."
		end
	end

	entity:SetOwnerFaction(faction and faction.index or 0)
	entity.heat = 0
	PLUGIN:SaveData()

	return entity:GetFrontName() .. " now belongs to " .. (faction and ("the " .. faction.name) or "nobody") .. "."
end

ix.crime.SavePlaces = function()
	PLUGIN:SaveData()
end
