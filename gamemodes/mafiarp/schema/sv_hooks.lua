-- SERVER ONLY. Small schema-wide hooks that don't belong to one plugin.

-- Effects tied to a body end with it: a new character or a respawn starts sober.
function Schema:PlayerLoadedCharacter(client, character, oldCharacter)
	client:SetLocalVar("mafiaDrunk", nil)
end

function Schema:PlayerDeath(client)
	client:SetLocalVar("mafiaDrunk", nil)
end
