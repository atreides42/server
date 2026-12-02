--[[
	SERVER ONLY. Marked bills: the "dirtymoney" item, holding its amount in item data.
	They're contraband, so police can seize them, and they can't be spent until washed at a front.
]]

-- Puts marked bills in the character's inventory, or on the ground at their feet if it's full.
function ix.crime.GiveDirtyMoney(client, amount)
	amount = math.floor(amount)

	if (amount <= 0) then
		return
	end

	local character = client:GetCharacter()
	local inventory = character and character:GetInventory()

	if (!inventory or !inventory:Add("dirtymoney", 1, {amount = amount})) then
		ix.item.Spawn("dirtymoney", client:GetPos() + Vector(0, 0, 16), nil, angle_zero, {amount = amount})
		client:Notify("No room for the money. It's on the ground at your feet.")
	end
end

-- Every stack of marked bills a character carries (bags included).
function ix.crime.GetDirtyStacks(character)
	local stacks = {}

	for _, item in pairs(character:GetInventory():GetItems()) do
		if (item.uniqueID == "dirtymoney") then
			stacks[#stacks + 1] = item
		end
	end

	return stacks
end

function ix.crime.CountDirtyMoney(character)
	local total = 0

	for _, item in ipairs(ix.crime.GetDirtyStacks(character)) do
		total = total + item:GetData("amount", 0)
	end

	return total
end

-- Takes up to `amount` from the character's stacks, smallest first. Returns what was taken.
function ix.crime.TakeDirtyMoney(character, amount)
	local stacks = ix.crime.GetDirtyStacks(character)
	local taken = 0

	table.sort(stacks, function(a, b)
		return a:GetData("amount", 0) < b:GetData("amount", 0)
	end)

	for _, item in ipairs(stacks) do
		if (taken >= amount) then
			break
		end

		local value = item:GetData("amount", 0)
		local need = amount - taken

		if (value <= need) then
			taken = taken + value
			item:Remove()
		else
			item:SetData("amount", value - need)
			taken = amount
		end
	end

	return taken
end
