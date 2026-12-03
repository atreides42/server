--[[
	CLIENT ONLY. Draws what the server sent and nothing more:
	  - a small label under the crosshair naming the faction that owns the door you look at, and
	    the place's name (the server only sends the properties this player may know about)
	  - for admins with the physgun: a glow on the selected doors, a key hint, the property window
]]

local doors = {} -- [entity index] = {faction index, property name, shared with you}
local selected = {} -- [entity index] = true, the admin tool's selection
local RANGE = 140 * 140
local alpha = 0
local shown

net.Receive("ixMafiaDoorOwners", function()
	doors = {}

	for _ = 1, net.ReadUInt(10) do
		local info = {net.ReadUInt(8), net.ReadString(), net.ReadBool()}

		for _ = 1, net.ReadUInt(8) do
			doors[net.ReadUInt(16)] = info
		end
	end
end)

net.Receive("ixMafiaPropSelection", function()
	selected = {}

	for _ = 1, net.ReadUInt(10) do
		selected[net.ReadUInt(16)] = true
	end
end)

local function Blocked(client)
	return !client:Alive() or !client:GetCharacter() or IsValid(ix.gui.menu) or IsValid(ix.gui.characterMenu)
end

local function Target(client)
	if (Blocked(client)) then
		return
	end

	local trace = client:GetEyeTraceNoCursor()
	local entity = trace.Entity

	if (IsValid(entity) and doors[entity:EntIndex()] and trace.StartPos:DistToSqr(trace.HitPos) < RANGE) then
		return doors[entity:EntIndex()]
	end
end

local function HoldingTool(client)
	local weapon = client:GetActiveWeapon()

	return client:IsAdmin() and IsValid(weapon) and weapon:GetClass() == "weapon_physgun"
end

hook.Add("HUDPaint", "ixMafiaDoorOwner", function()
	local client = LocalPlayer()
	local UI = ix.mafiaUI

	if (!IsValid(client) or !UI) then
		return
	end

	-- Admin tool hint, only while it's useful.
	if (HoldingTool(client) and !Blocked(client)) then
		local count = table.Count(selected)
		local entity = client:GetEyeTraceNoCursor().Entity
		local onDoor = IsValid(entity) and entity:IsDoor()

		if (count > 0 or onDoor) then
			local text = (count > 0 and (count .. " selected  ·  ") or "") .. "R select door  ·  Shift+R property"
			draw.SimpleText(text, "mafiaUI.HUDSmall", ScrW() * 0.5, ScrH() - UI.Scale(120),
				ColorAlpha(UI.colors.muted, 220), TEXT_ALIGN_CENTER)
		end
	end

	local target = Target(client)

	if (target) then
		shown = target
	end

	alpha = math.Approach(alpha, target and 1 or 0, FrameTime() * 4)

	if (alpha <= 0 or !shown) then
		return
	end

	local faction = ix.faction.indices[shown[1]]

	if (!faction) then
		return
	end

	local x, y = ScrW() * 0.5, ScrH() * 0.5 + UI.Scale(26)
	local _, height = draw.SimpleText(faction.name, "mafiaUI.HUDSmall", x, y,
		ColorAlpha(UI.colors.text, 210 * alpha), TEXT_ALIGN_CENTER)

	-- A short line in the faction's colour, so a glance is enough.
	local width = UI.Scale(24)
	surface.SetDrawColor(ColorAlpha(faction.color or UI.colors.accent, 200 * alpha))
	surface.DrawRect(x - width * 0.5, y + height + UI.Scale(3), width, 1)

	local place = shown[2] .. (shown[3] and "  ·  shared with you" or "")
	draw.SimpleText(place, "mafiaUI.Small", x, y + height + UI.Scale(8), ColorAlpha(UI.colors.muted, 200 * alpha), TEXT_ALIGN_CENTER)
end)

