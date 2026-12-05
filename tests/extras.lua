-- Handing cash over (mafiaeconomy), introducing yourself (mafiascoreboard) and hunger (mafiafood).
local F = {}
for i, f in ipairs(ix.faction.indices) do F[f.uniqueID] = i end

local function Fresh(name, pos)
	local p = MakePlayer(name, F.citizen, {pos = pos})
	return p, p:GetCharacter()
end
local function Has(p, text) for _, n in ipairs(p.__notes) do if n:find(text, 1, true) then return true end end end

T("cash: hand money to the person in front of you", function()
	local a, ac = Fresh("Payer", Vector(30000, 0, 0))
	local b, bc = Fresh("Payee", Vector(30040, 0, 0))
	ac:SetMoney(100) bc:SetMoney(0)
	Look(b)
	eq(Act(a, "cashHand", 40), "You hand over $40.")
	eq(ac:GetMoney(), 60) eq(bc:GetMoney(), 40)
	ok(Has(b, "Payer hands you $40."), "receiver told (no recognition plugin: names shown)")
	eq(Act(a, "cashHand", 500), "You don't have $500 on you.")
	eq(ac:GetMoney(), 60, "nothing moved")
	ok(Act(a, "cashHand", 0):find("whole number"), "zero refused by the menu")
	ok(Act(a, "cashHand", -5):find("whole number"), "negative refused by the menu")
	-- Too far away: the line isn't offered.
	b.__pos = Vector(31000, 0, 0)
	eq(Act(a, "cashHand", 10), "NOTLISTED")
	b.__pos = Vector(30040, 0, 0)
	-- Broke: not offered.
	ac:SetMoney(0)
	eq(Act(a, "cashHand", 1), "NOTLISTED")
	ok(ix.mafiaBank.HandCash(a, b, 1):find("don't have"), "server checks again")
	eq(ix.mafiaBank.HandCash(a, a, 1), "There's nobody to hand it to.")
	Look(nil)
end)

T("introductions: one person, or everyone nearby", function()
	-- Helix's recognition plugin, just for this test.
	CHARMETA.Recognize = function(self, id)
		local rgn = self:GetData("rgn", "")
		if rgn:find("," .. id .. ",", 1, true) then return false end
		self:SetData("rgn", rgn .. "," .. id .. ",")
		return true
	end
	CHARMETA.DoesRecognize = function(self, other)
		local id = type(other) == "table" and other:GetID() or other
		return self.id == id or self:GetData("rgn", ""):find("," .. id .. ",", 1, true) ~= nil
	end
	local a, ac = Fresh("Newcomer", Vector(32000, 0, 0))
	local b, bc = Fresh("Local", Vector(32040, 0, 0))
	local c, cc = Fresh("Bystander", Vector(32100, 0, 0))
	local d, dc = Fresh("FarAway", Vector(39000, 0, 0))
	Look(b)
	eq(Act(a, "introduce"), "You introduce yourself.")
	ok(bc:DoesRecognize(ac) and not ac:DoesRecognize(bc), "one way")
	ok(Has(b, "Newcomer introduces themselves."), "told")
	eq(Act(a, "introduce"), "NOTLISTED", "not offered once they know you")
	-- The cash card now shows the giver's name only to those who know them.
	cc:SetMoney(10)
	Look(a)
	Act(c, "cashHand", 5)
	ok(Has(a, "Someone hands you $5."), "a stranger stays Someone")
	Look(nil)
	eq(Act(a, "introduceAll"), "You introduce yourself to 1 person.")
	ok(cc:DoesRecognize(ac) and not dc:DoesRecognize(ac), "only within talking range")
	eq(Act(a, "introduceAll"), "NOTLISTED", "nobody left to meet")
	CHARMETA.Recognize = nil
	CHARMETA.DoesRecognize = nil
end)

T("hunger: empties with time, meals fill it, starving wears you down but never kills", function()
	local p, c = Fresh("Hungry", Vector(34000, 0, 0))
	hook.Run("PlayerLoadedCharacter", p, c)
	eq(p:GetLocalVar("mafiaHunger"), 100, "starts full")
	local minutes = ix.config.Get("mafiaHungerMinutes")
	for _ = 1, minutes / 2 do RunTimer("ixMafiaHunger") end
	eq(p:GetLocalVar("mafiaHunger"), 50, "half way")
	-- a plain plate of spaghetti: 25
	local meal = c:GetInventory():Add("spaghetti", 1, {quality = 2})
	UseItem(meal, "Eat", p)
	eq(math.Round(ix.food.GetHunger(c)), 75)
	-- excellent food fills more, capped at full
	meal = c:GetInventory():Add("spaghetti", 1, {quality = 4})
	UseItem(meal, "Eat", p)
	eq(ix.food.GetHunger(c), 100)
	-- store food too
	ix.food.SetHunger(p, 0)
	local sandwich = c:GetInventory():Add("sandwich", 1)
	UseItem(sandwich, "Consume", p)
	eq(ix.food.GetHunger(c), 30)
	-- starving: health drops to the floor and stays there
	ix.food.SetHunger(p, 0)
	p:SetHealth(36)
	RunTimer("ixMafiaHunger")
	eq(p:Health(), 34) ok(Has(p, "starving"), "warned")
	for _ = 1, 20 do RunTimer("ixMafiaHunger") end
	eq(p:Health(), ix.config.Get("mafiaStarveFloor"), "never below the floor")
	ok(p:Alive(), "alive")
	-- downed or jailed: no drain
	ix.food.SetHunger(p, 50)
	local downed = ix.wounds.IsDowned
	ix.wounds.IsDowned = function(who) return who == p end
	RunTimer("ixMafiaHunger")
	ix.wounds.IsDowned = downed
	eq(ix.food.GetHunger(c), 50, "paused while downed")
	-- off switch
	ix.config.Set("mafiaHungerMinutes", 0)
	RunTimer("ixMafiaHunger")
	eq(ix.food.GetHunger(c), 50, "off")
	ix.food.SyncHunger(p)
	eq(p:GetLocalVar("mafiaHunger"), nil, "HUD hidden when off")
	ix.config.Set("mafiaHungerMinutes", minutes)
end)
