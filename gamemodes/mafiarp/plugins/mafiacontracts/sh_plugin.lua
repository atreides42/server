--[[
	MafiaRP Contracts: put a price on someone's head.
	The money is taken when the contract is placed and held until the job is done, the contract
	is cancelled, or it expires (then it's refunded, even to someone who's offline).
	Anyone but the police can see the board (/Contracts), except the contracts on themselves.
	One person takes a job at a time and has a while to finish it, or it goes back on the board.
	The killer gets paid only if they took the contract and it's still theirs.

	  sv_contracts.lua  SERVER  everything: placing, taking, paying, expiry, refunds, saving
	  cl_contracts.lua  CLIENT  the board window
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Contracts"
PLUGIN.author = "atreides42"
PLUGIN.description = "Contracts on people's heads, with escrow and refunds."

ix.contracts = ix.contracts or {}

local category = "MafiaRP Contracts"

ix.config.Add("mafiaContractMin", 500, "Smallest contract anyone can place.", nil, {
	data = {min = 0, max = 100000},
	category = category
})

ix.config.Add("mafiaContractMax", 50000, "Largest contract anyone can place.", nil, {
	data = {min = 100, max = 10000000},
	category = category
})

ix.config.Add("mafiaContractHours", 2, "Hours an untaken contract stays on the board before it's refunded.", nil, {
	data = {min = 1, max = 72},
	category = category
})

ix.config.Add("mafiaContractTakeMinutes", 20, "Minutes a hitman has to finish a job before it goes back on the board.", nil, {
	data = {min = 1, max = 240},
	category = category
})

ix.config.Add("mafiaContractPerPlacer", 2, "Open contracts one character can have placed at once.", nil, {
	data = {min = 1, max = 20},
	category = category
})

if (SERVER) then
	util.AddNetworkString("ixMafiaContracts")      -- server -> client: the board
	util.AddNetworkString("ixMafiaContractAction") -- client -> server: take / drop / cancel

	ix.log.AddType("mafiaContract", function(client, text)
		return string.format("%s %s", IsValid(client) and client:Name() or "The server", text)
	end)
end

ix.util.Include("sv_contracts.lua")
ix.util.Include("cl_contracts.lua")

ix.command.Add("Contract", {
	description = "Put a price on someone's head. The money is held until the job's done.",
	arguments = {ix.type.player, ix.type.number, bit.bor(ix.type.text, ix.type.optional)},
	OnRun = function(self, client, target, amount, note)
		return ix.contracts.Place(client, target, amount, note)
	end
})

ix.command.Add("Contracts", {
	description = "See the contracts on the board.",
	OnRun = function(self, client)
		return ix.contracts.OpenBoard(client)
	end
})
