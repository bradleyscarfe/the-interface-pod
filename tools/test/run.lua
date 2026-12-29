-- Loads The Pod and the addon in The Pod's stand-in for the game and uses all of it. Usage, from the repo's root:
-- lua5.1 tools/test/run.lua (The Pod is in a folder the-pod beside this one, or where THE_POD says)
local POD = os.getenv("THE_POD") or "../the-pod"
local game = dofile(POD .. "/tools/test/game.lua")
dofile("tools/test/more.lua")(game)
local checks = 0
local function check(ok, what)
	checks = checks + 1
	if not ok then
		error(what, 2)
	end
end
local function near(a, b) return math.abs(a - b) < 0.6 end

game.units.player = { name = "Zanju", class = "SHAMAN", player = true, level = 52, health = 2684, max = 3312, power = 80, powerMax = 100, powerType = "ENERGY",
	buffs = { {}, {}, { count = 3 } }, debuffs = { { kind = "Curse" } }, at = { 0, 0 }, shield = 100, heal = 200 }
for i = 1, 40 do
	game.actions[i] = {}
end
-- Saved by the version that had the theme and the animations itself: The Pod goes on with them.
TheInterfacePodDB = { version = 1, parts = { hud = { light = true, motion = false, glass = 40 }, bars = { slot = 44 }, cast = { width = 300 }, party = { width = 180 }, pet = { panel = false } } }
game.load("ThePod", POD)
local UI = game.load("TheInterfacePod", ".")
local S = UI.Settings
check(ThePod.GetTheme() == "light" and not ThePod.HasMotion() and S.Get("party", "width") == 180, "what was chosen before is lost")
check(not TheInterfacePodDB.parts.pet and TheInterfacePodDB.parts.hud.glass == nil and TheInterfacePodDB.version == 5, "options that are gone are still saved")
check(S.Get("bars", "slot") == 40 and not TheInterfacePodDB.parts.bars and not TheInterfacePodDB.parts.cast, "sizes for the old design are still there")
check(UI.Look.Colour("surface")[1] > 0.9, "the HUD isn't light with The Pod's theme")
TheInterfacePodDB.parts.party, TheInterfacePodDB.parts.hud = nil, nil
do
	local new = TheInterfacePodDB
	TheInterfacePodDB = { version = 4, parts = { xp = { on = false, height = 6, text = false } } }
	S.Load()
	check(S.Get("xp", "height") == 14 and not S.Get("xp", "on"), "the experience bar's old height is still there, or it is on again")
	TheInterfacePodDB = new
	S.Load()
end
ThePod.SetTheme("dark")
ThePod.SetMotion(true)
game.login()
local parts = UI.Parts.all
local units = UI.Units.frames

-- Every part of the settings has its code, and the other way round.
for _, part in ipairs(S.PARTS) do
	check(parts[part.key], "nothing draws the part " .. part.key)
end
for key in pairs(parts) do
	check(S.Part(key), "the part " .. key .. " has no settings")
end

-- Where everything is, in the pixels of a screen of 3440 x 1440, as on the design's page.
local function pixels(o)
	local x, y, w, h = game.rect(o)
	return x * 1.2, (game.height - y - h) * 1.2, w * 1.2, h * 1.2
end
local function at(o, x, y, w, h, what)
	local a, b, c, d = pixels(o)
	check(math.abs(a - x) < 0.6 and math.abs(b - y) < 0.6 and math.abs(c - w) < 0.6 and math.abs(d - h) < 0.6, ("%s is at %.1f %.1f, %.1f x %.1f"):format(what, a, b, c, d))
end
at(parts.player.holder, 1262, 1010, 288, 114, "the player's frame")
at(parts.target.holder, 1890, 1010, 288, 114, "the target's frame")
at(units.player.disc, 1262, 1012, 96, 96, "the player's portrait")
at(units.player.health, 1350, 1036, 193, 32, "the player's health")
at(units.player.name, 1262 + 184 - 88, 1014, 176, 14, "the player's name")
at(parts.pet.holder, 1262, 1132, 180, 58, "the pet's frame")
at(units.pet.disc, 1262, 1139.5, 50, 50, "the pet's portrait")
at(units.pet.health, 1308, 1153, 128.8, 14, "the pet's health")
at(units.pet.power, 1308, 1170, 119, 6, "the pet's power")
at(units.pet.name, 1262 + 110.8 - 60.8, 1135, 121.6, 12, "the pet's name")
at(parts.targettarget.holder, 1998, 1132, 180, 58, "the target's target")
at(units.targettarget.disc, 2128, 1139.5, 50, 50, "its portrait")
at(parts.bars.holder, 1454, 1324, 532, 92, "the action bars")
at(parts.map.holder, 3160, 24, 256, 292, "the map")
at(parts.auras.holder, 3144 - 356, 42, 356, 108, "your buffs")
at(parts.chat.back, 24, 1148, 480, 228, "the chat")
at(ChatFrame1, 32, 1184, 464, 184, "the chat's words")
check(parts.player.holder:GetAlpha() == 0, "the player's frame shows with nothing to do")
check(MainActionBar.EndCaps:GetAlpha() == 0, "the gryphons show")
check(not MicroMenuContainer:IsVisible() and not BagsBar:IsVisible(), "the menu and bag buttons show")
BagsBar:SetParent(UIParent)
check(not BagsBar:IsVisible(), "the game brings the bag buttons back")
check(not units.target:IsVisible(), "a target's frame without a target")

local enemy = { name = "Burning Blade Cultist", class = "WARLOCK", level = 58, enemy = true, health = 620, max = 1000, power = 90, powerMax = 100, rank = "elite", mark = 8,
	threat = 3, debuffs = { { kind = "Magic" }, { control = true } }, buffs = { {} }, shield = 50, quest = "Cultist slain: 3/8" }
local function Target(who)
	game.units.target = who
	game.fire("PLAYER_TARGET_CHANGED")
	game.tick(0.6)
