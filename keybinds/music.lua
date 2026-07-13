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

local function fetchMusicSink()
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
		return musicSink, musicStream
	end

	return nil, nil
end

t = hl.timer(function()
	local sink, stream = fetchMusicSink()

	if not sink or not stream then
		return
	end

	-- Set target.object on Spotify's stream via the "default" metadata.
	-- WirePlumber's linking/find-defined-target.lua reads this property and
	-- routes the stream to the named node instead of the default sink.
	io.popen("pw-metadata -n default " .. stream .. " target.object spotify-virtual-sink"):read("*l")

	hl.notification.create({
		text = "Music sink found\nCommand set: '" .. GetMusicVolumeCommand() .. "'",
		timeout = 2000,
		color = "rgba(00ccccee)",
	})

	t:set_enabled(false)
end, { timeout = 1000, type = "repeat" })

function GetMusicVolumeCommand()
	if not musicSink then
		return nil
	end

	return "wpctl set-volume " .. tostring(musicSink)
end
