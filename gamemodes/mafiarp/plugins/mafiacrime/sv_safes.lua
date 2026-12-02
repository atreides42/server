--[[
	SERVER ONLY. Cracking safes and vaults.
	Needs Safecracking Tools and enough police online. The cracker has to keep working at the safe
	for the whole crack time (looking at it, close by); the moment they start, every officer gets
	an alarm with a marker. Success pays marked bills and empties the safe until it restocks.
]]

-- Name of the Helix area containing a position, for alarm messages.
function ix.crime.PlaceName(position)
	if (!ix.area) then
		return
	end

	for name, area in pairs(ix.area.stored) do
		if (position:WithinAABox(area.startPosition, area.endPosition)) then
			return name
		end
	end
end

function ix.crime.CountPolice()
	local count = 0

	for _, client in player.Iterator() do
		local character = client:GetCharacter()

		if (character and ix.org.IsPolice(character:GetFaction())) then
			count = count + 1
		end
	end

	return count
end

-- Tells every officer, with a marker on their screen for a few minutes.
function ix.crime.RaiseAlarm(label, position)
	local place = ix.crime.PlaceName(position)
	local text = place and (label .. " at " .. place) or label
	local receivers = {}

	for _, client in player.Iterator() do
		local character = client:GetCharacter()

		if (character and ix.org.IsPolice(character:GetFaction())) then
			receivers[#receivers + 1] = client
			client:Notify("Alarm: " .. text .. ".")
		end
	end

	if (#receivers > 0) then
		net.Start("ixMafiaAlarm")
			net.WriteString(text)
			net.WriteVector(position)
			net.WriteUInt(ix.config.Get("mafiaAlarmDuration", 180), 16)
		net.Send(receivers)
	end
end

local function Settings(safe)
	if (safe:GetVault()) then
		return ix.config.Get("mafiaVaultCrackTime", 120), ix.config.Get("mafiaVaultMinPolice", 3),
			ix.config.Get("mafiaVaultPayoutMin", 3000), ix.config.Get("mafiaVaultPayoutMax", 6000),
			ix.config.Get("mafiaVaultRestock", 3600)
	end

	return ix.config.Get("mafiaSafeCrackTime", 45), ix.config.Get("mafiaSafeMinPolice", 1),
		ix.config.Get("mafiaSafePayoutMin", 400), ix.config.Get("mafiaSafePayoutMax", 900),
		ix.config.Get("mafiaSafeRestock", 1800)
end

function ix.crime.UseSafe(client, safe)
	if (client:IsRestricted() or client.ixMafiaBusy) then
		return
	end

	if (safe:GetCracking()) then
		client:Notify("Someone is already working on it.")
		return
	end

	local remaining = safe:GetRestockAt() - CurTime()

	if (remaining > 0) then
		client:Notify("It's been cleaned out. Come back in about " .. Schema.Count(math.ceil(remaining / 60), "minute") .. ".")
		return
	end

	local character = client:GetCharacter()

	if (ix.org.IsPolice(character:GetFaction())) then
		client:Notify("It's locked tight.")
		return
	end

	if (!character:GetInventory():HasItem("safetools")) then
		client:NotifyLocalized("mafiaNeedSafeTools")
		return
	end

	local crackTime, minPolice, payoutMin, payoutMax, restock = Settings(safe)

	if (ix.crime.CountPolice() < minPolice) then
		client:Notify("Too quiet out there. A job like this needs at least " .. minPolice .. " police on duty.")
		return
	end

	safe:SetCracking(true)
	client.ixMafiaBusy = true
	client:SetAction(safe:GetVault() and "Drilling the vault..." or "Cracking the safe...", crackTime)

	ix.crime.RaiseAlarm(safe:GetLabel(), safe:GetPos())
	ix.log.Add(client, "mafiaCrime", "started cracking " .. safe:GetLabel() .. ".")

	if (ix.evidence) then
		ix.evidence.LeavePrint(client, safe, safe:GetLabel())
	end

	client:DoStaredAction(safe, function()
		client.ixMafiaBusy = nil
		safe:SetCracking(false)

		if (!client:Alive() or client:IsRestricted() or client:GetCharacter() != character) then
			return
		end

		local payout = math.random(math.min(payoutMin, payoutMax), math.max(payoutMin, payoutMax))
		safe:SetRestockAt(CurTime() + restock)

		ix.crime.GiveDirtyMoney(client, payout)

		if (ix.respect) then
			ix.respect.Add(character:GetFaction(), safe:GetVault() and 15 or 5, "cracked " .. safe:GetLabel())
		end
		safe:EmitSound("doors/door_metal_medium_open1.wav", 70)
		client:Notify("It's open. " .. ix.currency.Get(payout) .. " in marked bills. Wash it before you spend it.")
		ix.log.Add(client, "mafiaCrime", "cracked " .. safe:GetLabel() .. " for " .. payout .. " in marked bills.")

		if (ix.news) then
			local place = ix.crime.PlaceName(safe:GetPos()) or safe:GetLabel()

			if (safe:GetVault()) then
				ix.news.Publish("VAULT CLEANED OUT AT " .. place:utf8upper(),
					"Thieves walked off with thousands in banded notes. Police are asking the public for help.")
			else
				ix.news.Publish("Safe cracked at " .. place, "The owner says the take was \"modest\". Nobody saw a thing.")
			end
		end
	end, crackTime, function()
		if (IsValid(safe)) then
			safe:SetCracking(false)
		end

		if (IsValid(client)) then
			client.ixMafiaBusy = nil
			client:SetAction()
		end
	end, 96)
end
