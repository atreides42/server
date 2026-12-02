--[[
	SERVER ONLY. Rackets. A shop's protector and till are saved with the plugin's data.
]]

local PLUGIN = PLUGIN
local USE_DISTANCE = 128 * 128
local MODELS = {
	"models/humans/group01/male_07.mdl", "models/humans/group01/male_08.mdl",
	"models/humans/group01/male_09.mdl", "models/humans/group01/female_02.mdl",
	"models/humans/group01/female_04.mdl"
}

local function Spawn(info)
	local entity = ents.Create("ix_mafia_shopkeeper")
	entity.model = info.model
	entity:SetPos(info.pos)
	entity:SetAngles(info.ang)
	entity:Spawn()
	entity:SetShopName(info.name or "Shop")

	local faction = info.protector and ix.faction.teams[info.protector]
	entity:SetProtector(faction and faction.index or 0)
	entity.till = tonumber(info.till) or 0

	return entity
end

function PLUGIN:SaveData()
	local data = {}

	for _, shop in ipairs(ents.FindByClass("ix_mafia_shopkeeper")) do
		local faction = ix.faction.indices[shop:GetProtector()]

		data[#data + 1] = {
			pos = shop:GetPos(),
			ang = shop:GetAngles(),
			model = shop:GetModel(),
			name = shop:GetShopName(),
			protector = faction and faction.uniqueID,
			till = shop.till or 0
		}
	end

	self:SetData({shops = data, numbers = ix.racket.SaveNumbers and ix.racket.SaveNumbers()})
end

function PLUGIN:LoadData()
	local stored = self:GetData() or {}
	local shops = stored.shops or (stored[1] and stored) or {} -- older saves were just the list of shops

	for _, info in ipairs(shops) do
		Spawn(info)
	end

	if (ix.racket.LoadNumbers) then
		ix.racket.LoadNumbers(stored.numbers)
	end
end

-- Bets and draws save a moment later, so a busy numbers game isn't a disk write per slip.
ix.racket.Save = function()
	Schema.SaveSoon(PLUGIN)
end

function ix.racket.Create(client, name)
	local trace = client:GetEyeTraceNoCursor()

	if (!trace.Hit or trace.HitPos:DistToSqr(client:GetShootPos()) > 300 * 300) then
		return "Look at a spot on the floor close by."
	end

	name = string.sub(string.Trim(name or ""), 1, 40)

	if (name == "") then
		return "Give the shop a name."
	end

	Spawn({
		pos = trace.HitPos,
		ang = Angle(0, (client:GetPos() - trace.HitPos):Angle().y, 0),
		model = MODELS[math.random(#MODELS)],
		name = name
	})

	PLUGIN:SaveData()
	return "Placed the shopkeeper of " .. name .. "."
end

function ix.racket.Remove(client)
	local entity = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(entity) or entity:GetClass() != "ix_mafia_shopkeeper") then
		return "Look at a shopkeeper."
	end

	entity:Remove()
	PLUGIN:SaveData()

	return "Removed."
end

--[[ The window ]]

local function Role(character, shop)
	local faction = ix.faction.indices[character:GetFaction()]

	if (!faction) then
		return "none"
	elseif (faction.isPolice) then
		return "police"
	elseif (faction.isFamily) then
		return faction.index == shop:GetProtector() and "protector" or "family"
	end

	return "none"
end

function ix.racket.Open(client, shop)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted()) then
		return
	end

	client.ixMafiaShop = shop

	local role = Role(character, shop)

	net.Start("ixMafiaShopOpen")
		net.WriteEntity(shop)
		net.WriteString(role)
		-- Only the protecting family knows what's in the till.
		net.WriteUInt(role == "protector" and (shop.till or 0) or 0, 32)
		net.WriteBool(role != "none") -- families and police know who collects here; civilians don't
	net.Send(client)
end

