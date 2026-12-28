-- Writes what the stand-in for the game shows to a list for preview.py, which paints it: one line of JSON for each picture
-- and text, from the lowest to the highest.
local POD = os.getenv("THE_POD") or "../the-pod"
local folder, scene = arg[1], arg[2]
local game = dofile(POD .. "/tools/test/game.lua")
game.letters = dofile(folder .. "/letters.lua")
dofile("tools/test/more.lua")(game)
dofile("tools/test/scene.lua")(game, scene)

local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local STRATA = { BACKGROUND = 0, LOW = 1, MEDIUM = 2, HIGH = 3, DIALOG = 4, FULLSCREEN = 5, FULLSCREEN_DIALOG = 6, TOOLTIP = 7 }

local function json(value)
	if type(value) == "table" then
		local out = {}
		if #value > 0 or next(value) == nil then
			for i, one in ipairs(value) do
				out[i] = json(one)
			end
			return "[" .. table.concat(out, ",") .. "]"
		end
		for key, one in pairs(value) do
			out[#out + 1] = ("%q:%s"):format(key, json(one))
		end
		return "{" .. table.concat(out, ",") .. "}"
	elseif type(value) == "string" then
		return '"' .. value:gsub('[\\"]', "\\%0"):gsub("\n", "\\n") .. '"'
	end
	return tostring(value)
end

-- From the top, in the pixels of the screen.
local _, high = GetPhysicalScreenSize()
local pixel = high / game.height
local function box(o)
	local x, y, w, h = game.rect(o)
	return { x * pixel, (game.height - y - h) * pixel, w * pixel, h * pixel }
end

local list = {}
for n, o in ipairs(game.made) do
	local s = o._
	local region = s.kind == "Texture" or s.kind == "FontString"
	if (region or s.kind == "Minimap" or s.kind == "Cooldown" and s.cooling or s.kind == "EditBox") and s.layer ~= "HIGHLIGHT" and o:IsVisible() then
		local alpha, strata, clips, p = 1, nil, {}, o
		while p do
			alpha = alpha * (p._.alpha or 1)
			strata = strata or p._.strata
			if p._.clips then
				clips[#clips + 1] = box(p)
			end
			p = p._.parent
		end
		local place = box(o)
		if alpha > 0 and place[3] > 0 and place[4] > 0 then
			local level = region and s.parent:GetFrameLevel() or o:GetFrameLevel()
			local item = { kind = s.kind, box = place, alpha = alpha, clips = clips, tint = s.tint, scale = game.scaleOf(o) * pixel,
				order = { STRATA[strata or "MEDIUM"], level, region and LAYER[s.layer] or 0, s.kind == "FontString" and 1 or 0, s.sub or 0, n } }
			if s.kind == "Texture" and s.picture then
				item.picture = tostring(s.picture)
				if item.picture:find("AddOns") then
					item.file = game.file(item.picture) .. ".tga"
				end
				item.coord, item.slice, item.blend, item.grey, item.cell, item.tiled = s.coord, s.slice, s.blend, s.grey, s.cell, s.wrap == "REPEAT"
				for i, mask in ipairs(s.masks or {}) do
					item.masks = item.masks or {}
					item.masks[i] = { box = box(mask), file = game.file(mask._.picture) .. ".tga", ends = mask._.wrap ~= "CLAMP" }
				end
				item.gradient = s.gradient
				if s.offsets and s.offsets[3] then
					item.lean = {}
					for corner = 1, 4 do
						item.lean[corner] = s.offsets[corner][1] * pixel * game.scaleOf(o)
					end
				end
				item.lean = item.lean or s.offsets and s.offsets[2] and s.offsets[2][1] * pixel * game.scaleOf(o)
				list[#list + 1] = item
			elseif s.kind == "FontString" or s.kind == "EditBox" then
				if s.words and s.words ~= "" and s.file then
					item.lines, item.font, item.size, item.outline = s.kind == "EditBox" and { s.words } or o:Lines(), s.file, s.size, (s.flags or ""):find("OUTLINE") ~= nil
					item.shadow = s.shadow
					item.justify, item.top, item.spacing, item.cut = s.justify or (s.kind == "EditBox" and "LEFT" or "CENTER"), s.upright == "TOP", s.spacing or 0, s.w and s.w > 0 or false
					list[#list + 1] = item
				end
			elseif s.kind == "Minimap" then
				list[#list + 1] = item
			elseif s.kind == "Cooldown" then
				item.share = s.cooling
				list[#list + 1] = item
			end
		end
	end
end
table.sort(list, function(a, b)
	for i = 1, 6 do
		if a.order[i] ~= b.order[i] then
			return a.order[i] < b.order[i]
		end
	end
	return false
end)
local file = io.open(folder .. "/list.json", "w")
for _, item in ipairs(list) do
	file:write(json(item), "\n")
end
file:close()
