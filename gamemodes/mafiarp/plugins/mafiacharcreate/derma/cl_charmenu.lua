--[[
	CLIENT ONLY. Custom minimal character menu. Replaces Helix's "ixCharMenu" panel.

	Screens:
	  Select: one card per character slot. Filled cards have Play / Delete, empty cards start a new character.
	  Create: one page. Model preview on the left, all fields on the right, Create at the bottom.

	It talks to the server with Helix's own net messages (ixCharacterChoose, ixCharacterDelete,
	ixCharacterCreate), so every server-side check in Helix and sv_validation.lua still applies.

	Colors come from the shared mafiaui plugin (ix.mafiaUI.colors) when it's installed,
	otherwise from the matching fallback below.
]]

local PLUGIN = PLUGIN

-- Tweak these if the model framing looks off on your models.
local CARD_MODEL_FOV = 34
local CARD_LOOK_AT = Vector(0, 0, 46)
local CREATE_MODEL_FOV = 40
local CREATE_LOOK_AT = Vector(0, 0, 40)

local FALLBACK_COLORS = {
	bg = Color(10, 10, 10, 235),
	panel = Color(255, 255, 255, 6),
	line = Color(255, 255, 255, 22),
	text = Color(228, 224, 216),
	muted = Color(140, 136, 128),
	accent = Color(176, 150, 104),
	danger = Color(170, 80, 70)
}

-- Look colors up when drawing, so the shared theme wins even though it loads after this plugin.
local function C(name)
	local theme = ix.mafiaUI and ix.mafiaUI.colors

	return theme and theme[name] or FALLBACK_COLORS[name]
end

local function S(value)
	return math.max(1, math.Round(value * ScrH() / 1080))
end

local function CreateFonts()
	local font = ix.config.Get("genericFont", "Roboto")

	surface.CreateFont("mafiaChar.Title", {font = font, size = S(34), weight = 300, extended = true, antialias = true})
	surface.CreateFont("mafiaChar.Text", {font = font, size = S(19), weight = 400, extended = true, antialias = true})
	surface.CreateFont("mafiaChar.Label", {font = font, size = S(13), weight = 600, extended = true, antialias = true})
	surface.CreateFont("mafiaChar.Small", {font = font, size = S(15), weight = 400, extended = true, antialias = true})
end

CreateFonts()

function PLUGIN:LoadFonts(font, genericFont)
	CreateFonts()
end

function PLUGIN:OnScreenSizeChanged()
	CreateFonts()
end

local function GetSlotCount()
	return hook.Run("GetMaxPlayerCharacter", LocalPlayer()) or ix.config.Get("maxCharacters", 5)
end

local function GetFactionModel(faction, index)
	local models = faction and faction:GetModels(LocalPlayer()) or {}
	local model = models[index]

	if (istable(model)) then
		return model[1], model[2] or 0, model[3]
	end

	return model or "models/error.mdl"
end

local function Menu()
	return ix.gui.characterMenu
end

--------------------------------------------------------------------------------
-- Small building blocks
--------------------------------------------------------------------------------

-- Plain text button.
local BUTTON = {}

AccessorFunc(BUTTON, "colorName", "ColorName")

function BUTTON:Init()
	self:SetText("")
	self.label = ""
	self.font = "mafiaChar.Text"
	self.colorName = "text"
end

function BUTTON:SetLabel(text, font)
	self.label = text
	self.font = font or self.font

	surface.SetFont(self.font)
	local width, height = surface.GetTextSize(text)

	self:SetSize(width + S(16), height + S(12))
end

