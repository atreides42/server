-- A small, server-side mock of GMod + Helix, enough to load the MafiaRP schema and run flows.
-- Not a faithful engine: it exists to catch nil errors, wrong names and broken logic.
-- Run through tests/run.sh.

ROOT = arg and arg[1] or "mirror"
SERVER, CLIENT = true, false
NOW, OSNOW = 1000, 1700000000
function CurTime() return NOW end
local realTime = os.time
os.time = function(t) if t then return realTime(t) end return OSNOW end
function RealTime() return NOW end
function SysTime() return NOW end

LOG = {}
local function log(...) LOG[#LOG + 1] = table.concat({...}, " ") end

-- basic GMod helpers
function IsValid(v) return v ~= nil and v ~= NULL and (type(v) ~= "table" or (v.IsValid == nil or v:IsValid())) end
function isstring(v) return type(v) == "string" end
function isnumber(v) return type(v) == "number" end
function istable(v) return type(v) == "table" end
function isfunction(v) return type(v) == "function" end
function isentity(v) return type(v) == "table" and v.__entity == true end
function tobool(v) return v and v ~= 0 and v ~= "0" and v ~= "false" end
NULL = setmetatable({}, {__index = function() return function() end end})
function ErrorNoHalt(...) log("ERRORNOHALT", ...) end
function MsgN() end
function print_r() end
function AddCSLuaFile() end
function include() end
function DeriveGamemode() end
function SetNetVar(k, v) GLOBALNET = GLOBALNET or {}; GLOBALNET[k] = v end
function GetNetVar(k, d) local v = GLOBALNET and GLOBALNET[k]; if v == nil then return d end return v end
function Format(f, ...) return string.format(f, ...) end
vector_origin = nil -- set after Vector
angle_zero = nil
color_white, color_black = {r=255,g=255,b=255,a=255}, {r=0,g=0,b=0,a=255}
for _, n in ipairs({"IN_JUMP","IN_SPEED","IN_DUCK","IN_WALK","IN_USE","IN_RELOAD"}) do _G[n] = 2 ^ (#n) end
IN_JUMP, IN_SPEED, IN_DUCK, IN_WALK = 2, 131072, 4, 262144
DMG_DIRECT, DMG_CRUSH, DMG_FALL = 268435456, 1, 32
SOLID_VPHYSICS, SOLID_BBOX, SIMPLE_USE, MOVETYPE_NONE, MOVETYPE_NOCLIP, MOVETYPE_WALK = 6, 2, 3, 0, 8, 2
RENDERGROUP_BOTH = 9
RENDERGROUP_OPAQUE = 7
EF_BONEMERGE, EF_BONEMERGE_FASTCULL, EF_PARENT_ANIMATES, EF_NODRAW = 1, 128, 512, 32
SOLID_NONE, COLLISION_GROUP_WEAPON = 0, 11
TEXT_ALIGN_CENTER, TEXT_ALIGN_LEFT, TEXT_ALIGN_RIGHT = 1, 0, 2

bit = require("bit")

-- string extensions
function string.Trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function string.utf8upper(s) return s:upper() end
function string.StartWith(s, p) return s:sub(1, #p) == p end
string.Explode = function(sep, s) local t = {} for p in (s .. sep):gmatch("(.-)" .. sep) do t[#t+1] = p end return t end

-- table extensions
function table.Count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
function table.Copy(t) local c = {} for k, v in pairs(t) do c[k] = type(v) == "table" and table.Copy(v) or v end return c end
function table.SortByMember(t, member, asc)
	table.sort(t, function(a, b) if asc then return a[member] < b[member] end return a[member] > b[member] end)
end
function table.HasValue(t, v) for _, x in pairs(t) do if x == v then return true end end end
function table.GetKeys(t) local k = {} for key in pairs(t) do k[#k+1] = key end return k end
function table.IsEmpty(t) return next(t) == nil end
function table.RemoveByValue(t, v) for i, x in ipairs(t) do if x == v then table.remove(t, i) return i end end return false end
function SortedPairs(t, desc)
	local keys = table.GetKeys(t)
	table.sort(keys, function(a, b) a, b = tostring(a), tostring(b) if desc then return a > b end return a < b end)
	local i = 0
	return function() i = i + 1 local k = keys[i] if k ~= nil then return k, t[k] end end
end
function SortedPairsByMemberValue(t, member, desc)
	local keys = table.GetKeys(t)
	table.sort(keys, function(a, b) if desc then return t[a][member] > t[b][member] end return t[a][member] < t[b][member] end)
	local i = 0
	return function() i = i + 1 local k = keys[i] if k ~= nil then return k, t[k] end end
end

-- math
function math.Clamp(v, a, b) return math.min(math.max(v, a), b) end
function math.Round(v, d) local m = 10 ^ (d or 0) return math.floor(v * m + 0.5) / m end
math.randomseed(1)

-- Vector / Angle
local VEC = {}
VEC.__index = VEC
function Vector(x, y, z) return setmetatable({x = x or 0, y = y or 0, z = z or 0, __vector = true}, VEC) end
VEC.__add = function(a, b) return Vector(a.x + b.x, a.y + b.y, a.z + b.z) end
VEC.__sub = function(a, b) return Vector(a.x - b.x, a.y - b.y, a.z - b.z) end
VEC.__mul = function(a, b) if type(a) == "number" then a, b = b, a end return Vector(a.x * b, a.y * b, a.z * b) end
VEC.__eq = function(a, b) return a.x == b.x and a.y == b.y and a.z == b.z end
VEC.__tostring = function(a) return string.format("[%g %g %g]", a.x, a.y, a.z) end
function VEC:DistToSqr(o) local dx, dy, dz = self.x - o.x, self.y - o.y, self.z - o.z return dx*dx + dy*dy + dz*dz end
function VEC:Distance(o) return math.sqrt(self:DistToSqr(o)) end
function VEC:Length() return math.sqrt(self.x^2 + self.y^2 + self.z^2) end
function VEC:Length2D() return math.sqrt(self.x^2 + self.y^2) end
function VEC:Normalize() local l = self:Length() if l > 0 then self.x, self.y, self.z = self.x/l, self.y/l, self.z/l end end
function VEC:GetNormalized() local v = Vector(self.x, self.y, self.z) v:Normalize() return v end
function VEC:WithinAABox(a, b)
	return self.x >= math.min(a.x, b.x) and self.x <= math.max(a.x, b.x) and self.y >= math.min(a.y, b.y)
		and self.y <= math.max(a.y, b.y) and self.z >= math.min(a.z, b.z) and self.z <= math.max(a.z, b.z)
end
function VEC:Angle() return Angle(0, 0, 0) end
function isvector(v) return type(v) == "table" and v.__vector == true end
vector_origin = Vector(0, 0, 0)
function Angle(p, y, r) return {p = p or 0, y = y or 0, r = r or 0} end
angle_zero = Angle()
function Color(r, g, b, a) return {r = r, g = g, b = b, a = a or 255} end

-- timers
TIMERS, SIMPLE = {}, {}
timer = {}
function timer.Create(name, delay, reps, fn) TIMERS[name] = {delay = delay, reps = reps, fn = fn, left = reps} end
function timer.Simple(delay, fn) SIMPLE[#SIMPLE + 1] = {at = NOW + delay, fn = fn} end
function timer.Remove(name) TIMERS[name] = nil end
function timer.Exists(name) return TIMERS[name] ~= nil end
function timer.Adjust(name, delay) if TIMERS[name] then TIMERS[name].delay = delay end end
function timer.RepsLeft(name) return TIMERS[name] and TIMERS[name].left or 0 end
function RunTimer(name) assert(TIMERS[name], "no timer " .. name).fn() end
function RunSimple()
	local due = {}
	for i = #SIMPLE, 1, -1 do if SIMPLE[i].at <= NOW then due[#due+1] = table.remove(SIMPLE, i) end end
	for i = #due, 1, -1 do due[i].fn() end
end
function Advance(seconds) NOW = NOW + seconds OSNOW = OSNOW + seconds RunSimple() end

-- net (records what was sent)
NETLOG = {}
net = {}
local current
function net.Start(name) current = {name = name, data = {}} end
for _, n in ipairs({"WriteString","WriteUInt","WriteBool","WriteEntity","WriteFloat","WriteVector","WriteData","WriteTable","WriteType","WriteInt"}) do
	net[n] = function(v) current.data[#current.data + 1] = v end
end
function net.Send(to) current.to = to NETLOG[#NETLOG + 1] = current end
function net.Broadcast() current.to = "all" NETLOG[#NETLOG + 1] = current end
NETRECV = {}
function net.Receive(name, fn) NETRECV[name] = fn end
local reading
function SimNet(name, client, values)
	local i = 0
	reading = values
	local function nxt() i = i + 1 return reading[i] end
	for _, n in ipairs({"ReadString","ReadUInt","ReadBool","ReadEntity","ReadFloat","ReadVector","ReadInt"}) do net[n] = nxt end
	assert(NETRECV[name], "no receiver " .. name)(0, client)
end
function LastNet(name) for i = #NETLOG, 1, -1 do if NETLOG[i].name == name then return NETLOG[i] end end end

util = {}
function util.AddNetworkString() end
function util.TableToJSON(t) return t end
function util.JSONToTable(t) return t end
function util.Compress(s) return "x" end
function util.Effect() end
TRACE = {}
function util.TraceLine(data) return {Entity = TRACE.entity, Hit = TRACE.hit ~= false, HitPos = TRACE.pos or Vector(), HitNormal = Vector(0,0,1), HitSky = false} end
function EffectData() return setmetatable({}, {__index = function() return function() end end}) end
function DamageInfo()
	local d = {damage = 0}
	function d:SetDamage(v) self.damage = v end
	function d:GetDamage() return self.damage end
	function d:SetDamageType(v) self.type = v end
	function d:IsDamageType(t) return self.type == t end
	function d:SetAttacker(v) self.attacker = v end
	function d:GetAttacker() return self.attacker end
	function d:SetInflictor(v) self.inflictor = v end
	function d:GetInflictor() return self.inflictor end
	return d
end

-- hooks: plugins in load order, then Schema, then hook.Add
hook = {added = {}}
PLUGINS_ORDER = {}
function hook.Add(name, id, fn) hook.added[name] = hook.added[name] or {} hook.added[name][id] = fn end
function hook.Remove(name, id) if hook.added[name] then hook.added[name][id] = nil end end
function hook.Run(name, ...)
	for _, plugin in ipairs(PLUGINS_ORDER) do
		local fn = rawget(plugin, name)
		if fn then local a, b, c, d = fn(plugin, ...) if a ~= nil then return a, b, c, d end end
	end
	if Schema and rawget(Schema, name) then local a, b, c = Schema[name](Schema, ...) if a ~= nil then return a, b, c end end
	for _, fn in pairs(hook.added[name] or {}) do local a, b, c = fn(...) if a ~= nil then return a, b, c end end
	if GM_HOOKS[name] then return GM_HOOKS[name](...) end
end
GM_HOOKS = {}

player = {list = {}}
function player.Iterator() local i = 0 return function() i = i + 1 local p = player.list[i] if p then return i, p end end end
function player.GetAll() return player.list end

-- entities
ENTS = {}
ENT_CLASSES = {}
local ENTMETA = {}
ENTMETA.__index = function(self, k)
	local class = rawget(self, "__class")
	local def = class and ENT_CLASSES[class]
	while def do -- ENT.Base inheritance, as scripted_ents does it
		if def[k] ~= nil then return def[k] end
		def = def.Base and ENT_CLASSES[def.Base]
	end
	return ENTMETA[k]
end
local entID = 0
local function NewEntity(class)
	entID = entID + 1
	local e = setmetatable({__entity = true, __class = class, __id = entID, __valid = true, __pos = Vector(), __nw = {}, __dt = {}}, ENTMETA)
	ENTS[#ENTS + 1] = e
	return e
end
function ENTMETA:IsValid() return rawget(self, "__valid") end
function ENTMETA:GetClass() return self.__class end
function ENTMETA:Remove()
	if not self.__valid then return end
	self.__valid = false
	for _, fn in pairs(rawget(self, "__onremove") or {}) do fn(self) end
end
function ENTMETA:CallOnRemove(name, fn) rawset(self, "__onremove", rawget(self, "__onremove") or {}) self.__onremove[name] = fn end
function ENTMETA:SetParent(p) self.__parent = p end
function ENTMETA:GetParent() return self.__parent or NULL end
function ENTMETA:AddEffects(f) self.__effects = bit.bor(self.__effects or 0, f) end
function ENTMETA:SetBodyGroups(s) self.__bodygroups = s end
function ENTMETA:GetSkin() return self.__skin or 0 end
function ENTMETA:SetSkin(v) self.__skin = v end
function ENTMETA:GetPhysicsObjectCount() return 0 end
function ENTMETA:GetPos() return self.__pos end
function ENTMETA:SetPos(v) self.__pos = v end
function ENTMETA:GetAngles() return self.__ang or Angle() end
function ENTMETA:SetAngles(a) self.__ang = a end
function ENTMETA:WorldSpaceCenter() return self.__pos end
function ENTMETA:SetModel(m) self.__model = m end
function ENTMETA:GetModel() return self.__model end
function ENTMETA:IsPlayer() return false end
function ENTMETA:IsDoor() return self.__door == true end
function ENTMETA:GetInternalVariable(k) return self.__ivars and self.__ivars[k] end
function ENTMETA:Fire(input) self.__fired = input if input == "unlock" then self.__ivars = {m_bLocked = false} end end
function ENTMETA:EntIndex() return self.__id end
for _, n in ipairs({"PhysicsInit","SetSolid","SetUseType","SetMoveType","SetCollisionBounds","DrawShadow","EmitSound","DropToFloor","NextThink","ResetSequence","SetColor","Activate","SetLocalPos","SetLocalAngles","SetTransmitWithParent","SetCollisionGroup"}) do
	ENTMETA[n] = function() end
end
function ENTMETA:GetPhysicsObject() return {IsValid = function() return true end, EnableMotion = function() end} end
function ENTMETA:GetSequenceList() return {} end
function ENTMETA:OBBMaxs() return Vector(0, 0, 40) end
function ENTMETA:GetNetVar(k, d) local v = self.__nw[k] if v == nil then return d end return v end
function ENTMETA:SetNetVar(k, v) self.__nw[k] = v end
function ENTMETA:NetworkVar(kind, slot, name)
	local defaults = {Int = 0, Float = 0, Bool = false, String = ""}
	self["Set" .. name] = function(s, v) s.__dt[name] = v end
	self["Get" .. name] = function(s) local v = s.__dt[name] if v == nil then return defaults[kind] end return v end
end

ents = {}
function ents.Create(class)
	local e = NewEntity(class)
	if e.SetupDataTables then e:SetupDataTables() end
	return e
end
local spawnOrig
function ENTMETA:Spawn() if self.Initialize then self:Initialize() end end
function ents.FindByClass(class)
	local found = {}
	for _, e in ipairs(ENTS) do if e.__valid and e.__class == class then found[#found + 1] = e end end
	return found
end

-- players
local PLY = {}
for k, v in pairs(ENTMETA) do if type(v) == "function" then PLY[k] = v end end
PLY.__index = function(self, k) return PLY[k] end
function PLY:IsPlayer() return true end
function PLY:IsBot() return false end
-- Helix's whitelist, per player. __whitelist nil means every faction (most test players).
function PLY:HasWhitelist(index)
	local f = ix.faction.indices[index]
	if f and f.isDefault then return true end
	return self.__whitelist == nil or self.__whitelist[index] == true
end
function PLY:SetWhitelisted(index, bOn)
	if not ix.faction.indices[index] then return false end
	self.__whitelist = self.__whitelist or {}
	self.__whitelist[index] = bOn and true or nil
	return true
end
function FindMetaTable(name) if name == "Player" then return PLY end end
function PLY:UserID() return self.__id end
function PLY:Name() return self.__name end
function PLY:SteamName() return self.__name end
function PLY:SteamID64() return self.__steam end
function PLY:SteamID() return self.__steam end
function PLY:IsAdmin() return self.__admin == true end
function PLY:IsSuperAdmin() return self.__admin == true end
function PLY:GetCharacter() return self.__char end
function PLY:Alive() return self.__alive end
function PLY:Health() return self.__hp end
function PLY:SetHealth(v) self.__hp = v end
function PLY:GetMaxHealth() return 100 end
function PLY:IsFemale() return false end
function PLY:InVehicle() return false end
function PLY:Notify(text) self.__notes[#self.__notes + 1] = text end
function PLY:NotifyLocalized(key) self.__notes[#self.__notes + 1] = "@" .. key end
function PLY:ChatPrint(text) self.__notes[#self.__notes + 1] = "chat:" .. text end
function PLY:LastNote() return self.__notes[#self.__notes] end
function PLY:SetLocalVar(k, v) self.__lv[k] = v end
function PLY:GetLocalVar(k, d) local v = self.__lv[k] if v == nil then return d end return v end
function PLY:IsRestricted() return self:GetNetVar("restricted", false) end
function PLY:GetShootPos() return self.__pos + Vector(0, 0, 64) end
function PLY:EyePos() return self:GetShootPos() end
function PLY:GetAimVector() return Vector(1, 0, 0) end
function PLY:EyeAngles() return Angle() end
function PLY:GetEyeTraceNoCursor() return {Entity = TRACE.entity, Hit = true, HitPos = TRACE.pos or self.__pos, HitNormal = Vector(0, 0, 1)} end
function PLY:GetEyeTrace() return self:GetEyeTraceNoCursor() end
function PLY:SetAction(text) self.__action = text end
function PLY:KeyDown(key) return self.__keys and self.__keys[key] end
function PLY:GetWalkSpeed() return 90 end
function PLY:SetLocalVelocity() end
function PLY:GetVelocity() return Vector() end
function PLY:GetActiveWeapon() return self.__weapon or NULL end
function PLY:GetWeapons() return self.__weps or {} end
function PLY:Give(class) self.__weps = self.__weps or {} local w = {GetClass = function() return class end, SetClip1 = function() end, Clip1 = function() return 0 end, Remove = function() end} self.__weps[#self.__weps+1] = w return w end
function PLY:Kill() self.__alive = false hook.Run("DoPlayerDeath", self, self, DamageInfo()) hook.Run("PlayerDeath", self, self, self) end
function PLY:Spawn() self.__alive = true self.__hp = 100 hook.Run("PlayerSpawn", self) hook.Run("PlayerLoadout", self) hook.Run("PostPlayerLoadout", self) end
function PLY:TakeDamageInfo(d)
	hook.Run("EntityTakeDamage", self, d)
	self.__hp = self.__hp - d:GetDamage()
	if self.__hp <= 0 and self.__alive then
		self.__alive = false
		hook.Run("DoPlayerDeath", self, d:GetAttacker(), d)
		hook.Run("PlayerDeath", self, d:GetInflictor(), d:GetAttacker())
	end
end
-- Helix's restriction, copied in spirit
function PLY:SetRestricted(state, noMsg)
	if state then
		self:SetNetVar("restricted", true)
		self.ixRestrictWeps = self.ixRestrictWeps or {}
		for _, w in ipairs(self.__weps or {}) do self.ixRestrictWeps[#self.ixRestrictWeps + 1] = {class = w:GetClass()} end
		self.__weps = {}
	else
		self:SetNetVar("restricted", nil)
		if self.ixRestrictWeps then for _, v in ipairs(self.ixRestrictWeps) do self:Give(v.class) end self.ixRestrictWeps = nil end
	end
end
-- Stared actions finish at once unless the test says the actor looks away.
function PLY:DoStaredAction(entity, callback, time, onCancel)
	if self.__lookAway then if onCancel then onCancel() end return end
	callback()
end

function MakePlayer(name, factionID, opts)
	opts = opts or {}
	local p = NewEntity("player")
	setmetatable(p, PLY)
	p.__name, p.__steam, p.__alive, p.__hp, p.__notes, p.__lv = name, opts.steam or ("STEAM_" .. name), true, 100, {}, {}
	p.__admin = opts.admin
	p.__pos = opts.pos or Vector()
	player.list[#player.list + 1] = p
	local char = MakeCharacter(name, factionID, p)
	p.__char = char
	char.vars.money = opts.money or 0
	return p, char
end
function PLY:GetMoveType() return self.__movetype or MOVETYPE_WALK end
function PLY:SetMoveType(v) self.__movetype = v end
function PLY:IsInArea() return self.__area ~= nil end
function PLY:GetArea() return self.__area end
function PLY:RestoreStamina() end
function PLY:Team() return self.__team end
function PLY:Freeze() end
function PLY:StripWeapons() self.__weps = {} end
function PLY:StripWeapon() end
function PLY:SetRunSpeed() end
function PLY:SetWalkSpeed() end
function PLY:GetRunSpeed() return 200 end
function PLY:SelectWeapon() end
function PLY:HasWeapon(c) for _, w in ipairs(self.__weps or {}) do if w:GetClass() == c then return true end end return false end
function PLY:ScreenFade() end
function PLY:SetEyeAngles() end
function PLY:GetNetVar(k, d) local v = self.__nw[k] if v == nil then return d end return v end
function PLY:SetNetVar(k, v) self.__nw[k] = v end
function PLY:GetUserGroup() return self.__admin and "superadmin" or "user" end
function PLY:Kick() self.__kicked = true end
function PLY:IsWorld() return false end
function PLY:GetRagdollEntity() return NULL end
function PLY:LagCompensation() end
function PLY:Armor() return 0 end
function PLY:SetArmor() end
function PLY:DropToFloor() end
function PLY:SetupHands() self.__handsSetups = (self.__handsSetups or 0) + 1 end
-- Helix's server ragdoll, as far as the gamemode cares: same model, at the player.
function PLY:CreateServerRagdoll()
	local e = ents.Create("prop_ragdoll")
	e:SetModel(self:GetModel())
	e:SetPos(self:GetPos())
	return e
end
NewEntityPublic = NewEntity
-- Map-created entities (doors): tests set __mapID on the ones that are part of the map.
function ENTMETA:MapCreationID() return rawget(self, "__mapID") or -1 end
function ents.GetMapCreatedEntity(id) for _, e in ipairs(ENTS) do if e.__valid and rawget(e, "__mapID") == id then return e end end return NULL end
function ents.Iterator() local i = 0 return function() repeat i = i + 1 until not ENTS[i] or ENTS[i].__valid if ENTS[i] then return i, ENTS[i] end end end
