-- A payphone. Placed with /PayphoneCreate and saved by the phones plugin. E picks it up.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Payphone"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true -- saved by the phones plugin instead
ENT.RenderGroup = RENDERGROUP_BOTH

if (SERVER) then
	function ENT:Initialize()
		self:SetModel("models/props_trainstation/payphone001a.mdl")
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		local physics = self:GetPhysicsObject()

		if (IsValid(physics)) then
			physics:EnableMotion(false)
		end
	end

	function ENT:Use(client)
		if (IsValid(client) and client:IsPlayer() and client:GetCharacter() and ix.phones.Open) then
			ix.phones.Open(client, self)
		end
	end
else
	local labelDistance = 200 * 200

	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:DrawTranslucent()
		local UI = ix.mafiaUI

		if (!UI or EyePos():DistToSqr(self:GetPos()) > labelDistance) then
			return
		end

		cam.Start3D2D(self:WorldSpaceCenter() + Vector(0, 0, 30), Angle(0, EyeAngles().y - 90, 90), 0.08)
			draw.SimpleText("TELEPHONE", "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
