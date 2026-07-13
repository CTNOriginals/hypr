---Set the music volume to value%
---so if value = -5, the volume will be set to 5%-
---and if the value is positive, it will be value%+
---@param value number
function SetMusicVolume(value)
	local cmd = GetMusicVolumeCommand()
	if not cmd then
		return
	end

	local volume = tostring(value) .. "%+"

	if value < 0 then
		volume = tostring(math.abs(value)) .. "%-"
	end

	-- hl.notification.create({
	-- 	text = cmd .. " " .. volume,
	-- 	timeout = 4000,
	-- 	color = "rgba(ff8800ee)",
	-- })

	os.execute(cmd .. " " .. volume)
end

-- hl.bind("CTRL + XF86AudioRaiseVolume", hl.dsp.exec_cmd(cmd .. " 5%+"), { locked = true, repeating = true })

hl.bind("CTRL + XF86AudioRaiseVolume", function()
	SetMusicVolume(5)
end, { locked = true, repeating = true })
hl.bind("CTRL + XF86AudioLowerVolume", function()
	SetMusicVolume(-5)
end, { locked = true, repeating = true })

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
