--[[
	SERVER ONLY. Contracts in the C menu (see schema/sh_interact.lua).
	Show only decides what's listed; ix.contracts checks everything again.
]]

local function NotPolice(client)
	local character = client:GetCharacter()
	return character != nil and !ix.org.IsPolice(character:GetFaction())
end

ix.interact.Add("contractBoard", {
	target = "self",
	section = "Money",
	order = 50,
	label = "The contract board",
	Show = NotPolice,
	Run = function(client) return ix.contracts.OpenBoard(client) end
})

ix.interact.Add("contractPlace", {
	target = "self",
	section = "Money",
	order = 51,
	label = "Put out a contract",
	fields = {
		{key = "who", type = "choice", label = "On", choices = function(client) return ix.interact.Players(client) end},
		{key = "amount", type = "number", label = "Price", min = 1},
		{key = "note", type = "text", label = "Note", optional = true, max = 80}
	},
	Show = NotPolice,
	Run = function(client, _, values)
		local target = ix.interact.PlayerFrom(values.who)

		if (!IsValid(target)) then
			return "They're not around any more."
		end

		return ix.contracts.Place(client, target, values.amount, values.note)
	end
})