hook.Add("PreDrawHalos", "ixMafiaDoorSelection", function()
	local client = LocalPlayer()

	if (!IsValid(client) or !HoldingTool(client) or table.IsEmpty(selected)) then
		return
	end

	local list = {}

	for index in pairs(selected) do
		local entity = Entity(index)

		if (IsValid(entity)) then
			list[#list + 1] = entity
		end
	end

	halo.Add(list, ix.mafiaUI and ix.mafiaUI.colors.accent or color_white, 2, 2, 1, true, true)
end)

--[[ The property window (admins) ]]

local function Send(request)
	net.Start("ixMafiaPropEditorSave")
		net.WriteString(util.TableToJSON(request))
	net.SendToServer()
end

net.Receive("ixMafiaPropEditor", function()
	local data = util.JSONToTable(net.ReadString()) or {}
	local UI = ix.mafiaUI

	if (!UI) then
		return
	end

	if (IsValid(ix.gui.mafiaProperty)) then
		ix.gui.mafiaProperty:Remove()
	end

	local colors = UI.colors
	local frame = vgui.Create("ixMafiaFrame")
	frame:SetTitle(data.existing and "Property" or "New property", (data.doors or 0) .. " doors selected")
	frame:SetSize(UI.Scale(440), UI.Scale(560))
	frame:Center()
	frame:MakePopup()
	ix.gui.mafiaProperty = frame

	local choice = data.faction or ""

	local note = frame:Add("DLabel")
	note:Dock(TOP)
	note:SetFont("mafiaUI.Small")
	note:SetTextColor(colors.muted)
	note:SetWrap(true)
	note:SetAutoStretchVertical(true)
	note:SetText(data.existing and
		("Saving replaces its " .. (data.had or 0) .. " doors with the selection." ..
			(#(data.shared or {}) > 0 and (" Shared with " .. table.concat(data.shared, ", ") .. "; a new owner clears that.") or ""))
		or "Selected doors that belong to another property move to this one.")

	local name = frame:Add("ixMafiaEntry")
	name:Dock(TOP)
	name:DockMargin(0, UI.Scale(12), 0, UI.Scale(12))
	name:SetPlaceholder("Name, e.g. Vito's Pizzeria")
	name:SetValue(data.name or "")
	name:RequestFocus()

	local heading = UI.SectionLabel(frame, "Owned by")
	heading:Dock(TOP)

	local list = frame:Add("ixMafiaScroll")
	list:Dock(FILL)
	list:DockMargin(0, UI.Scale(6), 0, UI.Scale(10))

	local options = {{id = "", name = "Nobody"}}

	for _, faction in ipairs(data.factions or {}) do
		options[#options + 1] = faction
	end

	for _, option in ipairs(options) do
		local row = list:Add("DButton")
		row:Dock(TOP)
		row:SetTall(UI.Scale(30))
		row:SetText("")
		row:SetCursor("hand")
		row.Paint = function(this, w, h)
			local picked = choice == option.id

			draw.SimpleText(option.name, "mafiaUI.Body", UI.Scale(14), h * 0.5,
				picked and colors.accent or (this:IsHovered() and colors.text or colors.muted), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

			if (picked) then
				surface.SetDrawColor(colors.accent)
				surface.DrawRect(0, UI.Scale(8), 2, h - UI.Scale(16))
			end

			return true
		end
		row.DoClick = function()
			choice = option.id
		end
	end

	local buttons = frame:Add("Panel")
	buttons:Dock(BOTTOM)
	buttons:SetTall(UI.Scale(34))

	local save = buttons:Add("ixMafiaButton")
	save:SetLabel("Save")
	save:Dock(FILL)
	save.DoClick = function()
		Send({action = "save", name = name:GetValue(), faction = choice})
		frame:Close()
	end

	local clear = buttons:Add("ixMafiaButton")
	clear:SetLabel("Clear selection")
	clear:SizeToLabel()
	clear:Dock(LEFT)
	clear:DockMargin(0, 0, UI.Scale(8), 0)
	clear.DoClick = function()
		Send({action = "clear"})
		frame:Close()
	end

	if (data.existing) then
		local delete = buttons:Add("ixMafiaButton")
		delete:SetLabel("Delete")
		delete:SetVariant("danger")
		delete:SizeToLabel()
		delete:Dock(LEFT)
		delete:DockMargin(0, 0, UI.Scale(8), 0)
		delete.DoClick = function()
			Derma_Query("Delete " .. (data.name or "this property") .. "? Its doors will belong to nobody.", "Delete",
				"Delete", function() Send({action = "delete"}) end, "Keep it")
			frame:Close()
		end
	end
end)