local function NearbyMember(factionIndex, position, radius)
	radius = radius * radius

	for _, client in player.Iterator() do
		local character = client:GetCharacter()

		if (character and character:GetFaction() == factionIndex and client:Alive() and
			!client:IsRestricted() and client:GetPos():DistToSqr(position) <= radius) then
			return client
		end
	end
end

local actions = {}

function actions.lean(client, character, shop)
	local faction = ix.faction.indices[character:GetFaction()]

	if (!faction or !faction.isFamily) then
		return "Only a family can offer protection."
	end

	if (shop:GetProtector() == faction.index) then
		return "They already pay us."
	end

	if (ix.respect and ix.respect.AtTruce(faction.index, shop:GetProtector())) then
		return "We have a truce with the " .. ix.faction.indices[shop:GetProtector()].name .. ". Not their shops."
	end

	if ((shop.nextTakeover or 0) > CurTime()) then
		return "They're still shaken from the last visit. Give it a few minutes."
	end

	local old = ix.faction.indices[shop:GetProtector()]

	if (old and NearbyMember(old.index, shop:GetPos(), ix.config.Get("mafiaRacketGuardRadius", 800))) then
		return "The " .. old.name .. " have people close by. Not now."
	end

	if (client.ixMafiaBusy) then
		return
	end

	local seconds = ix.config.Get("mafiaRacketLeanTime", 10)

	client.ixMafiaBusy = true
	client:SetAction("Explaining how things work around here...", seconds)

	if (math.random(100) <= ix.config.Get("mafiaRacketTipChance", 30) and ix.crime and ix.crime.RaiseAlarm) then
		ix.crime.RaiseAlarm("Extortion at " .. shop:GetShopName(), shop:GetPos())
	end

	client:DoStaredAction(shop, function()
		client.ixMafiaBusy = nil

		if (!client:Alive() or client:IsRestricted() or client:GetCharacter() != character) then
			return
		end

		-- Check again: someone may have shown up while we talked.
		local current = ix.faction.indices[shop:GetProtector()]

		if (current and current.index != faction.index and
			NearbyMember(current.index, shop:GetPos(), ix.config.Get("mafiaRacketGuardRadius", 800))) then
			client:Notify("The " .. current.name .. " turned up. The shopkeeper won't budge.")
			return
		end

		shop:SetProtector(faction.index)
		shop.till = 0

		if (ix.respect) then
			ix.respect.Add(faction.index, 10, "shook down " .. shop:GetShopName())

			if (current) then
				ix.respect.Add(current.index, -5, "lost " .. shop:GetShopName())
			end
		end

		shop.nextTakeover = CurTime() + ix.config.Get("mafiaRacketTakeoverCooldown", 600)
		Schema.SaveSoon(PLUGIN)

		client:Notify(shop:GetShopName() .. " pays the " .. faction.name .. " now.")
		ix.org.NotifyOrg(faction.index, character:GetName() .. " got " .. shop:GetShopName() .. " paying us.", client)

		if (current) then
			ix.org.NotifyOrg(current.index, shop:GetShopName() .. " stopped paying us. Someone else got to them.")
		end

		ix.log.Add(client, "mafiaRacket", "shook down " .. shop:GetShopName() .. " for the " .. faction.name .. ".")
	end, seconds, function()
		if (IsValid(client)) then
			client.ixMafiaBusy = nil
			client:SetAction()
		end
	end, 96)
end

function actions.collect(client, character, shop)
	local faction = ix.faction.indices[character:GetFaction()]

	if (!faction or shop:GetProtector() != faction.index) then
		return "They don't pay you."
	end

	local till = shop.till or 0

	if (till <= 0) then
		return "Nothing to collect yet."
	end

	shop.till = 0
	Schema.SaveSoon(PLUGIN)

	local share = math.floor(till * ix.config.Get("mafiaRacketCollectorShare", 25) / 100)
	local added = ix.org.AddFunds(faction.uniqueID, till - share, "Collection: " .. shop:GetShopName(), client)

	-- A full treasury can't take it all; the collector keeps the rest.
	character:GiveMoney(share + (till - share - added))
	ix.log.Add(client, "mafiaRacket", "collected " .. till .. " from " .. shop:GetShopName() .. ".")

	return "Collected " .. ix.currency.Get(till) .. ". " .. ix.currency.Get(added) .. " went to the family, you keep the rest."
