ix.mafiaUI = ix.mafiaUI or {}

local UI = ix.mafiaUI

-- Kept identical to the character menu's fallback palette so both always match.
UI.colors = {
	bg = Color(10, 10, 10, 235),
	panel = Color(255, 255, 255, 6),
	hover = Color(255, 255, 255, 14),
	line = Color(255, 255, 255, 22),
	text = Color(228, 224, 216),
	muted = Color(140, 136, 128),
	accent = Color(176, 150, 104),
	danger = Color(170, 80, 70),
	good = Color(120, 150, 105)
}

function UI.Scale(value)
	return math.Round(value * math.Clamp(ScrH() / 1080, 0.75, 1.6))
end

local function CreateFonts(genericFont)
	genericFont = genericFont or ix.config.Get("genericFont", "Roboto")

	local fonts = {
		["mafiaUI.Title"] = {size = 30, weight = 300},
		["mafiaUI.Heading"] = {size = 20, weight = 500},
		["mafiaUI.Body"] = {size = 17, weight = 400},
		["mafiaUI.Small"] = {size = 14, weight = 400},
		["mafiaUI.Label"] = {size = 13, weight = 600}, -- small caps labels
		["mafiaUI.HUD"] = {size = 18, weight = 500, shadow = true},
		["mafiaUI.HUDSmall"] = {size = 15, weight = 400, shadow = true}
	}

	for name, data in pairs(fonts) do
		surface.CreateFont(name, {
			font = genericFont,
			size = UI.Scale(data.size),
			weight = data.weight,
			extended = true,
			antialias = true,
			shadow = data.shadow
		})
	end
end

hook.Add("LoadFonts", "ixMafiaUI", function(font, genericFont)
	CreateFonts(genericFont)
end)

hook.Add("OnScreenSizeChanged", "ixMafiaUI", function()
	CreateFonts()
end)

--[[ Drawing helpers. Plain rectangles only: cheap to draw every frame. ]]

local surface = surface

function UI.DrawPanel(x, y, w, h, fill, border)
	local c = fill or UI.colors.bg
	surface.SetDrawColor(c.r, c.g, c.b, c.a)
	surface.DrawRect(x, y, w, h)

	if (border != false) then
		c = border or UI.colors.line
		surface.SetDrawColor(c.r, c.g, c.b, c.a)
		surface.DrawOutlinedRect(x, y, w, h)
	end
end

function UI.DrawRule(x, y, w, color)
	local c = color or UI.colors.line
	surface.SetDrawColor(c.r, c.g, c.b, c.a)
	surface.DrawRect(x, y, w, 1)
end

-- A thin progress bar: track plus fill.
function UI.DrawBar(x, y, w, h, fraction, color)
	local c = UI.colors.line
	surface.SetDrawColor(c.r, c.g, c.b, c.a)
	surface.DrawRect(x, y, w, h)

	c = color or UI.colors.accent
	surface.SetDrawColor(c.r, c.g, c.b, c.a)
	surface.DrawRect(x, y, math.Round(w * math.Clamp(fraction, 0, 1)), h)
end

function UI.Money(amount)
	return ix.currency.Get(math.floor(amount or 0))
end

-- "3 hours ago" style, for ledgers and the roster.
function UI.TimeAgo(timestamp)
	local seconds = math.max(os.time() - (timestamp or 0), 0)

	if (seconds < 90) then
		return "just now"
	elseif (seconds < 3600) then
		return math.floor(seconds / 60) .. "m ago"
	elseif (seconds < 86400) then
		return math.floor(seconds / 3600) .. "h ago"
	end

	return math.floor(seconds / 86400) .. "d ago"
end

-- Fonts may be requested before Helix fires LoadFonts on a lua refresh.
if (ix.config.Get) then
	CreateFonts()
end
