--[[
	CLIENT ONLY. The City Herald card: slides down from the top centre, holds, slides away.
	Drawn in HUDPaint from one cached entry, no panels.
]]

local HOLD = 7
local SLIDE = 0.35

local current -- {headline, subline, bAd, start}

net.Receive("ixMafiaNews", function()
	local headline = net.ReadString()
	local subline = net.ReadString()
	local bAd = net.ReadBool()

	if (!ix.option.Get("mafiaNewsCards", true)) then
		return
	end

	current = {headline, subline, bAd, CurTime()}
	surface.PlaySound(bAd and "buttons/lightswitch2.wav" or "ambient/levels/canals/windchime2.wav")
end)

hook.Add("HUDPaint", "ixMafiaNews", function()
	if (!current) then
		return
	end

	local UI = ix.mafiaUI
	local elapsed = CurTime() - current[4]

	if (elapsed > HOLD + SLIDE * 2) then
		current = nil
		return
	end

	-- 0 -> 1 sliding in, 1 holding, 1 -> 0 sliding out.
	local shown = math.min(elapsed / SLIDE, 1, (HOLD + SLIDE * 2 - elapsed) / SLIDE)
	shown = math.ease and math.ease.OutCubic(math.Clamp(shown, 0, 1)) or math.Clamp(shown, 0, 1)

	local colors = UI.colors
	local headlineFont = current[3] and "mafiaUI.Body" or "mafiaUI.Heading"

	-- Grow to fit the text, up to most of the screen.
	if (!current.width) then
		surface.SetFont(headlineFont)
		local headlineWidth = surface.GetTextSize(current[1])
		surface.SetFont("mafiaUI.Small")
		local sublineWidth = surface.GetTextSize(current[2])

		current.width = math.Clamp(math.max(headlineWidth, sublineWidth) + UI.Scale(36), UI.Scale(460), ScrW() * 0.8)
	end

	local w = current.width
	local h = UI.Scale(current[2] != "" and 92 or 70)
	local x = ScrW() * 0.5 - w * 0.5
	local y = -h + (h + UI.Scale(24)) * shown

	UI.DrawPanel(x, y, w, h, colors.bg, colors.line)
	UI.DrawRule(x, y, w, colors.accent)

	local pad = UI.Scale(18)
	local masthead = current[3] and "THE CITY HERALD  ·  CLASSIFIED" or "THE CITY HERALD  ·  EXTRA"

	draw.SimpleText(masthead, "mafiaUI.Label", x + pad, y + UI.Scale(12), colors.accent)
	draw.SimpleText(current[1], headlineFont, x + pad, y + UI.Scale(32), colors.text)

	if (current[2] != "") then
		draw.SimpleText(current[2], "mafiaUI.Small", x + pad, y + UI.Scale(60), colors.muted)
	end
end)
