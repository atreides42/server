-- A crackable shop safe or bank vault. Placed with /SafeCreate and saved by the crime plugin.
-- The server runs the cracking (sv_safes.lua); the client only draws the label.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Safe"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true -- saved by the crime plugin instead
ENT.RenderGroup = RENDERGROUP_BOTH

-- Placeholder models from stock HL2. Swap for period props when you have them.
ENT.SafeModel = "models/props_c17/FurnitureDrawer001a.mdl"
ENT.VaultModel = "models/props_lab/lockerdoorleft.mdl"

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "Vault")
	self:NetworkVar("Bool", 1, "Cracking")
	self:NetworkVar("Float", 0, "RestockAt")
	self:NetworkVar("String", 0, "SafeName")
end

function ENT:GetLabel()
	local name = self:GetSafeName()

	if (name != "") then
		return name
	end

	return self:GetVault() and "Bank Vault" or "Safe"
end

if (SERVER) then
	function ENT:Initialize()
		self:ApplyKind()
		self:SetUseType(SIMPLE_USE)
	end

	function ENT:ApplyKind()
		self:SetModel(self:GetVault() and self.VaultModel or self.SafeModel)
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)

		local physics = self:GetPhysicsObject()

		if (IsValid(physics)) then
			physics:EnableMotion(false)
		end
	end

	function ENT:Use(client)
		if (IsValid(client) and client:IsPlayer() and client:GetCharacter() and ix.crime.UseSafe) then
			ix.crime.UseSafe(client, self)
		end
	end
else
	local labelDistance = 260 * 260

	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:DrawTranslucent()
		local UI = ix.mafiaUI

		if (!UI or EyePos():DistToSqr(self:GetPos()) > labelDistance) then
			return
		end

		local status, color

		if (self:GetCracking()) then
			status, color = "someone's working on it", UI.colors.danger
		elseif (self:GetRestockAt() > CurTime()) then
			status, color = "empty", UI.colors.muted
		else
			status, color = "locked", UI.colors.muted
		end

		cam.Start3D2D(self:GetPos() + Vector(0, 0, self:OBBMaxs().z + 10), Angle(0, EyeAngles().y - 90, 90), 0.08)
			draw.SimpleText(self:GetLabel():utf8upper(), "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
			draw.SimpleText(status, "mafiaUI.Small", 0, 22, color, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
