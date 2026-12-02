--[[
	SERVER ONLY. Stoves, cooking and the cooking skill.
	  Who:      the owner and key holders of the property a stove belongs to.
	  Cooking:  pick a recipe at the stove, have its ingredients on you, and stay at the stove for
	            its time. Ingredients are used up whether it comes out well or burnt.
	  Skill:    each character has cooking experience (char data mafiaCookXP) that sets their level
	            (ix.food.levels: Novice, Line Cook, Cook, Chef, Head Chef). Recipes need a level.
	            Higher levels burn less, cook better food and sometimes get an extra portion.
	            Dishes well below your level teach you a quarter as much.
	  Specialty: from Cook on, a character picks Italian, Diner or Deli (char data
	            mafiaCookSpecialty). Their own cuisine comes out better with more extra portions, and
	            only they can cook its signature dish. Changing later costs mafiaCookRespecPercent of
	            their experience.
	  Quality:  score = level x 15 + specialty bonus + 0-40 at random - recipe level x 10, graded by
	            ix.food.grades (Poor, Plain, Good, Excellent). Better meals heal more.
	  Fed:      eating a meal keeps you well fed for mafiaFedMinutes: a little health back every 10s.
]]

local PLUGIN = PLUGIN
local USE_DISTANCE = 128 * 128

local STATUS_READY, STATUS_MISSING, STATUS_LEVEL, STATUS_SIGNATURE = 0, 1, 2, 3

function ix.food.GetXP(character)
	return character:GetData("mafiaCookXP", 0)
end

function ix.food.GetLevel(character)
	return ix.food.LevelFor(ix.food.GetXP(character))
end

function ix.food.GetSpecialty(character)
	local specialty = character:GetData("mafiaCookSpecialty")
	return ix.food.specialties[specialty or ""] and specialty or nil
end

local function NextLevelXP(level)
	local entry = ix.food.levels[level + 2]
	return entry and entry[2] or nil
end

local function GiveXP(client, character, amount)
	if (amount <= 0) then
		return
	end

	local before = ix.food.GetLevel(character)
	local xp = ix.food.GetXP(character) + amount

	character:SetData("mafiaCookXP", xp)

	local after = ix.food.LevelFor(xp)

	if (after > before) then
		local text = "You're a " .. ix.food.LevelTitle(after) .. " now."

		if (after >= ix.food.specialtyLevel and !ix.food.GetSpecialty(character)) then
			text = text .. " Pick a specialty at the stove or with /CookSpecialty."
		end

		client:Notify(text)
	end
end

function ix.food.SetXP(character, xp, admin)
	xp = math.max(math.floor(xp), 0)
	character:SetData("mafiaCookXP", xp)
	ix.log.Add(admin, "mafiaFood", "set " .. character:GetName() .. "'s cooking experience to " .. xp .. ".")

	return character:GetName() .. " is a " .. ix.food.LevelTitle(ix.food.LevelFor(xp)) .. " (" .. xp .. " experience)."
end

function ix.food.SetSpecialty(client, specialty)
	local character = client:GetCharacter()

	if (!character) then
		return
	end

	local info = ix.food.specialties[specialty]

	if (!info) then
		return "Pick one of: " .. table.concat(ix.food.specialtyOrder, ", ") .. "."
	end

	if (ix.food.GetLevel(character) < ix.food.specialtyLevel) then
		return "You need to be a " .. ix.food.LevelTitle(ix.food.specialtyLevel) .. " before you specialise."
	end

	local current = ix.food.GetSpecialty(character)

	if (current == specialty) then
		return "That's already your specialty."
	end

	local text = "You specialise in " .. info.name .. " cooking now."

	-- The first pick is free. Changing costs experience (but never drops you below a Cook).
	if (current) then
		local xp = ix.food.GetXP(character)
		local floor = ix.food.levels[ix.food.specialtyLevel + 1][2]
		local lost = math.min(math.floor(xp * ix.config.Get("mafiaCookRespecPercent", 50) / 100), math.max(xp - floor, 0))

		character:SetData("mafiaCookXP", xp - lost)
		text = text .. " Unlearning " .. ix.food.specialties[current].name .. " cost you " .. lost .. " experience."
	end

	character:SetData("mafiaCookSpecialty", specialty)
	ix.log.Add(client, "mafiaFood", "picked the " .. info.name .. " cooking specialty.")

	return text
end

local function MissingIngredients(inventory, recipe)
	for uniqueID, amount in pairs(recipe.ingredients) do
		if (inventory:GetItemCount(uniqueID) < amount) then
			return true
		end
	end

	return false
end

