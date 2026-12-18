-- tmux-like leader key: leaderKey (default mainMod + H) enters the leader submap,
-- Escape or the leader key again leaves it
local leaderKey = HOST_VARS.leaderKey or (HOST_VARS.mainMod .. " + H")
local mod = HOST_VARS.resizeMod or "ALT"
local step = HOST_VARS.resizeStep or 40

hl.define_submap("leader", function()
	-- Resize the active window
	hl.bind(mod .. " + left", hl.dsp.window.resize({ x = -step, y = 0, relative = true }), { repeating = true })
	hl.bind(mod .. " + right", hl.dsp.window.resize({ x = step, y = 0, relative = true }), { repeating = true })
	hl.bind(mod .. " + up", hl.dsp.window.resize({ x = 0, y = -step, relative = true }), { repeating = true })
	hl.bind(mod .. " + down", hl.dsp.window.resize({ x = 0, y = step, relative = true }), { repeating = true })

	-- Exit. kb_options caps:swapescape makes Hyprland see the Escape key as Caps_Lock, so bind both.
	-- ignore_mods so it also works while resizeMod is still held
	hl.bind("Escape", hl.dsp.submap("reset"), { ignore_mods = true })
	hl.bind("Caps_Lock", hl.dsp.submap("reset"), { ignore_mods = true })
	hl.bind(leaderKey, hl.dsp.submap("reset"))
end)

hl.bind(leaderKey, hl.dsp.submap("leader"))
