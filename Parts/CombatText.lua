--[[
CombatText: turns off all of the game's floating combat text: damage and healing over others, and what scrolls beside your own
character. The game has a setting for each kind of it. What a character had is saved, and comes back with our option.
]]

local _, UI = ...

local MAIN = "enableFloatingCombatText"
local KINDS = { MAIN }
for _, kind in ipairs({ "CombatDamage", "CombatLogPeriodicSpells", "CombatHealing", "CombatHealingAbsorbTarget", "CombatHealingAbsorbSelf", "SpellMechanics", "SpellMechanicsOther",
	"PetMeleeDamage", "PetSpellDamage", "DodgeParryMiss", "DamageReduction", "RepChanges", "Reactives", "FriendlyHealers", "CombatState", "ComboPoints", "LowManaHealth", "EnergyGains",
	"PeriodicEnergyGains", "HonorGains", "Auras" }) do
	table.insert(KINDS, "floatingCombatText" .. kind .. "_v2")
end

local function Apply()
	local all = TheInterfacePodDB.combatText or {}
	TheInterfacePodDB.combatText = all
	local me = UnitName("player") .. "-" .. GetRealmName()
	local on = UI.Settings.Get("hud", "combatText")
	if on then
		for kind, value in pairs(all[me] or {}) do
			SetCVar(kind, value)
		end
		all[me] = nil
	else
		for _, kind in ipairs(KINDS) do
			local value = GetCVar(kind) -- nothing, if this version of the game doesn't have it
			if value and value ~= "0" then
				all[me] = all[me] or {}
				all[me][kind] = value
				SetCVar(kind, "0")
			end
		end
	end
	-- What is scrolling at this moment goes too.
	if CombatText then
		CombatText:SetShown(on)
	end
end

UI.OnLogin(function()
	Apply()
	-- A character's own settings can come from the game's server only after that.
	UI.RegisterEvent("VARIABLES_LOADED", Apply)
end)
UI.RegisterMessage("SETTINGS", function(_, part, key)
	if not part or part == "hud" and (not key or key == "combatText") then
		Apply()
	end
end)