end
for _, secret in ipairs({ false, true }) do
	game.secret = secret
	Target(enemy)
	check(units.target:IsVisible() and parts.player.holder:GetAlpha() == 1, "no frames with a target")
	check(units.target.healthText._.words == "620 / 1,000", "the target's health reads " .. tostring(units.target.healthText._.words))
	check(units.target.powerText._.words == "90 / 100", "the target's power reads " .. tostring(units.target.powerText._.words))
	check(units.target.numbers:GetAlpha() == 0, "numbers without the mouse")
	units.target._.scripts.OnEnter(units.target)
	game.tick(0.5)
	check(units.target.numbers:GetAlpha() == 1, "no numbers with the mouse")
	units.target._.scripts.OnLeave(units.target)
	check(units.target.dragon:IsShown() and units.target.circles.raid:IsShown(), "no dragon or raid mark")
	check(near(units.target.health.shield:Share(), 0.05), "the target's shield")
	check(units.target.name._.words == enemy.name, "the target's name")
	check(near(units.target.health:Share(), 0.62), "the target's bar")

	-- A whole fight: nothing clickable may be touched, and changes of settings wait for its end.
	game.units.nameplate1 = enemy
	local plate = game.plate("nameplate1", 100, 200)
	check(plate.UnitFrame:GetAlpha() == 0, "the game's own nameplate shows")
	-- What the game does to its own nameplate when a fight starts, and when it colours its bar.
	plate.UnitFrame:SetAlpha(1)
	plate.UnitFrame.selectionHighlight:SetAlpha(0.25)
	plate.UnitFrame.selectionHighlight:SetVertexColor(1, 1, 1)
	check(plate.UnitFrame:GetAlpha() == 0 and plate.UnitFrame.selectionHighlight:GetAlpha() == 0, "the game's own nameplate comes back in a fight")
	-- The game takes its drawing off before anyone hears of it, and may give it to a nameplate that isn't ours.
	local theirs = plate.UnitFrame
	plate.UnitFrame = nil
	game.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
	check(theirs:GetAlpha() == 1, "the game's drawing stays hidden after ours is gone")
	theirs:SetAlpha(0.5)
	check(theirs:GetAlpha() == 0.5, "the game's drawing can't be seen on another nameplate")
	plate.UnitFrame = theirs
	game.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	check(theirs:GetAlpha() == 0, "the game's own nameplate shows the second time")
	local ours
	for _, o in ipairs(game.made) do
		ours = o.base == plate and o or ours
	end
	check(ours.count._.words == "3/8" and ours.chosen and ours.bars:GetAlpha() == 1, "the target's nameplate")
	check(near(ours.health:Share(), 0.62) and near((select(3, game.rect(ours.body))) * 1.2, 160), "a nameplate's size")
	-- Nobody is fainter than your target.
	game.units.nameplate3 = { name = "Burning Blade Thug", enemy = true, health = 1, max = 2 }
	game.plate("nameplate3", 300, 200)
	local faint = false
	for _, o in ipairs(game.made) do
		faint = faint or o.bars and o.bars:GetAlpha() < 1
	end
	check(not faint, "a nameplate that can be seen through")
	game.fire("NAME_PLATE_UNIT_REMOVED", "nameplate3")
	table.remove(game.plates)
	game.units.nameplate2 = { name = "Innkeeper", role = "Innkeeper", health = 1, max = 1 }
	game.plate("nameplate2", -200, 200)
	for _, o in ipairs(game.made) do
		if o.isFriend and o:IsVisible() then
			local _, y = game.rect(o.friend)
			check(near(y, (select(2, game.rect(o.base)))) and o.role._.words == "<Innkeeper>", "a friend's name isn't at the lower edge of the game's plate")
		end
	end
	game.fight(true)
	enemy.health = 200
	game.combo = 4
	for _, unit in ipairs({ "player", "target", "nameplate1" }) do
		for _, event in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_DISPLAYPOWER", "UNIT_LEVEL", "UNIT_FLAGS", "UNIT_THREAT_LIST_UPDATE", "UNIT_HEAL_PREDICTION", "UNIT_FACTION", "UNIT_NAME_UPDATE" }) do
			game.fire(event, unit)
		end
	end
	game.fire("RAID_TARGET_UPDATE")
	game.tick(0.5)
	check(near(units.target.health:Share(), 0.2), "the target's bar in a fight")
	for _, unit in ipairs({ "player", "target" }) do
		local cast = units[unit].cast
		game.units[unit].cast = { name = "Shadow Bolt", whole = 3, left = 1.4, locked = unit == "target" }
		game.fire("UNIT_SPELLCAST_START", unit)
		game.tick(0.5)
		check(cast:IsVisible() and cast:GetAlpha() == 1 and cast.name._.words == "Shadow Bolt" and cast.time._.words == "1.4", "the cast bar of " .. unit)
		game.units[unit].cast = nil
		game.fire(unit == "player" and "UNIT_SPELLCAST_STOP" or "UNIT_SPELLCAST_INTERRUPTED", unit)
		check(cast:IsVisible(), "a cast bar gone at once")
		game.tick(1)
		check(not cast:IsVisible(), "a cast bar that stays")
	end
	-- Your own cast: red when somebody interrupted it, also when the game says it failed first; grey and gone sooner when it failed by itself.
	local cast = units.player.cast
	for _, how in ipairs({ { nil, "locked", "Failed" }, { game.hide("Creature-1"), "stopped", "Interrupted" }, { "Creature-1", "stopped", "Interrupted", true }, { "Player-1", "locked", "Failed" } }) do
		game.units.player.cast = { name = "Shadow Bolt", whole = 3, left = 1.4 }
		game.fire("UNIT_SPELLCAST_START", "player")
		game.tick(0.5)
		game.units.player.cast = nil
		if how[4] then
			game.fire("UNIT_SPELLCAST_FAILED", "player", "Cast-1", 1)
		end
		game.fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-1", 1, how[1])
		game.fire("UNIT_SPELLCAST_STOP", "player", "Cast-1", 1)
		check(cast.name._.words == how[3] and cast.why.colours == how[2], "a cast that ended as " .. how[3])
		game.tick(0.27)
		check(cast:IsVisible() == (how[3] ~= "Failed"), "how long a cast stays that ended as " .. how[3])
		game.tick(1)
	end
	S.Set("player", "width", 320)
	check(near((select(3, game.rect(units.player))) * 1.2, 288), "a frame changed its size in a fight")
	Target(nil)
	game.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
	Target(enemy)
	game.actions[3].usable, game.actions[3].noPower, game.actions[4].cooling = false, true, true
	game.fire("SPELL_UPDATE_COOLDOWN")
	game.fire("ACTIONBAR_SLOT_CHANGED", 3)
	MainActionBar.actionButtons[3]:UpdateUsable()
	MainActionBar.actionButtons[4].cooldown._.scripts.OnCooldownDone(MainActionBar.actionButtons[4].cooldown)
	ActionButton_UpdateRangeIndicator(MainActionBar.actionButtons[1], true, false)
	ActionButtonSpellAlertManager:ShowAlert(MainActionBar.actionButtons[2])
	MainActionBar.actionButtons[5]._.scripts.OnMouseDown(MainActionBar.actionButtons[5])
	MainActionBar.actionButtons[5]:SetButtonState("NORMAL")
	game.tick(0.5)
	check(MainActionBar.actionButtons[2].alert:IsShown(), "no light for a spell to use now")
	ActionButtonSpellAlertManager:HideAlert(MainActionBar.actionButtons[2])
	check(not MainActionBar.actionButtons[2].alert:IsShown(), "a light that stays")
	SlashCmdList.THEINTERFACEPOD()
	check(not UI.editing and game.said, "move mode opened in a fight")
	game.fight(false)
	check(near((select(3, game.rect(units.player))) * 1.2, 320), "a change made in a fight was lost")
	S.Reset("player")
	enemy.health = 620
	game.fire("UNIT_FACTION", "nameplate2")
	table.remove(game.plates)
	table.remove(game.plates)
	Target(nil)
