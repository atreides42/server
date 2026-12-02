--[[
	Base panels for MafiaRP menus. All flat: a dark fill, 1px lines, one accent colour.
	  ixMafiaFrame   popup window with a title and a quiet close link
	  ixMafiaButton  text button; SetVariant("danger") for destructive ones
	  ixMafiaEntry   single-line text entry with an underline
	  ixMafiaScroll  scroll panel with a hairline scrollbar
	Colours are read at paint time, so a changed palette applies immediately.
]]

local UI = ix.mafiaUI

--[[ ixMafiaButton ]]

local BUTTON = {}

function BUTTON:Init()
	self:SetFont("mafiaUI.Body")
	self:SetText("")
	self:SetTall(UI.Scale(34))
	self:SetCursor("hand")
	self.label = ""
	self.variant = "normal"
	self.hoverFraction = 0
end

function BUTTON:SetLabel(text)
	self.label = text
end

function BUTTON:SetVariant(variant)
	self.variant = variant
end

function BUTTON:SizeToLabel(padding)
	surface.SetFont("mafiaUI.Body")
	self:SetWide(surface.GetTextSize(self.label) + (padding or UI.Scale(28)))
end

function BUTTON:Think()
	local target = (self:IsHovered() and self:IsEnabled()) and 1 or 0
	self.hoverFraction = Lerp(FrameTime() * 14, self.hoverFraction, target)
end

function BUTTON:Paint(w, h)
	local colors = UI.colors
	local enabled = self:IsEnabled()
	local accent = self.variant == "danger" and colors.danger or colors.accent

	surface.SetDrawColor(255, 255, 255, 6 + 10 * self.hoverFraction)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(accent.r, accent.g, accent.b, enabled and (40 + 140 * self.hoverFraction) or 20)
	surface.DrawOutlinedRect(0, 0, w, h)

	local textColor = !enabled and colors.muted or (self.hoverFraction > 0.5 and accent or colors.text)
	draw.SimpleText(self.label, "mafiaUI.Body", w * 0.5, h * 0.5, textColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	return true
end

function BUTTON:OnMousePressed(code)
	if (self:IsEnabled()) then
		surface.PlaySound("ui/buttonclickrelease.wav")
	end

	DButton.OnMousePressed(self, code)
end

vgui.Register("ixMafiaButton", BUTTON, "DButton")

--[[ ixMafiaEntry ]]

local ENTRY = {}

function ENTRY:Init()
	self:SetFont("mafiaUI.Body")
	self:SetTall(UI.Scale(34))
	self:SetPaintBackground(false)
	self:SetTextColor(UI.colors.text)
	self:SetCursorColor(UI.colors.accent)
	self:SetHighlightColor(ColorAlpha(UI.colors.accent, 90))
	self:SetDrawLanguageID(false)
end

function ENTRY:SetPlaceholder(text)
	self:SetPlaceholderText(text)
	self:SetPlaceholderColor(UI.colors.muted)
end

function ENTRY:Paint(w, h)
	local colors = UI.colors

	surface.SetDrawColor(colors.panel.r, colors.panel.g, colors.panel.b, colors.panel.a)
	surface.DrawRect(0, 0, w, h)

	local line = self:HasFocus() and colors.accent or colors.line
	surface.SetDrawColor(line.r, line.g, line.b, line.a)
	surface.DrawRect(0, h - 1, w, 1)

	self:DrawTextEntryText(colors.text, self:GetHighlightColor(), colors.accent)
end

vgui.Register("ixMafiaEntry", ENTRY, "DTextEntry")

--[[ ixMafiaScroll ]]

local SCROLL = {}

function SCROLL:Init()
	local bar = self:GetVBar()
	bar:SetWide(UI.Scale(4))
	bar:SetHideButtons(true)

	bar.Paint = function(this, w, h)
		surface.SetDrawColor(255, 255, 255, 8)
		surface.DrawRect(0, 0, w, h)
	end

	bar.btnGrip.Paint = function(this, w, h)
		local c = UI.colors.accent
		surface.SetDrawColor(c.r, c.g, c.b, this:IsHovered() and 200 or 110)
		surface.DrawRect(0, 0, w, h)
	end
end

vgui.Register("ixMafiaScroll", SCROLL, "DScrollPanel")

--[[ ixMafiaFrame ]]

local FRAME = {}

function FRAME:Init()
	self.title = ""
	self.subtitle = nil
	self.headerHeight = UI.Scale(64)
	self.openTime = SysTime()

	self:DockPadding(UI.Scale(24), self.headerHeight + UI.Scale(12), UI.Scale(24), UI.Scale(20))

	self.close = self:Add("DButton")
	self.close:SetText("")
	self.close:SetCursor("hand")
	self.close.Paint = function(this, w, h)
		local color = this:IsHovered() and UI.colors.text or UI.colors.muted
		draw.SimpleText("CLOSE", "mafiaUI.Label", w, h * 0.5, color, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		return true
	end
	self.close.DoClick = function()
		self:Close()
	end

	self:SetAlpha(0)
	self:AlphaTo(255, 0.15)
end

function FRAME:SetTitle(title, subtitle)
	self.title = title
	self.subtitle = subtitle
end

function FRAME:PerformLayout(w, h)
	self.close:SetSize(UI.Scale(80), UI.Scale(20))
	self.close:SetPos(w - UI.Scale(24) - self.close:GetWide(), UI.Scale(22))
end

function FRAME:Close()
	if (self.bClosing) then
		return
	end

	self.bClosing = true
	self:AlphaTo(0, 0.1, 0, function()
		self:Remove()
	end)

	if (self.OnClose) then
		self:OnClose()
	end
end

function FRAME:Think()
	-- Escape closes the window instead of opening the game menu.
	if (input.IsKeyDown(KEY_ESCAPE) and gui.IsGameUIVisible()) then
		gui.HideGameUI()
		self:Close()
	end
end

function FRAME:Paint(w, h)
	local colors = UI.colors

	Derma_DrawBackgroundBlur(self, self.openTime)
	UI.DrawPanel(0, 0, w, h, colors.bg, colors.line)

	local x = UI.Scale(24)

	draw.SimpleText(self.title, "mafiaUI.Title", x, UI.Scale(14), colors.text)

	if (self.subtitle) then
		surface.SetFont("mafiaUI.Title")
		local titleWidth = surface.GetTextSize(self.title)

		draw.SimpleText(self.subtitle, "mafiaUI.Body", x + titleWidth + UI.Scale(14), UI.Scale(25), colors.muted)
	end

	-- Short accent stroke over a full hairline: the only decoration.
	UI.DrawRule(x, self.headerHeight - 1, w - x * 2, colors.line)
	UI.DrawRule(x, self.headerHeight - 1, UI.Scale(40), colors.accent)
end

vgui.Register("ixMafiaFrame", FRAME, "EditablePanel")

-- Small helper: a label in small caps used for section headers.
function UI.SectionLabel(parent, text)
	local label = parent:Add("DLabel")
	label:SetFont("mafiaUI.Label")
	label:SetText(text:utf8upper())
	label:SetTextColor(UI.colors.muted)
	label:SizeToContents()

	return label
end
