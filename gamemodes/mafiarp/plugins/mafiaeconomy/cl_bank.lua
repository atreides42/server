--[[
	CLIENT ONLY. The teller window. Shows your balances (sent by Helix to you alone) and sends
	deposit or withdrawal requests. The server checks distance, amounts and balances.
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
	local teller = net.ReadEntity()
	local UI = ix.mafiaUI

	if (!UI or IsValid(ix.gui.mafiaBank)) then
		return
	end

	local frame = vgui.Create("ixMafiaFrame")
	frame:SetTitle("Bank", "City Savings & Trust")
	frame:SetSize(UI.Scale(420), UI.Scale(330))
	frame:Center()
	frame:MakePopup()
	ix.gui.mafiaBank = frame

	-- Close if we walk away from the counter.
	local baseThink = frame.Think
	frame.Think = function(this)
		baseThink(this)

		if (!IsValid(teller) or LocalPlayer():GetPos():DistToSqr(teller:GetPos()) > 160 * 160) then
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
end)
