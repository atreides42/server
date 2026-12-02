--[[
	SERVER ONLY. Business fronts.
	  Buying:     a family member with the "treasury" permission buys an unowned front from the
	              family treasury. Selling gives back mafiaFrontSellPercent of the price.
	  Income:     an owned front pays mafiaFrontIncome into its family's treasury every cycle.
	  Laundering: anyone can wash marked bills at an owned front. The owning family gets
	              mafiaLaunderOwnRate back; anyone else gets mafiaLaunderRate, and the difference
	              goes to the owning family. Each front washes at most mafiaLaunderCapacity an hour.
	  Heat:       washing raises heat, which cools over time. Police (with "raid") can look into a
	              front: if its heat is at mafiaFrontSeizeHeat or more, it's shut down and loses its owner.
	The client window only shows what's sent here and sends button presses back.
]]

local USE_DISTANCE = 128 * 128
local HOUR = 3600

local function IsNear(client, front)
	return IsValid(front) and client:Alive() and client:GetPos():DistToSqr(front:GetPos()) <= USE_DISTANCE
end

local function CapacityLeft(front)
	local now, used = CurTime(), 0

	for i = #front.washed, 1, -1 do
		local entry = front.washed[i]

		if (now - entry[1] > HOUR) then
			table.remove(front.washed, i)
		else
			used = used + entry[2]
		end
	end

	return math.max(ix.config.Get("mafiaLaunderCapacity", 5000) - used, 0)
end

local function IsOwnerMember(character, front)
	return front:GetOwnerFaction() != 0 and character:GetFaction() == front:GetOwnerFaction()
end

local function WashRate(character, front)
	return IsOwnerMember(character, front) and ix.config.Get("mafiaLaunderOwnRate", 85) or ix.config.Get("mafiaLaunderRate", 65)
end

function ix.crime.OpenFront(client, front)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted()) then
		return
	end

	client.ixMafiaFront = front

	local owner = front:GetOwnerFaction()
	local faction = ix.faction.indices[character:GetFaction()]
	local isMember = IsOwnerMember(character, front)
	local canManage = faction != nil and faction.isFamily == true and ix.org.HasPerm(character, "treasury")
		and (owner == 0 or isMember)
	local isPolice = ix.org.IsPolice(character:GetFaction())

	net.Start("ixMafiaFrontOpen")
		net.WriteEntity(front)
		net.WriteBool(isMember)
		net.WriteBool(canManage)
		net.WriteBool(isPolice and ix.org.HasPerm(character, "raid"))
		net.WriteUInt(CapacityLeft(front), 32)
		net.WriteUInt(ix.crime.CountDirtyMoney(character), 32)
		net.WriteUInt(WashRate(character, front), 7)
		-- Only the owners know how hot their books are.
		net.WriteUInt(isMember and math.Clamp(math.Round(front.heat or 0), 0, 1023) or 0, 10)
		net.WriteUInt(ix.config.Get("mafiaFrontSeizeHeat", 60), 10)
	net.Send(client)
end

local function Save()
	if (ix.crime.SavePlaces) then
		ix.crime.SavePlaces()
	end
end

local actions = {}

function actions.buy(client, character, front)
	local faction = ix.faction.indices[character:GetFaction()]

	if (!faction or !faction.isFamily) then
		return "Only a family can buy a front."
	end

	if (!ix.org.HasPerm(character, "treasury")) then
		return "@mafiaNoPerm"
	end

	if (front:GetOwnerFaction() != 0) then
		return "It isn't for sale."
	end

	local price = front:GetPrice()

	if (!ix.org.TakeFunds(faction.uniqueID, price, "Bought " .. front:GetFrontName(), client)) then
		return "The treasury doesn't have " .. ix.currency.Get(price) .. "."
	end

	front:SetOwnerFaction(faction.index)
	front.heat = 0
	front.washed = {}
	Save()

	if (ix.respect) then
		ix.respect.Add(faction.index, 5, "bought " .. front:GetFrontName())
	end

	ix.org.NotifyOrg(faction.index, character:GetName() .. " bought " .. front:GetFrontName() .. " for the family.")
	ix.org.RefreshMenus(faction.index)
	ix.log.Add(client, "mafiaCrime", "bought " .. front:GetFrontName() .. " for the " .. faction.name .. ".")
end

function actions.sell(client, character, front)
	if (!IsOwnerMember(character, front)) then
		return "It isn't your family's."
	end

	if (!ix.org.HasPerm(character, "treasury")) then
		return "@mafiaNoPerm"
	end

	local faction = ix.faction.indices[front:GetOwnerFaction()]
	local value = math.floor(front:GetPrice() * ix.config.Get("mafiaFrontSellPercent", 50) / 100)

	front:SetOwnerFaction(0)
	front.heat = 0
	Save()

	ix.org.AddFunds(faction.uniqueID, value, "Sold " .. front:GetFrontName(), client)
	ix.org.NotifyOrg(faction.index, character:GetName() .. " sold " .. front:GetFrontName() .. " for " .. ix.currency.Get(value) .. ".")
	ix.org.RefreshMenus(faction.index)
	ix.log.Add(client, "mafiaCrime", "sold " .. front:GetFrontName() .. ".")
