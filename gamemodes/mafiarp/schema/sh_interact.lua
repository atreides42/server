--[[
	The interaction menu (the context menu key, C by default) and the accept / decline card.

	Look at someone, a placed object or nothing at all and press C: the server works out what
	you can do there and sends back a short list. Nothing is decided on the client; it only draws
	the list (plugins/mafiaui/cl_interact.lua) and sends back which line was picked.

	Plugins add lines from their sv_ files with ix.interact.Add(id, data):
	  target    "player" (the person you look at), "entity" (the object you look at) or "self"
	  classes   entity only: {ix_mafia_dicetable = true}; leave out to match any entity
	  section   heading the line sits under: "Police", "Department", "Family", "Money", "Town", "Notes"
	  order     lower comes first (default 50)
	  label     text, or function(client, target) returning text
	  reach     how close you have to be, in units (players 96, objects 128)
	  Show      function(client, target) -> true to list it. Cheap checks only, no messages.
	  fields    optional inputs asked for before it runs, in order:
	              {key = "amount", type = "number", label = "Amount", min = 1}
	              {key = "reason", type = "text", label = "Reason", max = 80, optional = true}
	              {key = "who", type = "choice", label = "Who", choices = function(client, target)
	                  return {{value = "12", label = "Tony Russo"}, ...} end}
	  Run       function(client, target, values) -> message for the player (or nil)

	For "self" lines target is nil. Everything is checked again when the line runs: the action
	must still Show, you must still be close, choices must be ones the server offered.

	ix.interact.Ask(target, data, callback) puts an accept / decline card in front of a player:
	  data      {title = "Invitation", text = "...", seconds = 60, accept = "Join", decline = "No"}
	  callback  function(bAccepted, bTimedOut) -> message for the target (or nil). Runs once:
	            on an answer, on timeout, or when the target leaves or switches character.
	Returns true, or false and a reason when the target is already deciding something.
]]

ix.interact = ix.interact or {}
ix.interact.actions = ix.interact.actions or {}

-- The client never needs the actions (the server sends what applies), so this is a no-op there.
-- The real one is in sv_interact.lua.
if (CLIENT) then
	function ix.interact.Add() end
end
