--[[
	CLIENT ONLY. Draws the interaction menu and the accept / decline card. What goes in them and
	whether anything is allowed is decided on the server (schema/sv_interact.lua).

	  C (the context menu key)  ask the server what you can do with whatever you're looking at
	                            (with the physgun or toolgun out, C is sandbox's menu as usual)
	  F2 / F3 (gm_showteam / gm_showspare1)  decline / accept the card at the bottom of the screen
	                            (F4 is third person, F1 the main menu: cl_keys.lua)
	The card's buttons can also be clicked while the menu (and so the cursor) is up.
]]

local UI = ix.mafiaUI

local function KeyName(bind, fallback)
	local key = input.LookupBinding(bind, true)
	return string.upper(key or fallback)
end

--[[ The menu ]]

local MENU = {}

function MENU:Init()
	self:SetWide(UI.Scale(300))
	self:MakePopup()
	self:SetKeyboardInputEnabled(false) -- keep walking until a field needs typing
	self:SetAlpha(0)
	self:AlphaTo(255, 0.1)

	self.wasDown = true -- the press that opened it doesn't count as a click outside
end

function MENU:SetData(target, data)
	self.target = target
	self.data = data
	self:ShowLines()
end

function MENU:Reset()
	self:Clear()
	self:DockPadding(UI.Scale(18), UI.Scale(14), UI.Scale(18), UI.Scale(14))
end

function MENU:AddHeader(kicker, title)
	local label = UI.SectionLabel(self, kicker or "")
	label:Dock(TOP)

	local name = self:Add("DLabel")
	name:SetFont("mafiaUI.Heading")
	name:SetText(title or "")
	name:SetTextColor(UI.colors.text)
	name:SizeToContents()
	name:Dock(TOP)
	name:DockMargin(0, UI.Scale(2), 0, UI.Scale(8))
end

-- A flat text row: hover tint, accent on hover. The look the roster rows use.
function MENU:AddRow(text, onClick, muted)
	local row = self:Add("DButton")
	row:SetText("")
	row:SetTall(UI.Scale(30))
	row:Dock(TOP)
	row:SetCursor(onClick and "hand" or "arrow")
	row.Paint = function(this, w, h)
		local colors = UI.colors
		local hovered = onClick and this:IsHovered()

		if (hovered) then
			surface.SetDrawColor(255, 255, 255, 10)
			surface.DrawRect(0, 0, w, h)
		end

		local color = muted and colors.muted or (hovered and colors.accent or colors.text)
		draw.SimpleText(text, "mafiaUI.Body", UI.Scale(6), h * 0.5, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		return true
	end
	row.DoClick = function()
		if (onClick) then
			surface.PlaySound("ui/buttonclickrelease.wav")
			onClick()
		end
	end

	return row
end

function MENU:ShowLines()
	self:Reset()
	self:SetKeyboardInputEnabled(false)
	self:AddHeader(self.data.kicker, self.data.title)

	local lines = self.data.lines or {}
	local section

	if (#lines == 0) then
		self:AddRow("Nothing to do here.", nil, true)
	end

	for _, line in ipairs(lines) do
		if (line.section != section) then
			section = line.section

			if (section != "") then
				local label = UI.SectionLabel(self, section)
				label:Dock(TOP)
				label:DockMargin(0, UI.Scale(8), 0, UI.Scale(2))
			end
		end

		self:AddRow(line.label, function()
			if (line.fields and #line.fields > 0) then
				self:ShowForm(line)
			else
				self:Send(line, {})
			end
		end)
	end

	self:Fit()
end

-- Fields for one line. Choices are rows to click; numbers and text are entries.
function MENU:ShowForm(line)
	self:Reset()
	self:AddHeader(self.data.title, line.label)

	local entries = {}
	local chosen = {}

	local submit = function()
		local values = {}

		for i, field in ipairs(line.fields) do
			values[i] = field.type == "choice" and (chosen[i] or "") or entries[i]:GetValue()
		end

		self:Send(line, values)
	end

	for i, field in ipairs(line.fields) do
		local label = UI.SectionLabel(self, (field.label or "") .. (field.optional and "  (optional)" or ""))
		label:Dock(TOP)
		label:DockMargin(0, UI.Scale(6), 0, UI.Scale(2))

		if (field.type == "choice") then
			local list = self:Add("ixMafiaScroll")
			list:Dock(TOP)
			list:SetTall(math.min(#field.choices, 6) * UI.Scale(28) + 2)

			if (#field.choices == 0) then
				list:SetTall(UI.Scale(28))

				local empty = list:Add("DLabel")
				empty:SetFont("mafiaUI.Small")
				empty:SetText("Nobody.")
				empty:SetTextColor(UI.colors.muted)
				empty:Dock(TOP)
			end

			for _, choice in ipairs(field.choices) do
				local option = list:Add("DButton")
				option:SetText("")
				option:SetTall(UI.Scale(28))
				option:Dock(TOP)
				option.Paint = function(this, w, h)
					local colors = UI.colors
					local selected = chosen[i] == choice.value

					if (selected or this:IsHovered()) then
						surface.SetDrawColor(255, 255, 255, selected and 14 or 7)
						surface.DrawRect(0, 0, w, h)
					end

					if (selected) then
						surface.SetDrawColor(colors.accent.r, colors.accent.g, colors.accent.b, 255)
						surface.DrawRect(0, 0, 2, h)
					end

					draw.SimpleText(choice.label, "mafiaUI.Small", UI.Scale(10), h * 0.5,
						selected and colors.accent or colors.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

					return true
				end
				option.DoClick = function()
					chosen[i] = choice.value

					-- A single choice and nothing else to fill in: go straight away.
					if (#line.fields == 1) then
						submit()
					end
				end
			end
		else
			local entry = self:Add("ixMafiaEntry")
			entry:Dock(TOP)
			entry:SetPlaceholder(field.placeholder or "")
			entry:SetNumeric(field.type == "number")

			if (field.max) then
				entry:SetMaximumCharCount(field.max)
			end

			entry.OnEnter = submit
			entries[i] = entry
		end
	end

	local buttons = self:Add("Panel")
	buttons:Dock(TOP)
	buttons:DockMargin(0, UI.Scale(12), 0, 0)
	buttons:SetTall(UI.Scale(30))

	local go = buttons:Add("ixMafiaButton")
	go:SetLabel("Go")
	go:SizeToLabel()
	go:Dock(LEFT)
	go.DoClick = submit

	local back = buttons:Add("ixMafiaButton")
	back:SetLabel("Back")
	back:SizeToLabel()
	back:Dock(LEFT)
	back:DockMargin(UI.Scale(8), 0, 0, 0)
	back.DoClick = function()
		self:ShowLines()
	end

	self:Fit()

	-- Typing needs the keyboard; give it only while a form is up.
	if (next(entries)) then
		self:SetKeyboardInputEnabled(true)

		for i = 1, #line.fields do
			if (entries[i]) then
				entries[i]:RequestFocus()
				break
			end
		end
	end
end

function MENU:Send(line, values)
	net.Start("ixMafiaInteractRun")
		net.WriteString(line.id)
		net.WriteUInt(#values, 4)

		for i = 1, #values do
			net.WriteString(tostring(values[i] or ""))
		end
	net.SendToServer()

	self:Close()
end

-- Height follows the content; the card sits just right of the crosshair.
function MENU:Fit()
	self:InvalidateLayout(true)
	self:SizeToChildren(false, true)

	local _, _, _, bottom = self:GetDockPadding()
	self:SetTall(self:GetTall() + bottom)
	self:SetPos(ScrW() * 0.5 + UI.Scale(48), math.max(ScrH() * 0.5 - self:GetTall() * 0.5, UI.Scale(16)))
end

function MENU:Close()
	if (self.bClosing) then
		return
	end

	self.bClosing = true
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
	self:AlphaTo(0, 0.08, 0, function()
		self:Remove()
	end)
end

function MENU:Think()
	if (input.IsKeyDown(KEY_ESCAPE) and gui.IsGameUIVisible()) then
		gui.HideGameUI()
		self:Close()
		return
	end

	-- A click anywhere off the menu (and off an accept / decline card) closes it.
	local down = input.IsMouseDown(MOUSE_LEFT) or input.IsMouseDown(MOUSE_RIGHT)

	if (down and !self.wasDown) then
		local hovered = vgui.GetHoveredPanel()
		local card = ix.gui.mafiaPrompt

		if (!IsValid(hovered) or !(hovered == self or self:IsOurChild(hovered) or
			(IsValid(card) and (hovered == card or card:IsOurChild(hovered))))) then
			self:Close()
			return
		end
	end

	self.wasDown = down

	-- The person walked off, or you did.
	local target = self.target

	if (target != nil and (!IsValid(target) or LocalPlayer():GetPos():DistToSqr(target:GetPos()) > 250 * 250)) then
		self:Close()
	elseif (!LocalPlayer():Alive()) then
		self:Close()
	end
end

function MENU:Paint(w, h)
	local colors = UI.colors

	UI.DrawPanel(0, 0, w, h, colors.bg, colors.line)
	surface.SetDrawColor(colors.accent.r, colors.accent.g, colors.accent.b, 255)
	surface.DrawRect(0, 0, 2, h)
end

vgui.Register("ixMafiaInteract", MENU, "EditablePanel")

local function CloseMenu()
	if (IsValid(ix.gui.mafiaInteract)) then
		ix.gui.mafiaInteract:Close()
		return true
	end
end

net.Receive("ixMafiaInteractMenu", function()
	local target = net.ReadEntity()
	local data = util.JSONToTable(net.ReadString() or "") or {}

	if (IsValid(ix.gui.mafiaInteract)) then
		ix.gui.mafiaInteract:Remove()
	end

	-- Opened on a person or object: close if it goes away. On yourself: nothing to watch.
	local menu = vgui.Create("ixMafiaInteract")
	menu:SetData(IsValid(target) and target or nil, data)
	ix.gui.mafiaInteract = menu
end)

--[[ The accept / decline card ]]

local prompt -- {id, title, text, accept, decline, expires, seconds, panel}

local function Answer(bAccepted)
	if (!prompt) then
		return
	end

	net.Start("ixMafiaPromptAnswer")
		net.WriteUInt(prompt.id, 16)
		net.WriteBool(bAccepted)
	net.SendToServer()

	if (IsValid(prompt.panel)) then
		prompt.panel:Remove()
	end

	prompt = nil
end

local function PromptButton(parent, text, hint, variant, onClick)
	local button = parent:Add("ixMafiaButton")
	button:SetLabel(text .. "  " .. hint)
	button:SetVariant(variant)
	button:SizeToLabel()
	button:Dock(LEFT)
	button:DockMargin(0, 0, UI.Scale(8), 0)
	button.DoClick = onClick

	return button
end

local function ShowPrompt(data)
	local card = vgui.Create("EditablePanel")
	card:SetWide(UI.Scale(400))
	card:DockPadding(UI.Scale(16), UI.Scale(14), UI.Scale(16), UI.Scale(16))
	card:SetAlpha(0)
	card:AlphaTo(255, 0.2)
	card:SetMouseInputEnabled(true)

	local kicker = UI.SectionLabel(card, data.title)
	kicker:Dock(TOP)

	local text = card:Add("DLabel")
	text:SetFont("mafiaUI.Body")
	text:SetText(data.text)
	text:SetTextColor(UI.colors.text)
	text:SetWrap(true)
	text:SetAutoStretchVertical(true)
	text:Dock(TOP)
	text:DockMargin(0, UI.Scale(4), 0, UI.Scale(12))

	local buttons = card:Add("Panel")
	buttons:SetTall(UI.Scale(30))
	buttons:Dock(TOP)

	PromptButton(buttons, data.accept, KeyName("gm_showspare1", "F3"), "normal", function() Answer(true) end)
	PromptButton(buttons, data.decline, KeyName("gm_showteam", "F2"), "danger", function() Answer(false) end)

	card.Paint = function(this, w, h)
		local colors = UI.colors

		UI.DrawPanel(0, 0, w, h, colors.bg, colors.line)
		surface.SetDrawColor(colors.accent.r, colors.accent.g, colors.accent.b, 255)
		surface.DrawRect(0, 0, 2, h)
		UI.DrawBar(0, h - 2, w, 2, (data.expires - CurTime()) / data.seconds, colors.accent)
	end

	card.PerformLayout = function(this, w, h)
		this:SizeToChildren(false, true)
		this:SetTall(this:GetTall() + UI.Scale(16))
		this:SetPos(ScrW() * 0.5 - w * 0.5, ScrH() * 0.7)
	end

	card.Think = function(this)
		if (CurTime() > data.expires) then
			this:Remove()
		end
	end

	data.panel = card
	ix.gui.mafiaPrompt = card
	surface.PlaySound("buttons/button17.wav")
end

net.Receive("ixMafiaPrompt", function()
	local id = net.ReadUInt(16)

	if (!net.ReadBool()) then
		if (prompt and prompt.id == id) then
			if (IsValid(prompt.panel)) then
				prompt.panel:Remove()
			end

			prompt = nil
		end

		return
	end

	if (prompt and IsValid(prompt.panel)) then
		prompt.panel:Remove()
	end

	prompt = {
		id = id,
		title = net.ReadString(),
		text = net.ReadString(),
		accept = net.ReadString(),
		decline = net.ReadString()
	}

	prompt.seconds = math.max(net.ReadUInt(16), 1)
	prompt.expires = CurTime() + prompt.seconds

	ShowPrompt(prompt)
end)

--[[ Keys ]]

hook.Add("PlayerBindPress", "ixMafiaInteract", function(client, bind, pressed)
	if (!pressed) then
		return
	end

	bind = bind:lower()

	if (prompt and bind:find("gm_showspare1", 1, true)) then
		Answer(true)
		return true
	elseif (prompt and bind:find("gm_showteam", 1, true)) then
		Answer(false)
		return true
	end
end)

-- Helix runs on sandbox, which opens its context menu on C. Ours takes over, except while
-- building: with the physgun or toolgun out you get sandbox's menu (right-click > Make Persistent).
local BUILD_TOOLS = {weapon_physgun = true, gmod_tool = true}

hook.Add("OnContextMenuOpen", "ixMafiaInteract", function()
	local client = LocalPlayer()
	local weapon = client:GetActiveWeapon()

	if (IsValid(weapon) and BUILD_TOOLS[weapon:GetClass()]) then
		return
	end

	if (CloseMenu()) then
		return false
	end

	if (client:GetCharacter() and !IsValid(ix.gui.menu) and !IsValid(ix.gui.characterMenu)) then
		net.Start("ixMafiaInteractOpen")
		net.SendToServer()
	end

	return false -- returning anything stops sandbox opening its own menu
end)
