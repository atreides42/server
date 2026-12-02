--[[
	CLIENT ONLY. The "Family" / "Department" tab in the Helix menu (F1).
	It draws what the server sends and turns button presses into requests. Buttons are greyed
	out using the same rank rules as the server, but only as a hint: the server checks again.
]]

local UI -- ix.mafiaUI, resolved at runtime (this plugin loads before mafiaui)

local function SendAction(action, id)
	net.Start("ixMafiaOrgAction")
		net.WriteString(action)
		net.WriteUInt(id or 0, 32)
	net.SendToServer()
end

local function SetMenuOpen(bOpen)
	net.Start("ixMafiaOrgRequest")
		net.WriteBool(bOpen)
	net.SendToServer()
end

--[[ A roster row ]]

local ROW = {}

function ROW:Init()
	self:SetTall(UI.Scale(38))
	self:SetCursor("hand")
	self.member = {}
end

function ROW:SetMember(member, rankName)
	self.member = member
	self.rankName = rankName
	self.status = member.online and "online" or UI.TimeAgo(member.seen)
end

function ROW:Paint(w, h)
	local colors = UI.colors
	local selected = self.selected

	if (selected or self:IsHovered()) then
		surface.SetDrawColor(255, 255, 255, selected and 14 or 7)
		surface.DrawRect(0, 0, w, h)
	end

	if (selected) then
		surface.SetDrawColor(colors.accent.r, colors.accent.g, colors.accent.b, 255)
		surface.DrawRect(0, 0, 2, h)
	end

	local pad = UI.Scale(14)
	local dot = UI.Scale(6)
	local dotColor = self.member.online and colors.good or colors.line

	surface.SetDrawColor(dotColor.r, dotColor.g, dotColor.b, dotColor.a)
	surface.DrawRect(pad, h * 0.5 - dot * 0.5, dot, dot)

	draw.SimpleText(self.member.name or "", "mafiaUI.Body", pad + dot + UI.Scale(12), h * 0.5, colors.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	draw.SimpleText(self.rankName or "", "mafiaUI.Small", w * 0.62, h * 0.5, colors.muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	draw.SimpleText(self.status, "mafiaUI.Small", w - pad, h * 0.5, colors.muted, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

	UI.DrawRule(0, h - 1, w, colors.panel)
end

--[[ The tab panel ]]

local PANEL = {}

function PANEL:Init()
	ix.gui.mafiaOrg = self

	self:Dock(FILL)
	self.data = nil
	SetMenuOpen(true)
end

function PANEL:OnRemove()
	SetMenuOpen(false)
end

function PANEL:Paint(w, h)
	if (!self.data) then
		draw.SimpleText("Loading...", "mafiaUI.Body", w * 0.5, h * 0.5, UI.colors.muted, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end

function PANEL:CanManage(member, perm)
	local character = LocalPlayer():GetCharacter()

	if (!character or !member or member.id == character:GetID() or !ix.org.HasPerm(character, perm)) then
		return false
	end

	local _, myRank = ix.org.GetRankInfo(character)
	return member.rank < myRank
end

function PANEL:SelectMember(member)
	self.selected = member

	for _, row in ipairs(self.rows or {}) do
		row.selected = row.member.id == member.id
	end

	self:UpdateButtons()
end

function PANEL:UpdateButtons()
	if (!self.promote) then
		return -- flat families have no member actions
	end

	local member = self.selected
	local character = LocalPlayer():GetCharacter()
	local _, myRank = ix.org.GetRankInfo(character)

	self.promote:SetEnabled(self:CanManage(member, "promote") and member.rank + 1 < (myRank or 0))
	self.demote:SetEnabled(self:CanManage(member, "promote") and member.rank > 1)
	self.remove:SetEnabled(self:CanManage(member, "kick"))
end

function PANEL:SetData(data)
	self.data = data
	self:Clear()

	local colors = UI.colors
	local faction = ix.faction.indices[data.faction]
	local character = LocalPlayer():GetCharacter()

	if (!faction or !character) then
		return
	end

	local pad = UI.Scale(24)
	self:DockPadding(pad, pad, pad, pad)

	-- Header: faction name and your rank.
	local header = self:Add("Panel")
	header:Dock(TOP)
	header:SetTall(UI.Scale(64))
	header.Paint = function(this, w, h)
		draw.SimpleText(faction.name, "mafiaUI.Title", 0, 0, colors.text)
		local rankName = ix.org.GetRankName(character)

		draw.SimpleText((rankName and (rankName .. "  ·  ") or "") .. Schema.Count(#data.members, "member", "members"),
			"mafiaUI.Body", 0, UI.Scale(36), colors.muted)

		UI.DrawRule(0, h - 1, w, colors.line)
		UI.DrawRule(0, h - 1, UI.Scale(40), colors.accent)
	end

	-- Bottom bar: member actions on the left, leave on the right.
	local actions = self:Add("Panel")
	actions:Dock(BOTTOM)
	actions:DockMargin(0, UI.Scale(12), 0, 0)
	actions:SetTall(UI.Scale(34))

	local function ActionButton(label, action, variant)
		local button = actions:Add("ixMafiaButton")
		button:SetLabel(label)
		button:SizeToLabel()
		button:Dock(LEFT)
		button:DockMargin(0, 0, UI.Scale(8), 0)
		button:SetVariant(variant or "normal")
		button:SetEnabled(false)
		button.DoClick = function()
			if (self.selected) then
				SendAction(action, self.selected.id)
			end
		end

		return button
	end

	-- Families are whitelisted by admins, so only ranked factions get member actions.
	self.promote, self.demote, self.remove = nil, nil, nil

	if (faction.ranks) then
		self.promote = ActionButton("Promote", "promote")
		self.demote = ActionButton("Demote", "demote")
		self.remove = ActionButton("Remove", "remove", "danger")
	end

	if (faction.ranks and !ix.org.IsLeader(character)) then
		local leave = actions:Add("ixMafiaButton")
		leave:SetLabel("Leave " .. (faction.isPolice and "the department" or "the family"))
		leave:SizeToLabel()
		leave:Dock(RIGHT)
		leave:SetVariant("danger")
		leave.DoClick = function()
			Derma_Query("Leave the " .. faction.name .. "? You'll go back to being a civilian.", "Leave",
				"Leave", function() SendAction("leave") end, "Stay")
		end
	end

	-- Right column (families only): what the family holds.
	if (faction.isFamily) then
		local side = self:Add("Panel")
		side:Dock(RIGHT)
		side:SetWide(UI.Scale(340))
		side:DockMargin(UI.Scale(24), UI.Scale(16), 0, 0)

		local holdingsLabel = UI.SectionLabel(side, "Holdings")
		holdingsLabel:Dock(TOP)
		holdingsLabel:DockMargin(0, 0, 0, UI.Scale(4))

		local holdings = data.holdings or {}
		local shownHoldings = math.min(#holdings, 6)

		local holdingList = side:Add("Panel")
		holdingList:Dock(TOP)
		holdingList:SetTall(UI.Scale(20) * math.max(shownHoldings, 1) + (#holdings > shownHoldings and UI.Scale(20) or 0))
		holdingList.Paint = function(this, w, h)
			if (#holdings == 0) then
				draw.SimpleText("Nothing yet.", "mafiaUI.Small", 0, 0, colors.muted)
				return
			end

			for i = 1, shownHoldings do
				local y = (i - 1) * UI.Scale(20)
				draw.SimpleText(holdings[i][2], "mafiaUI.Small", 0, y, colors.text)
				draw.SimpleText(holdings[i][1], "mafiaUI.Small", w - UI.Scale(10), y, colors.muted, TEXT_ALIGN_RIGHT)
			end

			if (#holdings > shownHoldings) then
				draw.SimpleText("and " .. (#holdings - shownHoldings) .. " more", "mafiaUI.Small", 0, shownHoldings * UI.Scale(20), colors.muted)
			end
		end
	end

	-- Roster.
	local rosterLabel = UI.SectionLabel(self, "Members")
	rosterLabel:Dock(TOP)
	rosterLabel:DockMargin(0, UI.Scale(16), 0, UI.Scale(6))

	local list = self:Add("ixMafiaScroll")
	list:Dock(FILL)

	table.sort(data.members, function(a, b)
		if (a.rank != b.rank) then
			return a.rank > b.rank
		end

		if (a.online != b.online) then
			return a.online
		end

		return a.name < b.name
	end)

	self.rows = {}

	for _, member in ipairs(data.members) do
		local row = list:Add("ixMafiaOrgRow")
		row:Dock(TOP)
		row:SetMember(member, faction.ranks and faction.ranks[member.rank] and faction.ranks[member.rank].name)
		row.OnMousePressed = function()
			self:SelectMember(member)
		end

		self.rows[#self.rows + 1] = row

		if (self.selected and self.selected.id == member.id) then
			self.selected = member
			row.selected = true
		end
	end

	if (self.selected) then
		self:UpdateButtons()
	end
end

vgui.Register("ixMafiaOrgRow", ROW, "Panel")
vgui.Register("ixMafiaOrgPanel", PANEL, "EditablePanel")

hook.Add("InitializedPlugins", "ixMafiaOrgMenu", function()
	UI = ix.mafiaUI
end)

UI = ix.mafiaUI -- set already on a Lua refresh

function PLUGIN:CreateMenuButtons(tabs)
	local character = LocalPlayer():GetCharacter()

	if (!character or !(ix.org.IsOrg(character:GetFaction()) or ix.org.IsFamily(character:GetFaction()))) then
		return
	end

	tabs[ix.org.IsPolice(character:GetFaction()) and "department" or "family"] = {
		Create = function(info, container)
			container:Add("ixMafiaOrgPanel")
		end
	}
end

net.Receive("ixMafiaOrgData", function()
	local length = net.ReadUInt(32)
	local raw = util.Decompress(net.ReadData(length) or "")
	local data = raw and util.JSONToTable(raw)

	if (data and IsValid(ix.gui.mafiaOrg)) then
		ix.gui.mafiaOrg:SetData(data)
	end
end)