end

function actions.statement(client, character, shop)
	if (!ix.org.IsPolice(character:GetFaction())) then
		return "@mafiaNoPerm"
	end

	local protector = ix.faction.indices[shop:GetProtector()]

	if (!protector) then
		return "The shopkeeper says business is fine and nobody bothers them."
	end

	client.ixMafiaStatements = client.ixMafiaStatements or {}

	if ((client.ixMafiaStatements[shop] or 0) > CurTime()) then
		return "You already asked. They're not going to say more today."
	end

	client.ixMafiaStatements[shop] = CurTime() + 600

	-- The more the street fears the family, the less likely anyone talks.
	local silence = ix.respect and ix.respect.Level(protector.index) * ix.config.Get("mafiaRespectSilence", 5) or 0

	-- Unless an informant has just named the family: then the police lean harder.
	if ((shop.ixMafiaPressuredUntil or 0) > CurTime()) then
		silence = silence - ix.config.Get("mafiaInformantPressure", 30)
	end

	if (math.random(100) > ix.config.Get("mafiaRacketStatementChance", 40) - silence) then
		return "The shopkeeper won't look you in the eye. \"I don't know anything.\""
	end

	shop:SetProtector(0)
	shop.till = 0
	Schema.SaveSoon(PLUGIN)

	if (ix.respect) then
		ix.respect.Add(protector.index, -10, shop:GetShopName() .. " talked to the police")
	end

	local reward = ix.config.Get("mafiaRacketStatementReward", 150)

	if (reward > 0) then
		character:GiveMoney(reward)
	end

	ix.org.NotifyOrg(protector.index, shop:GetShopName() .. " talked to the police. They're done paying us.")
	ix.log.Add(client, "mafiaRacket", "broke the " .. protector.name .. " racket at " .. shop:GetShopName() .. ".")

	if (ix.news) then
		ix.news.Publish("SHOPKEEPER TALKS", "The owner of " .. shop:GetShopName() .. " told police who's been collecting.")
	end

	return "They talked. It was the " .. protector.name .. "." ..
		(reward > 0 and (" The city pays " .. ix.currency.Get(reward) .. ".") or "")
end

net.Receive("ixMafiaShopAction", function(_, client)
	local action = actions[net.ReadString()]
	local character = client:GetCharacter()
	local shop = client.ixMafiaShop

	if (!action or !character or client:IsRestricted()) then
		return
	end

	if ((client.ixMafiaNextShop or 0) > CurTime()) then
		return
	end

	client.ixMafiaNextShop = CurTime() + 0.5

	if (!IsValid(shop) or client:GetPos():DistToSqr(shop:GetPos()) > USE_DISTANCE) then
		client:NotifyLocalized("mafiaTooFar")
		return
	end

	ix.org.Reply(client, action(client, character, shop))
end)

-- Protected shops fill their tills, up to a cap.
timer.Create("ixMafiaRacket", math.max(ix.config.Get("mafiaRacketInterval", 600), 60), 0, function()
	local pay = ix.config.Get("mafiaRacketPay", 75)
	local cap = pay * ix.config.Get("mafiaRacketTillCap", 4)
	local changed = false

	for _, shop in ipairs(ents.FindByClass("ix_mafia_shopkeeper")) do
		local protector = shop:GetProtector()

		if (ix.faction.indices[protector] and (shop.till or 0) < cap) then
			-- Feared families get paid a little more.
			local bonus = ix.respect and ix.respect.Level(protector) * ix.config.Get("mafiaRespectRacketBonus", 10) or 0
			shop.till = math.min((shop.till or 0) + math.floor(pay * (100 + bonus) / 100), cap)
			changed = true
		end
	end

	if (changed) then
		Schema.SaveSoon(PLUGIN)
	end
end)
