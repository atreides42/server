-- Banker NPC. Talking to them (E) shows your accounts and opens new ones. They stand still and idle.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Banker"
ENT.Category = "MafiaRP"
ENT.Spawnable = true
ENT.AdminOnly = true
ENT.AutomaticFrameAdvance = true
ENT.RenderGroup = RENDERGROUP_BOTH

function ENT:SetIdle()
	for index, name in ipairs(self:GetSequenceList()) do
		name = name:lower()

		if (name:find("idle") and name != "idlenoise") then
			return self:ResetSequence(index)
		end
	end
end

function ENT:Initialize()
	if (SERVER) then
		self:SetModel("models/humans/group01/male_02.mdl")
		self:SetUseType(SIMPLE_USE)
		self:SetMoveType(MOVETYPE_NONE)
		self:SetSolid(SOLID_BBOX)
		self:SetCollisionBounds(Vector(-14, -14, 0), Vector(14, 14, 72))
		self:DrawShadow(true)
	end

	timer.Simple(1, function()
		if (IsValid(self)) then
			self:SetIdle()
		end
	end)
end

if (SERVER) then
	-- Spawned from the menu: stand where you aimed, facing you.
	function ENT:SpawnFunction(client, trace)
		local angles = (client:GetPos() - trace.HitPos):Angle()

		local entity = ents.Create("ix_mafia_banker")
		entity:SetPos(trace.HitPos)
		entity:SetAngles(Angle(0, angles.y, 0))
		entity:Spawn()

		return entity
	end

	function ENT:Use(activator)
		if (IsValid(activator) and activator:IsPlayer() and activator:GetCharacter()) then
			local plugin = ix.plugin.Get("mafiaeconomy")

			if (plugin) then
				plugin:OpenBanker(activator, self)
			end
		end
	end

	-- Keeps the idle animation playing; nothing else runs here.
	function ENT:Think()
		self:NextThink(CurTime() + 0.2)
		return true
	end
else
	local labelDistance = 240 * 240

	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:DrawTranslucent()
		local UI = ix.mafiaUI

		if (!UI or EyePos():DistToSqr(self:GetPos()) > labelDistance) then
			return
		end

		cam.Start3D2D(self:GetPos() + Vector(0, 0, 80), Angle(0, EyeAngles().y - 90, 90), 0.08)
			draw.SimpleText("BANKER", "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
			draw.SimpleText("Press E to talk", "mafiaUI.Small", 0, 22, UI.colors.muted, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
