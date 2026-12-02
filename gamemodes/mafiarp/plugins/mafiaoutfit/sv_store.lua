--[[
	SERVER ONLY. Clothing stores: a clerk placed by an admin with /ClothierCreate <name> [line].
	E opens the rack. The server picks what to show (only clothes that fit the buyer, only the
	store's line), and checks everything again on buying: distance, stock, price, room to carry.
	Helix's vendor entity can sell clothing items too, since they're ordinary items.
]]

local PLUGIN = PLUGIN

local USE_DISTANCE = 128 * 128

util.AddNetworkString("ixMafiaClothierOpen")
util.AddNetworkString("ixMafiaClothierBuy")

function ix.outfit.ClothingPrice(item)
	return math.max(math.Round((item.price or 0) * ix.config.Get("mafiaClothierPricePercent", 100) / 100), 0)
end

-- Does this store carry this item? Items without lines are sold everywhere; a store without a
-- line sells everything.
local function Stocks(clerk, item)
	local line = clerk:GetLine()

	if (line == "" or !item.outfitLines) then
		return true
	end

	for _, itemLine in ipairs(item.outfitLines) do
		if (itemLine:lower() == line:lower()) then
			return true
		end
	end

	return false
end

-- What this store would sell this character, sorted by slot then name.
function ix.outfit.StoreStock(clerk, character)
	local list = {}

	for uniqueID, item in pairs(ix.outfit.clothing) do
		if (Stocks(clerk, item) and ix.outfit.Fits(character, item) == true) then
			list[#list + 1] = uniqueID
		end
	end

	table.sort(list, function(a, b)
		local x, y = ix.outfit.clothing[a], ix.outfit.clothing[b]
		local slotX, slotY = ix.outfit.slotIndex[x.outfitSlot].order, ix.outfit.slotIndex[y.outfitSlot].order

		if (slotX != slotY) then
			return slotX < slotY
		end

		return x.name < y.name
	end)

	return list
end

function ix.outfit.OpenClothier(client, clerk)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted()) then
		return
	end

	if (!ix.outfit.GetHead(character)) then
		client:Notify("Nothing on these racks would fit you.")
		return
	end

	local stock = ix.outfit.StoreStock(clerk, character)

	if (#stock == 0) then
		client:Notify("They've got nothing in your size today.")
		return
	end

	client.ixMafiaClothier = clerk

	net.Start("ixMafiaClothierOpen")
		net.WriteEntity(clerk)
		net.WriteUInt(#stock, 12)

		for _, uniqueID in ipairs(stock) do
			net.WriteString(uniqueID)
			net.WriteUInt(ix.outfit.ClothingPrice(ix.outfit.clothing[uniqueID]), 24)
		end
	net.Send(client)
end

net.Receive("ixMafiaClothierBuy", function(_, client)
	local uniqueID = net.ReadString()
	local character = client:GetCharacter()
	local clerk = client.ixMafiaClothier

	if (!character or client:IsRestricted() or (client.ixMafiaNextClothes or 0) > CurTime()) then
		return
	end

	client.ixMafiaNextClothes = CurTime() + 0.5

	if (!IsValid(clerk) or !client:Alive() or client:GetPos():DistToSqr(clerk:GetPos()) > USE_DISTANCE) then
		client:NotifyLocalized("mafiaTooFar")
		return
	end

	local item = ix.outfit.clothing[uniqueID]

	if (!item or !Stocks(clerk, item) or ix.outfit.Fits(character, item) != true) then
		return
	end

	local price = ix.outfit.ClothingPrice(item)

	if (!character:HasMoney(price)) then
		client:Notify("You need " .. ix.currency.Get(price) .. ".")
		return
	end

	if (!character:GetInventory():Add(uniqueID)) then
		client:Notify("You can't carry any more.")
		return
	end

	if (price > 0) then
		character:TakeMoney(price)
	end

	ix.log.Add(client, "mafiaClothes", "bought " .. item.name .. " for " .. ix.currency.Get(price) .. " at " .. clerk:GetClerkName() .. ".")
	client:Notify("Bought " .. item.name .. " for " .. ix.currency.Get(price) .. ". Wear it from your inventory or the C menu.")
end)

ix.log.AddType("mafiaClothes", function(client, text)
	return client:Name() .. " " .. text
end)

--[[ Placement and saving ]]

local function SpawnClerk(info)
	local entity = ents.Create("ix_mafia_clothier")
	entity:SetPos(info.pos)
	entity:SetAngles(info.ang)
	entity:Spawn()
	entity:SetClerkName(info.name or "Clothing store")
	entity:SetLine(info.line or "")

	return entity
end

function ix.outfit.CreateClothier(client, name, line)
	local trace = client:GetEyeTraceNoCursor()

	if (!trace.Hit or trace.HitPos:DistToSqr(client:GetShootPos()) > 300 * 300) then
		return "Look at a spot closer to you."
	end

	name = string.Trim(name or "")

	if (name == "") then
		return "Give the store a name."
	end

	local angles = (client:GetPos() - trace.HitPos):Angle()

	SpawnClerk({pos = trace.HitPos, ang = Angle(0, angles.y, 0), name = name, line = line and string.Trim(line) or ""})
	PLUGIN:SaveData()

	return "Placed " .. name .. (line and line != "" and (" (sells the \"" .. line .. "\" line)") or "") .. "."
end

function ix.outfit.RemoveClothier(client)
	local entity = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(entity) or entity:GetClass() != "ix_mafia_clothier") then
		return "Look at a clothing store clerk."
	end

	local name = entity:GetClerkName()
	entity:Remove()
	PLUGIN:SaveData()

	return "Removed " .. name .. "."
end

function PLUGIN:SaveData()
	local clerks = {}

	for _, entity in ipairs(ents.FindByClass("ix_mafia_clothier")) do
		clerks[#clerks + 1] = {pos = entity:GetPos(), ang = entity:GetAngles(), name = entity:GetClerkName(), line = entity:GetLine()}
	end

	self:SetData({clerks = clerks})
end

function PLUGIN:LoadData()
	local data = self:GetData() or {}

	for _, info in ipairs(data.clerks or {}) do
		SpawnClerk(info)
	end
end
