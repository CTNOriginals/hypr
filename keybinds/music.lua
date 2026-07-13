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
	os.execute("pw-metadata " .. stream .. " target.object spotify-virtual-sink")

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

---@return number currentVolume 0 if nil
function GetCurrentMusicVolume()
	if not musicSink then
		return 0
	end

	local output = io.popen("wpctl get-volume " .. musicSink):read("*l")
	local value = tonumber(output:match("[%d%.]+"))

	return value or 0
end

---if abs(value) >= 1: value / 100
---the resulting value will be capped between 0 and 1
---and truncated after 3 decimals, so 0.51657 = 0.516
---@param value number
---@return number volume
function GetMusicVolumeValue(value)
	local percision = 100000
	local getNum = function(num)
		return math.floor(num * percision)
	end

	local current = getNum(GetCurrentMusicVolume())

	if math.abs(value) >= 1 then
		value = value / 100
	end

	value = getNum(value)

	local volume = (current + value) / percision

	volume = math.min(volume, 1)
	volume = math.max(volume, 0)

	return volume
end

---@param value number
function SetMusicVolume(value)
	local cmd = GetMusicVolumeCommand()

	if not cmd then
		return
	end

	local volume = GetMusicVolumeValue(value)

	os.execute(cmd .. " " .. volume)

	local volumefile = os.getenv("FS_MUSIC_VOLUME")
	if not volumefile then
		return
	end

	local volumestring = tostring(math.floor(volume * 100))
	local waybarSignal = os.getenv(SIGNAL_WAYBAR_MUSIC_VOLUME)
	os.execute("pkill -RTMIN+" .. waybarSignal .. " waybar")

	local f = io.open(volumefile, "w")
	if not f then
		hl.notification.create({
			text = "File not exist: " .. volumefile,
			timeout = 2000,
			color = "rgba(ff2222ee)",
		})
		os.execute("echo " .. volumestring .. " > " .. volumefile)
		return
	end

	f:write(volumestring)
	f:close()
end