local function RecipeStatus(character, recipe)
	if (recipe.signature and ix.food.GetSpecialty(character) != recipe.cuisine) then
		return STATUS_SIGNATURE
	end

	if (ix.food.GetLevel(character) < recipe.level) then
		return STATUS_LEVEL
	end

	if (MissingIngredients(character:GetInventory(), recipe)) then
		return STATUS_MISSING
	end

	return STATUS_READY
end

function ix.food.SkillReport(client)
	local character = client:GetCharacter()

	if (!character) then
		return
	end

	local xp, level = ix.food.GetXP(character), ix.food.GetLevel(character)
	local specialty = ix.food.GetSpecialty(character)
	local nextXP = NextLevelXP(level)
	local lines = {
		"Cooking: " .. ix.food.LevelTitle(level) .. ", " .. xp .. " experience" ..
			(nextXP and (" (" .. ix.food.LevelTitle(level + 1) .. " at " .. nextXP .. ")") or "") .. ".",
		"Specialty: " .. (specialty and ix.food.specialties[specialty].name or
			(level >= ix.food.specialtyLevel and "none yet, pick one with /CookSpecialty <italian|diner|deli>" or
			("none (from " .. ix.food.LevelTitle(ix.food.specialtyLevel) .. " on)"))) .. "."
	}

	local known = {}

	for _, recipe in ipairs(ix.food.recipes) do
		local status = RecipeStatus(character, recipe)

		if (status == STATUS_READY or status == STATUS_MISSING) then
			known[#known + 1] = recipe.name
		end
	end

	lines[#lines + 1] = "You can cook: " .. table.concat(known, ", ") .. "."

	return table.concat(lines, "\n")
end

--[[ The stove window ]]

local function StoveProperty(stove)
	return ix.food.GetProperty(stove:GetPropertyID())
end

function ix.food.OpenStove(client, stove)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted()) then
		return
	end

	local property = StoveProperty(stove)

	if (!ix.food.CanUse(character, property)) then
		client:Notify("This isn't your kitchen.")
		return
	end

	client.ixMafiaStove = stove

	local xp, level = ix.food.GetXP(character), ix.food.GetLevel(character)

	net.Start("ixMafiaStoveOpen")
		net.WriteEntity(stove)
		net.WriteString(property.name)
		net.WriteUInt(xp, 32)
		net.WriteUInt(level, 8)
		net.WriteUInt(NextLevelXP(level) or 0, 32)
		net.WriteString(ix.food.GetSpecialty(character) or "")
		net.WriteBool(level >= ix.food.specialtyLevel)
		net.WriteUInt(#ix.food.recipes, 8)

		for _, recipe in ipairs(ix.food.recipes) do
			net.WriteString(recipe.id)
			net.WriteUInt(RecipeStatus(character, recipe), 3)
		end
	net.Send(client)
end

local function Roll(character, recipe)
	local level = ix.food.GetLevel(character)
	local isSpecialty = recipe.cuisine != nil and ix.food.GetSpecialty(character) == recipe.cuisine
	local bonus = isSpecialty and ix.config.Get("mafiaCookSpecialtyBonus", 20) or 0

	local burn = ix.config.Get("mafiaCookBurnChance", 25) - level * ix.config.Get("mafiaCookBurnPerLevel", 5)
		- (isSpecialty and 5 or 0)

	if (math.random(100) <= burn) then
		return nil
	end

	local score = level * 15 + bonus + math.random(0, 40) - recipe.level * 10
	local portions = recipe.yield

	if (math.random(100) <= level * ix.config.Get("mafiaCookExtraPerLevel", 8) + bonus) then
		portions = portions + 1
	end

	return ix.food.GradeFor(score), portions
end

local function XPFor(character, recipe)
	local xp = recipe.xp * ix.config.Get("mafiaCookXPPercent", 100) / 100

	if (ix.food.GetLevel(character) >= recipe.level + 2) then
		xp = xp / 4
	end

	return xp
end

local function Finish(client, stove, recipe)
	local character = client:GetCharacter()
	local inventory = character and character:GetInventory()

	-- Things may have changed while they cooked: re-check everything.
	if (!inventory or !IsValid(stove) or !client:Alive() or client:IsRestricted()
		or !ix.food.CanUse(character, StoveProperty(stove)) or RecipeStatus(character, recipe) != STATUS_READY) then
		client:Notify("You didn't get to finish.")
		return
	end

	for uniqueID, amount in pairs(recipe.ingredients) do
		local items = inventory:GetItemsByUniqueID(uniqueID)

		for i = 1, amount do
			items[i]:Remove()
		end
	end

	local grade, portions = Roll(character, recipe)

	if (!grade) then
		GiveXP(client, character, math.floor(XPFor(character, recipe) / 2))
		stove:EmitSound("ambient/fire/mtov_flame2.wav", 60)
		ix.log.Add(client, "mafiaFood", "burnt " .. recipe.name .. ".")
		client:Notify("You burnt the " .. recipe.name .. ". It goes in the trash.")
		return
	end

	local data = {quality = grade, cook = character:GetName()}
	local dropped = 0

	for _ = 1, portions do
		if (!inventory:Add(recipe.output, 1, data)) then
			ix.item.Spawn(recipe.output, stove:GetPos() + Vector(0, 0, 40), nil, angle_zero, data)
			dropped = dropped + 1
		end
	end

	GiveXP(client, character, math.max(math.floor(XPFor(character, recipe)), 1))
	stove:EmitSound("player/pl_burnpain" .. math.random(1, 3) .. ".wav", 40, 160)
	ix.log.Add(client, "mafiaFood", "cooked " .. portions .. "x " .. recipe.name .. " (" .. ix.food.grades[grade][1] .. ").")

	client:Notify("You cooked " .. Schema.Count(portions, "portion") .. " of " .. ix.food.grades[grade][1]:lower() .. " " ..
		recipe.name .. "." .. (dropped > 0 and " You couldn't carry it all; the rest is on the stove." or ""))
end

local actions = {}

function actions.cook(client, character, stove)
	local recipe = ix.food.recipeByID[net.ReadString()]

	if (!recipe) then
		return
	end

	local status = RecipeStatus(character, recipe)

	if (status == STATUS_SIGNATURE) then
		return "Only a " .. ix.food.specialties[recipe.cuisine].name .. " cook knows how to make that."
	elseif (status == STATUS_LEVEL) then
		return "You need to be a " .. ix.food.LevelTitle(recipe.level) .. " to cook that."
	elseif (status == STATUS_MISSING) then
		return "You don't have everything for " .. recipe.name .. "."
	end

	if (client.ixMafiaBusy) then
		return "You're busy."
	end

	if (IsValid(stove.ixCook) and stove.ixCook != client) then
		return "Someone's already using this stove."
	end

	client.ixMafiaBusy = true
	stove.ixCook = client
	client:SetAction("Cooking " .. recipe.name .. "...", recipe.time)

	client:DoStaredAction(stove, function()
		client.ixMafiaBusy = nil
		stove.ixCook = nil
		Finish(client, stove, recipe)
	end, recipe.time, function()
		if (IsValid(stove)) then
			stove.ixCook = nil
		end

		if (IsValid(client)) then
			client.ixMafiaBusy = nil
			client:SetAction()
		end
	end, 128)

	return false -- don't reopen the window while they cook
end

function actions.specialty(client, character, stove)
	return ix.food.SetSpecialty(client, net.ReadString())
end

net.Receive("ixMafiaStoveAction", function(_, client)
	local action = actions[net.ReadString()]
	local character = client:GetCharacter()
	local stove = client.ixMafiaStove

	if (!action or !character or client:IsRestricted()) then
		return
	end

	if ((client.ixMafiaNextStove or 0) > CurTime()) then
		return
	end

	client.ixMafiaNextStove = CurTime() + 0.5

	if (!IsValid(stove) or !client:Alive() or client:GetPos():DistToSqr(stove:GetPos()) > USE_DISTANCE) then
		client:NotifyLocalized("mafiaTooFar")
		return
	end

	if (!ix.food.CanUse(character, StoveProperty(stove))) then
		client:Notify("This isn't your kitchen.")
		return
	end

	local result = action(client, character, stove)

	if (result == false) then
		return
	end

	ix.org.Reply(client, result)
	ix.food.OpenStove(client, stove) -- refresh the window
end)

--[[ Being well fed ]]

function ix.food.Feed(client)
	local minutes = ix.config.Get("mafiaFedMinutes", 10)

	if (minutes > 0) then
		client:SetLocalVar("mafiaFed", CurTime() + minutes * 60)
	end
end

timer.Create("ixMafiaFed", 10, 0, function()
	local regen = ix.config.Get("mafiaFedRegen", 1)
	local now = CurTime()

	for _, client in ipairs(player.GetAll()) do
		local fedUntil = client:GetLocalVar("mafiaFed")

		if (fedUntil) then
			if (fedUntil < now) then
				client:SetLocalVar("mafiaFed", nil)
			elseif (regen > 0 and client:Alive() and client:Health() < client:GetMaxHealth()
				and !(ix.wounds and ix.wounds.IsDowned(client))) then
				client:SetHealth(math.min(client:Health() + regen, client:GetMaxHealth()))
			end
		end
	end
end)

-- A new body (or a different character) starts hungry.
function PLUGIN:PlayerDeath(client)
	client:SetLocalVar("mafiaFed", nil)
end
