Schema.name = "MafiaRP"
Schema.author = "atreides42"
Schema.description = "Crime families, cops and the city in between."

ix.currency.Set("$", "dollar", "dollars")

-- Shared helpers for organisations (families and police). The rank tables live on each
-- faction file; the logic that changes ranks is server only, in plugins/mafiaorgs.
ix.util.Include("sh_orgs.lua")

ix.util.Include("sv_hooks.lua")
