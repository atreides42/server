-- SERVER ONLY. Placing stills. The entity handles brewing and use.

local PLUGIN = PLUGIN
local PLACE_DISTANCE = 96

ix.log.AddType("mafiaStill", function(client, text)
	return string.format("%s %s", client:Name(), text)
end)

function PLUGIN:PlaceStill(client)
	local character = client:GetCharacter()

	if (!character) then
		return false
	end

	local count = 0

	for _, still in ipairs(ents.FindByClass("ix_mafia_still")) do
		if (still:GetOwnerID() == character:GetID()) then
			count = count + 1
		end
	end

	if (count >= ix.config.Get("mafiaStillLimit", 2)) then
		client:Notify("You already have as many stills running as you can manage.")
		return false
	end

	local trace = util.TraceLine({
		start = client:EyePos(),
		endpos = client:EyePos() + client:GetAimVector() * PLACE_DISTANCE,
		filter = client
	})

	if (!trace.Hit or trace.HitSky or trace.HitNormal.z < 0.7 or IsValid(trace.Entity)) then
		client:Notify("Look at a flat spot on the floor close to you.")
		return false
	end

	local still = ents.Create("ix_mafia_still")
	still:SetPos(trace.HitPos)
	still:SetAngles(Angle(0, client:EyeAngles().y + 180, 0))
	still:Spawn()
	still:SetOwnerID(character:GetID())
	still.ownerFaction = character:GetFaction()
	still.ownerSteamID = client:SteamID64()
	still:DropToFloor()

	ix.log.Add(client, "mafiaStill", "set up a still.")
	return true
end

-- Stills survive restarts: saved with Helix's normal SaveData cycle and put back on load.
function PLUGIN:SaveData()
	local stills = {}

	for _, still in ipairs(ents.FindByClass("ix_mafia_still")) do
		local faction = ix.faction.indices[still.ownerFaction or 0]

		stills[#stills + 1] = {
			pos = still:GetPos(),
			ang = still:GetAngles(),
			owner = still:GetOwnerID(),
			steamID = still.ownerSteamID,
			faction = faction and faction.uniqueID,
			jars = still:GetJars()
		}
	end

	self:SetData({stills = stills, runs = ix.bootleg.runPoints})
end

function PLUGIN:LoadData()
	local data = self:GetData() or {}
	local stills = data.stills or (data[1] and data) or {} -- older saves were just the list of stills

	ix.bootleg.LoadRunPoints(data.runs)

	for _, info in ipairs(stills) do
		local still = ents.Create("ix_mafia_still")
		still:SetPos(info.pos)
		still:SetAngles(info.ang)
		still:Spawn()
		still:SetOwnerID(info.owner or 0)
		still:SetJars(math.min(info.jars or 0, ix.config.Get("mafiaStillMaxJars", 4)))
		still.ownerSteamID = info.steamID
		still.ownerFaction = info.faction and ix.faction.teams[info.faction] and ix.faction.teams[info.faction].index
		-- Counts as old enough to raid: it was running before the restart.
		still.placedAt = CurTime() - ix.config.Get("mafiaRaidMinAge", 180)
	end
end
