-- Get the wpctl music id:
-- 1. Find the virtual sink ID from wpctl status Sinks section (matches "spotify-virtual-sink")
-- 2. Find the Spotify stream node ID from wpctl status Streams section (matches "Spotify", excludes port lines)
-- 3. Route Spotify to the virtual sink via pw-metadata target.object
-- 4. Bind volume keys to control the virtual sink's volume with wpctl set-volume
--
-- Volume control works by routing Spotify through a virtual sink (spotify-virtual-sink)
-- created in pipewire.conf.d/10-spotify-virtual.conf via libpipewire-module-loopback.
-- We control the virtual sink's volume, which is independent of Spotify's internal
-- volume. This avoids the bug where WirePlumber restores the stream volume on
-- playback updates (song changes, seeking, etc.), causing volume to snap back.

local t
local musicSink
local musicStream
t = hl.timer(function()
	-- Find the virtual sink's node ID in the Sinks section of wpctl status
	if not musicSink then
		musicSink = io.popen(
			"wpctl status | awk '/Sinks:/{s=1} s && /spotify-virtual-sink/{match($0,/[0-9]+/); print substr($0,RSTART,RLENGTH); exit}'"
		):read("*l")
	end
	-- Find Spotify's stream node ID in the Streams section (only exists while playing)
	if not musicStream then
		musicStream = io.popen("wpctl status | awk '/Streams:/{s=1} s && /Spotify/ && !/output_/ {print $1+0; exit}'")
			:read("*l")
	end
	-- Wait for both to exist: virtual sink is always up, but Spotify stream only
	-- appears once playback starts. Retry every 2.5s until then.
	if musicSink and musicStream then
		-- Set target.object on Spotify's stream via the "default" metadata.
		-- WirePlumber's linking/find-defined-target.lua reads this property and
		-- routes the stream to the named node instead of the default sink.
		io.popen("pw-metadata -n default " .. musicStream .. " target.object spotify-virtual-sink"):read("*l")

		local cmd = "wpctl set-volume " .. musicSink
		hl.bind("CTRL + XF86AudioRaiseVolume", hl.dsp.exec_cmd(cmd .. " 5%+"), { locked = true, repeating = true })
		hl.bind("CTRL + XF86AudioLowerVolume", hl.dsp.exec_cmd(cmd .. " 5%-"), { locked = true, repeating = true })
		t:set_enabled(false)

		hl.notification.create({
			text = "Music sink found\nCommand set: '" .. tostring(cmd) .. "'",
			timeout = 2000,
			color = "rgba(00ccccee)",
		})
	end
end, { timeout = 1000, type = "repeat" })

hl.bind(
	"XF86AudioRaiseVolume",
	hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 0.02+"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioLowerVolume",
	hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.02-"),
	{ locked = true, repeating = true }
)

hl.bind(
	"XF86AudioMute",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioMicMute",
	hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
	{ locked = true, repeating = true }
)

hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl --player=spotify play-pause"), { locked = true })
hl.bind("XF86AudioStop", hl.dsp.exec_cmd("playerctl --player=spotify play-pause"), { locked = true })

-- hl.bind("CTRL + XF86AudioStop", hl.dsp.exec_cmd("playerctl --player=spotify play-pause"), { locked = true })

hl.bind("CTRL + SHIFT + XF86AudioRaiseVolume", hl.dsp.exec_cmd("playerctl --player=spotify next"), { locked = true })
hl.bind(
	"CTRL + SHIFT + XF86AudioLowerVolume",
	hl.dsp.exec_cmd("playerctl --player=spotify previous"),
	{ locked = true }
)

hl.bind(
	"CTRL + XF86AudioPlay",
	hl.dsp.exec_cmd("playerctl --player=spotify position 5-"),
	{ locked = true, repeating = true }
)
hl.bind(
	"CTRL + XF86AudioMute",
	hl.dsp.exec_cmd("playerctl --player=spotify position 5+"),
	{ locked = true, repeating = true }
)

--#region kenisis
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl --player=spotify next"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl --player=spotify previous"), { locked = true })
hl.bind(
	"XF86AudioRewind",
	hl.dsp.exec_cmd("playerctl --player=spotify position 5-"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioForward",
	hl.dsp.exec_cmd("playerctl --player=spotify position 5+"),
	{ locked = true, repeating = true }
)
--#endregion

-- hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })
-- hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })
-- hl.bind("XF86HomePage", hl.dsp.exec_cmd("playerctl --player=spotify volume 0.05-"), { locked = true, repeating = true })
-- hl.bind("XF86Mail", hl.dsp.exec_cmd("playerctl --player=spotify volume 0.05+"), { locked = true, repeating = true })
-- hl.bind("CTRL + XF86HomePage", hl.dsp.exec_cmd("playerctl --player=spotify volume 0.1-"), { locked = true, repeating = true })
-- hl.bind("CTRL + XF86Mail", hl.dsp.exec_cmd("playerctl --player=spotify volume 0.1+"), { locked = true, repeating = true })
-- hl.bind("SHIFT + XF86HomePage", hl.dsp.exec_cmd("playerctl --player=spotify volume 0.2-"), { locked = true, repeating = true })
-- hl.bind("SHIFT + XF86Mail", hl.dsp.exec_cmd("playerctl --player=spotify volume 0.2+"), { locked = true, repeating = true })
