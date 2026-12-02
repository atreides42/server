--[[
	Chat commands. Shared so players get autocomplete; OnRun only runs on the server, and every
	check lives in the sv_ files. Commands that act on "the person you're looking at" need you
	to be up close and facing them.
]]

ix.command.Add("Frisk", {
	description = "Pat down the person you're looking at for contraband.",
	OnRun = function(self, client)
		return ix.law.Frisk(client)
	end
})

ix.command.Add("Confiscate", {
	description = "Seize every piece of contraband the person you're looking at is carrying.",
	OnRun = function(self, client)
		return ix.law.Confiscate(client)
	end
})

ix.command.Add("Cuff", {
	description = "Handcuff the person you're looking at.",
	OnRun = function(self, client)
		return ix.law.TryCuff(client)
	end
})

ix.command.Add("Uncuff", {
	description = "Take the cuffs or rope off the person you're looking at.",
	OnRun = function(self, client)
		return ix.law.TryUncuff(client)
	end
})

ix.command.Add("Untie", {
	description = "Untie the person you're looking at.",
	OnRun = function(self, client)
		return ix.law.TryUntie(client)
	end
})

ix.command.Add("Escort", {
	description = "Lead the restrained person you're looking at, or let go of them.",
	OnRun = function(self, client)
		return ix.law.ToggleEscort(client)
	end
})

ix.command.Add("Jail", {
	description = "Jail the cuffed person you're looking at.",
	arguments = {ix.type.number, bit.bor(ix.type.text, ix.type.optional)},
	OnRun = function(self, client, minutes, reason)
		return ix.law.TryJail(client, minutes, reason)
	end
})

ix.command.Add("Unjail", {
	description = "Release someone from jail early.",
	arguments = ix.type.player,
	OnRun = function(self, client, target)
		return ix.law.TryUnjail(client, target)
	end
})

ix.command.Add("Bail", {
	description = "Pay someone's bail at the police front desk.",
	arguments = ix.type.player,
	OnRun = function(self, client, target)
		return ix.law.PayBail(client, target)
	end
})

ix.command.Add("JailTime", {
	description = "How long you have left, and your bail.",
	OnRun = function(self, client)
		if (!ix.law.IsJailed(client)) then
			return "You aren't in jail."
		end

		return Schema.Count(math.ceil(ix.law.GetJailRemaining(client) / 60), "minute") .. " left. Bail is " ..
			ix.currency.Get(ix.law.GetBail(client)) .. "."
	end
})

ix.command.Add("Wanted", {
	description = "Put someone on the wanted list.",
	arguments = {ix.type.player, ix.type.text},
	OnRun = function(self, client, target, reason)
		return ix.law.SetWanted(client, target, reason)
	end
})

ix.command.Add("Unwanted", {
	description = "Take someone off the wanted list.",
	arguments = ix.type.character,
	OnRun = function(self, client, target)
		local err = ix.law.CheckOfficer(client, "arrest")

		if (err) then
			return err
		end

		if (!ix.law.ClearWanted(target:GetID())) then
			return target:GetName() .. " isn't wanted."
		end

		ix.log.Add(client, "mafiaLaw", "took " .. target:GetName() .. " off the wanted list.")
		return target:GetName() .. " is off the wanted list."
	end
})

ix.command.Add("JailAddSpot", {
	description = "Mark where you're standing as a jail cell.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.law.AddCell(client)
	end
})

ix.command.Add("JailClearSpots", {
	description = "Remove every jail cell spot on this map.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.law.ClearCells()
	end
})

ix.command.Add("JailSetRelease", {
	description = "Mark where you're standing as the release point and bail desk.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.law.SetRelease(client)
	end
})

ix.command.Add("Interrogate", {
	description = "Offer the cuffed family member you're looking at a deal to talk (police).",
	OnRun = function(self, client)
		return ix.law.Interrogate(client)
	end
})

ix.command.Add("Talk", {
	description = "Take the deal: give up your family to the police for half your next sentence.",
	OnRun = function(self, client)
		return ix.law.Talk(client)
	end
})

ix.command.Add("Record", {
	description = "Look up someone's arrest record (the person you're looking at, or by name).",
	arguments = bit.bor(ix.type.player, ix.type.optional),
	OnRun = function(self, client, target)
		return Schema.PrintLines(client, ix.law.ShowRecord(client, target))
	end
})
