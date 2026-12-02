-- SERVER ONLY. Small schema-wide hooks that don't belong to one plugin.

-- Effects tied to a body end with it: a new character or a respawn starts sober.
function Schema:PlayerLoadedCharacter(client, character, oldCharacter)
	client:SetLocalVar("mafiaDrunk", nil)
end

function Schema:PlayerDeath(client)
	client:SetLocalVar("mafiaDrunk", nil)
end

-- Commands with several lines of output print them to chat; a notification only fits one line.
function Schema.PrintLines(client, text)
	if (!isstring(text)) then
		return
	end

	if (!text:find("\n", 1, true)) then
		return text -- one line: let Helix show it as usual
	end

	for line in text:gmatch("[^\n]+") do
		client:ChatPrint(line)
	end
end
