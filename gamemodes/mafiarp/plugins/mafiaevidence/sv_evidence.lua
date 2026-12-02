--[[
	SERVER ONLY. Casings, prints and case files.
	Case files live in memory, keyed by the character who left the evidence. Officers only ever
	see a case number until the lab names the suspect.
]]

local PLUGIN = PLUGIN
local REACH = 96 * 96
local QUIET_WEAPONS = {ix_hands = true, ix_keys = true, weapon_crowbar = true, weapon_stunstick = true, weapon_fists = true}
local SHELLS = {
	Buckshot = {"models/shells/shell_12gauge.mdl", "a shotgun shell"},
	["357"] = {"models/shells/shell_57.mdl", "a revolver casing"},
	Pistol = {"models/shells/shell_9mm.mdl", "a pistol casing"},
	SMG1 = {"models/shells/shell_9mm.mdl", "a pistol-calibre casing"},
	AR2 = {"models/shells/shell_556.mdl", "a rifle casing"}
}
local DEFAULT_SHELL = {"models/shells/shell_9mm.mdl", "a shell casing"}

ix.evidence.cases = ix.evidence.cases or {} -- [character id] = {number, name, pieces = {{text, time}}}
ix.evidence.nextCase = ix.evidence.nextCase or 1

local function PlaceName(position)
	return ix.crime and ix.crime.PlaceName and ix.crime.PlaceName(position)
end

local function IsPolice(character)
	return character != nil and ix.org.IsPolice(character:GetFaction())
end

local function HasGloves(character)
	return character:GetInventory():HasItem("gloves") != false
end

--[[ Leaving evidence ]]

