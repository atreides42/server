--[[
	CLIENT ONLY. While you're down: the world drains of colour and blurs, darker as time runs
	out, and the HUD counts down.
]]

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

hook.Add("RenderScreenspaceEffects", "ixMafiaDowned", function()
	local finish = LocalPlayer():GetNetVar("mafiaDowned")

	if (!finish) then
		return
	end

	local total = math.max(ix.config.Get("mafiaBleedTime", 60), 1)
	local fraction = 1 - math.Clamp((finish - CurTime()) / total, 0, 1) -- 0 just downed, 1 about to die

	colorMod["$pp_colour_colour"] = 0.35 - 0.3 * fraction
	colorMod["$pp_colour_brightness"] = -0.05 - 0.15 * fraction
	colorMod["$pp_colour_addr"] = 0.04
	DrawColorModify(colorMod)
	DrawMotionBlur(0.1, 0.5 + 0.3 * fraction, 0.02)
end)

function PLUGIN:GetMafiaHUDLines(lines, character)
	local finish = LocalPlayer():GetNetVar("mafiaDowned")

	if (finish) then
		local seconds = math.max(math.ceil(finish - CurTime()), 0)
		lines[#lines + 1] = {"Bleeding out  ·  " .. seconds .. "s  ·  C to give up", ix.mafiaUI.colors.danger}
	end
end