end

-- A party, a pet and a focus.
game.units.pet = { name = "Razor", level = 51, health = 91, max = 100, power = 60, powerMax = 100, powerType = "FOCUS" }
game.units.focus = enemy
for i, class in ipairs({ "WARRIOR", "PRIEST", "MAGE", "DRUID" }) do
	game.units["party" .. i] = { name = "Friend " .. i, class = class, player = true, health = 60 + i, max = 100, power = 10, powerMax = 20, leader = i == 1, offline = i == 3, far = i == 4, debuffs = { {} } }
end
game.fire("UNIT_PET", "player")
game.fire("PLAYER_FOCUS_CHANGED")
game.fire("GROUP_ROSTER_UPDATE")
Target(game.units.party1)
check(units.party2:IsVisible() and units.party3.content:GetAlpha() == UI.Look.dimmed and units.party4.content:GetAlpha() == UI.Look.dimmed, "the party")
check(units.party3:GetAlpha() == 1 and units.party3.panel:GetAlpha() == 1, "the background of someone offline can be seen through")
Target(game.units.party3)
check(units.target.health:GetAlpha() == UI.Look.dimmed and units.target:GetAlpha() == 1 and units.target.disc:GetAlpha() == 1, "a target who is offline")
Target(game.units.party1)
check(units.party1.chosen:GetAlpha() == 1 and units.party2.chosen:GetAlpha() == 0, "the chosen party member")
check(units.party3.number._.words == "Offline", "someone offline")

-- A hunter's pet: a face when it isn't happy. Then your target's target, which nobody tells about when it changes.
for mood, picture in ipairs({ "Unhappy", "Uneasy", false }) do
	game.units.pet.mood = mood
	game.fire("UNIT_HAPPINESS", "pet")
	local circle = units.pet.circles.mood
	check(circle:IsShown() == (picture ~= false) and (not picture or tostring(circle.mark._.picture):find(picture)), "the pet's mood " .. mood)
end
at(units.pet.circles.level, 1262 + 25 - 16.26 - 9, 1164.5 - 16.26 - 9, 18, 18, "the pet's level")
game.units.pet.mood = 1
game.fire("UNIT_HAPPINESS", "pet")
S.Set("pet", "mood", false)
check(not units.pet.circles.mood:IsShown(), "a mood that is turned off")
S.Reset("pet")
game.units.pet.mood = nil
for _, secret in ipairs({ false, true }) do
	game.secret = secret
	local ofTarget, drawn = units.targettarget, 0
	local draw = SetPortraitTexture
	SetPortraitTexture = function(texture, unit)
		drawn = drawn + (unit == "targettarget" and 1 or 0)
		draw(texture, unit)
	end
	game.units.targettarget = { name = "Morrag", guid = "Player-2", player = true, class = "WARRIOR", health = 40, max = 100, power = 1, powerMax = 2, powerType = "RAGE" }
	game.drive()
	game.tick(0.6)
	check(ofTarget:IsVisible() and ofTarget.name._.words == "Morrag" and near(ofTarget.health:Share(), 0.4), "your target's target")
	check(ofTarget.name._.tint[1] == 1 and ofTarget.name._.tint[2] == 1 and not ofTarget.ring, "the name of your target's target isn't white")
	drawn = 0
	game.units.targettarget.health = 30
	game.tick(1)
	check(near(ofTarget.health:Share(), 0.3) and (secret or drawn == 0), "your target's target doesn't follow")
	game.units.targettarget = { name = "Elsin", guid = "Player-3", player = true, class = "PRIEST", health = 90, max = 100, power = 1, powerMax = 2, powerType = "MANA" }
	game.tick(0.6)
	check(ofTarget.name._.words == "Elsin" and drawn > 0, "someone else as your target's target")
	game.units.targettarget = nil
	game.drive()
	game.tick(0.6)
	check(not ofTarget:IsVisible(), "a target's target that is gone")
	SetPortraitTexture = draw
