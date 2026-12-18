-- tmux-like leader key: leaderKey (default mainMod + H) enters the leader submap,
-- Escape or the leader key again leaves it
local leaderKey = HOST_VARS.leaderKey or (HOST_VARS.mainMod .. " + H")
local mod = HOST_VARS.resizeMod or "ALT"
local step = HOST_VARS.resizeStep or 40

hl.define_submap("leader", function()
	-- Resize the active window, only taking space from its direct neighbours
	local tile = require("workspace.tile")
	local deltas = { left = { -step, 0 }, right = { step, 0 }, up = { 0, -step }, down = { 0, step } }
	for dir, d in pairs(deltas) do
		hl.bind(mod .. " + " .. dir, function()
			tile.resize(d[1], d[2])
			require("workspace.fontscale").schedule()
		end, { repeating = true })
	end

	-- Exit. kb_options caps:swapescape makes Hyprland see the Escape key as Caps_Lock, so bind both.
	-- ignore_mods so it also works while resizeMod is still held
	hl.bind("Escape", hl.dsp.submap("reset"), { ignore_mods = true })
	hl.bind("Caps_Lock", hl.dsp.submap("reset"), { ignore_mods = true })
	hl.bind(leaderKey, hl.dsp.submap("reset"))
end)

-- Not universal: inside the leader this key leaves it instead
hl.bind(leaderKey, hl.dsp.submap("leader"), { submap_universal = false })
