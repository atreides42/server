--[[
	CLIENT ONLY. The deed, supplier and stove windows, and a "well fed" HUD line.
	They only show what the server sent; every button sends a request the server checks again.
]]

local PLUGIN = PLUGIN

local function Frame(key, title, subtitle, width, height, entity)
	local UI = ix.mafiaUI

	if (IsValid(ix.gui[key])) then
		ix.gui[key]:Remove()
	end

	local frame = vgui.Create("ixMafiaFrame")
	frame:SetTitle(title, subtitle)
	frame:SetSize(UI.Scale(width), UI.Scale(height))
	frame:Center()
	frame:MakePopup()
	ix.gui[key] = frame

	local baseThink = frame.Think
	frame.Think = function(this)
		baseThink(this)

		if (!IsValid(entity) or LocalPlayer():GetPos():DistToSqr(entity:GetPos()) > 160 * 160) then
			this:Close()
		end
	end

	return frame
end

local function Note(parent, text)
	local UI = ix.mafiaUI
	local note = parent:Add("DLabel")
	note:Dock(TOP)
	note:DockMargin(0, UI.Scale(6), 0, UI.Scale(6))
	note:SetFont("mafiaUI.Small")
	note:SetTextColor(UI.colors.muted)
	note:SetWrap(true)
	note:SetAutoStretchVertical(true)
	note:SetText(text)

	return note
end

-- A row with text on the left and a small button on the right.
local function Row(parent, text, subtext, buttonLabel, onClick, variant)
	local UI = ix.mafiaUI
	local colors = UI.colors

	local row = parent:Add("Panel")
	row:Dock(TOP)
	row:SetTall(UI.Scale(subtext and 50 or 38))
	row.Paint = function(this, w, h)
		draw.SimpleText(text, "mafiaUI.Body", 0, UI.Scale(subtext and 6 or 10), this.textColor or colors.text)

		if (subtext) then
			draw.SimpleText(subtext, "mafiaUI.Small", 0, UI.Scale(28), colors.muted)
		end

		UI.DrawRule(0, h - 1, w, colors.panel)
	end

	if (buttonLabel) then
		local button = row:Add("ixMafiaButton")
		button:SetLabel(buttonLabel)
		button:SetVariant(variant or "normal")
		button:SizeToLabel(UI.Scale(14))
		button:Dock(RIGHT)
		button:DockMargin(0, UI.Scale(7), 0, UI.Scale(7))
		button.DoClick = onClick
	end

	return row
end

--[[ Deed ]]

local function DeedAction(action, writer)
	net.Start("ixMafiaDeedAction")
		net.WriteString(action)

		if (writer) then
			writer()
		end
	net.SendToServer()
end

