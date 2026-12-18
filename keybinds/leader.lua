-- tmux-like leader key: SUPER+H enters the leader submap, Escape or SUPER+H leaves it
local mainMod = HOST_VARS.mainMod
local step = 40

hl.define_submap("leader", function()
	-- Resize the active window
	hl.bind("ALT + left", hl.dsp.window.resize({ x = -step, y = 0, relative = true }), { repeating = true })
	hl.bind("ALT + right", hl.dsp.window.resize({ x = step, y = 0, relative = true }), { repeating = true })
	hl.bind("ALT + up", hl.dsp.window.resize({ x = 0, y = -step, relative = true }), { repeating = true })
	hl.bind("ALT + down", hl.dsp.window.resize({ x = 0, y = step, relative = true }), { repeating = true })

	-- Exit. kb_options caps:swapescape makes Hyprland see the Escape key as Caps_Lock, so bind both.
	-- ignore_mods so it also works while ALT is still held
	hl.bind("Escape", hl.dsp.submap("reset"), { ignore_mods = true })
	hl.bind("Caps_Lock", hl.dsp.submap("reset"), { ignore_mods = true })
	hl.bind(mainMod .. " + H", hl.dsp.submap("reset"))
end)

hl.bind(mainMod .. " + H", hl.dsp.submap("leader"))
