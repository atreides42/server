-- Street buyer NPC for one drug (/DrugBuyerCreate <drug>). E sells every unit of it you carry.
-- No label: players find buyers by asking around, and the buyer tells you what they want.
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "ix_mafia_dealer"
ENT.PrintName = "Buyer"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true
ENT.AutomaticFrameAdvance = true
ENT.RenderGroup = RENDERGROUP_BOTH
ENT.npcModel = "models/humans/group01/male_09.mdl" -- placeholder model

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "Drug")
end

if (SERVER) then
	function ENT:Use(client)
		if (IsValid(client) and client:IsPlayer() and client:GetCharacter()
			and (client.ixMafiaNextNPC or 0) <= CurTime()) then
			client.ixMafiaNextNPC = CurTime() + 1

			local result = ix.drugs.Sell(client, self)

			if (isstring(result)) then
				client:Notify(result)
			end
		end
	end
end