local function DropCasing(client, character, weapon)
	local evidence = ents.FindByClass("ix_mafia_evidence")

	if (#evidence >= ix.config.Get("mafiaEvidenceMax", 80)) then
		local oldest

		for _, entity in ipairs(evidence) do
			if (!oldest or entity.ixTime < oldest.ixTime) then
				oldest = entity
			end
		end

		if (IsValid(oldest)) then
			oldest:Remove()
		end
	end

	local ammo = weapon.GetPrimaryAmmoType and game.GetAmmoName(weapon:GetPrimaryAmmoType())
	local shell = SHELLS[ammo or ""] or DEFAULT_SHELL
	local offset = Vector(math.random(-24, 24), math.random(-24, 24), 4)

	local entity = ents.Create("ix_mafia_evidence")
	entity.model = shell[1]
	entity:SetPos(client:GetPos() + offset)
	entity:SetAngles(Angle(0, math.random(0, 359), 90))
	entity:Spawn()
	entity:DropToFloor()

	entity.ixTime = CurTime()
	entity.ixCharacter = character:GetID()
	entity.ixName = character:GetName()
	entity.ixText = shell[2]
	entity.ixPlace = PlaceName(entity:GetPos())
end

function PLUGIN:EntityFireBullets(entity, data)
	if (!IsValid(entity) or !entity:IsPlayer()) then
		return
	end

	local character = entity:GetCharacter()
	local weapon = entity:GetActiveWeapon()

	if (!character or IsPolice(character) or !IsValid(weapon) or QUIET_WEAPONS[weapon:GetClass()]) then
		return
	end

	if ((entity.ixMafiaNextCasing or 0) > CurTime()) then
		return
	end

	entity.ixMafiaNextCasing = CurTime() + ix.config.Get("mafiaEvidenceCasingInterval", 4)
	DropCasing(entity, character, weapon)
end

-- Called by other plugins when someone handles something: a safe, a lock.
function ix.evidence.LeavePrint(client, entity, label)
	local character = IsValid(client) and client:GetCharacter()

	if (!character or !IsValid(entity) or IsPolice(character) or HasGloves(character)) then
		return
	end

	entity.ixMafiaPrints = entity.ixMafiaPrints or {}
	entity.ixMafiaPrints[character:GetID()] = {
		name = character:GetName(),
		time = CurTime(),
		text = "prints on " .. (label or "a door")
	}
	entity.ixMafiaPrintPlace = PlaceName(entity:GetPos())
end

--[[ Case files ]]

local function Prune(case, now)
	local keep = ix.config.Get("mafiaEvidenceCaseTime", 3600)

	for i = #case.pieces, 1, -1 do
		if (now - case.pieces[i].time > keep) then
			table.remove(case.pieces, i)
		end
	end
end

local function Solve(officer, characterID, case)
	ix.evidence.cases[characterID] = nil

	local reason = "Named by evidence (case " .. case.number .. ")"
	local officerName = officer:GetCharacter():GetName()

	if (ix.law and ix.law.AddWanted) then
		ix.law.AddWanted(characterID, case.name, reason, officerName)
	end

	-- If the suspect is in a family, the evidence gets a warrant on the family too.
	local suspect = ix.char.loaded[characterID]

	if (suspect and ix.law.GrantWarrant) then
		ix.law.GrantWarrant(suspect:GetFaction(), "evidence in case " .. case.number)
	end

	for _, client in ipairs(ix.law.PoliceOnline()) do
		client:Notify("The lab matched case " .. case.number .. " to " .. case.name .. ".")
	end

	local reward = ix.config.Get("mafiaEvidenceReward", 100)

	if (reward > 0) then
		officer:GetCharacter():GiveMoney(reward)
		officer:Notify("The city pays " .. ix.currency.Get(reward) .. " for the break in the case.")
	end

	ix.log.Add(officer, "mafiaEvidence", "closed case " .. case.number .. ": " .. case.name .. ".")

	if (ix.news) then
		ix.news.Publish("POLICE NAME A SUSPECT", "Detectives say the evidence points to " .. case.name .. ". The public is told to keep clear.")
	end
end

-- Files one piece of evidence and names the suspect when there's enough.
local function File(officer, characterID, name, text, place)
	local now = CurTime()
	local case = ix.evidence.cases[characterID]

	if (!case) then
		case = {number = ix.evidence.nextCase, name = name, pieces = {}}
		ix.evidence.nextCase = ix.evidence.nextCase + 1
		ix.evidence.cases[characterID] = case
	end

	Prune(case, now)
	case.pieces[#case.pieces + 1] = {text = text .. (place and (" at " .. place) or ""), time = now}

	local needed = ix.config.Get("mafiaEvidenceNeeded", 3)

	ix.log.Add(officer, "mafiaEvidence", "filed " .. text .. " in case " .. case.number .. " (" .. name .. ").")

	if (#case.pieces >= needed) then
		Solve(officer, characterID, case)
		return
	end

	officer:Notify("Filed in case " .. case.number .. ". " .. #case.pieces .. " of " .. needed .. " pieces.")
end

function ix.evidence.ListCases(client)
	local character = client:GetCharacter()

	if (!IsPolice(character)) then
		return "@mafiaNotPolice"
	end

	local now, lines = CurTime(), {}

	for id, case in pairs(ix.evidence.cases) do
		Prune(case, now)

		if (#case.pieces == 0) then
			ix.evidence.cases[id] = nil
		else
			lines[#lines + 1] = case
		end
	end

	if (#lines == 0) then
		return "No open cases."
	end

	table.SortByMember(lines, "number", true)

	local needed = ix.config.Get("mafiaEvidenceNeeded", 3)
	local text = {"Open cases:"}

	for _, case in ipairs(lines) do
		local latest = case.pieces[#case.pieces]

		text[#text + 1] = "Case " .. case.number .. ": " .. #case.pieces .. " of " .. needed .. " pieces. Latest: " ..
			latest.text .. ", " .. Schema.Count(math.max(math.floor((now - latest.time) / 60), 1), "minute") .. " ago."
	end

	Schema.PrintLines(client, table.concat(text, "\n"))
end

--[[ Handling evidence ]]

function ix.evidence.Use(client, entity)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted() or client.ixMafiaBusy or entity.ixMafiaTaken) then
		return
	end

	local police = IsPolice(character)
	local seconds = ix.config.Get("mafiaEvidenceBagTime", 2)

	local function Finish()
		client.ixMafiaBusy = nil

		if (!IsValid(entity) or entity.ixMafiaTaken or !client:Alive() or client:IsRestricted()
			or client:GetCharacter() != character) then
			return
		end

		entity.ixMafiaTaken = true
		entity:Remove()

		if (police) then
			File(client, entity.ixCharacter, entity.ixName, entity.ixText, entity.ixPlace)
		else
			client:Notify("You pocket " .. entity.ixText .. ". Nobody will find that one.")
		end
	end

	if (seconds <= 0) then
		return Finish()
	end

	client.ixMafiaBusy = true
	client:SetAction(police and "Bagging evidence..." or "Picking it up...", seconds)
	client:DoStaredAction(entity, Finish, seconds, function()
		if (IsValid(client)) then
			client.ixMafiaBusy = nil
			client:SetAction()
		end
	end, 96)
end

function ix.evidence.Dust(client)
	local character = client:GetCharacter()

	if (!IsPolice(character)) then
		return "@mafiaNotPolice"
	end

	if (client:IsRestricted() or client.ixMafiaBusy) then
		return
	end

	local entity = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(entity) or entity:IsPlayer() or entity:GetPos():DistToSqr(client:GetShootPos()) > REACH * 4) then
		return "Look at a door, a safe or something someone handled."
	end

	local seconds = ix.config.Get("mafiaEvidenceDustTime", 4)

	client.ixMafiaBusy = true
	client:SetAction("Dusting for prints...", seconds)
	client:DoStaredAction(entity, function()
		client.ixMafiaBusy = nil

		if (!IsValid(entity) or !client:Alive() or client:IsRestricted() or client:GetCharacter() != character) then
			return
		end

		local now, keep, found = CurTime(), ix.config.Get("mafiaEvidenceLifetime", 1200), 0

		for id, mark in pairs(entity.ixMafiaPrints or {}) do
			if (now - mark.time <= keep) then
				found = found + 1
				File(client, id, mark.name, mark.text, entity.ixMafiaPrintPlace)
			end
		end

		entity.ixMafiaPrints = nil

		if (found == 0) then
			client:Notify("Nothing but smudges.")
		end
	end, seconds, function()
		if (IsValid(client)) then
			client.ixMafiaBusy = nil
			client:SetAction()
		end
	end, 128)
end

-- Old casings get swept up and old prints wear off.
timer.Create("ixMafiaEvidence", 60, 0, function()
	local now, keep = CurTime(), ix.config.Get("mafiaEvidenceLifetime", 1200)

	for _, entity in ipairs(ents.FindByClass("ix_mafia_evidence")) do
		if (now - (entity.ixTime or 0) > keep) then
			entity:Remove()
		end
	end
end)
