--[[
	CLIENT ONLY. Function keys.

	  F1 (gm_showhelp)    open / close the main menu (inventory, character and the rest of the tabs).
	                      F1 or Tab closes it again.
	  F4 (gm_showspare2)  toggle third person (Helix's thirdperson plugin; the server allows it with
	                      the "thirdperson" config, on by default in sh_plugin.lua)

	F2 / F3 answer the accept / decline card while one is up (cl_interact.lua); otherwise they keep
	their Helix jobs (F2 door menu, F3 recognition).
]]

local function BindKey(bind)
	local key = input.LookupBinding(bind, true)
	return key and input.GetKeyCode(key)
end

local function OpenMenu()
	local client = LocalPlayer()

	if (!client:GetCharacter() or IsValid(ix.gui.characterMenu)) then
		return
	end

	if (IsValid(ix.gui.menu)) then
		ix.gui.menu:Remove()
		return
	end

	local menu = vgui.Create("ixMenu")
	local baseKeyPressed = menu.OnKeyCodePressed

	-- The menu takes keyboard focus, so F1 never reaches PlayerBindPress while it's open.
	menu.OnKeyCodePressed = function(this, key)
		if (key == BindKey("gm_showhelp")) then
			this:Remove()
			return
		end

		return baseKeyPressed(this, key)
	end
end

hook.Add("PlayerBindPress", "ixMafiaKeys", function(client, bind, pressed)
	if (!pressed) then
		return
	end

	bind = bind:lower()

	if (bind:find("gm_showhelp", 1, true)) then
		OpenMenu()
		return true
	elseif (bind:find("gm_showspare2", 1, true)) then
		if (client:GetCharacter()) then
			RunConsoleCommand("ix_togglethirdperson")
		end

		return true
	end
end)
