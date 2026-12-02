--[[
	CLIENT ONLY. The shopkeeper's window. Shows what the server sent and offers the one or two
	things your role can do here; the server checks every press again.
]]

local function SendAction(action)
	net.Start("ixMafiaShopAction")
		net.WriteString(action)
	net.SendToServer()
end

net.Receive("ixMafiaShopOpen", function()
	local shop = net.ReadEntity()
	local role = net.ReadString()
	local till = net.ReadUInt(32)
	local bKnows = net.ReadBool()
	local UI = ix.mafiaUI

	if (!UI or !IsValid(shop)) then
		return
	end

	if (IsValid(ix.gui.mafiaShop)) then
		ix.gui.mafiaShop:Remove()
	end

	local colors = UI.colors
	local protector = ix.faction.indices[shop:GetProtector()]

	local frame = vgui.Create("ixMafiaFrame")
	frame:SetTitle(shop:GetShopName(), "the shopkeeper")
	frame:SetSize(UI.Scale(440), UI.Scale(260))
	frame:Center()
	frame:MakePopup()
	ix.gui.mafiaShop = frame

	local baseThink = frame.Think
	frame.Think = function(this)
		baseThink(this)

		if (!IsValid(shop) or LocalPlayer():GetPos():DistToSqr(shop:GetPos()) > 160 * 160) then
			this:Close()
		end
	end

	local text = frame:Add("DLabel")
	text:Dock(TOP)
	text:SetFont("mafiaUI.Body")
	text:SetTextColor(colors.text)
	text:SetWrap(true)
	text:SetAutoStretchVertical(true)

	if (role == "protector") then
		text:SetText("\"Your envelope's ready, same as always.\"\n\nThe till holds " .. UI.Money(till) .. " for the family.")
	elseif (role == "police") then
		text:SetText(protector and ("Word is the " .. protector.name .. " collect here.") or "Nobody seems to be leaning on this place.")
	elseif (role == "family") then
		text:SetText(bKnows and protector and ("\"I already pay the " .. protector.name .. ". I can't pay twice.\"")
			or "\"Business is slow. What can I do for you?\"")
	else
		text:SetText("\"Business is slow. What can I do for you?\"")
	end

	local function Button(label, action, variant)
		local button = frame:Add("ixMafiaButton")
		button:SetLabel(label)
		button:Dock(BOTTOM)
		button:DockMargin(0, UI.Scale(8), 0, 0)
		button:SetVariant(variant or "normal")
		button.DoClick = function()
			SendAction(action)
			frame:Close()
		end

		return button
	end

	if (role == "protector") then
		Button("Collect " .. UI.Money(till), "collect"):SetEnabled(till > 0)
	elseif (role == "family") then
		Button(protector and "Explain they pay us now" or "Offer them protection", "lean", "danger")
	elseif (role == "police" and protector) then
		Button("Take a statement", "statement")
	end
end)
