--[[
	CLIENT ONLY. The Tab scoreboard: draws the list the server sent, decides nothing.
	Strangers arrive with no name or look, and get the silhouette.
]]

local PLUGIN = PLUGIN
local UI = ix.mafiaUI

local REFRESH = 3
local ROW_HEIGHT = 52
local FACE = 40

local data -- last list from the server
local lists = setmetatable({}, {__mode = "k"}) -- open list panels, refreshed when a list arrives

--[[ Face: a still close-up on the head, dressed by the outfit plugin when it can ]]

local FACEPANEL = {}

function FACEPANEL:Init()
	self:SetFOV(26)
	self:SetMouseInputEnabled(false)
end

function FACEPANEL:SetLook(look)
	if (ix.outfit and ix.outfit.DressPanel) then
		ix.outfit.DressPanel(self, look)
	else
		self:SetModel(look.rig)
	end

	local entity = self.Entity

	if (!IsValid(entity)) then
		return
	end

	entity:SetSkin(look.skin or 0)

	local sequence = entity:LookupSequence("idle_all_01")
	entity:ResetSequence(sequence > 0 and sequence or 0)
	entity:SetAngles(Angle(0, 0, 0))
	entity:SetupBones()

	local bone = entity:LookupBone("ValveBiped.Bip01_Head1")
	local head = bone and entity:GetBonePosition(bone)

	if (!head or head == entity:GetPos()) then
		head = entity:GetPos() + Vector(0, 0, 64)
	end

	head = head + Vector(0, 0, 1)

	self:SetLookAt(head)
	self:SetCamPos(head + Vector(28, 0, 0))
	entity:SetEyeTarget(head + Vector(28, 0, 0))
end

function FACEPANEL:LayoutEntity()
	-- keep still: DModelPanel spins its model by default
end

function FACEPANEL:Paint(w, h)
	surface.SetDrawColor(255, 255, 255, 6)
	surface.DrawRect(0, 0, w, h)

	DModelPanel.Paint(self, w, h)
end

vgui.Register("ixMafiaScoreboardFace", FACEPANEL, "DModelPanel")

-- Head and shoulders in a muted grey, for anyone you don't know.
local function DrawSilhouette(x, y, size)
	local c = UI.colors.line
	local headSize = math.Round(size * 0.36)

	surface.SetDrawColor(255, 255, 255, 6)
	surface.DrawRect(x, y, size, size)

	draw.RoundedBox(headSize * 0.5, x + (size - headSize) * 0.5, y + size * 0.2, headSize, headSize, c)
	draw.RoundedBoxEx(math.Round(size * 0.2), x + size * 0.18, y + size * 0.62, size * 0.64, size * 0.38, c,
		true, true, false, false)
end

--[[ One row ]]

local ROW = {}

function ROW:Init()
	self:Dock(TOP)
	self:SetTall(UI.Scale(ROW_HEIGHT))
	self:SetMouseInputEnabled(false)
end

function ROW:SetRow(row)
	self.row = row

	if (row.look) then
		local size = UI.Scale(FACE)

		self.face = self:Add("ixMafiaScoreboardFace")
		self.face:SetSize(size, size)
		self.face:SetPos(UI.Scale(12), math.Round((self:GetTall() - size) * 0.5))
		self.face:SetLook(row.look)
	end
end

function ROW:SetPing(ping)
	if (self.row) then
		self.row.ping = ping
	end
end

