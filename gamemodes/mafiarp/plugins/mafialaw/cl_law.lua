--[[
	CLIENT ONLY. Draws what the server decided: a HUD line when you're restrained or in jail,
	and the wanted list for police. Nothing here changes game state.
]]

local wanted = {} -- {{name, reason, expires (CurTime)}}

net.Receive("ixMafiaWanted", function()
	wanted = {}

	for i = 1, net.ReadUInt(8) do
		wanted[i] = {net.ReadString(), net.ReadString(), CurTime() + net.ReadUInt(16)}
	end
end)

local MAX_WANTED_LINES = 4

function PLUGIN:GetMafiaHUDLines(lines, character)
	local client = LocalPlayer()
	local colors = ix.mafiaUI.colors
	local finish = client:GetLocalVar("mafiaJailEnd")

	if (finish) then
		local seconds = math.max(math.ceil(finish - CurTime()), 0)
		lines[#lines + 1] = {string.format("In jail  ·  %d:%02d left", math.floor(seconds / 60), seconds % 60), colors.danger}
		lines[#lines + 1] = {client:GetLocalVar("mafiaJailReason", ""), colors.muted}
	end

	local restraint = client:GetNetVar("mafiaRestraint")

	if (restraint) then
		lines[#lines + 1] = {restraint == "cuffs" and "Handcuffed" or "Tied up", colors.danger}
	end

	if (!ix.org.IsPolice(character:GetFaction())) then
		return
	end

	local shown = 0

	for _, entry in ipairs(wanted) do
		if (entry[3] > CurTime()) then
			shown = shown + 1

			if (shown <= MAX_WANTED_LINES) then
				lines[#lines + 1] = {"Wanted: " .. entry[1] .. "  ·  " .. entry[2], colors.accent}
			end
		end
	end

	if (shown > MAX_WANTED_LINES) then
		lines[#lines + 1] = {"+" .. (shown - MAX_WANTED_LINES) .. " more wanted", colors.muted}
	end
end

-- Helix shows a big "restricted" message for restricted players unless told not to; the law
-- plugin always restricts quietly and shows the line above instead.
