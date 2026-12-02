--[[
	SHARED. The police radio: /r or /radio reaches every officer on duty, anywhere on the map.
	Anyone standing next to an officer hears their side of it, so watch what you say in public.
	A restrained or downed officer can't reach their radio.
]]

local NEARBY = 160 * 160

local function IsOfficer(client)
	local character = IsValid(client) and client:GetCharacter()
	return character and ix.org.IsPolice(character:GetFaction()) or false
end

ix.chat.Register("radio", {
	format = "[Radio] %s: \"%s\"",
	color = Color(140, 170, 200),
	prefix = {"/r", "/radio"},
	description = "Talk on the police radio.",
	indicator = "chatTalking",
	deadCanChat = false,
	CanSay = function(self, speaker, text)
		if (!IsOfficer(speaker)) then
			speaker:NotifyLocalized("mafiaNotPolice")
			return false
		end

		if (speaker:IsRestricted()) then
			speaker:Notify("You can't reach your radio.")
			return false
		end
	end,
	CanHear = function(self, speaker, listener)
		return IsOfficer(listener) or speaker:GetPos():DistToSqr(listener:GetPos()) <= NEARBY
	end
})