function BUTTON:Paint(width, height)
	local color

	if (self:GetDisabled()) then
		color = C("line")
	elseif (self:IsHovered()) then
		color = self.colorName == "danger" and C("danger") or C("accent")
	else
		color = self.colorName == "danger" and C("muted") or C(self.colorName)
	end

	draw.SimpleText(self.label, self.font, width * 0.5, height * 0.5, color, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	return true
end

vgui.Register("mafiaCharButton", BUTTON, "DButton")

-- Small uppercase caption above a field.
local function AddCaption(parent, text)
	local label = parent:Add("DLabel")
	label:SetFont("mafiaChar.Label")
	label:SetText(text:utf8upper())
	label:SetTextColor(C("muted"))
	label:SizeToContents()
	label:Dock(TOP)
	label:DockMargin(0, S(18), 0, S(4))

	return label
end

-- Text entry with only a bottom rule.
local function AddEntry(parent, placeholder, bMultiline)
	local entry = parent:Add("DTextEntry")
	entry:Dock(TOP)
	entry:SetFont("mafiaChar.Text")
	entry:SetTall(bMultiline and S(70) or S(30))
	entry:SetMultiline(bMultiline or false)
	entry:SetUpdateOnType(true)
	entry:SetPaintBackground(false)
	entry.placeholder = placeholder

	entry.Paint = function(this, width, height)
		surface.SetDrawColor(this:HasFocus() and C("accent") or C("line"))
		surface.DrawRect(0, height - 1, width, 1)

		if (this:GetValue() == "" and !this:HasFocus() and this.placeholder) then
			draw.SimpleText(this.placeholder, "mafiaChar.Text", S(3), bMultiline and S(4) or height * 0.5, C("line"),
				TEXT_ALIGN_LEFT, bMultiline and TEXT_ALIGN_TOP or TEXT_ALIGN_CENTER)
		end

		this:DrawTextEntryText(C("text"), C("accent"), C("text"))
	end

	return entry
end

-- Dropdown with only a bottom rule and a dark list.
local function StyleCombo(combo, placeholder)
	combo:SetFont("mafiaChar.Small")
	combo:SetSortItems(false)
	combo:SetValue(placeholder)
	combo:SetTextColor(C("muted"))

	combo.Paint = function(this, width, height)
		surface.SetDrawColor((this:IsHovered() or this:IsMenuOpen()) and C("accent") or C("line"))
		surface.DrawRect(0, height - 1, width, 1)
	end

	combo.DropButton.Paint = function(this, width, height)
		local x, y, size = width * 0.5, height * 0.5, S(4)

		surface.SetDrawColor(C("muted"))
		surface.DrawLine(x - size, y - size * 0.5, x, y + size * 0.5)
		surface.DrawLine(x, y + size * 0.5, x + size, y - size * 0.5)
	end

	combo.OnMenuOpened = function(this, menu)
		menu.Paint = function(_, width, height)
			surface.SetDrawColor(16, 16, 16, 250)
			surface.DrawRect(0, 0, width, height)
			surface.SetDrawColor(C("line"))
			surface.DrawOutlinedRect(0, 0, width, height)
		end

		for _, option in ipairs(menu:GetCanvas():GetChildren()) do
			option:SetFont("mafiaChar.Small")
			option:SetTextColor(C("text"))
			option.Paint = function(this2, width, height)
				if (this2:IsHovered()) then
					surface.SetDrawColor(255, 255, 255, 12)
					surface.DrawRect(0, 0, width, height)
				end
			end
		end
	end

	local baseSelect = combo.OnSelect

	combo.OnSelect = function(this, index, value, data)
		this:SetTextColor(C("text"))

		if (baseSelect) then
			baseSelect(this, index, value, data)
		end
	end
end

-- Thin slider: track, fill, value on the right. GetLimit (optional) caps how high it can go.
local SLIDER = {}

function SLIDER:Init()
	self.min, self.max, self.value = 0, 10, 0
	self:SetTall(S(24))
	self:SetCursor("hand")
end

function SLIDER:SetRange(min, max)
	self.min, self.max = min, math.max(min, max)
	self.value = math.Clamp(self.value, self.min, self.max)
end

function SLIDER:GetValue()
	return self.value
end

function SLIDER:SetValue(value)
	value = math.Clamp(math.Round(value), self.min, self.max)

	if (self.GetLimit) then
		value = math.min(value, self:GetLimit())
	end

	if (value != self.value) then
		self.value = value

		if (self.OnValueChanged) then
			self:OnValueChanged(value)
		end
	end
end

function SLIDER:GetTrackWidth()
	return self:GetWide() - S(44)
end

function SLIDER:ValueFromCursor()
	local x = self:CursorPos()
	local fraction = math.Clamp(x / self:GetTrackWidth(), 0, 1)

	return self.min + fraction * (self.max - self.min)
end

function SLIDER:OnMousePressed(code)
	if (code == MOUSE_LEFT and self:IsEnabled()) then
		self.bDragging = true
		self:MouseCapture(true)
		self:SetValue(self:ValueFromCursor())
	end
end

function SLIDER:OnMouseReleased(code)
	if (self.bDragging) then
		self.bDragging = nil
		self:MouseCapture(false)
	end
end

function SLIDER:Think()
	if (self.bDragging) then
		if (!input.IsMouseDown(MOUSE_LEFT)) then
			self:OnMouseReleased(MOUSE_LEFT)
			return
		end

		self:SetValue(self:ValueFromCursor())
	end
end

function SLIDER:Paint(width, height)
	local track = self:GetTrackWidth()
	local fraction = self.max > self.min and (self.value - self.min) / (self.max - self.min) or 0
	local y = math.floor(height * 0.5)
	local knob = S(8)

	surface.SetDrawColor(C("line"))
	surface.DrawRect(0, y, track, 1)

	local fill = self:IsEnabled() and C("accent") or C("muted")

	surface.SetDrawColor(fill)
	surface.DrawRect(0, y, track * fraction, 1)
	surface.DrawRect(math.Clamp(track * fraction - knob * 0.5, 0, track - knob), y - knob * 0.5, knob, knob)

	draw.SimpleText(tostring(self.value), "mafiaChar.Text", width, y, C("text"), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
end

vgui.Register("mafiaCharSlider", SLIDER, "Panel")

local function CreateModelPanel(parent, fov, lookAt)
	local model = parent:Add("ixModelPanel")
	model:SetFOV(fov)
	model:SetLookAt(lookAt)
	model:SetMouseInputEnabled(false)

	return model
end

--------------------------------------------------------------------------------
-- Slot card
--------------------------------------------------------------------------------

local SLOT = {}

function SLOT:Init()
	self:SetCursor("hand")
end

function SLOT:Setup(character)
	self.character = character
	self:Clear()

	if (!character) then
		return
	end

	local id = character:GetID()
	local current = LocalPlayer():GetCharacter()
	local bCurrent = current and current:GetID() == id

	self.model = CreateModelPanel(self, CARD_MODEL_FOV, CARD_LOOK_AT)
	self.model:Dock(FILL)

	-- Dressed characters (mafiaoutfit) are drawn from the look the server saved on them.
	local look = ix.outfit and character:GetData("outfitLook")

	if (istable(look) and ix.outfit.DressPanel) then
		ix.outfit.DressPanel(self.model, look)
	else
		self.model:SetModel(character:GetModel())
	end

	local info = self:Add("Panel")
	info:Dock(BOTTOM)
	info:DockPadding(S(16), S(12), S(16), S(10))
	info:SetTall(S(120))

	local name = info:Add("DLabel")
	name:SetFont("mafiaChar.Text")
	name:SetText(character:GetName())
	name:SetTextColor(C("text"))
	name:Dock(TOP)
	name:SetTall(S(24))

	local details = {}
	local age = character.GetAge and character:GetAge()
	local nationality = character.GetNationality and character:GetNationality()
	local faction = ix.faction.indices[character:GetFaction()]

	if (age and age != 0) then
		details[#details + 1] = tostring(age)
	end

	if (nationality and nationality != "") then
		details[#details + 1] = nationality
	end

	if (faction) then
		details[#details + 1] = L(faction.name)
	end

	local detailLabel = info:Add("DLabel")
	detailLabel:SetFont("mafiaChar.Small")
	detailLabel:SetText(table.concat(details, "  ·  "))
	detailLabel:SetTextColor(C("muted"))
	detailLabel:Dock(TOP)
	detailLabel:SetTall(S(20))

	-- Play / Delete, or the delete confirmation
	self.actions = info:Add("Panel")
	self.actions:Dock(BOTTOM)
	self.actions:SetTall(S(32))

	self:ShowActions(bCurrent)
end

function SLOT:ShowActions(bCurrent)
	self.actions:Clear()

	local play = self.actions:Add("mafiaCharButton")
	play:SetLabel(bCurrent and "In use" or "Play", "mafiaChar.Small")
	play:SetColorName("accent")
	play:SetDisabled(bCurrent)
	play:Dock(LEFT)
	play.DoClick = function()
		local menu = Menu()

		if (IsValid(menu)) then
			menu:SetMouseInputEnabled(false)
		end

		net.Start("ixCharacterChoose")
			net.WriteUInt(self.character:GetID(), 32)
		net.SendToServer()
	end

	local delete = self.actions:Add("mafiaCharButton")
	delete:SetLabel("Delete", "mafiaChar.Small")
	delete:SetColorName("danger")
	delete:Dock(RIGHT)
	delete.DoClick = function()
		self:ShowConfirm(bCurrent)
	end
end

function SLOT:ShowConfirm(bCurrent)
	self.actions:Clear()

	local question = self.actions:Add("DLabel")
	question:SetFont("mafiaChar.Small")
	question:SetText("Delete for good?")
	question:SetTextColor(C("danger"))
	question:SizeToContents()
	question:Dock(LEFT)

	local no = self.actions:Add("mafiaCharButton")
	no:SetLabel("No", "mafiaChar.Small")
	no:Dock(RIGHT)
	no.DoClick = function()
		self:ShowActions(bCurrent)
	end

	local yes = self.actions:Add("mafiaCharButton")
	yes:SetLabel("Yes", "mafiaChar.Small")
	yes:SetColorName("danger")
	yes:Dock(RIGHT)
	yes.DoClick = function()
		local menu = Menu()

		if (IsValid(menu)) then
			menu:ShowNotice(1, L("deleteComplete", self.character:GetName()))
		end

		-- the server answers with ixCharacterDelete, which refreshes the cards
		net.Start("ixCharacterDelete")
			net.WriteUInt(self.character:GetID(), 32)
		net.SendToServer()

		yes:SetDisabled(true)
		no:SetDisabled(true)
	end
end

function SLOT:OnMousePressed(code)
	if (code == MOUSE_LEFT and !self.character) then
		local menu = Menu()

		if (IsValid(menu)) then
			menu:ShowCreate()
		end
	end
end

function SLOT:Paint(width, height)
	surface.SetDrawColor(C("panel"))
	surface.DrawRect(0, 0, width, height)

	local hovered = self:IsHovered() or self:IsChildHovered()

	surface.SetDrawColor(hovered and C("accent") or C("line"))
	surface.DrawOutlinedRect(0, 0, width, height)

	if (!self.character) then
		local color = hovered and C("accent") or C("muted")

		draw.SimpleText("+", "mafiaChar.Title", width * 0.5, height * 0.5 - S(14), color, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.SimpleText("New character", "mafiaChar.Small", width * 0.5, height * 0.5 + S(20), color,
			TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end

vgui.Register("mafiaCharSlot", SLOT, "Panel")

--------------------------------------------------------------------------------
-- Select screen
--------------------------------------------------------------------------------

local SELECT = {}

function SELECT:Init()
	self:Dock(FILL)

	self.title = self:Add("DLabel")
	self.title:SetFont("mafiaChar.Label")
	self.title:SetText(((L2("schemaName") or Schema.name or "")):utf8upper())
	self.title:SetTextColor(C("muted"))
	self.title:SizeToContents()

	self.heading = self:Add("DLabel")
	self.heading:SetFont("mafiaChar.Title")
	self.heading:SetText("Characters")
	self.heading:SetTextColor(C("text"))
	self.heading:SizeToContents()

	self.slots = self:Add("Panel")
	self.cards = {}

	self.leave = self:Add("mafiaCharButton")
	self.leave.DoClick = function()
		local menu = Menu()

		if (IsValid(menu) and menu.bUsingCharacter) then
			menu:Close()
		else
			RunConsoleCommand("disconnect")
		end
	end

	self:UpdateReturnButton()
	self:Populate()
end

-- Helix calls this (through ix.gui.characterMenu.mainPanel) when a character is kicked.
function SELECT:UpdateReturnButton(bValue)
	local menu = self:GetParent()

	if (bValue != nil) then
		menu.bUsingCharacter = bValue
	end

	self.leave:SetLabel(menu.bUsingCharacter and "Return" or "Leave", "mafiaChar.Small")
	self:InvalidateLayout()
end

function SELECT:Populate()
	self.slots:Clear()
	self.cards = {}

	-- never hide existing characters, even if the slot count was lowered later
	local count = math.max(GetSlotCount(), #ix.characters)

	for i = 1, count do
		local id = ix.characters[i]
		local card = self.slots:Add("mafiaCharSlot")
		card:Setup(id and ix.char.loaded[id] or nil)

		self.cards[i] = card
	end

	self:InvalidateLayout()
end

function SELECT:PerformLayout(width, height)
	local margin = S(64)
	local cardWidth, cardHeight, gap = S(260), S(440), S(20)
	local count = #self.cards

	self.title:SetPos(margin, margin)
	self.heading:SetPos(margin, margin + self.title:GetTall() + S(6))

	local rowWidth = count * cardWidth + math.max(count - 1, 0) * gap
	local scale = math.min(1, (width - margin * 2) / math.max(rowWidth, 1))

	cardWidth, cardHeight, gap = cardWidth * scale, cardHeight * scale, gap * scale
	rowWidth = rowWidth * scale

	self.slots:SetSize(rowWidth, cardHeight)
	self.slots:SetPos((width - rowWidth) * 0.5, (height - cardHeight) * 0.5 + S(20))

	for i, card in ipairs(self.cards) do
		card:SetPos((i - 1) * (cardWidth + gap), 0)
		card:SetSize(cardWidth, cardHeight)
	end

	self.leave:SetPos(margin - S(8), height - margin - self.leave:GetTall())
end

vgui.Register("mafiaCharSelect", SELECT, "Panel")

--------------------------------------------------------------------------------
-- Create screen
--------------------------------------------------------------------------------

local CREATE = {}

function CREATE:Init()
	self:Dock(FILL)
	self:SetVisible(false)
end

function CREATE:GetFactions()
	local factions = {}

	for _, faction in SortedPairs(ix.faction.teams) do
		if (ix.faction.HasWhitelist(faction.index)) then
			factions[#factions + 1] = faction
		end
	end

	return factions
end

function CREATE:Open()
	self:Clear()
	self.payload = {}
	self.bWaiting = false

	local factions = self:GetFactions()

	if (#factions == 0) then
		Menu():ShowNotice(3, "There are no factions you can join.")
		Menu():ShowSelect()
		return
	end

	local default = factions[1]

	for _, faction in ipairs(factions) do
		if (faction.isDefault) then
			default = faction
			break
		end
	end

	self.factions = factions
	self:Build()
	self:SetFaction(default.index)
	self:SetVisible(true)
end

function CREATE:SetFaction(index)
	local faction = ix.faction.indices[index]
	local models = faction:GetModels(LocalPlayer())

	self.payload.faction = index

	-- With the outfit plugin's heads registered, the arrows pick a face instead of a whole model.
	self.bHeads = ix.outfit != nil and ix.outfit.UsesHeads(index)

	if (self.bHeads) then
		self.payload.model = nil
		self:SetHeadIndex(math.random(1, math.max(#ix.outfit.HeadsFor(index, self.payload.gender), 1)))
	else
		self.payload.head = nil
		self:SetModelIndex(math.random(1, math.max(#models, 1)))
	end

	-- some factions force a name
	local name, bDisabled = hook.Run("GetDefaultCharacterName", LocalPlayer(), index)

	if (name) then
		self.nameEntry:SetValue(name)
		self.payload.name = name
	end

	self.nameEntry:SetEnabled(!bDisabled)
end

function CREATE:SetModelIndex(index)
	local faction = ix.faction.indices[self.payload.faction]
	local count = #faction:GetModels(LocalPlayer())

	if (count < 1) then
		return
	end

	index = ((index - 1) % count) + 1
	self.payload.model = index
	self.preview:SetModel(GetFactionModel(faction, index))
	self.modelCount:SetText(count > 1 and string.format("%d / %d", index, count) or "")
	self.prevModel:SetVisible(count > 1)
	self.nextModel:SetVisible(count > 1)
end

-- Heads that fit the chosen faction and gender. The server checks the pick again.
function CREATE:SetHeadIndex(index)
	local heads = ix.outfit.HeadsFor(self.payload.faction, self.payload.gender)
	local count = #heads

	self.prevModel:SetVisible(count > 1)
	self.nextModel:SetVisible(count > 1)

	if (count < 1) then
		self.payload.head = nil
		self.headIndex = nil
		self.preview:SetModel("models/error.mdl")
		self.modelCount:SetText("No faces for this gender yet")
		return
	end

	index = ((index - 1) % count) + 1

	local head = heads[index]
	self.headIndex = index
	self.payload.head = head.id

	ix.outfit.DressPanel(self.preview, ix.outfit.BaseLook(head))
	self.modelCount:SetText(count > 1 and string.format("%s  ·  %d / %d", head.name, index, count) or head.name)
end

-- After the gender changes: keep the same face if it still fits, otherwise start the list over.
function CREATE:RefreshHeads()
	local heads = ix.outfit.HeadsFor(self.payload.faction, self.payload.gender)

	for i, head in ipairs(heads) do
		if (head.id == self.payload.head) then
			return self:SetHeadIndex(i)
		end
	end

	self:SetHeadIndex(1)
end

function CREATE:StepModel(delta)
	if (self.bHeads) then
		self:SetHeadIndex((self.headIndex or 1) + delta)
	else
		self:SetModelIndex(self.payload.model + delta)
	end
end

function CREATE:Build()
	local payload = self.payload

	-- left: model preview
	self.left = self:Add("Panel")

	self.preview = CreateModelPanel(self.left, CREATE_MODEL_FOV, CREATE_LOOK_AT)
	self.preview:Dock(FILL)

	local modelBar = self.left:Add("Panel")
	modelBar:Dock(BOTTOM)
	modelBar:SetTall(S(40))

	self.prevModel = modelBar:Add("mafiaCharButton")
	self.prevModel:SetLabel("<")
	self.prevModel:Dock(LEFT)
	self.prevModel.DoClick = function()
		self:StepModel(-1)
	end

	self.nextModel = modelBar:Add("mafiaCharButton")
	self.nextModel:SetLabel(">")
	self.nextModel:Dock(RIGHT)
	self.nextModel.DoClick = function()
		self:StepModel(1)
	end

	self.modelCount = modelBar:Add("DLabel")
	self.modelCount:SetFont("mafiaChar.Small")
	self.modelCount:SetTextColor(C("muted"))
	self.modelCount:SetContentAlignment(5)
	self.modelCount:Dock(FILL)

	-- right: the form
	self.right = self:Add("Panel")

	local footer = self.right:Add("Panel")
	footer:Dock(BOTTOM)
	footer:SetTall(S(48))
	footer:DockMargin(0, S(12), 0, 0)

	local back = footer:Add("mafiaCharButton")
	back:SetLabel("Back")
	back:SetColorName("muted")
	back:Dock(LEFT)
	back.DoClick = function()
		if (!self.bWaiting) then
			Menu():ShowSelect()
		end
	end

	self.createButton = footer:Add("mafiaCharButton")
	self.createButton:SetLabel("Create")
	self.createButton:SetColorName("accent")
	self.createButton:Dock(RIGHT)
	self.createButton.DoClick = function()
		self:Submit()
	end

	local scroll = self.right:Add("DScrollPanel")
	scroll:Dock(FILL)
	scroll:GetVBar():SetWide(S(4))
	scroll:GetVBar():SetHideButtons(true)
	scroll:GetVBar().Paint = nil
	scroll:GetVBar().btnGrip.Paint = function(_, width, height)
		surface.SetDrawColor(C("line"))
		surface.DrawRect(0, 0, width, height)
	end

	local form = scroll:Add("Panel")
	form:Dock(TOP)
	form:DockPadding(0, 0, S(16), S(8))
	self.form = form

	local heading = form:Add("DLabel")
	heading:SetFont("mafiaChar.Title")
	heading:SetText("New character")
	heading:SetTextColor(C("text"))
	heading:SizeToContents()
	heading:Dock(TOP)

	-- faction, only when there's a choice
	if (#self.factions > 1) then
		AddCaption(form, "Faction")

		local combo = form:Add("DComboBox")
		combo:Dock(TOP)
		combo:SetTall(S(30))
		StyleCombo(combo, "")

		for _, faction in ipairs(self.factions) do
			combo:AddChoice(L(faction.name), faction.index, faction.isDefault)
		end

		combo:SetTextColor(C("text"))
		combo.OnSelect = function(this, index, value, data)
			self:SetFaction(data)
		end
	end

	AddCaption(form, "Name")
	self.nameEntry = AddEntry(form, "First and last name")
	self.nameEntry.OnValueChange = function(this, text)
		payload.name = text
	end

	AddCaption(form, "Description")
	local description = AddEntry(form, "What people notice about you", true)
	description.OnValueChange = function(this, text)
		payload.description = text
	end

	-- age
	local minAge, maxAge = ix.config.Get("mafiaAgeMin", 18), ix.config.Get("mafiaAgeMax", 75)

	AddCaption(form, "Age")
	local age = form:Add("mafiaCharSlider")
	age:Dock(TOP)
	age:SetRange(minAge, maxAge)
	age.value = math.Clamp(ix.char.vars.age.default or 30, minAge, maxAge)
	age.OnValueChanged = function(this, value)
		payload.age = value
	end
	payload.age = age.value

	-- dropdown grid, two columns; choices come from the server
	local choices = GetNetVar("mafiaChoices", {})
	local fields = ix.mafiaChar.choiceFields
	local rowHeight = S(62)

	local grid = form:Add("Panel")
	grid:Dock(TOP)
	grid:SetTall(math.ceil(#fields / 2) * rowHeight)
	grid.cells = {}

	for i, info in ipairs(fields) do
		local cell = grid:Add("Panel")

		local caption = cell:Add("DLabel")
		caption:SetFont("mafiaChar.Label")
		caption:SetText(info.label:utf8upper())
		caption:SetTextColor(C("muted"))
		caption:SizeToContents()
		caption:Dock(TOP)
		caption:DockMargin(0, S(18), 0, S(4))

		local combo = cell:Add("DComboBox")
		combo:Dock(TOP)
		combo:SetTall(S(28))
		StyleCombo(combo, "Select")

		for _, option in ipairs(choices[info.key] or {}) do
			combo:AddChoice(option)
		end

		combo.OnSelect = function(this, index, value)
			this:SetTextColor(C("text"))
			payload[info.key] = value

			if (info.key == "gender" and self.bHeads) then
				self:RefreshHeads()
			end
		end

		grid.cells[i] = cell
	end

	grid.PerformLayout = function(this, width, height)
		local gap = S(24)
		local cellWidth = (width - gap) * 0.5

		for i, cell in ipairs(this.cells) do
			cell:SetPos(((i - 1) % 2) * (cellWidth + gap), math.floor((i - 1) / 2) * rowHeight)
			cell:SetSize(cellWidth, rowHeight)
		end
	end

	self:BuildStats(form)

	-- grow to fit the fields so the scroll panel knows how tall the form is
	form.PerformLayout = function(this)
		this:SizeToChildren(false, true)
	end

	form:InvalidateLayout(true)
end

function CREATE:BuildStats(form)
	if (table.IsEmpty(ix.attributes.list)) then
		return
	end

	local pool = hook.Run("GetDefaultAttributePoints", LocalPlayer(), self.payload) or 10

	if (pool < 1) then
		return
	end

	local payload = self.payload
	local sliderMax = ix.config.Get("mafiaStatSliderMax", 10)

	-- statOrder first, then any other attributes alphabetically
	local ordered, seen = {}, {}

	for _, key in ipairs(ix.mafiaChar.statOrder) do
		if (ix.attributes.list[key]) then
			ordered[#ordered + 1] = key
			seen[key] = true
		end
	end

	for key, _ in SortedPairsByMemberValue(ix.attributes.list, "name") do
		if (!seen[key]) then
			ordered[#ordered + 1] = key
		end
	end

	local header = form:Add("Panel")
	header:Dock(TOP)
	header:DockMargin(0, S(28), 0, 0)
	header:SetTall(S(20))

	local caption = header:Add("DLabel")
	caption:SetFont("mafiaChar.Label")
	caption:SetText("STATS")
	caption:SetTextColor(C("muted"))
	caption:SizeToContents()
	caption:Dock(LEFT)

	local remaining = header:Add("DLabel")
	remaining:SetFont("mafiaChar.Label")
	remaining:SetTextColor(C("accent"))
	remaining:Dock(RIGHT)

	payload.attributes = {}

	local function Spent()
		local total = 0

		for _, value in pairs(payload.attributes) do
			total = total + value
		end

		return total
	end

	local function UpdateRemaining()
		remaining:SetText(string.format("%d LEFT", pool - Spent()))
		remaining:SizeToContents()
	end

	for _, key in ipairs(ordered) do
		local attribute = ix.attributes.list[key]
		payload.attributes[key] = 0

		local row = form:Add("Panel")
		row:Dock(TOP)
		row:DockMargin(0, S(12), 0, 0)
		row:SetTall(S(46))

		local name = row:Add("DLabel")
		name:SetFont("mafiaChar.Small")
		name:SetText(L(attribute.name))
		name:SetTextColor(C("text"))
		name:SetPos(0, 0)
		name:SizeToContents()

		local description = row:Add("DLabel")
		description:SetFont("mafiaChar.Small")
		description:SetText(L(attribute.description))
		description:SetTextColor(C("muted"))
		description:SizeToContents()

		local slider = row:Add("mafiaCharSlider")
		slider:SetRange(0, math.min(attribute.maxValue or sliderMax, sliderMax))
		slider:SetEnabled(!attribute.noStartBonus)
		slider.GetLimit = function()
			return pool - (Spent() - payload.attributes[key])
		end
		slider.OnValueChanged = function(this, value)
			payload.attributes[key] = value
			UpdateRemaining()
		end

		row.PerformLayout = function(this, width, height)
			description:SetPos(width - description:GetWide(), 0)
			description:SetVisible(description:GetWide() < width - name:GetWide() - S(24))
			slider:SetPos(0, name:GetTall() + S(4))
			slider:SetSize(width, S(24))
		end
	end

	UpdateRemaining()
end

-- Runs Helix's client-side checks first, so mistakes show up here instead of after a round trip.
function CREATE:Validate()
	for key, var in SortedPairsByMemberValue(ix.char.vars, "index") do
		if (var.OnValidate) then
			local result = {var:OnValidate(self.payload[key], self.payload, LocalPlayer())}

			if (result[1] == false) then
				return false, L(unpack(result, 2))
			end
		end
	end

	return true
end

function CREATE:SetWaiting(bWaiting)
	self.bWaiting = bWaiting

	if (IsValid(self.createButton)) then
		self.createButton:SetDisabled(bWaiting)
		self.createButton:SetLabel(bWaiting and "Creating" or "Create")
	end
end

function CREATE:Submit()
	if (self.bWaiting) then
		return
	end

	local bValid, err = self:Validate()

	if (!bValid) then
		Menu():ShowNotice(3, err)
		return
	end

	self:SetWaiting(true)

	timer.Create("mafiaCharCreateTimeout", 10, 1, function()
		if (IsValid(self) and self.bWaiting) then
			self:SetWaiting(false)
			Menu():ShowNotice(3, L("unknownError"))
		end
	end)

	net.Start("ixCharacterCreate")
	net.WriteUInt(table.Count(self.payload), 8)

	for key, value in pairs(self.payload) do
		net.WriteString(key)
		net.WriteType(value)
	end

	net.SendToServer()
end

function CREATE:PerformLayout(width, height)
	if (!IsValid(self.left)) then
		return
	end

	local margin = S(64)
	local formWidth = math.min(S(560), width * 0.5)
	local previewWidth = math.min(S(420), width - formWidth - margin * 3)

	self.left:SetPos(margin + (width * 0.5 - margin - previewWidth) * 0.5, margin)
	self.left:SetSize(previewWidth, height - margin * 2)

	self.right:SetPos(width * 0.5, margin)
	self.right:SetSize(formWidth, height - margin * 2)
end

function CREATE:Paint(width, height)
	if (IsValid(self.left)) then
		local x, y = self.left:GetPos()

		surface.SetDrawColor(C("panel"))
		surface.DrawRect(x, y, self.left:GetWide(), self.left:GetTall() - S(40))
	end
end

vgui.Register("mafiaCharCreate", CREATE, "Panel")

--------------------------------------------------------------------------------
-- Container (registered as ixCharMenu so Helix opens this one)
--------------------------------------------------------------------------------

local MENU = {}

function MENU:Init()
	if (IsValid(ix.gui.loading)) then
		ix.gui.loading:Remove()
	end

	if (IsValid(ix.gui.characterMenu)) then
		if (IsValid(ix.gui.characterMenu.channel)) then
			ix.gui.characterMenu.channel:Stop()
		end

		ix.gui.characterMenu:Remove()
	end

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)

	self.bUsingCharacter = LocalPlayer().GetCharacter and LocalPlayer():GetCharacter() and true or false

	-- named mainPanel because Helix calls ix.gui.characterMenu.mainPanel:UpdateReturnButton()
	self.mainPanel = self:Add("mafiaCharSelect")
	self.createPanel = self:Add("mafiaCharCreate")

	self.notice = self:Add("DLabel")
	self.notice:SetFont("mafiaChar.Small")
	self.notice:SetText("")
	self.notice:SetContentAlignment(5)
	self.notice:SetMouseInputEnabled(false)

	self:MakePopup()
	self:SetAlpha(0)
	self:AlphaTo(255, 0.4)

	ix.gui.characterMenu = self

	if (!IsValid(ix.gui.intro)) then
		self:PlayMusic()
	end

	hook.Run("OnCharacterMenuCreated", self)
end

function MENU:PlayMusic()
	local path = "sound/" .. ix.config.Get("music", "")
	local url = path:match("http[s]?://.+")
	local play = url and sound.PlayURL or sound.PlayFile

	if (path == "sound/") then
		return
	end

	play(url or path, "noplay", function(channel)
		if (!IsValid(self) or !IsValid(channel)) then
			return
		end

		channel:SetVolume(0.4)
		channel:Play()

		self.channel = channel
	end)
end

function MENU:ShowNotice(type, text)
	self.notice:SetText(text or "")
	self.notice:SetTextColor(type == 3 and C("danger") or C("muted"))
	self.notice:SizeToContents()
	self.notice:SetAlpha(255)
	self.notice:Stop()
	self.notice:AlphaTo(0, 0.6, 5)
	self:InvalidateLayout()
end

function MENU:HideNotice()
	self.notice:SetAlpha(0)
end

function MENU:ShowCreate()
	if (#ix.characters >= GetSlotCount()) then
		self:ShowNotice(3, L("maxCharacters"))
		return
	end

	self.mainPanel:SetVisible(false)
	self.createPanel:Open()
end

function MENU:ShowSelect()
	self.createPanel:SetVisible(false)
	self.mainPanel:Populate()
	self.mainPanel:SetVisible(true)
end

function MENU:OnCharacterDeleted(character)
	self.bUsingCharacter = LocalPlayer():GetCharacter() and true or false
	self.mainPanel:UpdateReturnButton()
	self.mainPanel:Populate()
end

function MENU:OnCharacterLoadFailed(err)
	self:SetMouseInputEnabled(true)
	self:ShowNotice(3, err)
end

function MENU:IsClosing()
	return self.bClosing
end

function MENU:Close(bFromMenu)
	self.bClosing = true
	self.bFromMenu = bFromMenu

	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
	gui.EnableScreenClicker(false)

	if (IsValid(self.channel)) then
		self.channel:Stop()
		self.channel = nil
	end

	self:AlphaTo(0, 0.5, 0, function()
		if (IsValid(self)) then
			self:Remove()
		end
	end)
end

function MENU:PerformLayout(width, height)
	self.notice:SetPos((width - self.notice:GetWide()) * 0.5, height - S(48))
end

function MENU:Paint(width, height)
	if (!ix.option.Get("cheapBlur", false)) then
		ix.util.DrawBlur(self, 6)
	end

	surface.SetDrawColor(C("bg"))
	surface.DrawRect(0, 0, width, height)
end

function MENU:OnRemove()
	if (IsValid(self.channel)) then
		self.channel:Stop()
		self.channel = nil
	end
end

vgui.Register("ixCharMenu", MENU, "EditablePanel")

--------------------------------------------------------------------------------
-- Character creation replies from the server
--------------------------------------------------------------------------------

net.Receive("ixCharacterAuthed", function()
	timer.Remove("mafiaCharCreateTimeout")

	local id = net.ReadUInt(32)
	local count = net.ReadUInt(6)
	local charList = {}

	for _ = 1, count do
		charList[#charList + 1] = net.ReadUInt(32)
	end

	ix.characters = charList

	local menu = Menu()

	if (!IsValid(menu)) then
		return
	end

	menu.createPanel:SetWaiting(false)

	if (LocalPlayer():GetCharacter()) then
		-- already playing someone: just go back to the cards
		menu:ShowSelect()
		menu:ShowNotice(1, L("charCreated"))
	elseif (id) then
		-- first character: jump straight in
		menu:SetMouseInputEnabled(false)

		net.Start("ixCharacterChoose")
			net.WriteUInt(id, 32)
		net.SendToServer()
	else
		menu:ShowSelect()
	end
end)

-- On failure the player stays on the form with everything still filled in.
net.Receive("ixCharacterAuthFailed", function()
	timer.Remove("mafiaCharCreateTimeout")

	local fault = net.ReadString()
	local args = net.ReadTable()
	local menu = Menu()

	if (IsValid(menu)) then
		menu.createPanel:SetWaiting(false)
		menu:ShowNotice(3, L(fault, unpack(args)))
	end
end)

-- If the menu was already open when this file loaded (e.g. Lua refresh), rebuild it.
if (IsValid(ix.gui.characterMenu)) then
	ix.gui.characterMenu:Remove()
	vgui.Create("ixCharMenu")
end