function ROW:Paint(w, h)
	local colors = UI.colors
	local row = self.row

	if (!row) then
		return
	end

	local size = UI.Scale(FACE)
	local left = UI.Scale(12)
	local textX = left + size + UI.Scale(14)

	if (row.you) then
		surface.SetDrawColor(colors.accent.r, colors.accent.g, colors.accent.b, 10)
		surface.DrawRect(0, 0, w, h)
	end

	if (!row.look) then
		DrawSilhouette(left, math.Round((h - size) * 0.5), size)
	end

	local name = row.name or "Unknown"
	local nameColor = row.name and !row.stranger and colors.text or colors.muted

	if (row.org) then
		draw.SimpleText(name, "mafiaUI.Body", textX, h * 0.5 - UI.Scale(1), nameColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)

		local orgColor = row.org.color and Color(row.org.color[1], row.org.color[2], row.org.color[3]) or colors.muted
		draw.SimpleText(row.org.text, "mafiaUI.Small", textX, h * 0.5 + UI.Scale(1), orgColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	else
		draw.SimpleText(name, "mafiaUI.Body", textX, h * 0.5, nameColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	local right = w - UI.Scale(14)

	draw.SimpleText(tostring(row.ping or 0), "mafiaUI.Small", right, h * 0.5, colors.muted, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

	if (row.you or row.stranger) then
		surface.SetFont("mafiaUI.Small")
		local pingWidth = surface.GetTextSize("0000")

		draw.SimpleText(row.you and "YOU" or "UNKNOWN IC", "mafiaUI.Label", right - pingWidth - UI.Scale(12), h * 0.5,
			row.you and colors.accent or colors.danger, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	UI.DrawRule(left, h - 1, w - left * 2)
end

vgui.Register("ixMafiaScoreboardRow", ROW, "DPanel")

--[[ The list (also used as Helix's "ixScoreboard", so nothing else draws names from the client) ]]

local LIST = {}

local function Signature(rows)
	local parts = {}

	for i, row in ipairs(rows) do
		local look = row.look
		parts[i] = (row.name or "?") .. "|" .. (row.org and row.org.text or "") .. "|" .. (look and look.rig or "")
			.. "|" .. (look and #(look.parts or {}) or 0) .. "|" .. (row.stranger and 1 or 0)
	end

	return table.concat(parts, ";")
end

function LIST:Init()
	self.scroll = self:Add("ixMafiaScroll")
	self.scroll:Dock(FILL)
	self.rows = {}
	self.nextRequest = 0
	lists[self] = true

	self:Populate()
end

function LIST:Think()
	if (CurTime() >= self.nextRequest) then
		self.nextRequest = CurTime() + REFRESH
		PLUGIN.Request()
	end
end

function LIST:Populate()
	local rows = data and data.rows or {}
	local signature = Signature(rows)

	if (signature == self.signature and #self.rows == #rows) then
		for i, row in ipairs(rows) do
			self.rows[i]:SetPing(row.ping)
		end

		return
	end

	self.signature = signature
	self.scroll:Clear()
	self.rows = {}

	for i, row in ipairs(rows) do
		local panel = self.scroll:Add("ixMafiaScoreboardRow")
		panel:SetRow(row)
		self.rows[i] = panel
	end
end

vgui.Register("ixMafiaScoreboardList", LIST, "EditablePanel")
vgui.Register("ixScoreboard", table.Copy(LIST), "EditablePanel")

--[[ The Tab window ]]

local BOARD = {}

function BOARD:Init()
	local width = math.min(UI.Scale(560), ScrW() - 32)
	local height = math.min(UI.Scale(640), ScrH() - 64)

	self:SetSize(width, height)
	self:Center()
	self:MakePopup()
	self:SetKeyboardInputEnabled(false)
	self:DockPadding(0, UI.Scale(58), 0, UI.Scale(10))

	self.list = self:Add("ixMafiaScoreboardList")
	self.list:Dock(FILL)
end

function BOARD:Paint(w, h)
	local colors = UI.colors
	local pad = UI.Scale(14)

	UI.DrawPanel(0, 0, w, h)

	draw.SimpleText(GetHostName(), "mafiaUI.Heading", pad, UI.Scale(16), colors.text, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	local total = data and data.total or #player.GetAll()
	draw.SimpleText(total .. " IN TOWN", "mafiaUI.Label", w - pad, UI.Scale(22), colors.muted, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	UI.DrawRule(pad, UI.Scale(50), w - pad * 2, colors.line)
end

vgui.Register("ixMafiaScoreboard", BOARD, "EditablePanel")

--[[ Wiring ]]

local lastRequest = 0

function PLUGIN.Request()
	if (RealTime() - lastRequest < 0.5) then
		return
	end

	lastRequest = RealTime()
	net.Start("ixMafiaScoreboardRequest")
	net.SendToServer()
end

net.Receive("ixMafiaScoreboard", function()
	data = net.ReadTable()

	for panel in pairs(lists) do
		if (IsValid(panel)) then
			panel:Populate()
		else
			lists[panel] = nil
		end
	end
end)

function PLUGIN:ScoreboardShow()
	if (!LocalPlayer():GetCharacter()) then
		return -- in the character menu: let Helix do what it does there
	end

	if (IsValid(ix.gui.mafiaScoreboard)) then
		ix.gui.mafiaScoreboard:Remove()
	end

	ix.gui.mafiaScoreboard = vgui.Create("ixMafiaScoreboard")
	return true
end

function PLUGIN:ScoreboardHide()
	if (IsValid(ix.gui.mafiaScoreboard)) then
		ix.gui.mafiaScoreboard:Remove()
		return true
	end
end

-- Tab is the scoreboard now, so the F1 menu doesn't need Helix's own scoreboard tab.
function PLUGIN:InitializedPlugins()
	hook.Remove("CreateMenuButtons", "ixScoreboard")
end

function PLUGIN:OnCharacterMenuCreated()
	if (IsValid(ix.gui.mafiaScoreboard)) then
		ix.gui.mafiaScoreboard:Remove()
	end
end
