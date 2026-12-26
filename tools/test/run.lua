-- Loads The Pod and the addon in The Pod's stand-in for the game and uses all of it. Usage, from the repo's root:
-- lua5.1 tools/test/run.lua (The Pod is in a folder the-pod beside this one, or where THE_POD says)
local POD = os.getenv("THE_POD") or "../the-pod"
local game = dofile(POD .. "/tools/test/game.lua")
local checks = 0
local function check(ok, what)
	checks = checks + 1
	if not ok then
		error(what, 2)
	end
end
local function near(a, b) return math.abs(a - b) < 0.6 end

game.units.player = { name = "Zanju", class = "ROGUE", player = true, level = 52, health = 2684, max = 3312, power = 80, powerMax = 100, powerType = "ENERGY",
	buffs = { {}, {}, { count = 3 } }, debuffs = { { kind = "Curse" } } }
for i = 1, 40 do
	game.actions[i] = {}
end
-- Saved by the version that had the theme and the animations itself: The Pod goes on with them.
TheInterfacePodDB = { version = 1, parts = { hud = { light = true, motion = false }, bars = { slot = 44 } } }
game.load("ThePod", POD)
local UI = game.load("TheInterfacePod", ".")
local S = UI.Settings
check(ThePod.GetTheme() == "light" and not ThePod.HasMotion() and UI.Settings.Get("bars", "slot") == 44, "what was chosen before is lost")
check(UI.Look.Colour("surface")[1] > 0.9, "the HUD isn't light with The Pod's theme")
TheInterfacePodDB.parts.bars, TheInterfacePodDB.parts.hud = nil, nil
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

-- By default the player's frame is in the top left corner, there only in a fight or with a target.
local left, bottom, width, height = game.rect(units.player)
check(left == 24 and near(bottom + height, game.height - 24) and width == 280, "the player is not in the top left corner")
check(parts.player.holder:GetAlpha() == 0, "the player's frame shows with nothing to do")
check(not units.target:IsVisible(), "a target's frame without a target")

local enemy = { name = "Burning Blade Cultist", class = "WARLOCK", level = 58, enemy = true, health = 620, max = 1000, power = 90, powerMax = 100, rank = "elite", mark = 8,
	threat = 3, debuffs = { { kind = "Magic" }, {} }, buffs = { {} } }
local function Target(who)
	game.units.target = who
	game.fire("PLAYER_TARGET_CHANGED")
	game.tick(0.6)
end
for _, secret in ipairs({ false, true }) do
	game.secret = secret
	Target(enemy)
	check(units.target:IsVisible() and parts.player.holder:GetAlpha() == 1, "no frames with a target")
	check(units.target.number._.words == "62%", "the target's health reads " .. tostring(units.target.number._.words))
	check(units.target.name._.words == enemy.name, "the target's name")
	check(near(units.target.health:Share(), 0.62), "the target's bar")

	-- A whole fight: nothing clickable may be touched, and changes of settings wait for its end.
	game.units.nameplate1 = enemy
	local plate = game.plate("nameplate1", 100, 200)
	check(plate.UnitFrame:GetAlpha() == 0, "the game's own nameplate shows")
	game.units.nameplate2 = { name = "Innkeeper", role = "Innkeeper", health = 1, max = 1 }
	game.plate("nameplate2", -200, 200)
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
		local cast = parts[unit == "player" and "cast" or "targetcast"].cast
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
	S.Set("player", "width", 320)
	check(near((select(3, game.rect(units.player))), 280), "a frame changed its size in a fight")
	Target(nil)
	game.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
	Target(enemy)
	game.actions[3].usable, game.actions[3].noPower, game.actions[4].cooling = false, true, true
	game.fire("SPELL_UPDATE_COOLDOWN")
	game.fire("ACTIONBAR_SLOT_CHANGED", 3)
	MainActionBar.actionButtons[3]:UpdateUsable()
	MainActionBar.actionButtons[4].cooldown._.scripts.OnCooldownDone(MainActionBar.actionButtons[4].cooldown)
	ActionButton_UpdateRangeIndicator(MainActionBar.actionButtons[1], true, false)
	game.tick(0.5)
	SlashCmdList.THEINTERFACEPOD()
	check(not UI.editing and game.said, "move mode opened in a fight")
	game.fight(false)
	check(near((select(3, game.rect(units.player))), 320), "a change made in a fight was lost")
	S.Reset("player")
	enemy.health = 620
	game.fire("UNIT_FACTION", "nameplate2")
	table.remove(game.plates)
	table.remove(game.plates)
	Target(nil)
end

-- A party, a pet and a focus.
game.units.pet = { name = "Razor", health = 91, max = 100 }
game.units.focus = enemy
for i, class in ipairs({ "WARRIOR", "PRIEST", "MAGE", "DRUID" }) do
	game.units["party" .. i] = { name = "Friend " .. i, class = class, player = true, health = 60 + i, max = 100, power = 10, powerMax = 20, leader = i == 1, offline = i == 3, far = i == 4, debuffs = { {} } }
end
game.fire("UNIT_PET", "player")
game.fire("PLAYER_FOCUS_CHANGED")
game.fire("GROUP_ROSTER_UPDATE")
Target(game.units.party1)
check(units.party2:IsVisible() and units.party3:GetAlpha() == UI.Look.dimmed and units.party4:GetAlpha() == UI.Look.dimmed, "the party")
check(units.party1.chosen:GetAlpha() == 1 and units.party2.chosen:GetAlpha() == 0, "the chosen party member")
check(units.party3.number._.words == "Offline", "someone offline")

-- Experience, then the highest level with and without a reputation.
game.rested = 200
game.fire("UPDATE_EXHAUSTION")
game.xp = 500
game.fire("PLAYER_XP_UPDATE", "player")
game.tick(1)
game.maxLevel = true
game.fire("UPDATE_FACTION")
check(not parts.xp.holder:IsShown(), "an experience bar at the highest level")
game.faction = { name = "Orgrimmar", reaction = 6, currentStanding = 9000, currentReactionThreshold = 9000, nextReactionThreshold = 21000 }
game.fire("UPDATE_FACTION")
check(parts.xp.holder:IsShown(), "no reputation bar")
game.mail = true
game.fire("UPDATE_PENDING_MAIL")
game.fire("ZONE_CHANGED")
game.over = Minimap
game.tick(1)
game.over = nil
ChatFrame1EditBox._.scripts.OnEditFocusGained(ChatFrame1EditBox)
game.tick(0.5)
ChatFrame1EditBox._.scripts.OnEditFocusLost(ChatFrame1EditBox)
game.tick(40)
check(parts.chat.panel:GetAlpha() == 0, "the chat's background stays")
ChatFrame1:AddMessage("hello")
game.tick(1)
check(parts.chat.panel:GetAlpha() == 1, "the chat's background doesn't come back")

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
local cx, cy = game.rect(parts.cast.holder)
local nx = drag("cast", px + pw + 2 - cx, 200)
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
S.Set("hud", "glass", 0)
S.Set("bars", "slot", 48)
S.Set("menu", "show", "always")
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

print("All good: " .. checks .. " checks, " .. #game.made .. " frames, pictures and texts")
