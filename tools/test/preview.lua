-- Writes the HUD, as the stand-in for the game has it laid out, to a page. Used by preview.py.
local out, letters, scene = arg[1], arg[2], arg[3]
local game = dofile("tools/test/game.lua")
game.letters = dofile(letters)
game.width, game.height = 2134, 1200
dofile("tools/test/scene.lua")(game, scene)

local Z = { BACKGROUND = 0, BORDER = 20, ARTWORK = 40, OVERLAY = 60, HIGHLIGHT = 80 }
local STRATA = { BACKGROUND = 0, LOW = 1, MEDIUM = 2, HIGH = 3, DIALOG = 4, FULLSCREEN = 5, FULLSCREEN_DIALOG = 6 }
local html = {}
local function rgba(c, alpha) return ("rgba(%d,%d,%d,%.3f)"):format(c[1] * 255, c[2] * 255, c[3] * 255, (c[4] or 1) * (alpha or 1)) end
local function inside(style, x, y, w, h, clip)
	local cx, cy, cw, ch = game.rect(clip)
	return style .. ("clip-path:inset(%.2fpx %.2fpx %.2fpx %.2fpx);"):format(math.max(0, y + h - cy - ch), math.max(0, x + w - cx - cw), math.max(0, cy - y), math.max(0, cx - x))
end
for n, o in ipairs(game.made) do
	local s = o._
	local region = s.kind == "Texture" or s.kind == "FontString"
	if (region or s.kind == "Minimap") and o:IsVisible() and s.layer ~= "HIGHLIGHT" then
		local alpha, strata, clip, p = 1, nil, nil, o
		while p do
			alpha = alpha * (p._.alpha or 1)
			strata, clip = strata or p._.strata, clip or p._.clips and p or nil
			p = p._.parent
		end
		local x, y, w, h = game.rect(o)
		if alpha > 0 and w > 0 and h > 0 then
			local level = region and s.parent:GetFrameLevel() or o:GetFrameLevel()
			local z = (STRATA[strata or "MEDIUM"] or 2) * 100000 + level * 200 + (region and (Z[s.layer] or 40) + (s.sub or 0) + 10 or 0) + (s.kind == "FontString" and 5 or 0)
			local style = ("position:absolute;z-index:%d;left:%.2fpx;top:%.2fpx;width:%.2fpx;height:%.2fpx;opacity:%.3f;"):format(z, x, game.height - y - h, w, h, alpha)
			if clip then
				style = inside(style, x, y, w, h, clip)
			end
			local tint = s.tint or { 1, 1, 1, 1 }
			if s.kind == "Minimap" then
				html[#html + 1] = ('<div style="%sbackground:#6b5a3c;border-radius:%s"></div>'):format(style, tostring(s.mask):find("Round") and "50%" or "0")
			elseif s.kind == "FontString" then
				if s.words and s.words ~= "" then
					local size = (s.size or 12) * game.scaleOf(o)
					html[#html + 1] = ('<div style="%s%swhite-space:nowrap;margin:-3px 0;padding:3px 0;font:%.1fpx/%.1fpx \'%s\';color:%s;text-align:%s;%s">%s</div>'):format(style, s.w and s.w > 0 and "overflow:hidden;text-overflow:ellipsis;" or "", size, h, s.file or "Roboto-Regular.ttf",
						rgba(tint), (s.justify or "CENTER"):lower(), s.flags == "OUTLINE" and "text-shadow:0 0 2px #000,0 0 2px #000,0 0 1px #000" or "", s.words)
				end
			elseif s.picture then
				local name = tostring(s.picture):match("[^\\]+$")
				if tostring(s.picture):find("WHITE8X8") then
					html[#html + 1] = ('<div style="%sbackground:%s"></div>'):format(style, rgba(tint))
				elseif tostring(s.picture):find("AddOns") then
					local mask
					if s.slice then
						mask = ("-webkit-mask-box-image:url(%s.png) %d fill / %.2fpx stretch"):format(name, s.slice, s.slice * game.scaleOf(o))
					elseif name == "Dash" then
						mask = w > h and "-webkit-mask:repeating-linear-gradient(90deg,#000 0 4px,transparent 4px 8px)" or "-webkit-mask:repeating-linear-gradient(0deg,#000 0 4px,transparent 4px 8px)"
					else
						mask = ("-webkit-mask:url(%s.png) 0 0/100%% 100%%"):format(name)
					end
					html[#html + 1] = ('<div style="%sbackground:%s;%s"></div>'):format(style, rgba(tint), mask)
				elseif s.cell then
					html[#html + 1] = ('<div style="%sbackground:#ddd;clip-path:polygon(50%% 0,100%% 50%%,50%% 100%%,0 50%%)"></div>'):format(style)
				else -- a picture of the game's
					local round = s.masked and tostring(s.masked._.picture):find("Round") and "border-radius:50%" or ""
					html[#html + 1] = ('<div style="%sbackground:linear-gradient(135deg,hsl(%d 35%% 45%%),hsl(%d 40%% 22%%));%s"></div>'):format(style, n * 47 % 360, n * 47 % 360, round)
				end
			end
		end
	end
end
local faces = ""
for file in pairs(game.letters) do
	faces = faces .. ("@font-face{font-family:'%s';src:url(%s)}"):format(file, file)
end
local page = io.open(out, "w")
page:write("<style>" .. faces .. "body{margin:0;overflow:hidden;background:url(back.jpg) 0 0/cover,linear-gradient(#7a5a48,#8a6a44 55%,#5a4028)}</style>" .. table.concat(html, "\n"))
page:close()
