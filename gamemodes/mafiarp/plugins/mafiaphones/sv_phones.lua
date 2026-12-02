-- SERVER ONLY. Payphones: placing, saving, and the calls themselves.

local PLUGIN = PLUGIN
local USE_DISTANCE = 128 * 128

ix.phones = ix.phones or {}

local function Spawn(position, angles)
	local phone = ents.Create("ix_mafia_payphone")
	phone:SetPos(position)
	phone:SetAngles(angles)
	phone:Spawn()

	return phone
end

function PLUGIN:SaveData()
	local data = {}

	for _, phone in ipairs(ents.FindByClass("ix_mafia_payphone")) do
		data[#data + 1] = {pos = phone:GetPos(), ang = phone:GetAngles()}
	end

	self:SetData(data)
end

function PLUGIN:LoadData()
	for _, info in ipairs(self:GetData() or {}) do
		Spawn(info.pos, info.ang)
	end
end

function ix.phones.Create(client)
	local trace = client:GetEyeTraceNoCursor()

	if (!trace.Hit or trace.HitPos:DistToSqr(client:GetShootPos()) > 300 * 300) then
		return "Look at a wall or the floor close by."
	end

	-- On a wall: back against it. On the floor: facing you.
	local angles = trace.HitNormal.z < 0.7 and trace.HitNormal:Angle() or Angle(0, client:EyeAngles().y + 180, 0)
	local phone = Spawn(trace.HitPos, angles)

	if (trace.HitNormal.z >= 0.7) then
		phone:DropToFloor()
	end

	PLUGIN:SaveData()
	return "Payphone placed."
end

function ix.phones.Remove(client)
	local entity = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(entity) or entity:GetClass() != "ix_mafia_payphone") then
		return "Look at a payphone."
	end

	entity:Remove()
	PLUGIN:SaveData()

	return "Removed."
end

--[[ Wiretaps ]]

local function LookedAtPhone(client)
	local entity = client:GetEyeTraceNoCursor().Entity

	if (IsValid(entity) and entity:GetClass() == "ix_mafia_payphone" and
		entity:GetPos():DistToSqr(client:GetPos()) <= USE_DISTANCE) then
		return entity
	end
end

local function IsTapped(phone)
	return (phone.ixMafiaTapUntil or 0) > CurTime()
end

local function PhoneWhere(phone)
	local place = ix.crime and ix.crime.PlaceName(phone:GetPos())
	return place and ("the payphone at " .. place) or "a payphone"
end

function ix.phones.Wiretap(client)
	local err = ix.law and ix.law.CheckOfficer(client, "raid")

	if (err or !ix.law) then
		return err or "@mafiaNotPolice"
	end

	local phone = LookedAtPhone(client)

	if (!phone) then
		return "Look at a payphone close by."
	end

	local warrant = false

	for index in pairs(ix.law.warrants or {}) do
		if (ix.law.HasWarrant(index)) then
			warrant = true
			break
		end
	end

	if (!warrant) then
		return "The judge won't sign a tap without a case. Get a warrant on a family first."
	end

	local minutes = math.floor(ix.config.Get("mafiaWiretapTime", 1800) / 60)
	phone.ixMafiaTapUntil = CurTime() + minutes * 60
	ix.log.Add(client, "mafiaLaw", "tapped " .. PhoneWhere(phone) .. ".")

	return "The line's tapped for " .. Schema.Count(minutes, "minute") .. ". Family calls from it come to you."
end

function ix.phones.Sweep(client)
	local character = client:GetCharacter()
	local faction = character and ix.faction.indices[character:GetFaction()]

	if (!faction or !faction.isFamily) then
		return "You've got nothing to hide. Hopefully."
	end

	if (client:IsRestricted() or client.ixMafiaBusy) then
		return
	end

	local phone = LookedAtPhone(client)

	if (!phone) then
		return "Look at a payphone close by."
	end

	client.ixMafiaBusy = true
	client:SetAction("Unscrewing the receiver...", 6)

	client:DoStaredAction(phone, function()
		client.ixMafiaBusy = nil

		if (!IsValid(phone) or client:GetCharacter() != character) then
			return
		end

		if (!IsTapped(phone)) then
			client:Notify("It's clean.")
			return
		end

		phone.ixMafiaTapUntil = nil
		client:Notify("There's a little wire in the receiver that isn't the phone company's. You pull it out.")

		for _, officer in ipairs(ix.law.PoliceOnline()) do
			officer:Notify("The tap on " .. PhoneWhere(phone) .. " went dead.")
		end

		ix.log.Add(client, "mafiaLaw", "pulled the tap out of " .. PhoneWhere(phone) .. ".")
	end, 6, function()
		if (IsValid(client)) then
			client.ixMafiaBusy = nil
			client:SetAction()
		end
	end, 128)
