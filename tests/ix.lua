-- Helix mock + loader. Run after mock.lua.
local function exists(p) local f = io.open(p) if f then f:close() return true end end
local function listdir(p, pat)
	local out = {}
	local h = io.popen('ls -1 "' .. p .. '" 2>/dev/null')
	for l in h:lines() do if not pat or l:match(pat) then out[#out + 1] = l end end
	h:close()
	table.sort(out)
	return out
end
local function isdir(p) local h = io.popen('test -d "' .. p .. '" && echo y') local r = h:read("*l") h:close() return r == "y" end
LISTDIR, ISDIR = listdir, isdir

local DIRSTACK = {}
function RunFile(path)
	local chunk, err = loadfile(path)
	if not chunk then error("LOAD " .. path .. ": " .. err) end
	DIRSTACK[#DIRSTACK + 1] = path:match("^(.*)/[^/]*$")
	local ok, e = xpcall(chunk, debug.traceback)
	DIRSTACK[#DIRSTACK] = nil
	if not ok then error("RUN " .. path .. ": " .. e, 0) end
end

ix = {}
ix.util = {}
function ix.util.Include(file, realm)
	local name = file:match("([^/]+)$")
	realm = realm or (name:sub(1, 3) == "sv_" and "server") or (name:sub(1, 3) == "cl_" and "client") or "shared"
	if realm == "client" then return end
	local dir = DIRSTACK[#DIRSTACK]
	local path = dir .. "/" .. file
	if not exists(path) then path = ROOT .. "/" .. file end
	if not exists(path) then error("include missing: " .. file .. " from " .. dir) end
	RunFile(path)
end
function ix.util.StringMatches(a, b) return a:lower():find(b:lower(), 1, true) ~= nil end
function ix.util.FindPlayer(name) for _, p in ipairs(player.list) do if p:Name():lower():find(name:lower(), 1, true) then return p end end end
-- Helix's IncludeDir(dir, true) with a plugin path: every shared/server file in that folder.
function ix.util.IncludeDir(dir, bFromLua)
	if not isdir(dir) then return end
	for _, f in ipairs(listdir(dir, "%.lua$")) do
		if f:sub(1, 3) ~= "cl_" then RunFile(dir .. "/" .. f) end
	end
end

CONFIG = {}
ix.config = {stored = {}}
function ix.config.Add(key, default, desc, cb, data) ix.config.stored[key] = {default = default, data = data, cb = cb} end
function ix.config.Get(key, default)
	if CONFIG[key] ~= nil then return CONFIG[key] end
	local s = ix.config.stored[key]
	if s then return s.default end
	return default
end
function ix.config.Set(key, v) CONFIG[key] = v end
function ix.config.SetDefault(key, v) if ix.config.stored[key] then ix.config.stored[key].default = v else ix.config.stored[key] = {default = v} end end
ix.option = {Add = function() end, Get = function(k, d) return d end}
ix.lang = {AddTable = function() end}
CHATS = {}
ix.chat = {Register = function(k, d) CHATS[k] = d end}
function L(k) return k end

LOGS = {}
ix.log = {types = {}}
function ix.log.AddType(name, fn) ix.log.types[name] = fn end
function ix.log.Add(client, kind, ...)
	local fn = ix.log.types[kind]
	if not fn then error("log type missing: " .. tostring(kind)) end
	LOGS[#LOGS + 1] = fn(client, ...)
end
function ix.log.AddRaw(t) LOGS[#LOGS + 1] = t end
function LastLog() return LOGS[#LOGS] end

ix.type = {string = 1, text = 2, number = 4, player = 8, steamid = 16, character = 32, bool = 64, optional = 128}
COMMANDS = {}
ix.command = {list = COMMANDS}
function ix.command.Add(name, data) data.name = name COMMANDS[name:lower()] = data end
-- Runs a command as Helix would after parsing: returns what OnRun returned and notifies it.
function Cmd(client, name, ...)
	local data = assert(COMMANDS[name:lower()], "no command " .. name)
	if data.adminOnly and not client:IsAdmin() then return "@noPerm" end
	if data.superAdminOnly and not client:IsSuperAdmin() then return "@noPerm" end
	if data.OnCheckAccess and not data:OnCheckAccess(client) then return "@noPerm" end
	local r = data.OnRun(data, client, ...)
	if type(r) == "string" then
		if r:sub(1, 1) == "@" then client:NotifyLocalized(r:sub(2)) else client:Notify(r) end
	end
	return r
end

-- The C menu as the client sees it: what pressing C now would list for client.
function Menu(client)
	SimNet("ixMafiaInteractOpen", client, {})
	client.ixMafiaNextInteract = nil
	local sent = assert(LastNet("ixMafiaInteractMenu"), "no menu sent")
	return sent.data[2], sent.data[1]
end
function Listed(client, id)
	for _, line in ipairs(Menu(client).lines) do if line.id == id then return line end end
end
-- Opens the menu and picks a line, as the client would, through the real net messages.
-- Field values are given in order. Returns what the line answered, or "NOTLISTED".
function Act(client, id, ...)
	if not Listed(client, id) then return "NOTLISTED" end
	local n, raw = select("#", ...), {}
	for i = 1, n do local v = select(i, ...) raw[i] = v == nil and "" or tostring(v) end
	local values = {id, n}
	for i = 1, n do values[#values + 1] = raw[i] end
	client.ixMafiaNextInteractRun = nil
	local run, result = ix.interact.Run
	ix.interact.Run = function(...) result = run(...) return result end
	SimNet("ixMafiaInteractRun", client, values)
	ix.interact.Run = run
	return result
end
-- Answers the accept / decline card in front of client.
function Answer(client, bAccept)
	local prompt = ix.interact.prompts[client]
	if not prompt then return "NOPROMPT" end
	local reply, result = ix.interact.Reply
	ix.interact.Reply = function(to, message) if to == client and result == nil then result = message end return reply(to, message) end
	SimNet("ixMafiaPromptAnswer", client, {prompt.id, bAccept})
	ix.interact.Reply = reply
	return result
end

ix.currency = {}
function ix.currency.Set(sym) ix.currency.symbol = sym end
function ix.currency.Get(n) return "$" .. tostring(n) end
function ix.currency.Spawn() end
ix.area = {stored = {}, AddType = function() end, AddProperty = function() end}
ix.attributes = {list = {}}
ix.gui = {}
STORAGE = {}
ix.storage = {Open = function(client, inv, info) STORAGE[client] = {inv = inv, info = info} end, InUse = function() end, RemoveContext = function() end}
DATA = {}
ix.data = {Get = function(k, d) local v = DATA["_" .. k] if v == nil then return d end return v end, Set = function(k, v) DATA["_" .. k] = v end}
ix.inventory = {Register = function() end}
local invID = 1000
function ix.inventory.New(owner, kind, cb)
	invID = invID + 1
	local inv = NewInventory(nil)
	inv.id, inv.vars = invID, {}
	ix.item.inventories[invID] = inv
	if cb then cb(inv) end
end
function ix.inventory.Restore(id, w, h, cb) if ix.item.inventories[id] and cb then cb(ix.item.inventories[id]) end end
ix.characters = {}
-- Records queries instead of running them: QUERIES[n] = {kind, table, sets, wheres}.
QUERIES = {}
local QUERY = {}
QUERY.__index = QUERY
function QUERY:Update(k, v) self.sets[k] = v end
function QUERY:Where(k, v) self.wheres[k] = v end
function QUERY:Select() end
function QUERY:Limit() end
function QUERY:Callback(fn) self.cb = fn end
function QUERY:Execute() QUERIES[#QUERIES + 1] = self if self.cb then self.cb({}) end end
mysql = {}
function mysql:Update(t) return setmetatable({kind = "update", table = t, sets = {}, wheres = {}}, QUERY) end
function mysql:Select(t) return setmetatable({kind = "select", table = t, sets = {}, wheres = {}}, QUERY) end

-- factions
ix.faction = {indices = {}, teams = {}}
function ix.faction.HasWhitelist(client, index) return client.__whitelist == nil or client.__whitelist[index] == true end
function ix.faction.LoadFromDir(dir)
	for _, f in ipairs(listdir(dir, "%.lua$")) do
		local id = f:gsub("^sh_", ""):gsub("%.lua$", "")
		local index = #ix.faction.indices + 1
		FACTION = {index = index, uniqueID = id, isDefault = true}
		RunFile(dir .. "/" .. f)
		ix.faction.indices[index] = FACTION
		ix.faction.teams[id] = FACTION
		FACTION = nil
	end
end

-- items
ix.item = {list = {}, base = {}, instances = {}, inventories = {}}
local ITEMMETA = {}
ITEMMETA.__index = function(self, k) local def = ix.item.list[rawget(self, "uniqueID")] if def and def[k] ~= nil then return def[k] end return ITEMMETA[k] end
function ITEMMETA:GetData(k, d) local v = self.data[k] if v == nil then return d end return v end
function ITEMMETA:SetData(k, v) self.data[k] = v end
function ITEMMETA:GetName() return self.name end
function ITEMMETA:GetID() return self.id end
function ITEMMETA:GetOwner() return self.invOwner and self.invOwner.player end
function ITEMMETA:Remove()
	if self.inv and self.inv.items[self.id] then hook.Run("InventoryItemRemoved", self.inv, self) end
	ix.item.instances[self.id] = nil
	if self.inv then self.inv.items[self.id] = nil end
	return true
end
function ITEMMETA:GetDescription() return self.description end
local function LoadItem(path, base)
	local uid = path:match("([^/]+)%.lua$"):gsub("^sh_", "")
	ITEM = {uniqueID = uid, functions = {}, hooks = {}, postHooks = {}}
	if base and ix.item.base[base] then for k, v in pairs(ix.item.base[base]) do if k ~= "uniqueID" then ITEM[k] = v end end ITEM.functions = table.Copy(ix.item.base[base].functions or {}) ITEM.base = base end
	function ITEM:Hook(name, fn) self.hooks[name] = fn end
	function ITEM:PostHook(name, fn) self.postHooks[name] = fn end
	RunFile(path)
	local item = ITEM
	ITEM = nil
	return uid, item
end
function ix.item.LoadFromDir(dir)
	if isdir(dir .. "/base") then
		for _, f in ipairs(listdir(dir .. "/base", "%.lua$")) do
			local uid, item = LoadItem(dir .. "/base/" .. f)
			ix.item.base["base_" .. uid:gsub("^base_", "")] = item
			ix.item.base[uid] = item
		end
	end
	for _, f in ipairs(listdir(dir)) do
		if f:match("%.lua$") then
			local uid, item = LoadItem(dir .. "/" .. f) ix.item.list[uid] = item
		elseif f ~= "base" and isdir(dir .. "/" .. f) then
			for _, g in ipairs(listdir(dir .. "/" .. f, "%.lua$")) do
				local uid, item = LoadItem(dir .. "/" .. f .. "/" .. g, "base_" .. f)
				ix.item.list[uid] = item
			end
		end
	end
end
-- ix.item.Register(uniqueID, baseID, isBaseItem, path, luaGenerated), the luaGenerated way.
function ix.item.Register(uid, base, isBase, path, luaGenerated)
	local item = {uniqueID = uid, functions = {}, hooks = {}, postHooks = {}}
	if base and ix.item.base[base] then
		for k, v in pairs(ix.item.base[base]) do if k ~= "uniqueID" then item[k] = v end end
		item.functions = table.Copy(ix.item.base[base].functions or {})
		item.hooks = table.Copy(ix.item.base[base].hooks or {})
		item.base = base
	end
	;(isBase and ix.item.base or ix.item.list)[uid] = item
	return item
end
local itemID = 0
function ix.item.Spawn(uid, pos, cb, ang, data)
	itemID = itemID + 1
	local inst = setmetatable({uniqueID = uid, id = itemID, data = data or {}}, ITEMMETA)
	ix.item.instances[itemID] = inst
	if cb then cb(inst, NewEntity and nil) end
	return inst
end

-- inventories
local INV = {}
INV.__index = INV
function NewInventory(owner) return setmetatable({items = {}, owner = owner, slots = 20}, INV) end
function INV:GetItems() return self.items end
function INV:GetID() return self.id end
function INV:Add(uid, qty, data)
	assert(ix.item.list[uid], "no item " .. uid)
	qty = qty or 1
	local count = table.Count(self.items)
	if count + qty > self.slots then return false, "noFit" end
	local last
	for _ = 1, qty do
		itemID = itemID + 1
		local inst = setmetatable({uniqueID = uid, id = itemID, data = table.Copy(data or {}), inv = self, invOwner = self.owner, invID = self.id}, ITEMMETA)
		ix.item.instances[itemID] = inst
		self.items[itemID] = inst
		last = inst
	end
	return last
end
function INV:HasItem(uid) for _, it in pairs(self.items) do if it.uniqueID == uid then return it end end return false end
function INV:GetItemsByUniqueID(uid) local t = {} for _, it in pairs(self.items) do if it.uniqueID == uid then t[#t + 1] = it end end return t end
function INV:Remove(id) local it = self.items[id] if it then it:Remove() end end
function INV:GetItemCount(uid) return #self:GetItemsByUniqueID(uid) end
function INV:GetOwner() return self.owner and self.owner.player end

-- characters
ix.char = {vars = {}, loaded = {}}
CHARMETA = {}
CHARMETA.__index = CHARMETA
function ix.char.RegisterVar(name, data)
	data.index = data.index or table.Count(ix.char.vars)
	ix.char.vars[name] = data
	local up = name:sub(1, 1):upper() .. name:sub(2)
	if not data.bNoNetworking or true then
		if CHARMETA["Get" .. up] then return end
		CHARMETA["Get" .. up] = function(self, d) local v = self.vars[name] if v == nil then v = data.default if type(v) == "table" then v = table.Copy(v) self.vars[name] = v end end if v == nil then return d end return v end
		CHARMETA["Set" .. up] = function(self, v) local old = self.vars[name] self.vars[name] = v hook.Run("CharacterVarChanged", self, name, old, v) end
	end
end
function CHARMETA:GetID() return self.id end
function CHARMETA:GetName() return self.vars.name end
function CHARMETA:GetPlayer() return self.player end
-- Tests store the index; Helix stores the unique ID (code that writes vars directly does).
function CHARMETA:GetFaction() local v = self.vars.faction if type(v) == "string" then local f = ix.faction.teams[v] return f and f.index or 0 end return v end
function CHARMETA:SetFaction(v) local old = self.vars.faction self.vars.faction = v if self.player then self.player.__team = v end hook.Run("CharacterVarChanged", self, "faction", old, v) end
function CHARMETA:GetMoney() return self.vars.money or 0 end
function CHARMETA:SetMoney(v) self.vars.money = v end
function CHARMETA:GiveMoney(v) assert(type(v) == "number" and v == v, "GiveMoney bad amount " .. tostring(v)) assert(v >= 0, "GiveMoney negative " .. v) self.vars.money = self:GetMoney() + v return true end
function CHARMETA:TakeMoney(v) assert(type(v) == "number" and v >= 0, "TakeMoney bad " .. tostring(v)) self.vars.money = self:GetMoney() - v return true end
function CHARMETA:HasMoney(v) return self:GetMoney() >= v end
function CHARMETA:GetData(k, d) local v = self.vars.data[k] if v == nil then return d end return v end
function CHARMETA:SetData(k, v) self.vars.data[k] = v end
function CHARMETA:GetInventory() return self.inv end
function CHARMETA:GetAttribute(k, d) return (self.vars.attributes or {})[k] or d or 0 end
function CHARMETA:GetGender() return "male" end
function CHARMETA:Save() hook.Run("CharacterPreSave", self) end
function CHARMETA:GetModel() return self.vars.model or "m" end
function CHARMETA:SetModel(v) self.vars.model = v if self.player then self.player:SetModel(v) end end
local charID = 0
function MakeCharacter(name, faction, client)
	charID = charID + 1
	local c = setmetatable({id = charID, player = client, vars = {name = name, faction = faction, money = 0, data = {}}}, CHARMETA)
	c.inv = NewInventory(c)
	c.inv.id = 500000 + charID
	ix.item.inventories[c.inv.id] = c.inv
	ix.char.loaded[charID] = c
	if client then client.__team = faction end
	return c
end

-- plugins
ix.plugin = {list = {}}
function ix.plugin.Get(id) return ix.plugin.list[id] end
PLUGINMETA = {}
PLUGINMETA.__index = PLUGINMETA
function PLUGINMETA:SetData(v) DATA[self.uniqueID] = v end
function PLUGINMETA:GetData(d) local v = DATA[self.uniqueID] if v == nil then return d end return v end

local function LoadEntities(dir)
	if not isdir(dir) then return end
	for _, f in ipairs(listdir(dir)) do
		local class, path = f:gsub("%.lua$", ""), dir .. "/" .. f
		ENT = {}
		if isdir(path) then
			if exists(path .. "/shared.lua") then RunFile(path .. "/shared.lua") end
			if exists(path .. "/init.lua") then RunFile(path .. "/init.lua") end
		else
			RunFile(path)
		end
		ENT_CLASSES[class] = ENT
		ENT = nil
	end
end

function LoadPlugin(dir, id)
	PLUGIN = setmetatable({uniqueID = id, folder = dir}, PLUGINMETA)
	ix.plugin.list[id] = PLUGIN
	PLUGINS_ORDER[#PLUGINS_ORDER + 1] = PLUGIN
	-- Same order as Helix: items and entities first, then sh_plugin.lua.
	if isdir(dir .. "/items") then ix.item.LoadFromDir(dir .. "/items") end
	LoadEntities(dir .. "/entities/entities")
	local main = dir .. "/sh_plugin.lua"
	if exists(main) then RunFile(main) end
	PLUGIN = nil
end

function LoadAll()
	Schema = {folder = ROOT}
	RunFile(ROOT .. "/schema/sh_schema.lua")
	ix.faction.LoadFromDir(ROOT .. "/schema/factions")
	-- A second family for rivalry tests, made from the placeholder template like a real one would be.
	local family = FACTION_FAMILY
	local index = #ix.faction.indices + 1
	FACTION = {index = index, uniqueID = "rivals", isDefault = true}
	RunFile(ROOT .. "/schema/factions/sh_family.lua")
	FACTION.name = "Rivals"
	ix.faction.indices[index] = FACTION
	ix.faction.teams.rivals = FACTION
	FACTION, FACTION_FAMILY = nil, family
	ix.item.LoadFromDir(ROOT .. "/schema/items")
	for _, id in ipairs(listdir(ROOT .. "/plugins")) do
		if isdir(ROOT .. "/plugins/" .. id) then LoadPlugin(ROOT .. "/plugins/" .. id, id) end
	end
	hook.Run("InitializedPlugins")
	hook.Run("InitPostEntity")
	hook.Run("LoadData")
end

-- Spawns a player with a loaded character, through Helix's hook order.
function Join(name, factionID, opts)
	local p, c = MakePlayer(name, factionID, opts)
	hook.Run("PlayerInitialSpawn", p)
	hook.Run("PrePlayerLoadedCharacter", p, c)
	p:Spawn()
	hook.Run("PlayerLoadedCharacter", p, c)
	return p, c
end
for _, v in ipairs({"name", "description", "model", "class", "faction", "money", "data", "var", "attributes", "inventory", "steamID", "createTime", "lastJoinTime", "schema"}) do
	ix.char.vars[v] = {field = v, default = nil, index = #ix.char.vars}
end
