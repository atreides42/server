-- Drinking: a soft blur and a little colour loss while the server says you're drunk.
-- The server sets the "mafiaDrunk" local var (an end time); this only draws it.

local colorMod = {
	["$pp_colour_addr"] = 0,
	["$pp_colour_addg"] = 0,
	["$pp_colour_addb"] = 0,
	["$pp_colour_brightness"] = 0,
	["$pp_colour_contrast"] = 1,
	["$pp_colour_colour"] = 1,
	["$pp_colour_mulr"] = 0,
	["$pp_colour_mulg"] = 0,
	["$pp_colour_mulb"] = 0
}

hook.Add("RenderScreenspaceEffects", "ixMafiaDrunk", function()
	local client = LocalPlayer()
	local remaining = (client.GetLocalVar and client:GetLocalVar("mafiaDrunk", 0) or 0) - CurTime()

	if (remaining <= 0) then
		return
	end

	-- Fades out over the last 10 seconds.
	local strength = math.Clamp(remaining / 10, 0, 1)

	DrawMotionBlur(0.08, 0.6 * strength, 0.02)

	colorMod["$pp_colour_colour"] = 1 - 0.25 * strength
	DrawColorModify(colorMod)
end)
