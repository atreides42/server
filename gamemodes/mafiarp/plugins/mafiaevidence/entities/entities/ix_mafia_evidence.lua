-- A shell casing on the ground. Spawned by the evidence plugin when someone fires; never saved.
-- Police see a faint "EVIDENCE" label close up. E bags it (police) or pockets it (anyone else).
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Shell Casing"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true
ENT.RenderGroup = RENDERGROUP_BOTH

if (SERVER) then
	function ENT:Initialize()
		self:SetModel(self.model or "models/shells/shell_9mm.mdl")
		self:SetSolid(SOLID_BBOX)
		self:SetCollisionBounds(Vector(-4, -4, 0), Vector(4, 4, 3))
		self:SetMoveType(MOVETYPE_NONE)
		self:SetUseType(SIMPLE_USE)
	end

	function ENT:Use(client)
		if (IsValid(client) and client:IsPlayer() and ix.evidence.Use) then
			ix.evidence.Use(client, self)
		end
	end
else
	local LABEL_DISTANCE = 160 * 160

	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:DrawTranslucent()
		local UI = ix.mafiaUI
		local character = LocalPlayer():GetCharacter()

		if (!UI or !character or !ix.org.IsPolice(character:GetFaction()) or
			EyePos():DistToSqr(self:GetPos()) > LABEL_DISTANCE) then
			return
		end

		cam.Start3D2D(self:GetPos() + Vector(0, 0, 8), Angle(0, EyeAngles().y - 90, 90), 0.05)
			draw.SimpleText("EVIDENCE", "mafiaUI.Label", 0, 0, ColorAlpha(UI.colors.accent, 160), TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
