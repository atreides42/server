--[[
	CLIENT ONLY. The banker and ATM windows. They show your balances (sent by Helix to you
	alone) and send requests. The server checks accounts, distance, amounts and balances.
	The safe deposit box itself opens in Helix's normal storage window.
]]

local function Send(bDeposit, amount)
	amount = math.floor(tonumber(amount) or 0)

	if (amount < 1) then
		return
	end

	net.Start("ixMafiaBankAction")
		net.WriteBool(bDeposit)
		net.WriteUInt(math.min(amount, 2 ^ 32 - 1), 32)
	net.SendToServer()
end

net.Receive("ixMafiaBankOpen", function()
	local atm = net.ReadEntity()
	local UI = ix.mafiaUI

	if (!UI or IsValid(ix.gui.mafiaBank)) then
		return
	end

	local frame = vgui.Create("ixMafiaFrame")
	frame:SetTitle("ATM", "City Savings & Trust")
	frame:SetSize(UI.Scale(420), UI.Scale(380))
	frame:Center()
	frame:MakePopup()
	ix.gui.mafiaBank = frame

	-- Close if we walk away from the machine.
	local baseThink = frame.Think
	frame.Think = function(this)
		baseThink(this)

		if (!IsValid(atm) or LocalPlayer():GetPos():DistToSqr(atm:GetPos()) > 160 * 160) then
			this:Close()
		end
	end

	local balances = frame:Add("Panel")
	balances:Dock(TOP)
	balances:SetTall(UI.Scale(70))
	balances.Paint = function(this, w, h)
		local character = LocalPlayer():GetCharacter()

		if (!character) then
			return
		end

		local colors = UI.colors

		draw.SimpleText("IN THE BANK", "mafiaUI.Label", 0, 0, colors.muted)
		draw.SimpleText(UI.Money(character:GetBank()), "mafiaUI.Title", 0, UI.Scale(16), colors.accent)

		draw.SimpleText("ON YOU", "mafiaUI.Label", w, 0, colors.muted, TEXT_ALIGN_RIGHT)
		draw.SimpleText(UI.Money(character:GetMoney()), "mafiaUI.Title", w, UI.Scale(16), colors.text, TEXT_ALIGN_RIGHT)
	end

	local entry = frame:Add("ixMafiaEntry")
	entry:Dock(TOP)
	entry:DockMargin(0, UI.Scale(16), 0, UI.Scale(10))
	entry:SetNumeric(true)
	entry:SetPlaceholder("Amount")
	entry:RequestFocus()

	local row = frame:Add("Panel")
	row:Dock(TOP)
	row:SetTall(UI.Scale(34))

	local deposit = row:Add("ixMafiaButton")
	deposit:SetLabel("Deposit")
	deposit:Dock(LEFT)
	deposit.DoClick = function()
		Send(true, entry:GetValue())
		entry:SetValue("")
	end

	local withdraw = row:Add("ixMafiaButton")
	withdraw:SetLabel("Withdraw")
	withdraw:Dock(FILL)
	withdraw:DockMargin(UI.Scale(8), 0, 0, 0)
	withdraw.DoClick = function()
		Send(false, entry:GetValue())
		entry:SetValue("")
	end

	row.PerformLayout = function(this, w)
		deposit:SetWide((w - UI.Scale(8)) * 0.5)
	end

	local all = frame:Add("DButton")
	all:Dock(TOP)
	all:DockMargin(0, UI.Scale(12), 0, 0)
	all:SetTall(UI.Scale(20))
	all:SetText("")
	all:SetCursor("hand")
	all.Paint = function(this, w, h)
		local color = this:IsHovered() and UI.colors.text or UI.colors.muted
		draw.SimpleText("Deposit everything on me", "mafiaUI.Small", 0, h * 0.5, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		return true
	end
	all.DoClick = function()
		local character = LocalPlayer():GetCharacter()

		if (character) then
			Send(true, character:GetMoney())
		end
	end

	local box = frame:Add("ixMafiaButton")
	box:SetLabel("Open safe deposit box")
	box:Dock(BOTTOM)
	box.DoClick = function()
		net.Start("ixMafiaBankBox")
		net.SendToServer()
		frame:Close()
	end
end)

-- Banker: open an account, or a reminder of what the account gives you.
net.Receive("ixMafiaBankerOpen", function()
	local banker = net.ReadEntity()
	local hasAccount = net.ReadBool()
	local fee = net.ReadUInt(32)
	local UI = ix.mafiaUI

	if (!UI) then
		return
	end

	if (IsValid(ix.gui.mafiaBanker)) then
		ix.gui.mafiaBanker:Remove()
	end

	local frame = vgui.Create("ixMafiaFrame")
	frame:SetTitle("Banker", "City Savings & Trust")
	frame:SetSize(UI.Scale(440), UI.Scale(hasAccount and 250 or 290))
	frame:Center()
	frame:MakePopup()
	ix.gui.mafiaBanker = frame

	local baseThink = frame.Think
	frame.Think = function(this)
		baseThink(this)

		if (!IsValid(banker) or LocalPlayer():GetPos():DistToSqr(banker:GetPos()) > 160 * 160) then
			this:Close()
		end
	end

	local text = frame:Add("DLabel")
	text:Dock(TOP)
	text:SetFont("mafiaUI.Body")
	text:SetTextColor(UI.colors.text)
	text:SetWrap(true)
	text:SetAutoStretchVertical(true)

	if (hasAccount) then
		text:SetText("Your account is in good order. Any ATM in the city will let you deposit and withdraw cash, and open your safe deposit box.")

		local balance = frame:Add("Panel")
		balance:Dock(TOP)
		balance:DockMargin(0, UI.Scale(16), 0, 0)
		balance:SetTall(UI.Scale(50))
		balance.Paint = function(this, w, h)
			local character = LocalPlayer():GetCharacter()

			if (character) then
				draw.SimpleText("IN THE BANK", "mafiaUI.Label", 0, 0, UI.colors.muted)
				draw.SimpleText(UI.Money(character:GetBank()), "mafiaUI.Title", 0, UI.Scale(16), UI.colors.accent)
			end
		end

		return
	end

	text:SetText("Good day. An account keeps your money safe from the street, and comes with a safe deposit box for your valuables. You can use it at any ATM.")

	local cost = frame:Add("DLabel")
	cost:Dock(TOP)
	cost:DockMargin(0, UI.Scale(14), 0, 0)
	cost:SetFont("mafiaUI.Small")
	cost:SetTextColor(UI.colors.muted)
	cost:SetText(fee > 0 and ("Opening fee: " .. UI.Money(fee)) or "Opening an account is free.")
	cost:SizeToContents()

	local open = frame:Add("ixMafiaButton")
	open:SetLabel("Open an account")
	open:Dock(BOTTOM)
	open.DoClick = function()
		net.Start("ixMafiaBankerAccount")
		net.SendToServer()
		frame:Close()
	end
end)
