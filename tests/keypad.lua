-- Door codes (plugins/mafiadoors/sv_keypad.lua): admins allow a door a code, heads set it, the
-- door locks itself, outsiders type it, members and anyone inside walk through, sales wipe it.
local F = {}
for i, f in ipairs(ix.faction.indices) do F[f.uniqueID] = i end
local function P(name) for _, p in ipairs(player.list) do if p:Name() == name then return p, p:GetCharacter() end end end
local admin = P("Admin")
local don, donC = P("Don")
local goon, goonC = P("Goon")
local civ, civC = P("Civ")
local function reset() for _, p in ipairs(player.list) do p.__notes = {} p.ixMafiaNextKeypadUse = nil if ix.interact.IsAsking(p) then ix.interact.Cancel(p) end end Advance(2) end

getmetatable(Vector()).Dot = function(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end

-- A closed door at x = 5000 whose face looks down the x axis: x < 5000 is outside here.
local function Door(mapID, pos)
	local door = NewEntityPublic("prop_door_rotating")
	door.__door, door.__mapID, door.__pos = true, mapID, pos
	door.__ivars = {m_bLocked = false}
	door.GetForward = function() return Vector(1, 0, 0) end
	door.GetRight = function() return Vector(0, -1, 0) end
	door.OBBMins = function() return Vector(-1, -24, 0) end
	door.OBBMaxs = function() return Vector(1, 24, 90) end
	door.Fire = function(self, input, param, delay, activator)
		self.__inputs = self.__inputs or {}
		self.__inputs[#self.__inputs + 1] = input
		if input == "lock" then self.__ivars.m_bLocked = true
		elseif input == "unlock" then self.__ivars.m_bLocked = false
		elseif input == "use" then self.__usedBy = activator end
	end
	return door
end
local function Locked(door) return door.__ivars.m_bLocked == true end
local function Use(client, door) client.ixMafiaNextKeypadUse = nil door.__usedBy = nil return hook.Run("PlayerUse", client, door) end
local OUT, IN = Vector(4950, 0, 0), Vector(5050, 0, 0)

local club, back, plain, place
local positions = {}

T("keypad: admin lets a door take a code, the head sets it, the door locks", function()
	reset()
	for _, p in ipairs({admin, don, goon, civ}) do positions[p] = p.__pos end
	club, back, plain = Door(951, Vector(5000, 0, 0)), Door(952, Vector(5000, 60, 0)), Door(953, Vector(5000, 120, 0))
	place = ix.mafiaDoors.Set(nil, "Social Club", "family", {[951] = true, [952] = true, [953] = true})
	donC:SetData("mafiaHead", true)
	don.__pos, goon.__pos, civ.__pos, admin.__pos = OUT, OUT, OUT, OUT

	-- Nothing to set until an admin allows it.
	Look(club) eq(Act(don, "doorCodeSet", "1234"), "NOTLISTED")
	eq(Cmd(civ, "DoorKeypad"), "@noPerm")
	Look(nil) eq(Cmd(admin, "DoorKeypad"), "Look at a door.")
	Look(club) ok(Cmd(admin, "DoorKeypad"):find("Heads of The Family set it"), Notes(admin))
	Look(back) Cmd(admin, "DoorKeypad")
	ok(ix.mafiaDoors.KeypadAllowed(club) and not ix.mafiaDoors.KeypadAllowed(plain), "flags")

	-- Only the owning faction's head.
	Look(club)
	eq(Act(goon, "doorCodeSet", "1234"), "NOTLISTED")
	eq(Act(civ, "doorCodeSet", "1234"), "NOTLISTED")
	Look(plain) eq(Act(don, "doorCodeSet", "1234"), "NOTLISTED")
	Look(club)
	eq(Listed(don, "doorCodeSet").label, "Put a code on this door")
	ok(Act(don, "doorCodeSet", "12"):find("3 to 8 digits"))
	ok(Act(don, "doorCodeSet", "12a4"):find("3 to 8 digits"))
	ok(not Locked(club), "no code yet")
	ok(Act(don, "doorCodeSet", "0451"):find("The code is 0451"))
	ok(Locked(club), "locks itself") ok(not Locked(plain), "other doors untouched")
	eq(Listed(don, "doorCodeSet").label, "Change the door code")
	Look(back) Act(don, "doorCodeSet", "777")

	-- Members read the codes; others don't get the line.
	Look(nil)
	local list = Act(don, "propertyList")
	ok(list:find("Door code 0451, 777", 1, true) or list:find("Door code 777, 0451", 1, true), list)
	eq(Act(goon, "propertyList"), "NOTLISTED")

	-- Saved with the properties: a restart keeps the codes.
	local plugin = ix.plugin.list.mafiadoors
	plugin:LoadData() RunSimple()
	place = ix.mafiaDoors.Get(place.id)
	eq(ix.mafiaDoors.KeypadCode(club), "0451") eq(ix.mafiaDoors.KeypadCode(back), "777")
	ok(ix.mafiaDoors.KeypadAllowed(club) and not ix.mafiaDoors.KeypadAllowed(plain), "flags kept")
end)

T("keypad: outsiders type the code, members and the inside walk through, it relocks", function()
	reset()
	-- A stranger outside: locked, pointed at the keypad.
	eq(Use(goon, club), false) ok(Has(goon, "There's a keypad"), Notes(goon)) eq(club.__usedBy, nil)

	-- Wrong codes, then the keypad stops answering for a while.
	Look(club)
	eq(Act(goon, "doorCodeEnter", "1111"), "Wrong code.")
	eq(Act(goon, "doorCodeEnter", "2222"), "Wrong code.")
	eq(Act(goon, "doorCodeEnter", "3333"), "Wrong code. The keypad stops answering.")
	eq(Act(goon, "doorCodeEnter", "0451"), "The keypad won't take anything right now.")
	ok(Locked(club), "still locked")
	Advance(31)

	-- The right code opens it for them, and it locks again by itself.
	Act(goon, "doorCodeEnter", "0451")
	ok(not Locked(club), "open") eq(club.__usedBy, goon, "swung open for them")
	eq(Listed(goon, "doorCodeEnter"), nil, "no keypad line while it's open")
	Advance(7) RunSimple()
	for name in pairs(TIMERS) do if name:find("ixMafiaKeypad") then RunTimer(name) TIMERS[name] = nil end end
	ok(Locked(club), "relocked")

	-- Members walk in without the code.
	eq(Use(don, club), false) eq(club.__usedBy, don) ok(not Locked(club), "member opens it")
	for name in pairs(TIMERS) do if name:find("ixMafiaKeypad") then RunTimer(name) TIMERS[name] = nil end end
	ok(Locked(club), "relocked")

	-- Inside, anyone gets out.
	civ.__pos = IN
	eq(Use(civ, club), false) eq(club.__usedBy, civ) ok(not Locked(club), "opens from inside")
	civ.__pos = OUT
	for name in pairs(TIMERS) do if name:find("ixMafiaKeypad") then RunTimer(name) TIMERS[name] = nil end end

	-- Shared factions count as members.
	ix.mafiaDoors.SetShared(place, ix.faction.teams.rivals, true)
	eq(Use(goon, club), false) eq(club.__usedBy, goon)
	ix.mafiaDoors.SetShared(place, ix.faction.teams.rivals, false)
	for name in pairs(TIMERS) do if name:find("ixMafiaKeypad") then RunTimer(name) TIMERS[name] = nil end end

	-- Opened some other way (a lockpick): it still locks itself again.
	club:Fire("unlock")
	eq(Use(civ, club), nil, "an open door just opens")
	ok(TIMERS["ixMafiaKeypad" .. club:EntIndex()], "relock queued")
	RunTimer("ixMafiaKeypad" .. club:EntIndex()) ok(Locked(club))

	-- Doors without a code are left alone.
	eq(Use(civ, plain), nil)
end)

T("keypad: taking the code off, selling the place, and taking the keypad away", function()
	reset()
	Look(back)
	ok(Act(don, "doorCodeClear"):find("It's unlocked"))
	ok(not Locked(back)) eq(ix.mafiaDoors.KeypadCode(back), nil)
	eq(Act(don, "doorCodeClear"), "NOTLISTED")

	-- A sale wipes the old owner's codes and unlocks.
	ok(Locked(club))
	ix.mafiaDoors.SetFaction(place, ix.faction.teams.rivals)
	eq(ix.mafiaDoors.KeypadCode(club), nil) ok(not Locked(club), "unlocked for the new owner")
	ok(ix.mafiaDoors.KeypadAllowed(club), "the door can still take a code")
	Look(club) eq(Act(don, "doorCodeSet", "1234"), "NOTLISTED")
	goonC:SetData("mafiaHead", true)
	ok(Act(goon, "doorCodeSet", "9999"):find("9999")) ok(Locked(club))

	-- An admin takes the keypad away: code gone, unlocked.
	ok(Cmd(admin, "DoorKeypad"):find("its code is gone"))
	ok(not Locked(club)) ok(not ix.mafiaDoors.KeypadAllowed(club))
	eq(Act(goon, "doorCodeSet", "1234"), "NOTLISTED")

	goonC:SetData("mafiaHead", nil) donC:SetData("mafiaHead", nil)
	ix.mafiaDoors.Remove(place)
	for p, pos in pairs(positions) do p.__pos = pos end
end)