end

function actions.launder(client, character, front)
	local owner = ix.faction.indices[front:GetOwnerFaction()]

	if (!owner) then
		return "Nobody runs this place. Nothing gets washed here."
	end

	local dirty = ix.crime.CountDirtyMoney(character)

	if (dirty <= 0) then
		return "You don't have any marked bills."
	end

	local amount = math.min(dirty, CapacityLeft(front))

	if (amount <= 0) then
		return "The books can't take any more this hour."
	end

	local taken = ix.crime.TakeDirtyMoney(character, amount)

	if (taken <= 0) then
		return
	end

	local clean = math.floor(taken * WashRate(character, front) / 100)
	local cut = taken - clean

	character:GiveMoney(clean)
	front.washed[#front.washed + 1] = {CurTime(), taken}
	front.heat = (front.heat or 0) + taken / 1000 * ix.config.Get("mafiaFrontHeatPer1000", 10)

	-- Outsiders pay the house. A family washing its own money just loses the difference.
	if (!IsOwnerMember(character, front) and cut > 0) then
		ix.org.AddFunds(owner.uniqueID, cut, "Washing at " .. front:GetFrontName())
	end

	front:EmitSound("ambient/levels/labs/coinslot1.wav", 60)
	ix.log.Add(client, "mafiaCrime", "washed " .. taken .. " into " .. clean .. " at " .. front:GetFrontName() .. ".")

	return "You washed " .. ix.currency.Get(taken) .. " and walked away with " .. ix.currency.Get(clean) .. " clean."
end

function actions.investigate(client, character, front)
	if (!ix.org.IsPolice(character:GetFaction()) or !ix.org.HasPerm(character, "raid")) then
		return "@mafiaNoPerm"
	end

	local owner = ix.faction.indices[front:GetOwnerFaction()]

	if (!owner) then
		return "Nobody's running this place."
	end

	if ((front.nextInvestigation or 0) > CurTime()) then
		return "This place was gone through recently."
	end

	front.nextInvestigation = CurTime() + 300

	if ((front.heat or 0) < ix.config.Get("mafiaFrontSeizeHeat", 60)) then
		ix.log.Add(client, "mafiaCrime", "investigated " .. front:GetFrontName() .. " and found nothing.")
		return "The books look clean. For now."
	end

	front:SetOwnerFaction(0)
	front.heat = 0
	front.washed = {}
	Save()

	local reward = ix.config.Get("mafiaFrontSeizeReward", 300)

	if (reward > 0) then
		character:GiveMoney(reward)
	end

	if (ix.respect) then
		ix.respect.Add(owner.index, -15, "lost " .. front:GetFrontName() .. " to the police")
	end

	ix.org.NotifyOrg(owner.index, "The police shut down " .. front:GetFrontName() .. ". It's not ours any more.")
	ix.org.RefreshMenus(owner.index)
	ix.log.Add(client, "mafiaCrime", "shut down " .. front:GetFrontName() .. " (" .. owner.name .. ").")

	if (ix.news) then
		ix.news.Publish("POLICE PADLOCK " .. front:GetFrontName():utf8upper(),
			"Detectives say the books \"didn't add up\". The owners could not be reached.")
	end

	return "The books don't add up. You shut " .. front:GetFrontName() .. " down." ..
		(reward > 0 and (" The city pays " .. ix.currency.Get(reward) .. ".") or "")
end

net.Receive("ixMafiaFrontAction", function(_, client)
	local action = actions[net.ReadString()]
	local character = client:GetCharacter()
	local front = client.ixMafiaFront

	if (!action or !character or client:IsRestricted()) then
		return
	end

	if ((client.ixMafiaNextFront or 0) > CurTime()) then
		return
	end

	client.ixMafiaNextFront = CurTime() + 0.5

	if (!IsNear(client, front)) then
		client:NotifyLocalized("mafiaTooFar")
		return
	end

	ix.org.Reply(client, action(client, character, front))

	if (IsValid(front)) then
		ix.crime.OpenFront(client, front) -- refresh the window
	end
end)

-- Legitimate income, and heat cooling off.
timer.Create("ixMafiaFrontIncome", math.max(ix.config.Get("mafiaFrontIncomeInterval", 600), 60), 0, function()
	local income = ix.config.Get("mafiaFrontIncome", 100)

	if (income <= 0) then
		return
	end

	for _, front in ipairs(ents.FindByClass("ix_mafia_front")) do
		local owner = ix.faction.indices[front:GetOwnerFaction()]

		if (owner and owner.isFamily) then
			ix.org.AddFunds(owner.uniqueID, income, front:GetFrontName())
		end
	end
end)

timer.Create("ixMafiaFrontHeat", 600, 0, function()
	local decay = ix.config.Get("mafiaFrontHeatDecay", 10)

	for _, front in ipairs(ents.FindByClass("ix_mafia_front")) do
		front.heat = math.max((front.heat or 0) - decay, 0)
	end
end)
