--[[
	MafiaRP UI: one quiet, minimal look shared by every MafiaRP menu and the HUD.
	Client only, apart from this file. Nothing here makes gameplay decisions.

	  cl_theme.lua   colours, fonts, scaling and small drawing helpers (ix.mafiaUI)
	  cl_panels.lua  base panels: ixMafiaFrame, ixMafiaButton, ixMafiaEntry, ixMafiaScroll
	  cl_hud.lua     the corner HUD: cash, organisation and rank, turf
	  cl_effects.lua screen effects (drinking)
  cl_interact.lua the C menu and the accept / decline card (the server decides what's in them)
	  cl_keys.lua    F1 main menu, F4 third person

	Other MafiaRP plugins load before this one (alphabetical order), so they only touch
	ix.mafiaUI inside functions that run later, never at file load.
]]

PLUGIN.name = "MafiaRP Interface"
PLUGIN.author = "atreides42"
PLUGIN.description = "Minimal shared theme, base panels and HUD for MafiaRP."

-- Helix uses this colour for its own menus, so match the accent.
ix.config.SetDefault("color", Color(176, 150, 104))

-- F4 toggles third person (cl_keys.lua), so allow it unless an admin turns it off.
ix.config.SetDefault("thirdperson", true)

ix.option.Add("mafiaHUD", ix.type.bool, true, {
	category = "MafiaRP"
})

ix.lang.AddTable("english", {
	optMafiaHUD = "Show the MafiaRP HUD",
	optdMafiaHUD = "Cash, rank and turf in the top-right corner."
})

ix.util.Include("cl_theme.lua")
ix.util.Include("cl_panels.lua")
ix.util.Include("cl_hud.lua")
ix.util.Include("cl_effects.lua")
ix.util.Include("cl_interact.lua")
ix.util.Include("cl_keys.lua")
