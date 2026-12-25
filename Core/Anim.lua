--[[
Anim: everything that moves. One frame drives all of it and sleeps when nothing is moving; every change slows down
at its end, and the durations are in Look. With "Animations" off, a change lands at once.

	Anim.Fade(frame, 0.5)                                  -- from the alpha it has now
	Anim.Run(frame, "slide", 0.2, function(t) end, done)   -- t goes from 0 to 1; a new run of the same kind replaces the old one
	                                                       -- a last "true" keeps it even
]]

local _, UI = ...

local Anim = {}
UI.Anim = Anim

local playing = {}
local driver = CreateFrame("Frame")
driver:Hide()

local function Ease(t)
	return 1 - (1 - t) ^ 3
end

driver:SetScript("OnUpdate", function(self, elapsed)
	local ended
	for owner, kinds in pairs(playing) do
		for kind, run in pairs(kinds) do
			run.passed = run.passed + elapsed
			local t = math.min(1, run.passed / run.duration)
			run.step(run.even and t or Ease(t))
			if t == 1 and kinds[kind] == run then
				kinds[kind] = nil
				if run.done then
					ended = ended or {}
					ended[#ended + 1] = run.done
				end
			end
		end
		if not next(kinds) then
			playing[owner] = nil
		end
	end
	for _, done in ipairs(ended or {}) do
		done()
	end
	if not next(playing) then
		self:Hide()
	end
end)

function Anim.Stop(owner, kind)
	if playing[owner] then
		playing[owner][kind] = nil
	end
end

function Anim.Run(owner, kind, duration, step, done, even)
	if not UI.Settings.Get("hud", "motion") or duration <= 0 then
		Anim.Stop(owner, kind)
		step(1)
		if done then
			done()
		end
		return
	end
	playing[owner] = playing[owner] or {}
	playing[owner][kind] = { passed = 0, duration = duration, step = step, done = done, even = even }
	step(0)
	driver:Show()
end

function Anim.Fade(frame, to, duration, done)
	local from = frame.fadeAlpha or frame:GetAlpha()
	Anim.Run(frame, "fade", duration or UI.Look.motion[to > from and "show" or "hide"], function(t)
		frame.fadeAlpha = from + (to - from) * t
		frame:SetAlpha(frame.fadeAlpha)
	end, done)
end
