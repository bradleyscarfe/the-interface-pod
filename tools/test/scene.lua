--[[
What preview.py paints: the HUD as on the page "Together" of its design.

"fight": you, a target and three nameplates, both casting; "fight:3": the same as a rogue with so many combo points; "rest": nothing going on; "bars": every action bar, and "flyout": the same with a flyout open; "flyout:<bar>" on another bar than the main one;
"xp": the experience bar with the mouse on it; "tooltip": two of the game's tooltips; "chat": the mouse on the chat and
something being typed; "scrolled": the chat scrolled back; "edit" and "edit:<part>": move mode, on a part's page.
]]
return function(game, scene)
	local units = game.units
	units.player = { name = "Zanju", class = "HUNTER", player = true, level = 52, health = 2684, max = 3312, power = 1640, powerMax = 2480, powerType = "MANA", at = { 0, 0 },
		buffs = { { time = "28m", icon = 1 }, { time = "12m", icon = 2 }, { time = "8m", count = 3, icon = 3 }, { time = "58", icon = 4 }, { time = "14", icon = 5 }, { icon = 6 }, { icon = 7 } },
		debuffs = { { time = "12", count = 2, kind = "Curse", icon = 8 }, { time = "14", kind = "Poison", icon = 9 }, { time = "9", kind = "Magic", icon = 10 } } }
	game.combo = tonumber(scene:match("^fight:(%d)"))
	if game.combo then
		units.player.class, units.player.powerType, units.player.power, units.player.powerMax = "ROGUE", "ENERGY", 64, 100
	end
	for i = 1, 36 do
		if i ~= 11 and i ~= 23 then
			game.actions[i] = { usable = i ~= 6 and i ~= 7, noPower = i == 6 }
		end
	end
	game.mail, game.resting = true, scene == "rest"
	ThePodDB = { theme = os.getenv("THEME") }
	game.load("ThePod", os.getenv("THE_POD") or "../the-pod")
	local UI = game.load("TheInterfacePod", ".")
	PetActionBar._.shown, StanceBar._.shown = true, false
	game.login()

	for _, line in ipairs({ { "19:58", "SYSTEM", "Tivvy has come online." }, { "20:01", "MONSTER_SAY", "Orgrimmar Grunt says: Keep your blade sheathed inside the walls." },
		{ "20:02", "GUILD", "[Guild] |cffc69b6dMorrag|r: anyone for a dungeon tonight?" },
		{ "20:02", "GUILD", "[Guild] |cffffffffElsin|r: I can heal after eight, but I need to repair and pick up some water on the way" },
		{ "20:03", "LOOT", "You receive loot: |cffffffff[Heavy Leather]|r x3." }, { "20:04", "WHISPER", "|cff0070ddOruun|r whispers: are you coming too?" } }) do
		local info = ChatTypeInfo[line[2]]
		game.clock = line[1]
		ChatFrame1:AddMessage(line[3], info.r, info.g, info.b, info.id)
		game.tick(0.1)
	end
	ChatFrame3:AddMessage("Oruun whispers: hello?")
	game.tick(1)

	if scene:find("^fight") then
		units.target = { name = "Burning Blade Cultist", level = 54, enemy = true, health = 1894, max = 3055, power = 1512, powerMax = 1680, rank = "elite", mark = 8, quest = "Burning Blade Cultist slain: 3/8",
			shield = 300, debuffs = { { kind = "Magic", time = "24", icon = 1 }, { time = "6", count = 5, icon = 2 }, { kind = "Curse", time = "12", icon = 3 }, { kind = "Poison", time = "18", icon = 4, others = true } }, buffs = { { time = "2m", icon = 5 }, { icon = 6 } } }
		units.player.cast = { name = "Aimed Shot", whole = 3, left = 1.9 }
		units.target.cast = { name = "Shadow Bolt", whole = 2.5, left = 1.4 }
		units.player.heal = 300
		if not game.combo then
			units.pet = { name = "Razor", level = 51, health = 1420, max = 1560, power = 60, powerMax = 100, powerType = "FOCUS", mood = 2 }
		end
		units.targettarget = { name = "Morrag", player = true, class = "WARRIOR", level = 52, health = 60, max = 100, power = 40, powerMax = 100, powerType = "RAGE" }
		game.fire("PLAYER_TARGET_CHANGED")
		game.fire("UNIT_SPELLCAST_START", "player")
		units.nameplate1 = units.target
		game.plate("nameplate1", (2138 - 1720) / 1.2, (720 - 832) / 1.2)
		units.nameplate2 = { name = "Burning Blade Thug", level = 53, enemy = true, health = 880, max = 1000, debuffs = { { kind = "Magic", time = "12", icon = 1, control = true } } }
		game.plate("nameplate2", (968 - 1720) / 1.2, (720 - 474) / 1.2)
		units.nameplate3 = { name = "Morrag", class = "WARRIOR", player = true, level = 52, guild = "Orgrimmar Guard", health = 1, max = 1 }
		game.plate("nameplate3", (1333 - 1720) / 1.2, (720 - 515) / 1.2)
		game.fire("PLAYER_TARGET_CHANGED")
		game.fight(true)
		game.fire("UNIT_FLAGS", "player")
		game.fire("UNIT_HEAL_PREDICTION", "player")
		local buttons = MainActionBar.actionButtons
		for i in pairs({ [6] = true, [7] = true }) do
			buttons[i]:UpdateUsable()
		end
		buttons[4].cooldown._.cooling = 0.6
		buttons[4].cooldown:GetCountdownFontString():SetText("6")
		buttons[4].cooldown:GetCountdownFontString():SetPoint("CENTER")
		buttons[9].CheckedTexture._.shown = true
		ActionButtonSpellAlertManager:ShowAlert(buttons[2])
		ActionButton_UpdateRangeIndicator(buttons[5], true, false)
	elseif scene == "bars" or scene:find("^flyout") then
		for _, bar in ipairs({ MultiBarLeft, MultiBar5, MultiBar6, MultiBar7, MultiCastActionBarFrame }) do
			bar:Show()
		end
		for _, part in ipairs({ "bars", "barleft", "barright", "smallbar", "sideright", "sideleft" }) do
			UI.Settings.Set(part, "on", true)
			UI.Settings.Set(part, "show", "always")
		end
		game.totems[2] = "24"
		game.fire("PLAYER_TOTEM_UPDATE", 2)
		if scene ~= "bars" then
			local bar = _G[scene:match(":(%w+)") or "MainActionBar"]
			bar.actionButtons[4].popup, bar.actionButtons[6].popup = SpellFlyout, SpellFlyout
			bar.actionButtons[4]:UpdateArrowShown()
			bar.actionButtons[6]:UpdateArrowShown()
			bar.actionButtons[4]:TogglePopup()
			if bar.actionButtons[1]:GetName():find("Main") then
				MultiCastFlyoutFrame_ToggleFlyout(MultiCastFlyoutFrame, "slot", MultiCastSlotButton2)
			end
		end
	elseif scene == "xp" then
		game.quests, game.rested, game.xp = { { xp = 60, done = true, ready = true } }, 220, 440
		game.over = UI.Parts.all.xp.holder
		game.fire("PLAYER_XP_UPDATE", "player")
		game.tick(0.3)
	elseif scene == "tooltip" then
		units.mouseover = { name = "Morrag", player = true, class = "WARRIOR" }
		GameTooltip_SetDefaultAnchor(GameTooltip)
		GameTooltip:Say({ { "Morrag", 0, 1, 0, kind = Enum.TooltipDataLineType.UnitName, unitToken = "mouseover" }, { "Orgrimmar Guard" }, { "Level 52 Orc Warrior" }, { "Horde" } })
		ShoppingTooltip1:SetPoint("BOTTOMRIGHT", GameTooltip, "BOTTOMLEFT", -4, 0)
		ShoppingTooltip1:Say({ { "Blackstone Ring", 0, 0.44, 0.87 }, { "Item Level 52", 1, 0.82, 0 }, { "Binds when picked up" }, { "Unique" }, { "Finger" }, { "+6 Stamina" }, { "Requires Level 47" },
			{ "Equip: Improves your chance to hit by 1%.", 0, 1, 0 }, { "Equip: +20 Attack Power.", 0, 1, 0 } })
	elseif scene == "chat" then
		game.over = UI.Parts.all.chat.holder
		ChatFrame1EditBox._.shown = true
		ChatFrame1EditBox:SetFocus()
	elseif scene == "scrolled" then
		game.over = UI.Parts.all.chat.holder
		ChatFrame1:SetScrollOffset(2)
		ChatFrame1:AddMessage("Tivvy has gone offline.", 1, 1, 0, 1)
		ChatFrame1:AddMessage("Tivvy has come online.", 1, 1, 0, 1)
	end
	game.tick(1)
	game.fighting = false
	for change in (os.getenv("SET") or ""):gmatch("%S+") do
		local part, key, value = change:match("(%w+)%.(%w+)=(%w+)")
		value = tonumber(value) or value == "true" or value ~= "false" and value or false
		UI.Settings.Set(part, key, value)
	end
	if scene:find("^edit") then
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