end
game.secret = false

-- Experience: there after a gain and for the mouse, with the rested bonus and the finished quests, and gone at the highest level.
do
	local holder, meter, bar, words = parts.xp.holder, nil, nil, nil
	local marks = {}
	for _, o in ipairs(game.made) do
		if o._.kind == "StatusBar" and o._.parent and o._.parent._.parent == holder then
			meter, bar = o, o._.parent
		end
	end
	for _, o in ipairs(game.made) do
		if o._.parent == meter and o.at then
			marks[#marks + 1] = o
		elseif o._.parent and o._.parent._.parent == meter.over then
			words = o
		end
	end
	local rested, quests, gained = unpack(marks)
	at(meter, 26, 1440 - 5 - 14, 3440 - 52, 14, "the experience bar")
	at(bar, 24, 1440 - 3 - 18, 3440 - 48, 18, "the border of the experience bar")
	check(bar:GetAlpha() == 0 and near(meter._.value * 1000, 380), "the experience bar shows with nothing gained")
	game.rested, game.quests = 200, { { header = true }, { xp = 50, done = true, ready = true }, { xp = 30, done = true, ready = true },
		{ xp = 400 }, { xp = 7, ready = true }, { xp = 9, done = true }, { xp = 11, done = true, ready = true, task = true },
		{ xp = 13, done = true, ready = true, hidden = true }, { xp = 17, done = true, ready = true, internal = true } }
	game.fire("UPDATE_EXHAUSTION")
	game.fire("QUEST_LOG_UPDATE")
	game.tick(1)
	check(bar:GetAlpha() == 0 and near(rested.at * 1000, 580) and near(quests.at * 1000, 460), "the rested bonus or the finished quests are wrong")
	game.xp, game.rested = 500, 80
	game.fire("PLAYER_XP_UPDATE", "player")
	game.tick(0.25)
	check(near(gained.at * 1000, 500) and near(meter._.value * 1000, 380), "what was gained isn't there first")
	game.tick(1.3)
	check(bar:GetAlpha() == 1 and words._.parent:GetAlpha() == 0 and near(meter._.value * 1000, 500) and near(rested.at * 1000, 580), "the bar doesn't run into what was gained")
	check(words:GetText() == "Lvl " .. game.units.player.level .. " · 500 / 1,000 (50%)", "the bar says " .. words:GetText())
	game.tick(12)
	check(bar:GetAlpha() == 1, "the experience bar goes too soon")
	game.tick(4)
	check(bar:GetAlpha() == 0, "the experience bar stays")
	game.over = holder
	game.tick(0.6)
	check(bar:GetAlpha() == 1 and words._.parent:GetAlpha() == 1, "the mouse doesn't show the experience bar and its words")
	game.over = nil
	game.tick(1.2)
	check(bar:GetAlpha() == 0 and words._.parent:GetAlpha() == 0, "the experience bar stays after the mouse")

	-- A new level: full first, then from nothing to what is left. The level comes a moment before the rest.
	game.units.player.level = game.units.player.level + 1
	game.fire("PLAYER_LEVEL_UP")
	game.xp, game.rested = 100, 950
	game.fire("PLAYER_XP_UPDATE", "player")
	game.tick(1.4)
	check(near(meter._.value, 1) and meter.spark:GetAlpha() == 0, "the bar doesn't fill up at a new level")
	game.tick(0.3)
	check(meter._.value < 0.05, "the bar doesn't start again at a new level")
	game.tick(1.2)
	check(near(meter._.value * 1000, 100) and rested.at == 1 and words:GetText():find("^Lvl " .. game.units.player.level), "the bar isn't right after a new level")
	S.Set("xp", "height", 20)
	check(near(select(4, pixels(meter)), 20), "the experience bar's height")
	S.Reset("xp")
	game.maxLevel = true
	game.fire("PLAYER_XP_UPDATE", "player")
	game.tick(0.2)
	check(not holder:IsShown(), "an experience bar at the highest level")
	game.maxLevel, game.quests, game.xp, game.rested = false, {}, nil, nil
	S.Reset("xp")
end
game.mail = true
game.fire("UPDATE_PENDING_MAIL")
game.fire("ZONE_CHANGED")
game.dungeon = { "Deadmines", 5 }
game.fire("ZONE_CHANGED_NEW_AREA")
game.dungeon = nil
game.units.party2.at = { 50, 20 }
game.over = Minimap:GetParent()
game.tick(1)
game.over = nil

-- The other small bars: the pet's, and totems, of which one is down.
PetActionBar:Show()
MultiCastActionBarFrame:Show()
game.totems[2] = "24"
game.fire("PLAYER_TOTEM_UPDATE", 2)
check(MultiCastSlotButton2.down:GetAlpha() == 1 and MultiCastSlotButton1.down:GetAlpha() == 0, "the totem that is down")
do
	local x, _, w = pixels(parts.smallbar.holder)
	check(w > 400 and near(x + w / 2, 1720), "the small bars side by side")
end
MultiCastActionBarFrame:Hide()

-- The box to type in has the channel's colour around it, and white words.
do
	local box, white, coloured = ChatFrame1EditBox, UI.Look.Colour("lit"), nil
	box.channel = "GUILD"
	box:UpdateHeader()
	for _, o in ipairs(game.made) do
		coloured = coloured or o._.kind == "Texture" and tostring(o._.picture):find("Outline") and near(o._.tint[2], UI.Look.message.GUILD[2]) and o._.tint[1] == UI.Look.message.GUILD[1]
	end
	check(coloured and box._.tint[1] == white[1], "the box to type in doesn't follow the channel")
	local words = UI.Look.font.chat
	for _, text in ipairs({ box, box.header, box.headerSuffix, box.languageHeader, box.NewcomerHint, box.prompt }) do
		check(words.file:find(text._.file, 1, true) and text._.size == words.size and text._.flags == "", "the box to type in has other letters than the messages")
	end
end

-- The side bars: 5 and 6 on the right, 7 and 8 on the left, the first of each at the screen's edge.
for _, bar in ipairs({ MultiBarLeft, MultiBar5, MultiBar6, MultiBar7 }) do
	bar:Show()
end
S.Set("sideright", "on", true)
S.Set("sideleft", "on", true)
do
	local five, six, seven, eight = pixels(MultiBarLeft.actionButtons[1]), pixels(MultiBar5.actionButtons[1]), pixels(MultiBar6.actionButtons[1]), pixels(MultiBar7.actionButtons[1])
	check(near(five, 3440 - 24 - 4 - 36) and six < five and near(seven, 28) and eight > seven and eight < 200, "the side bars are on the wrong side")
	check(MultiBarLeft.actionButtons[1].way == "LEFT" and MultiBar6.actionButtons[1].way == "RIGHT", "the side bars' flyouts open over the edge of the screen")
end
S.Reset()

-- The game's red messages are gone, but not the yellow ones.
do
	local function say(event) game.told = nil; game.fire(event, 1, "words"); return game.told end
	check(not say("UI_ERROR_MESSAGE") and say("UI_INFO_MESSAGE"), "a red message is there, or the yellow ones are gone too")
	S.Set("hud", "errors", true)
	check(say("UI_ERROR_MESSAGE"), "the red messages can't be turned on")
	S.Reset("hud")
	check(not say("UI_ERROR_MESSAGE"), "the red messages stay on")
	UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
	check(not say("UI_ERROR_MESSAGE"), "a macro brings the red messages back")
end

-- The game's tooltip: at the bottom right in our look, without its health bar, and players in their class's colour.
do
	local tip = GameTooltip
	local function say(unit)
		GameTooltip_SetDefaultAnchor(tip)
		tip:Say({ { "Morrag", 0, 1, 0, kind = Enum.TooltipDataLineType.UnitName, unitToken = unit }, { "Level 52 Orc Warrior" } })
		return tip.lines[1]._.tint
	end
	game.units.friend, game.units.beast = { name = "Morrag", class = "WARRIOR", player = true }, { name = "Boar" }
	local class = C_ClassColor.GetClassColor("WARRIOR")
	check(say("friend")[1] == class.r, "a player's name isn't in the colour of their class")
	check(tip.lines[2]._.tint[1] == 1 and say("beast")[2] == 1 and say(game.hide("friend"))[2] == 1 and say()[2] == 1, "a colour was changed that isn't a player's name")
	local left, top, width, height = pixels(tip)
	check(near(left + width, 3440 - 24) and near(top + height, 1440 - 24), "the tooltip isn't at the bottom right")
	local line = tip.lines[2]
	check(line._.file == "Roboto-Regular.ttf" and near(select(4, pixels(line)), 14) and tip.lines[1]._.file == "Roboto-Medium.ttf", "the tooltip's words aren't ours")
	check(tip.NineSlice:GetAlpha() == 0 and tip.StatusBar:GetAlpha() == 0, "the game's box or its health bar shows")

	local function panels(frame)
		local count = 0
		for _, o in ipairs(game.made) do
			if o._.parent and o._.parent._.parent == frame and tostring(o._.picture):find("Panel") and o:IsVisible() then
				count = count + 1
			end
		end
		return count
	end
	check(panels(tip) == 1, "the tooltip has no panel")
	SharedTooltip_SetBackdropStyle(tip, nil, true)
	check(panels(tip) == 0, "a tooltip inside another has a panel of its own")
	SharedTooltip_SetBackdropStyle(tip)
	SharedTooltip_SetBackdropStyle(tip)
	check(panels(tip) == 1, "the panel doesn't come back, or comes twice")
	local late, closed = game.tooltip("LateTooltip"), game.tooltip("ClosedTooltip")
	closed._.forbidden = true
	SharedTooltip_SetBackdropStyle(late)
	SharedTooltip_SetBackdropStyle(closed)
	check(late.NineSlice:GetAlpha() == 0 and closed.NineSlice:GetAlpha() == 1, "one that comes later has the game's look, or a closed one was touched")
	ShoppingTooltip1:Show()
	check(ShoppingTooltip1.CompareHeader.art:GetAlpha() == 0 and panels(ShoppingTooltip1.CompareHeader) == 1, "the heading of a compared item isn't ours")

	S.Set("tooltip", "classColour", false)
	check(say("friend")[2] == 1, "the class colours can't be turned off")
	S.Place("tooltip", "TOPLEFT", 40, -40)
	say("friend")
	local x, y = pixels(tip)
	check(near(x, 40) and near(y, 40), "the tooltip doesn't follow its place")
	S.Set("tooltip", "on", false)
	say("friend")
	check(line._.file == "FRIZQT__.TTF" and line._.size == 12 and tip.NineSlice:GetAlpha() == 1 and tip.StatusBar:GetAlpha() == 1 and panels(tip) == 0 and tip:GetScale() == 1
		and tip._.points.BOTTOMRIGHT[1] == GameTooltipDefaultContainer, "the game's own tooltip doesn't come back")
	S.Reset("tooltip")
	tip:Hide()
	ShoppingTooltip1:Hide()
end

-- No combat text scrolls, and the game's settings for it are kept for whoever wants it back.
do
	local cvars = game.cvars
	check(cvars.enableFloatingCombatText == "0" and cvars.floatingCombatTextDodgeParryMiss_v2 == "0" and not CombatText:IsShown(), "combat text still scrolls")
	check(cvars.floatingCombatTextFloatMode_v2 == "1" and cvars.floatingCombatTextAuras_v2 == nil, "a setting was changed that isn't one of these")
	cvars.floatingCombatTextDodgeParryMiss_v2 = "1"
	game.fire("VARIABLES_LOADED")
	check(cvars.floatingCombatTextDodgeParryMiss_v2 == "0", "settings that come late turn the text on")
	S.Set("hud", "combatText", true)
	check(cvars.enableFloatingCombatText == "1" and cvars.floatingCombatTextDodgeParryMiss_v2 == "1" and cvars.floatingCombatTextCombatDamage_v2 == "0" and CombatText:IsShown(), "the combat text doesn't come back as it was")
	S.Reset("hud")
	check(cvars.enableFloatingCombatText == "0", "the combat text stays on")
end

-- Flyouts: opened for the first time in a fight, when only their pictures can be changed. As large as the slots, on black, and
-- the mouse on them keeps their own bar on the screen, and no other.
do
	local slot, other = MainActionBar.actionButtons[4], MultiBarRight.actionButtons[2]
	check(slot.way == "UP" and other.way == "UP" and not slot.arrow:IsShown() and slot.Arrow:GetAlpha() == 0, "a slot without a flyout has an arrow")
	slot.popup, other.popup = SpellFlyout, SpellFlyout
	slot:UpdateArrowShown()
	other:UpdateArrowShown()
	check(slot.arrow:IsShown() and slot.arrow._.coord[2] == 0, "no arrow up on a slot with a flyout")
	game.over = other
	game.fight(true)
	slot:TogglePopup()
	check(slot.arrow._.coord[2] == 1, "the arrow of an open flyout doesn't point back")
	local x, y, w = pixels(slot)
	local first, last = SpellFlyout.buttons[1], SpellFlyout.buttons[4]
	local a, b, c = pixels(first)
	check(near(a, x) and near(c, w) and b + c < y, "the flyout's buttons aren't as large as the slots")
	check(first.corners and first.NormalTexture:GetAlpha() == 0 and not SpellFlyout.Background.Start._.picture, "the flyout looks like the game's")
	check(near(game.scaleOf(first.Count) * 1000, game.scaleOf(slot.Count) * 1000), "a flyout's numbers have another size than a slot's")
	check(SpellFlyout.buttons[3].icon._.tint[1] == UI.Look.noPower[1] and first.icon._.tint[1] == 1, "the colour of a spell in a flyout without enough power")
	local tray
	for _, o in ipairs(game.made) do
		tray = tray or o._.parent == SpellFlyout.Background and o._.picture and o
	end
	local left, top, wide, high = pixels(tray)
	local _, high1 = pixels(last)
	check(near(left, x - 4) and near(wide, w + 8) and near(top, high1 - 4) and near(top + high, b + c + 4), "the black around a flyout")
	slot:TogglePopup()
	game.fight(false)
	check(not SpellFlyout:IsShown(), "the flyout stays open")

	Target(nil)
	game.over = SpellFlyout
	game.tick(1)
	check(MultiBarRight:GetAlpha() == 0 and MainActionBar:GetAlpha() == 0, "a closed flyout shows a bar")
	game.over = parts.barright.holder
	game.tick(1)
	other:TogglePopup()
	game.over = SpellFlyout
	game.tick(1)
	check(MultiBarRight:GetAlpha() == 1 and MultiBarBottomRight:GetAlpha() == 0 and MainActionBar:GetAlpha() == 0, "the mouse on a flyout doesn't keep its bar, or keeps another")
	game.over = nil
	game.tick(1)
	check(MultiBarRight:GetAlpha() == 0, "a bar stays when the mouse leaves its flyout")
	other:TogglePopup()

	-- The bars 1 and 2 and the small bar above them show together.
	slot:TogglePopup()
	game.over = SpellFlyout
	game.tick(1)
	check(MainActionBar:GetAlpha() == 1 and PetActionBar:GetAlpha() == 1, "the small bar goes while the mouse is on a flyout of the bar under it")
	slot:TogglePopup()
	game.over = nil

	-- A bar at the top of the screen opens its flyouts down.
	S.Set("barright", "point", "TOP")
	S.Set("barright", "y", -40)
	check(other.way == "DOWN", "flyouts open over the top of the screen")
	S.Reset("barright")
	check(other.way == "UP", "flyouts keep the way of the bar's old place")

	-- The spellbook has the same flyout, at the size it comes with.
	local book = CreateFrame("Button", nil, UIParent)
	book:SetPoint("CENTER")
	book:SetSize(40, 40)
	function book:GetPopupDirection() return "RIGHT" end
	SpellFlyout:AttachToButton(book)
	check(SpellFlyout:GetScale() == 1, "the spellbook's flyouts are as large as the action bars'")
	SpellFlyout:Hide()
	check(SpellFlyout:GetScale() == 1.5, "a flyout that a fight starts with has the spellbook's size")

	-- The totem bar's own flyout.
	MultiCastActionBarFrame:Show()
	MultiCastFlyoutFrame_ToggleFlyout(MultiCastFlyoutFrame, "slot", MultiCastSlotButton2)
	local _, _, totem = pixels(MultiCastFlyoutFrame.buttons[2])
	local _, _, under = pixels(MultiCastSlotButton2)
	check(near(totem, under) and not MultiCastFlyoutFrame.top._.picture and MultiCastFlyoutFrame.buttons[2].icon._.coord[1] == 0.08, "the totems to choose from: " .. totem .. " " .. under)
	check(not MultiCastFlyoutFrame.buttons[1].icon._.coord, "the picture for no totem was cut")
	game.over = MultiCastFlyoutFrame
	game.tick(1)
	check(MultiCastActionBarFrame:GetAlpha() == 1, "the totem bar goes while the mouse is on its flyout")
	game.over = nil
	MultiCastFlyoutFrame:Hide()
	MultiCastActionBarFrame:Hide()
	game.tick(1)
end

-- Chat.
ChatFrame1EditBox._.scripts.OnEditFocusGained(ChatFrame1EditBox)
game.tick(0.5)
ChatFrame1EditBox._.scripts.OnEditFocusLost(ChatFrame1EditBox)
-- It goes 5 seconds later, and can be seen going. The words have an outline as soon as it starts to.
local function outlined()
	for _, o in ipairs(game.made) do
		if o._.kind == "FontString" and o._.size == 16 and o._.file == "Roboto-Regular.ttf" and o:IsVisible() and o._.words ~= "" then
			return o._.flags ~= ""
		end
	end
end
ChatFrame1:AddMessage("words to look at")
game.tick(4.5)
check(parts.chat.back:GetAlpha() == 1 and outlined() == false, "the chat's background goes too early")
game.tick(0.9)
local half = parts.chat.back:GetAlpha()
check(half > 0.2 and half < 0.8 and outlined(), "the chat's background doesn't fade: " .. half)
game.tick(1)
check(parts.chat.back:GetAlpha() == 0, "the chat's background stays")
game.over = parts.chat.holder
game.tick(0.25)
half = parts.chat.back:GetAlpha()
check(half > 0.2 and half < 0.9 and outlined(), "the chat's background doesn't fade in: " .. half)
game.tick(0.4)
check(parts.chat.back:GetAlpha() == 1 and outlined() == false, "the chat's background isn't there for the mouse")
game.over = nil
game.tick(7)
check(parts.chat.back:GetAlpha() == 0, "the chat's background stays after the mouse")
check(GetCVar("showTimestamps") == "none", "the game writes the time as well")
local function said(words)
	for _, o in ipairs(game.made) do
		if o._.kind == "FontString" and o._.words == words and o:IsVisible() then
			return o
		end
	end
end
ChatFrame1:AddMessage("first")
game.tick(1)
ChatFrame1:AddMessage("|cffc69b6dMorrag|r: hello", 1, 1, 1, ChatTypeInfo.GUILD.id)
game.tick(0.1)
check(said("|cffdcb38cMorrag|r: hello"):GetAlpha() < 0.5, "a new message doesn't fade in")
game.tick(1)
local hello = said("|cffdcb38cMorrag|r: hello")
check(hello:GetAlpha() > 0.99 and near(hello._.tint[2], UI.Look.message.GUILD[2]), "a message's colour")
check(parts.chat.back:GetAlpha() == 0, "a message brings the chat's background back")
ChatFrame1:AddMessage(game.hide("Someone: something hidden"), 1, 1, 1, ChatTypeInfo.SAY.id)
for i = 1, 20 do
	ChatFrame1:AddMessage("line " .. i, 1, 1, 1, ChatTypeInfo.SYSTEM.id)
end
game.tick(1)
check(said("line 20") and not said("line 1"), "the newest messages")
game.over = parts.chat.holder
ChatFrame1:SetScrollOffset(18)
ChatFrame1:AddMessage("one more")
game.tick(1)
check(said("1 new message") and said("Someone: something hidden") and not said("one more"), "scrolled back")
ChatFrame1:ScrollToBottom()
game.tick(1)
check(not said("1 new message") and said("one more"), "scrolled to the end")
ChatFrame3:AddMessage("psst")
game.tick(1)
local tab = said("Whispers")
check(tab and near(({ pixels(tab) })[2], 1157), "the tabs")
for _, o in ipairs(game.made) do
	if o.theirs == ChatFrame3Tab then
		check(o.dot:IsShown(), "no sign of words in another window")
		game.click(o)
		check(not o.dot:IsShown() and o.line:IsShown() and ChatFrame3:IsShown(), "the window that was picked")
	end
end
game.tick(1)
check(said("psst"), "the other window's words")
FCF_Tab_OnClick(ChatFrame1Tab)
game.over = nil

-- Move mode. Every option is set to each of its ends in the window's own controls.
SlashCmdList.THEINTERFACEPOD()
local window = TheInterfacePodEdit
check(UI.editing and window:IsVisible(), "move mode doesn't open")
game.tick(1)
local function find(kind, test)
	for _, o in ipairs(game.made) do
		if o._.kind == kind and test(o) then
			return o
		end
	end
end
local function mover(key) return find("Frame", function(o) return o.tag and o.key == key end) end
for _, part in ipairs(S.PARTS) do
	for _, on in ipairs({ false, true }) do
		S.Set(part.key, "on", on)
	end
	for _, option in ipairs(part.options) do
		local values = option.kind == "slider" and { option.low, option.high } or option.kind == "switch" and { not option.default } or {}
		for _, one in ipairs(option.choices or {}) do
			values[#values + 1] = one[1]
		end
		for _, value in ipairs(values) do
			S.Set(part.key, option.key, value)
			game.tick(0.05)
		end
	end
	if part.point then
		local move = mover(part.key)
		check(move:IsVisible(), "nothing to drag for " .. part.key)
		move._.scripts.OnMouseDown(move, "RightButton")
		game.tick(0.1)
		S.Reset(part.key)
	end
end
S.Reset()

-- Dragging: it settles on the grid, on another part's edge, and is saved from the nearest corner.
local function drag(part, dx, dy)
	local move = mover(part)
	local x, y, w, h = game.rect(move)
	game.cursor = { x + w / 2, y + h / 2 }
	move._.scripts.OnMouseDown(move, "LeftButton")
	game.cursor = { x + w / 2 + dx, y + h / 2 + dy }
	game.tick(0.1)
	move._.scripts.OnMouseUp(move)
	return game.rect(parts[part].holder)
end
drag("map", -1800, -600)
check(S.Get("map", "point"):find("LEFT"), "a part on the left is saved from " .. S.Get("map", "point"))
local px, py, pw = game.rect(parts.player.holder)
local cx, cy = game.rect(parts.party.holder)
local nx = drag("party", px + pw + 2 - cx, 200)
check(near(nx, px + pw), "a part doesn't settle on another's edge")
local before = { game.rect(parts.target.holder) }
drag("target", 1, 1)
check(near(before[1], (game.rect(parts.target.holder))), "a click moved a part")

-- A corner of the chosen part.
local move = mover("target")
local handle = move.handles[4]
local l, b, w, h = game.rect(parts.target.holder)
game.cursor = { l + w, b }
handle._.scripts.OnMouseDown(handle)
game.cursor = { l + w * 1.5, b - 20 }
game.tick(0.1)
handle._.scripts.OnMouseUp(handle)
local l2, b2, w2, h2 = game.rect(parts.target.holder)
check(S.Get("target", "scale") == 150 and near(l2, l) and near(b2 + h2, b + h) and near(w2, w * 1.5), "a corner doesn't resize its part")

-- Cancel puts everything back; Done keeps it, and only what is different is saved.
local cancel = find("Button", function(o) return o.label and o.label._ and o.label._.words == "Cancel" end)
game.click(cancel)
check(not UI.editing and not window:IsVisible() and S.Get("target", "scale") == 100 and next(TheInterfacePodDB.parts) == nil, "Cancel kept something")
SlashCmdList.THEINTERFACEPOD()
game.tick(0.5)
S.Set("bars", "slot", 48)
S.Set("menu", "on", true)
S.Set("menu", "show", "always")
check(MicroMenuContainer:IsVisible() and BagsBar:IsVisible() and BagsBar:GetAlpha() == 1, "the menu and bag buttons don't come back")
game.fight(true) -- a fight closes it and keeps the changes
check(not UI.editing and not window:IsVisible() and TheInterfacePodDB.parts.bars.slot == 48, "a fight doesn't close move mode")
game.fight(false)
S.Reset()

-- The pages in The Pod's options: every part and every option is there, and changes what the HUD reads.
local pages = {}
for _, page in ipairs(ThePod.GetAddon("TheInterfacePod").pages) do
	UI.OpenOptions(page.key)
	game.tick(0.5)
	check(ThePodOptions:IsVisible(), "the options don't open on " .. page.key)
	for _, setting in ipairs(page.settings) do
		pages[setting.label] = (pages[setting.label] or 0) + 1
		if setting.set then
			local was = setting.get()
			local value
			if setting.type == "toggle" then
				value = not was
			elseif setting.type == "slider" then
				value = was == setting.low and setting.high or setting.low
			else
				value = setting.values[1][1]
			end
			setting.set(value)
			game.tick(0.05)
			check(setting.get() == value, "not kept: " .. setting.label)
			setting.set(was)
		end
	end
end
for _, part in ipairs(S.PARTS) do
	check(pages[part.name] == 1, "not in the options: " .. part.name)
end
check(next(TheInterfacePodDB.parts) == nil, "something is saved that is as it came")
UI.OpenOptions("hud")
local edit = find("Button", function(o) return o:IsVisible() and o.label and o.label._ and o.label._.words == "Edit" end)
game.click(edit)
game.tick(0.5)
check(UI.editing and not ThePodOptions:IsVisible() and TheInterfacePodEdit:IsVisible(), "the options don't lead to move mode")

-- A hunter has no totems, and the game says nothing about them: the pet's bar has to be there all the same.
game = dofile(POD .. "/tools/test/game.lua")
dofile("tools/test/more.lua")(game)
game.units.player = { name = "Zanju", class = "HUNTER", player = true, level = 52, health = 1, max = 2, power = 1, powerMax = 2, powerType = "MANA", at = { 0, 0 } }
game.load("ThePod", POD)
UI = game.load("TheInterfacePod", ".")
game.login()
PetActionBar:Show()
UI.Parts.Apply("smallbar")
check(#UI.Parts.all.smallbar.bars == 2 and PetActionBar.actionButtons[1].slot and UI.Parts.all.smallbar.backs[1]:IsShown(), "a hunter has no pet bar of ours")
check(MainActionBar.EndCaps:GetAlpha() == 0, "a hunter still has the gryphons")

-- A rogue's combo points: none without one, and the cast bar makes room for them. The game may hide how many there are.
game = dofile(POD .. "/tools/test/game.lua")
dofile("tools/test/more.lua")(game)
game.units.player = { name = "Zanju", class = "ROGUE", player = true, level = 52, health = 1, max = 2, power = 1, powerMax = 2, powerType = "ENERGY", at = { 0, 0 } }
game.load("ThePod", POD)
UI = game.load("TheInterfacePod", ".")
game.login()
local rogue = UI.Units.frames.player
for _, secret in ipairs({ false, true }) do
	game.secret = secret
	for _, step in ipairs({ { 0, 1092 }, { 3, 1112 }, { 5, 1112 }, { 0, 1092 } }) do
		game.combo = step[1]
		game.fire("UNIT_POWER_FREQUENT", "player")
		game.tick(0.1)
		at(rogue.cast, 1352.99, step[2], 164.68, 32, "the cast bar with " .. step[1] .. " combo points")
		for i = 1, 5 do
			check(rogue.points[i]:Share() == (i <= step[1] and 1 or 0), "combo point " .. i .. " of " .. step[1])
		end
	end
end
at(rogue.points, 1352.99, 1092, 164.68, 16, "the combo points")

-- Roboto Mono is drawn from its shapes: at 11 with a shadow, larger with an outline. Words in the other fonts aren't.
local counted, wrong = 0
for _, object in ipairs(game.made) do
	local s = object._
	if s.kind == "FontString" and s.file and (s.flags or "") ~= "" then
		local mono = s.file == "RobotoMono-Medium.ttf"
		counted = counted + (mono and s.size == 11 and 1 or 0)
		wrong = wrong or s.flags ~= (mono and (s.size == 11 and "SLUG" or "OUTLINE, SLUG") or "OUTLINE") and s.file .. " with the flags " .. s.flags
		wrong = wrong or mono and s.size == 11 and object.outlined and not s.shadow and "a number without a shadow"
		wrong = wrong or s.size ~= 11 and s.shadow and "a shadow at " .. s.size
	end
end
check(counted > 0 and not wrong, wrong)
check(UI.Units.frames.pet.healthText._.flags == "SLUG" and UI.Units.frames.pet.healthText._.shadow, "the pet's number")

print("All good: " .. checks .. " checks, " .. #game.made .. " frames, pictures and texts")
