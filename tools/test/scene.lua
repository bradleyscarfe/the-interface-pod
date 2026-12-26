-- What The Pod's preview.py draws of the HUD. From the repo's root:
-- python3 ../the-pod/tools/test/preview.py tools/test/scene.lua out.png <fight|rest|edit|edit:part>
-- SET="player.portrait=round hud.glass=100" and THEME=light in front change settings first.
-- What there is to see: "fight" (you, a target, a party, casts), "rest" (nothing going on), or "edit" and
-- "edit:<part>" (move mode, on a part's page).
return function(game, scene)
	local units = game.units
	units.player = { name = "Zanju", class = "HUNTER", player = true, level = 52, health = 2684, max = 3312, power = 1640, powerMax = 2480, powerType = "MANA", heal = 300,
		buffs = { { time = "28m" }, { time = "4m" }, { time = "12m" }, { time = "58s", count = 3 }, {}, { time = "1h" }, { time = "9m" } }, debuffs = { { kind = "Curse", time = "9s", count = 2 }, { kind = "Poison", time = "14s" } } }
	for i = 1, 36 do
		if i ~= 11 and i ~= 23 and i < 34 then
			game.actions[i] = { usable = i ~= 6, noPower = i == 6 }
		end
	end
	game.rested, game.mail = 260, true
	ThePodDB = { theme = os.getenv("THEME") }
	game.load("ThePod", os.getenv("THE_POD") or "../the-pod")
	local UI = game.load("TheInterfacePod", ".")
	game.login()
	if scene ~= "rest" then
		units.target = { name = "Burning Blade Cultist", level = 58, enemy = true, health = 620, max = 1000, power = 980, powerMax = 1000, rank = "elite", mark = 8,
			debuffs = { { kind = "Magic", time = "8s" }, { time = "12s" }, { kind = "Poison", time = "4s", count = 5 } }, buffs = { { time = "2m" } } }
		units.targettarget = { name = "Morrag", class = "WARRIOR", player = true, health = 46, max = 100 }
		units.focus = { name = "Voidwalker", enemy = true, level = 50, health = 71, max = 100, cast = { name = "Torment", whole = 3, left = 1 } }
		units.pet = { name = "Razor", health = 91, max = 100, level = 52 }
		for i, one in ipairs({ { "Morrag", "WARRIOR", 46 }, { "Elsin", "PRIEST", 100 }, { "Tivvy", "MAGE", 88 }, { "Oruun", "SHAMAN", 100 } }) do
			units["party" .. i] = { name = one[1], class = one[2], player = true, health = one[3], max = 100, power = 50, powerMax = 90, leader = i == 2, far = i == 4, level = 52, debuffs = i == 1 and { { kind = "Magic" } } or {} }
		end
		units.player.cast = { name = "Aimed Shot", whole = 3, left = 1.9 }
		units.target.cast = { name = "Shadow Bolt", whole = 3, left = 1.4 }
		game.fire("PLAYER_TARGET_CHANGED")
		game.fire("PLAYER_FOCUS_CHANGED")
		game.fire("UNIT_PET", "player")
		game.fire("GROUP_ROSTER_UPDATE")
		game.fire("UNIT_SPELLCAST_START", "player")
		units.nameplate1 = units.target
		game.plate("nameplate1", 200, 160)
		units.nameplate2 = { name = "Cultist Acolyte", level = 56, enemy = true, health = 900, max = 1000, threat = 3 }
		game.plate("nameplate2", 480, 90)
		units.nameplate3 = { name = "Morrag", class = "WARRIOR", player = true, level = 52, guild = "Dust Runners", health = 1, max = 1 }
		game.plate("nameplate3", -260, 40)
		units.nameplate4 = { name = "Innkeeper Gryshka", role = "Innkeeper", level = 30, health = 1, max = 1 }
		game.plate("nameplate4", -480, 160)
		game.fire("PLAYER_TARGET_CHANGED")
		game.fight(true)
	end
	for i, words in ipairs({ "[Guild] Morrag: anyone for a dungeon tonight?", "[Guild] Elsin: I can heal after eight", "[2. Trade] Looking for an enchanter, mats ready", "[Guild] Tivvy: count me in" }) do
		local line = ChatFrame1:CreateFontString()
		line:SetFont("Interface\\AddOns\\ThePod\\Media\\Fonts\\Roboto-Regular.ttf", 14, "OUTLINE")
		line:SetText(words)
		line:SetJustifyH("LEFT")
		line:SetPoint("BOTTOMLEFT", 0, (4 - i) * 18)
	end
	ChatFrame1:AddMessage("")
	game.tick(1)
	for change in (os.getenv("SET") or ""):gmatch("%S+") do -- such as SET="player.portrait=round"
		local part, key, value = change:match("(%w+)%.(%w+)=(%w+)")
		value = tonumber(value) or value == "true" or value ~= "false" and value or false
		game.fighting = false
		UI.Settings.Set(part, key, value)
	end
	if scene:find("^edit") then
		game.fight(false)
		SlashCmdList.THEINTERFACEPOD()
		local key = scene:match(":(%w+)")
		for _, o in ipairs(key and game.made or {}) do
			if o.key == key and o.handles then
				o._.scripts.OnMouseDown(o, "RightButton")
			end
		end
	end
	game.tick(1)
end
