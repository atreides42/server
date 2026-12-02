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

-- Saves a plugin's data a few seconds from now, once, however often it's asked in between.
-- For saves triggered by play (bets, collections) rather than by admins placing things.
function Schema.SaveSoon(plugin)
	local name = "ixMafiaSave." .. plugin.uniqueID

	if (!timer.Exists(name)) then
		timer.Create(name, 5, 1, function()
			plugin:SaveData()
		end)
	end
end
