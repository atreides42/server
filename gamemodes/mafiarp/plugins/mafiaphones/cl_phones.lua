-- CLIENT ONLY. The dialling window: what to say and who to ring. The server checks the rest.

local function Call(bPolice, message)
	net.Start("ixMafiaPhoneCall")
		net.WriteBool(bPolice)
		net.WriteString(string.sub(message or "", 1, 140))
	net.SendToServer()
end

net.Receive("ixMafiaPhoneOpen", function()
	local phone = net.ReadEntity()
	local bOrg = net.ReadBool()
	local cost = net.ReadUInt(16)
	local UI = ix.mafiaUI

	if (!UI or !IsValid(phone)) then
		return
	end

	if (IsValid(ix.gui.mafiaPhone)) then
		ix.gui.mafiaPhone:Remove()
	end

	local frame = vgui.Create("ixMafiaFrame")
	frame:SetTitle("Payphone", cost > 0 and (UI.Money(cost) .. " a call") or "free")
	frame:SetSize(UI.Scale(440), UI.Scale(bOrg and 260 or 220))
	frame:Center()
	frame:MakePopup()
	ix.gui.mafiaPhone = frame

	local baseThink = frame.Think
	frame.Think = function(this)
		baseThink(this)

		if (!IsValid(phone) or LocalPlayer():GetPos():DistToSqr(phone:GetPos()) > 160 * 160) then
			this:Close()
		end
	end

	local entry = frame:Add("ixMafiaEntry")
	entry:Dock(TOP)
	entry:SetPlaceholder("What do you say?")
	entry:RequestFocus()

	local note = frame:Add("DLabel")
	note:Dock(TOP)
	note:DockMargin(0, UI.Scale(8), 0, 0)
	note:SetFont("mafiaUI.Small")
	note:SetTextColor(UI.colors.muted)
	note:SetText("The police hear what you say and where this phone is, not who you are.")
	note:SizeToContents()

	local function Button(label, bPolice)
		local button = frame:Add("ixMafiaButton")
		button:SetLabel(label)
		button:Dock(BOTTOM)
		button:DockMargin(0, UI.Scale(8), 0, 0)
		button.DoClick = function()
			Call(bPolice, entry:GetValue())
			frame:Close()
		end
	end

	if (bOrg) then
		Button("Ring my people", false)
	end

	Button("Call the police", true)
end)
