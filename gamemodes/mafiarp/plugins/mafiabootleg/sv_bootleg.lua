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
	still:DropToFloor()

	ix.log.Add(client, "mafiaStill", "set up a still.")
	return true
end