net.Receive("ixMafiaDeedOpen", function()
	local deed = net.ReadEntity()
	local isOwner = net.ReadBool()
	local hasKey = net.ReadBool()
	local sellValue = net.ReadUInt(32)
	local doors = net.ReadUInt(8)
	local stoves = net.ReadUInt(8)
	local holders, people = {}, {}

	if (isOwner) then
		for i = 1, net.ReadUInt(8) do
			holders[i] = {net.ReadUInt(32), net.ReadString()}
		end

		for i = 1, net.ReadUInt(8) do
			people[i] = {net.ReadEntity(), net.ReadString()}
		end
	end

	local UI = ix.mafiaUI

	if (!UI or !IsValid(deed)) then
		return
	end

	local owner = deed:GetOwnerName()
	local frame = Frame("mafiaDeed", deed:GetPropertyName(), owner != "" and owner or "For sale", 460,
		isOwner and 560 or 300, deed)

	Note(frame, Schema.Count(doors, "door") .. " with locks" .. (stoves > 0 and (", a kitchen with " .. Schema.Count(stoves, "stove")) or "") .. ".")

	if (isOwner) then
		Note(frame, "Owner and key holders lock and unlock the doors with their keys, cook in the kitchen and buy from suppliers.")

		local list = frame:Add("ixMafiaScroll")
		list:Dock(FILL)

		UI.SectionLabel(list, "Key holders"):Dock(TOP)

		if (#holders == 0) then
			Row(list, "Nobody else has a key.")
		end

		for _, holder in ipairs(holders) do
			Row(list, holder[2], nil, "Take key", function()
				DeedAction("takekey", function() net.WriteUInt(holder[1], 32) end)
			end, "danger")
		end

		UI.SectionLabel(list, "Standing here"):Dock(TOP)

		if (#people == 0) then
			Row(list, "Bring someone here to give them a key.")
		end

		for _, person in ipairs(people) do
			Row(list, person[2], nil, "Give key", function()
				DeedAction("givekey", function() net.WriteEntity(person[1]) end)
			end)
		end

		local sell = frame:Add("ixMafiaButton")
		sell:SetLabel("Sell to the city  ·  " .. UI.Money(sellValue))
		sell:SetVariant("danger")
		sell:Dock(BOTTOM)
		sell:DockMargin(0, UI.Scale(8), 0, 0)
		sell.DoClick = function()
			Derma_Query("Sell " .. deed:GetPropertyName() .. " for " .. UI.Money(sellValue) .. "? Every key stops working.", "Sell",
				"Sell", function() DeedAction("sell") end, "Keep it")
		end
	elseif (owner == "") then
		Note(frame, "Buy it and it's yours: the keys, the kitchen, and the suppliers will deal with you.")

		local buy = frame:Add("ixMafiaButton")
		buy:SetLabel("Buy  ·  " .. UI.Money(deed:GetPrice()))
		buy:Dock(BOTTOM)
		buy.DoClick = function()
			DeedAction("buy")
		end
	else
		Note(frame, hasKey and "You have a key to this place." or "It's not for sale.")
	end
end)

--[[ Supplier ]]

net.Receive("ixMafiaSupplierOpen", function()
	local supplier = net.ReadEntity()
	local stock = {}

	for i = 1, net.ReadUInt(8) do
		stock[i] = {net.ReadString(), net.ReadUInt(16)}
	end

	local UI = ix.mafiaUI

	if (!UI or !IsValid(supplier)) then
		return
	end

	local frame = Frame("mafiaSupplier", supplier:GetSupplierName(), "Wholesale", 460, 560, supplier)
	Note(frame, "Cash on delivery. What doesn't fit in your pockets stays on the truck.")

	local list = frame:Add("ixMafiaScroll")
	list:Dock(FILL)

	local function Buy(uniqueID, quantity)
		net.Start("ixMafiaSupplierBuy")
			net.WriteString(uniqueID)
			net.WriteUInt(quantity, 8)
		net.SendToServer()
	end

	for _, entry in ipairs(stock) do
		local item = ix.item.list[entry[1]]

		if (item) then
			local row = Row(list, item.name, UI.Money(entry[2]) .. " each", "x5", function() Buy(entry[1], 5) end)

			local one = row:Add("ixMafiaButton")
			one:SetLabel("Buy")
			one:SizeToLabel(UI.Scale(14))
			one:Dock(RIGHT)
			one:DockMargin(0, UI.Scale(7), UI.Scale(6), UI.Scale(7))
			one.DoClick = function()
				Buy(entry[1], 1)
			end
		end
	end
end)

--[[ Stove ]]

local STATUS_TEXT = {
	[1] = "missing ingredients",
	[2] = "needs a better cook",
	[3] = "specialty dish"
}

local function StoveAction(action, value)
	net.Start("ixMafiaStoveAction")
		net.WriteString(action)
		net.WriteString(value)
	net.SendToServer()
end

local function IngredientText(recipe)
	local parts = {}
	local inventory = LocalPlayer():GetCharacter() and LocalPlayer():GetCharacter():GetInventory()

	for uniqueID, amount in SortedPairs(recipe.ingredients) do
		local item = ix.item.list[uniqueID]
		local have = inventory and inventory:GetItemCount(uniqueID) or 0

		parts[#parts + 1] = (amount > 1 and (amount .. "x ") or "") .. (item and item.name or uniqueID) ..
			(have < amount and " (" .. have .. ")" or "")
	end

	return table.concat(parts, ", ")
end

net.Receive("ixMafiaStoveOpen", function()
	local stove = net.ReadEntity()
	local propertyName = net.ReadString()
	local xp = net.ReadUInt(32)
	local level = net.ReadUInt(8)
	local nextXP = net.ReadUInt(32)
	local specialty = net.ReadString()
	local canSpecialise = net.ReadBool()
	local statuses = {}

	for _ = 1, net.ReadUInt(8) do
		local id = net.ReadString()
		statuses[id] = net.ReadUInt(3)
	end

	local UI = ix.mafiaUI

	if (!UI or !IsValid(stove)) then
		return
	end

	local colors = UI.colors
	local frame = Frame("mafiaStove", "Kitchen", propertyName, 520, 640, stove)

	-- The cook: level, a progress bar to the next one, and their specialty.
	local header = frame:Add("Panel")
	header:Dock(TOP)
	header:SetTall(UI.Scale(64))
	header.Paint = function(this, w, h)
		local title = ix.food.LevelTitle(level)
		local spec = ix.food.specialties[specialty]

		draw.SimpleText("COOKING", "mafiaUI.Label", 0, 0, colors.muted)
		draw.SimpleText(title .. (spec and ("  ·  " .. spec.name) or ""), "mafiaUI.Heading", 0, UI.Scale(16), colors.text)

		local floor = ix.food.levels[level + 1][2]
		local fraction = nextXP > 0 and math.Clamp((xp - floor) / (nextXP - floor), 0, 1) or 1

		UI.DrawBar(0, UI.Scale(48), w, UI.Scale(3), fraction, colors.accent)
		draw.SimpleText(nextXP > 0 and (xp .. " / " .. nextXP) or (xp .. ""), "mafiaUI.Small", w, UI.Scale(18), colors.muted, TEXT_ALIGN_RIGHT)
	end

	if (canSpecialise and specialty == "") then
		Note(frame, "You know your way around a kitchen now. Pick a specialty: your own cuisine comes out better, and only you can make its signature dish.")

		for _, id in ipairs(ix.food.specialtyOrder) do
			local info = ix.food.specialties[id]

			Row(frame, info.name, info.description, "Specialise", function()
				StoveAction("specialty", id)
			end)
		end
	end

	local list = frame:Add("ixMafiaScroll")
	list:Dock(FILL)
	list:DockMargin(0, UI.Scale(8), 0, 0)

	for _, recipe in ipairs(ix.food.recipes) do
		local status = statuses[recipe.id] or 2
		local cuisine = recipe.cuisine and ix.food.specialties[recipe.cuisine]
		local subtitle = IngredientText(recipe)

		if (status == 2) then
			subtitle = ix.food.LevelTitle(recipe.level) .. " and up"
		elseif (status == 3) then
			subtitle = (cuisine and cuisine.name or "") .. " specialty, " .. ix.food.LevelTitle(recipe.level) .. " and up"
		end

		local row = Row(list, recipe.name .. (cuisine and ("  ·  " .. cuisine.name) or ""), subtitle,
			status == 0 and "Cook" or nil, function()
				StoveAction("cook", recipe.id)
				frame:Close()
			end)

		if (status != 0) then
			row.textColor = colors.muted

			local tag = row:Add("DLabel")
			tag:SetFont("mafiaUI.Label")
			tag:SetText((STATUS_TEXT[status] or ""):utf8upper())
			tag:SetTextColor(colors.muted)
			tag:SizeToContents()
			tag:Dock(RIGHT)
		end
	end
end)

--[[ HUD ]]

function PLUGIN:GetMafiaHUDLines(lines, character)
	local fedUntil = LocalPlayer():GetLocalVar("mafiaFed")

	if (fedUntil and fedUntil > CurTime()) then
		lines[#lines + 1] = {"Well fed", ix.mafiaUI.colors.good}
	end
end
