--[[
	SHARED data, no logic. Everything here is a placeholder to tune in play (see the README).
	The server reads it to decide everything; the client only uses names for its windows.

	Ingredients: the item uniqueIDs suppliers sell, in order. Each one's price is ITEM.price in
	items/ingredients (times mafiaSupplierPricePercent).
	Recipes: what goes in, what comes out, the skill level it needs and which specialty it belongs to.
	  level      skill level needed (index into ix.food.levels, 0 = Novice)
	  cuisine    a specialty id, or nil for anyone. Specialty cooks cook their own cuisine better.
	  signature  only cooks of that specialty can make it at all
	  time       seconds at the stove
	  xp         experience for cooking it
	  yield      portions out (a skilled cook sometimes gets one more)
]]

ix.food = ix.food or {}

-- The order suppliers list them in.
ix.food.ingredients = {
	"flour",
	"canned_tomatoes",
	"cheese",
	"dry_pasta",
	"ground_beef",
	"cold_cuts",
	"pork_roll",
	"rolls",
	"eggs",
	"potatoes",
	"coffee_grounds"
}

-- Skill levels: {title, experience needed}. Level 0 is the first entry.
ix.food.levels = {
	{"Novice", 0},
	{"Line Cook", 40},
	{"Cook", 120},
	{"Chef", 300},
	{"Head Chef", 700}
}

-- A specialty can be picked from this level on (2 = Cook).
ix.food.specialtyLevel = 2

ix.food.specialties = {
	italian = {name = "Italian", description = "Pizza, red sauce, the Sunday table."},
	diner = {name = "Diner", description = "Short order: pork roll, burgers, breakfast all day."},
	deli = {name = "Deli", description = "Hoagies, subs and bagels behind the counter."}
}

ix.food.specialtyOrder = {"italian", "diner", "deli"}

ix.food.recipes = {
	-- Anyone
	{id = "coffee", name = "Pot of Coffee", output = "coffee_cup", yield = 3, level = 0, time = 5, xp = 2,
		ingredients = {coffee_grounds = 1}},

	-- Italian
	{id = "pizza", name = "Pizza Pie", output = "pizza", yield = 1, level = 0, time = 12, xp = 5, cuisine = "italian",
		ingredients = {flour = 1, canned_tomatoes = 1, cheese = 1}},
	{id = "spaghetti", name = "Spaghetti and Meatballs", output = "spaghetti", yield = 2, level = 1, time = 15, xp = 8, cuisine = "italian",
		ingredients = {dry_pasta = 1, canned_tomatoes = 1, ground_beef = 1}},
	{id = "ziti", name = "Baked Ziti", output = "baked_ziti", yield = 3, level = 2, time = 20, xp = 12, cuisine = "italian",
		ingredients = {dry_pasta = 1, canned_tomatoes = 1, cheese = 2}},
	{id = "gravy", name = "Sunday Gravy", output = "sunday_gravy", yield = 4, level = 3, time = 30, xp = 20, cuisine = "italian",
		signature = true, ingredients = {canned_tomatoes = 2, ground_beef = 1, cold_cuts = 1, dry_pasta = 1}},

	-- Diner
	{id = "porkroll", name = "Pork Roll, Egg and Cheese", output = "porkroll_sandwich", yield = 2, level = 0, time = 8, xp = 5, cuisine = "diner",
		ingredients = {pork_roll = 1, eggs = 1, cheese = 1, rolls = 1}},
	{id = "discofries", name = "Disco Fries", output = "disco_fries", yield = 2, level = 1, time = 10, xp = 7, cuisine = "diner",
		ingredients = {potatoes = 1, cheese = 1}},
	{id = "burger", name = "Cheeseburger Deluxe", output = "cheeseburger", yield = 2, level = 2, time = 14, xp = 12, cuisine = "diner",
		ingredients = {ground_beef = 1, rolls = 1, cheese = 1, potatoes = 1}},
	{id = "breakfast", name = "Breakfast Special", output = "breakfast_special", yield = 3, level = 3, time = 20, xp = 20, cuisine = "diner",
		signature = true, ingredients = {eggs = 2, pork_roll = 1, potatoes = 1, coffee_grounds = 1}},

	-- Deli
	{id = "hoagie", name = "Italian Hoagie", output = "hoagie", yield = 2, level = 0, time = 8, xp = 5, cuisine = "deli",
		ingredients = {cold_cuts = 1, rolls = 1, cheese = 1}},
	{id = "bagels", name = "Dozen Bagels", output = "bagel", yield = 4, level = 1, time = 15, xp = 8, cuisine = "deli",
		ingredients = {flour = 2, eggs = 1}},
	{id = "meatball", name = "Meatball Sub", output = "meatball_sub", yield = 2, level = 2, time = 14, xp = 12, cuisine = "deli",
		ingredients = {ground_beef = 1, rolls = 1, canned_tomatoes = 1, cheese = 1}},
	{id = "club", name = "Triple-Decker Club", output = "club_sandwich", yield = 3, level = 3, time = 20, xp = 20, cuisine = "deli",
		signature = true, ingredients = {cold_cuts = 2, rolls = 1, cheese = 1, eggs = 1}}
}

ix.food.recipeByID = {}

for _, recipe in ipairs(ix.food.recipes) do
	ix.food.recipeByID[recipe.id] = recipe
end

-- Meal quality grades: {name, lowest score, multiplier on health and stamina}.
ix.food.grades = {
	{"Poor", -math.huge, 0.6},
	{"Plain", 15, 1},
	{"Good", 40, 1.3},
	{"Excellent", 65, 1.6}
}

-- Level index (0-based) for an amount of experience.
function ix.food.LevelFor(xp)
	local level = 0

	for i, entry in ipairs(ix.food.levels) do
		if (xp >= entry[2]) then
			level = i - 1
		end
	end

	return level
end

function ix.food.LevelTitle(level)
	local entry = ix.food.levels[level + 1]
	return entry and entry[1] or "?"
end

function ix.food.GradeFor(score)
	local grade = 1

	for i, entry in ipairs(ix.food.grades) do
		if (score >= entry[2]) then
			grade = i
		end
	end

	return grade
end
