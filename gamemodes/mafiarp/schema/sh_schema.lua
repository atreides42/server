Schema.name = "MafiaRP"
Schema.author = "atreides42"
Schema.description = "Crime families, cops and the city in between."

ix.currency.Set("$", "dollar", "dollars")

-- "1 minute", "3 minutes". Pass the plural when it isn't just an added "s".
function Schema.Count(amount, singular, plural)
	return amount .. " " .. (amount == 1 and singular or (plural or singular .. "s"))
end

-- Shared helpers for organisations (families and police). The rank tables live on each
-- faction file; the logic that changes ranks is server only, in plugins/mafiaorgs.
ix.util.Include("sh_orgs.lua")
ix.util.Include("sh_interact.lua")
ix.util.Include("sv_interact.lua")
ix.util.Include("sh_guide.lua")

ix.util.Include("sv_hooks.lua")
