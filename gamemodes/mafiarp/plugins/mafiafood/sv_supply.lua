--[[
	SERVER ONLY. Supplier NPCs (wholesalers, the produce guy, the butcher) placed by admins with
	/SupplierCreate <name>. E opens their price list; everything here is checked again on buying.
	With mafiaSupplierOwnersOnly on, only members of a faction that owns a property can buy, so
	ingredients go through the people running a kitchen.
]]

local USE_DISTANCE = 128 * 128
local MAX_QUANTITY = 10

local function Price(uniqueID)
	local item = ix.item.list[uniqueID]
	local base = item and item.price or 0

	return math.max(math.Round(base * ix.config.Get("mafiaSupplierPricePercent", 100) / 100), 0)
end

ix.food.IngredientPrice = Price

local function CanBuy(character)
	if (ix.config.Get("mafiaSupplierOwnersOnly", true) and !ix.food.HasAnyProperty(character)) then
		return false, "I only sell wholesale. Come back when you've got a kitchen."
	end

	return true
end

function ix.food.OpenSupplier(client, supplier)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted()) then
		return
	end

	local allowed, reason = CanBuy(character)

	if (!allowed) then
		client:Notify(reason)
		return
	end

	client.ixMafiaSupplier = supplier

	net.Start("ixMafiaSupplierOpen")
		net.WriteEntity(supplier)
		net.WriteUInt(#ix.food.ingredients, 8)

		for _, uniqueID in ipairs(ix.food.ingredients) do
			net.WriteString(uniqueID)
			net.WriteUInt(Price(uniqueID), 16)
		end
	net.Send(client)
end

net.Receive("ixMafiaSupplierBuy", function(_, client)
	local uniqueID = net.ReadString()
	local quantity = math.Clamp(net.ReadUInt(8), 1, MAX_QUANTITY)
	local character = client:GetCharacter()
	local supplier = client.ixMafiaSupplier

	if (!character or client:IsRestricted() or (client.ixMafiaNextSupply or 0) > CurTime()) then
		return
	end

	client.ixMafiaNextSupply = CurTime() + 0.3

	if (!IsValid(supplier) or !client:Alive() or client:GetPos():DistToSqr(supplier:GetPos()) > USE_DISTANCE) then
		client:NotifyLocalized("mafiaTooFar")
		return
	end

	if (!table.HasValue(ix.food.ingredients, uniqueID) or !ix.item.list[uniqueID]) then
		return
	end

	local allowed, reason = CanBuy(character)

	if (!allowed) then
		client:Notify(reason)
		return
	end

	local price = Price(uniqueID)
	local inventory = character:GetInventory()
	local bought = 0

	-- One at a time, so a full inventory only pays for what fit.
	for _ = 1, quantity do
		if (!character:HasMoney(price)) then
			break
		end

		if (!inventory:Add(uniqueID)) then
			break
		end

		if (price > 0) then
			character:TakeMoney(price)
		end

		bought = bought + 1
	end

	local name = ix.item.list[uniqueID].name

	if (bought == 0) then
		client:Notify(character:HasMoney(price) and "You can't carry any more." or ("You need " .. ix.currency.Get(price) .. "."))
		return
	end

	ix.log.Add(client, "mafiaFood", "bought " .. bought .. "x " .. name .. " from " .. supplier:GetSupplierName() .. ".")
	client:Notify("Bought " .. bought .. "x " .. name .. " for " .. ix.currency.Get(price * bought) .. "." ..
		(bought < quantity and " That's all you could take." or ""))
end)

--[[ Placement and saving (the properties file saves everything in one table) ]]

local function SpawnSupplier(info)
	local entity = ents.Create("ix_mafia_supplier")
	entity:SetPos(info.pos)
	entity:SetAngles(info.ang)
	entity:Spawn()
	entity:SetSupplierName(info.name or "Supplier")

	if (info.model) then
		entity:SetModel(info.model)
	end

	return entity
end

function ix.food.CreateSupplier(client, name)
	local position = ix.food.AimPlacement(client)

	if (!position) then
		return "Look at a spot closer to you."
	end

	name = string.Trim(name)

	if (name == "") then
		return "Give the supplier a name."
	end

	-- Face whoever placed them.
	local angles = (client:GetPos() - position):Angle()

	SpawnSupplier({pos = position, ang = Angle(0, angles.y, 0), name = name})
	ix.plugin.Get("mafiafood"):SaveData()

	return "Placed " .. name .. "."
end

function ix.food.SupplierData()
	local data = {}

	for _, entity in ipairs(ents.FindByClass("ix_mafia_supplier")) do
		data[#data + 1] = {pos = entity:GetPos(), ang = entity:GetAngles(), name = entity:GetSupplierName()}
	end

	return data
end

function ix.food.LoadSuppliers(list)
	for _, info in ipairs(list) do
		SpawnSupplier(info)
	end
end