end

function ix.phones.Open(client, phone)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted()) then
		return
	end

	client.ixMafiaPhone = phone

	net.Start("ixMafiaPhoneOpen")
		net.WriteEntity(phone)
		net.WriteBool(ix.org.IsOrg(character:GetFaction()) or ix.org.IsFamily(character:GetFaction()))
		net.WriteUInt(ix.config.Get("mafiaPhoneCost", 1), 16)
	net.Send(client)
end

net.Receive("ixMafiaPhoneCall", function(_, client)
	local bPolice = net.ReadBool()
	local message = string.Trim(net.ReadString()):gsub("[\r\n]", " ")
	local character = client:GetCharacter()
	local phone = client.ixMafiaPhone

	if (!character or client:IsRestricted()) then
		return
	end

	if (!IsValid(phone) or client:GetPos():DistToSqr(phone:GetPos()) > USE_DISTANCE) then
		client:NotifyLocalized("mafiaTooFar")
		return
	end

	message = string.sub(message, 1, 140)

	if (#message < 3) then
		client:Notify("Say something.")
		return
	end

	if ((client.ixMafiaNextCall or 0) > CurTime()) then
		client:Notify("The line's busy. Try again in a moment.")
		return
	end

	local cost = ix.config.Get("mafiaPhoneCost", 1)

	if (cost > 0 and !character:HasMoney(cost)) then
		client:Notify("You need " .. ix.currency.Get(cost) .. " for the call.")
		return
	end

	local place = ix.crime and ix.crime.PlaceName(phone:GetPos())
	local where = place and ("a payphone at " .. place) or "a payphone"

	if (bPolice) then
		local officers = ix.law and ix.law.PoliceOnline() or {}

		if (#officers == 0) then
			client:Notify("It rings and rings. Nobody at the station picks up.")
			return
		end

		for _, officer in ipairs(officers) do
			officer:ChatPrint("[Call from " .. where .. "] \"" .. message .. "\"")
		end

		if (ix.crime and ix.crime.RaiseAlarm) then
			ix.crime.RaiseAlarm("Caller at " .. (place or "a payphone"), phone:GetPos())
		end

		-- Anonymous to the police, but staff can see who it was.
		ix.log.AddRaw(client:Name() .. " called the police from " .. where .. ": " .. message)
	else
		local faction = ix.faction.indices[character:GetFaction()]

		if (!faction or !(ix.org.IsOrg(faction.index) or faction.isFamily)) then
			return
		end

		-- A tapped line is heard whether or not anyone picks up.
		if (faction.isFamily and IsTapped(phone) and ix.law) then
			for _, officer in ipairs(ix.law.PoliceOnline()) do
				officer:ChatPrint("[Wiretap, " .. where .. "] " .. character:GetName() .. " to the " .. faction.name ..
					": \"" .. message .. "\"")
			end
		end

		local reached = 0

		for _, member in player.Iterator() do
			local memberChar = member:GetCharacter()

			if (member != client and memberChar and memberChar:GetFaction() == faction.index) then
				member:ChatPrint("[" .. character:GetName() .. " calling from " .. where .. "] \"" .. message .. "\"")
				reached = reached + 1
			end
		end

		if (reached == 0) then
			client:Notify("Nobody picks up.")
			return
		end

		ix.log.AddRaw(client:Name() .. " phoned the " .. faction.name .. " from " .. where .. ": " .. message)
	end

	if (cost > 0) then
		character:TakeMoney(cost)
	end

	client.ixMafiaNextCall = CurTime() + ix.config.Get("mafiaPhoneCooldown", 30)
	phone:EmitSound("buttons/button" .. math.random(14, 17) .. ".wav", 60)
	client:Notify("You hang up.")
end)
