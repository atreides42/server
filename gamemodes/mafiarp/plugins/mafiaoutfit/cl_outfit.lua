--[[
	CLIENT ONLY. Drawing, nothing else.
	  ix.outfit.DressPanel(panel, look)  dresses a model preview (character menu, store window)
	  the clothing store window          lists what the server sent; Buy sends a request it checks again

	Players in the world need nothing from this file: their parts are server entities.
]]

--[[ Dressed model previews ]]

local function RemoveParts(panel)
	for _, part in ipairs(panel.ixOutfitParts or {}) do
		if (IsValid(part)) then
			part:Remove()
		end
	end

	panel.ixOutfitParts = nil
end

-- look = {rig = "models/...", parts = {{model, skin, bodygroups}, ...}} (what the server saves on
-- the character, or ix.outfit.BaseLook). Works on any DModelPanel, including Helix's ixModelPanel.
function ix.outfit.DressPanel(panel, look)
	RemoveParts(panel)

	if (!istable(look) or !isstring(look.rig)) then
		return
	end

	panel:SetModel(look.rig)

	local entity = panel.Entity

	if (!IsValid(entity)) then
		return
	end

	panel.ixOutfitParts = {}

	for _, info in ipairs(look.parts or {}) do
		if (isstring(info.model)) then
			local part = ClientsideModel(info.model, RENDERGROUP_OPAQUE)

			if (IsValid(part)) then
				part:SetNoDraw(true)
				part:SetParent(entity)
				part:AddEffects(EF_BONEMERGE)
				part:SetSkin(info.skin or 0)

				if (isstring(info.bodygroups)) then
					part:SetBodyGroups(info.bodygroups)
				end

				panel.ixOutfitParts[#panel.ixOutfitParts + 1] = part
			end
		end
	end

	-- Draw the parts right after the (invisible) rig, every frame, and clean up with the panel.
	if (!panel.ixOutfitWrapped) then
		panel.ixOutfitWrapped = true

		local baseDraw = panel.DrawModel
		panel.DrawModel = function(this, ...)
			baseDraw(this, ...)

			for _, part in ipairs(this.ixOutfitParts or {}) do
				-- skip parts left from a model the panel has since replaced
				if (IsValid(part) and part:GetParent() == this.Entity) then
					part:DrawModel()
				end
			end
		end

		local baseRemove = panel.OnRemove
		panel.OnRemove = function(this, ...)
			RemoveParts(this)

			if (baseRemove) then
				return baseRemove(this, ...)
			end
		end
	end
end

-- A look with one item swapped in, for trying clothes on in the store.
local function TryOn(look, item)
	if (!istable(look) or !item) then
		return look
	end

	local copy = {rig = look.rig, parts = {}}
	local replaced = false

	for _, part in ipairs(look.parts or {}) do
		if (part.slot == item.outfitSlot) then
			replaced = true
			copy.parts[#copy.parts + 1] = {model = item.outfitModel, skin = item.outfitSkin, bodygroups = item.outfitBodygroups, slot = part.slot}
		else
			copy.parts[#copy.parts + 1] = part
		end
	end

	if (!replaced) then
		copy.parts[#copy.parts + 1] = {model = item.outfitModel, skin = item.outfitSkin, bodygroups = item.outfitBodygroups}
	end

	return copy
end

--[[ Clothing store ]]

net.Receive("ixMafiaClothierOpen", function()
	local clerk = net.ReadEntity()
	local stock = {}

	for i = 1, net.ReadUInt(12) do
		stock[i] = {net.ReadString(), net.ReadUInt(24)}
	end

	local UI = ix.mafiaUI

	if (!UI or !IsValid(clerk)) then
		return
	end

	local colors = UI.colors

	if (IsValid(ix.gui.mafiaClothier)) then
		ix.gui.mafiaClothier:Remove()
	end

	local frame = vgui.Create("ixMafiaFrame")
	frame:SetTitle(clerk:GetClerkName(), "Clothing")
	frame:SetSize(UI.Scale(760), UI.Scale(580))
	frame:Center()
	frame:MakePopup()
	ix.gui.mafiaClothier = frame

	local baseThink = frame.Think
	frame.Think = function(this)
		baseThink(this)

		if (!IsValid(clerk) or LocalPlayer():GetPos():DistToSqr(clerk:GetPos()) > 160 * 160) then
			this:Close()
		end
	end

	-- left: you, with whatever you hover over
	local character = LocalPlayer():GetCharacter()
	local look = character and character:GetData("outfitLook")

	local preview = frame:Add("ixModelPanel")
	preview:Dock(LEFT)
	preview:SetWide(UI.Scale(260))
	preview:SetFOV(34)
	preview:SetLookAt(Vector(0, 0, 40))
	preview:SetMouseInputEnabled(false)
	ix.outfit.DressPanel(preview, look)

	local function Show(item)
		ix.outfit.DressPanel(preview, item and TryOn(look, item) or look)
	end

	-- right: the racks, grouped
	local list = frame:Add("ixMafiaScroll")
	list:Dock(FILL)
	list:DockMargin(UI.Scale(16), 0, 0, 0)

	local lastGroup

	for _, entry in ipairs(stock) do
		local item = ix.item.list[entry[1]]
		local slot = item and ix.outfit.slotIndex[item.outfitSlot]

		if (item and slot) then
			if (slot.group != lastGroup) then
				lastGroup = slot.group
				local label = UI.SectionLabel(list, slot.group)
				label:Dock(TOP)
				label:DockMargin(0, UI.Scale(12), 0, UI.Scale(4))
			end

			local row = list:Add("Panel")
			row:Dock(TOP)
			row:SetTall(UI.Scale(50))
			row.Paint = function(this, w, h)
				draw.SimpleText(item.name, "mafiaUI.Body", 0, UI.Scale(6), colors.text)
				draw.SimpleText(UI.Money(entry[2]) .. "  ·  " .. slot.label, "mafiaUI.Small", 0, UI.Scale(28), colors.muted)
				UI.DrawRule(0, h - 1, w, colors.panel)
			end
			row.OnCursorEntered = function()
				Show(item)
			end

			local buy = row:Add("ixMafiaButton")
			buy:SetLabel("Buy")
			buy:SizeToLabel(UI.Scale(14))
			buy:Dock(RIGHT)
			buy:DockMargin(0, UI.Scale(9), 0, UI.Scale(9))
			buy.OnCursorEntered = function()
				Show(item)
			end
			buy.DoClick = function()
				net.Start("ixMafiaClothierBuy")
					net.WriteString(entry[1])
				net.SendToServer()
			end
		end
	end
end)
