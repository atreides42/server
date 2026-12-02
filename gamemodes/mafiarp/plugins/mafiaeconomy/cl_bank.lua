--[[
	CLIENT ONLY. The banker and ATM windows. They show your balances (char data that Helix
	sends to you alone) and send requests. The server checks accounts, distance, amounts and
	balances. Safe deposit boxes open in Helix's normal storage window.
]]

local function Accounts()
	return ix.mafiaBank.GetAccounts(LocalPlayer():GetCharacter())
end

local function Send(index, bDeposit, amount)
	amount = math.floor(tonumber(amount) or 0)

	if (amount < 1) then
		return
	end

	net.Start("ixMafiaBankAction")
		net.WriteUInt(index, 4)
		net.WriteBool(bDeposit)
		net.WriteUInt(math.min(amount, 2 ^ 32 - 1), 32)
	net.SendToServer()
end

-- Closes a window once we walk away from the entity it belongs to.
local function CloseWhenFar(frame, entity)
	local baseThink = frame.Think
	frame.Think = function(this)
		baseThink(this)

		if (!IsValid(entity) or LocalPlayer():GetPos():DistToSqr(entity:GetPos()) > 160 * 160) then
			this:Close()
		end
	end
end

net.Receive("ixMafiaBankOpen", function()
	local atm = net.ReadEntity()
	local UI = ix.mafiaUI

	if (!UI or IsValid(ix.gui.mafiaBank)) then
		return
	end

	local count = #Accounts()
	local selected = 1

	local frame = vgui.Create("ixMafiaFrame")
	frame:SetTitle("ATM", "City Savings & Trust")
	frame:SetSize(UI.Scale(420), UI.Scale(count > 1 and 414 or 380))
	frame:Center()
	frame:MakePopup()
	ix.gui.mafiaBank = frame
	CloseWhenFar(frame, atm)

	-- Account picker: quiet text tabs, only when there's more than one account.
	if (count > 1) then
		local tabs = frame:Add("Panel")
		tabs:Dock(TOP)
		tabs:SetTall(UI.Scale(22))
		tabs:DockMargin(0, 0, 0, UI.Scale(12))

		for index = 1, count do
			local tab = tabs:Add("DButton")
			tab:Dock(LEFT)
			tab:SetWide(UI.Scale(96))
			tab:SetText("")
			tab:SetCursor("hand")
			tab.Paint = function(this, w, h)
				local colors = UI.colors
				local active = selected == index
				local color = active and colors.accent or (this:IsHovered() and colors.text or colors.muted)

				draw.SimpleText("ACCOUNT #" .. index, "mafiaUI.Label", 0, h * 0.5 - 2, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

				if (active) then
					surface.SetDrawColor(colors.accent.r, colors.accent.g, colors.accent.b, 200)
					surface.DrawRect(0, h - 1, UI.Scale(72), 1)
				end

				return true
			end
			tab.DoClick = function()
				selected = index
			end
		end
	end

	local balances = frame:Add("Panel")
	balances:Dock(TOP)
	balances:SetTall(UI.Scale(70))
	balances.Paint = function(this, w, h)
		local character = LocalPlayer():GetCharacter()
		local account = Accounts()[selected]

		if (!character or !account) then
			return
		end

		local colors = UI.colors

		draw.SimpleText("IN THE BANK", "mafiaUI.Label", 0, 0, colors.muted)
		draw.SimpleText(UI.Money(account.balance or 0), "mafiaUI.Title", 0, UI.Scale(16), colors.accent)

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
		Send(selected, true, entry:GetValue())
		entry:SetValue("")
	end

	local withdraw = row:Add("ixMafiaButton")
	withdraw:SetLabel("Withdraw")
	withdraw:Dock(FILL)
	withdraw:DockMargin(UI.Scale(8), 0, 0, 0)
	withdraw.DoClick = function()
		Send(selected, false, entry:GetValue())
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
			Send(selected, true, character:GetMoney())
		end
	end

	local box = frame:Add("ixMafiaButton")
	box:SetLabel("Open safe deposit box")
	box:Dock(BOTTOM)
	box.DoClick = function()
		net.Start("ixMafiaBankBox")
			net.WriteUInt(selected, 4)
		net.SendToServer()
		frame:Close()
	end
end)

-- Banker: your accounts, and opening the next one while you're under the limit.
net.Receive("ixMafiaBankerOpen", function()
	local banker = net.ReadEntity()
	local count = net.ReadUInt(4)
	local max = net.ReadUInt(4)
	local fee = net.ReadUInt(32)
	local UI = ix.mafiaUI

	if (!UI) then
		return
	end

	if (IsValid(ix.gui.mafiaBanker)) then
		ix.gui.mafiaBanker:Remove()
	end

	local canOpen = count < max

	local frame = vgui.Create("ixMafiaFrame")
	frame:SetTitle("Banker", "City Savings & Trust")
	frame:SetSize(UI.Scale(440), UI.Scale(200 + count * 34 + (canOpen and 70 or 0)))
	frame:Center()
	frame:MakePopup()
	ix.gui.mafiaBanker = frame
	CloseWhenFar(frame, banker)

	local text = frame:Add("DLabel")
	text:Dock(TOP)
	text:SetFont("mafiaUI.Body")
	text:SetTextColor(UI.colors.text)
	text:SetWrap(true)
	text:SetAutoStretchVertical(true)

	if (count == 0) then
		text:SetText("Good day. An account keeps your money safe from the street, and comes with a safe deposit box for your valuables. You can use it at any ATM.")
	elseif (canOpen) then
		text:SetText("Your account is in good order. Another account keeps its own money and its own safe deposit box, apart from the first.")
	else
		text:SetText("Your accounts are in good order. Any ATM in the city will let you deposit and withdraw cash, and open your safe deposit boxes.")
	end

	-- One quiet line per account: number on the left, balance on the right.
	for index = 1, count do
		local line = frame:Add("Panel")
		line:Dock(TOP)
		line:DockMargin(0, index == 1 and UI.Scale(16) or 0, 0, 0)
		line:SetTall(UI.Scale(34))
		line.Paint = function(this, w, h)
			local account = Accounts()[index]
			local colors = UI.colors

			surface.SetDrawColor(colors.line.r, colors.line.g, colors.line.b, colors.line.a)
			surface.DrawRect(0, h - 1, w, 1)

			draw.SimpleText("ACCOUNT #" .. index, "mafiaUI.Label", 0, h * 0.5, colors.muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText(UI.Money(account and account.balance or 0), "mafiaUI.Body", w, h * 0.5,
				colors.accent, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		end
	end

	if (!canOpen) then
		return
	end

	local cost = frame:Add("DLabel")
	cost:Dock(TOP)
	cost:DockMargin(0, UI.Scale(14), 0, 0)
	cost:SetFont("mafiaUI.Small")
	cost:SetTextColor(UI.colors.muted)
	cost:SetText(fee > 0 and ("Opening fee: " .. UI.Money(fee)) or "Opening this account is free.")
	cost:SizeToContents()

	local open = frame:Add("ixMafiaButton")
	open:SetLabel(count == 0 and "Open an account" or "Open account #" .. (count + 1))
	open:Dock(BOTTOM)
	open.DoClick = function()
		net.Start("ixMafiaBankerAccount")
		net.SendToServer()
		frame:Close()
	end
end)
