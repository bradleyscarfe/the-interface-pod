--[[
Anim: everything that moves, by The Pod's animations. Every change slows down at its end, and the durations are in Look.
With "Animations" off in The Pod's options, a change lands at once.

	Anim.Fade(frame, 0.5)                                  -- from the alpha it has now; can have a duration, done and even too
	Anim.Run(frame, "slide", 0.2, function(t) end, done)   -- t goes from 0 to 1; a new run of the same kind replaces the old one
	                                                       -- a last "true" keeps it even
	Anim.Stop(frame, "slide")
]]

local _, UI = ...
local Pod = ThePod

local Anim = { Stop = Pod.Anim.Stop }
UI.Anim = Anim

local function Ease(t)
	return 1 - (1 - t) ^ 3
end

local function Even(t)
	return t
end

function Anim.Run(owner, kind, duration, step, done, even)
	if Pod.HasMotion() and duration > 0 then
		step(0)
	end
	Pod.Anim.Tween(owner, kind, duration, function(_, t) step(t) end, nil, done and function() done() end, even and Even or Ease)
end

function Anim.Fade(frame, to, duration, done, even)
	local from = frame.fadeAlpha or frame:GetAlpha()
	Anim.Run(frame, "fade", duration or UI.Look.motion[to > from and "show" or "hide"], function(t)
		frame.fadeAlpha = from + (to - from) * t
		frame:SetAlpha(frame.fadeAlpha)
	end, done, even)
end
