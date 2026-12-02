--[[
	SERVER ONLY. Headlines go out one at a time, a few seconds apart, so a busy minute doesn't
	stack cards on top of each other. The last few are kept for the C menu's "Read the paper".
]]

local GAP = 9 -- seconds between cards (each shows for about 8)
local KEEP = 8

ix.news.queue = ix.news.queue or {}
ix.news.recent = ix.news.recent or {}

local nextSend = 0

local function Send(entry)
	net.Start("ixMafiaNews")
		net.WriteString(entry.headline)
		net.WriteString(entry.subline or "")
		net.WriteBool(entry.bAd == true)
	net.Broadcast()

	table.insert(ix.news.recent, 1, entry)

	for i = #ix.news.recent, KEEP + 1, -1 do
		ix.news.recent[i] = nil
	end
end

-- headline: short and loud. subline: one sentence. bAd marks a paid classified.
function ix.news.Publish(headline, subline, bAd)
	if (#ix.news.queue >= 10) then
		return -- something is spamming; drop it rather than backing up for minutes
	end

	ix.news.queue[#ix.news.queue + 1] = {
		headline = string.sub(headline, 1, 90),
		subline = subline and string.sub(subline, 1, 140) or nil,
		bAd = bAd,
		time = os.time()
	}
end

timer.Create("ixMafiaNews", 1, 0, function()
	if (#ix.news.queue == 0 or CurTime() < nextSend) then
		return
	end

	Send(table.remove(ix.news.queue, 1))
	nextSend = CurTime() + GAP
end)

function ix.news.BuyAd(client, text)
	local character = client:GetCharacter()

	if (!character) then
		return
	end

	text = string.Trim(text or ""):gsub("[\r\n]", " ")

	if (#text < 4) then
		return "Write a bit more than that."
	end

	if ((client.ixMafiaNextAd or 0) > CurTime()) then
		return "The paper already has your last ad. Try again in a few minutes."
	end

	local cost = ix.config.Get("mafiaNewsAdCost", 100)

	if (cost > 0 and !character:HasMoney(cost)) then
		return "An ad costs " .. ix.currency.Get(cost) .. "."
	end

	if (cost > 0) then
		character:TakeMoney(cost)
	end

	client.ixMafiaNextAd = CurTime() + ix.config.Get("mafiaNewsAdCooldown", 300)
	ix.news.Publish(string.sub(text, 1, 90), nil, true)
	ix.log.AddRaw(client:Name() .. " placed an ad: " .. text)

	return "Your ad will run in the next edition."
end

function ix.news.Recent()
	if (#ix.news.recent == 0) then
		return "Nothing's happened yet. Slow news day."
	end

	local lines = {}

	for _, entry in ipairs(ix.news.recent) do
		lines[#lines + 1] = os.date("%H:%M", entry.time) .. "  " .. (entry.bAd and "[Ad] " or "") .. entry.headline
	end

	return table.concat(lines, "\n")
end
