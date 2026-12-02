-- ATM. Pressing E opens your accounts (money and safe deposit boxes) if you have any.
-- Everything else happens in sv_bank.lua. The model is a placeholder.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "ATM"
ENT.Category = "MafiaRP"
ENT.Spawnable = true
ENT.AdminOnly = true
ENT.RenderGroup = RENDERGROUP_BOTH

if (SERVER) then
	function ENT:Initialize()
		self:SetModel("models/props_lab/reciever_cart.mdl")
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		local physics = self:GetPhysicsObject()

		if (IsValid(physics)) then
			physics:EnableMotion(false)
		end
	end

	function ENT:Use(activator)
		if (IsValid(activator) and activator:IsPlayer() and activator:GetCharacter()) then
			local plugin = ix.plugin.Get("mafiaeconomy")

			if (plugin) then
				plugin:OpenATM(activator, self)
			end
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

		cam.Start3D2D(self:GetPos() + Vector(0, 0, self:OBBMaxs().z + 8), Angle(0, EyeAngles().y - 90, 90), 0.08)
			draw.SimpleText("ATM", "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
			draw.SimpleText("Press E", "mafiaUI.Small", 0, 22, UI.colors.muted, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
