hl.env("LIBVA_DRIVER_NAME", "nvidia")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("GBM_BACKEND", "nvidia-drm")
hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
hl.env("WLR_NO_HARDWARE_CURSORS", "1")

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

hl.env("FS_MUSIC_VOLUME", "/tmp/music_volume")

-- SIGRTMIN = io.popen("echo $(kill -l RTMIN)"):read("*n")

SIGNAL_WAYBAR_MUSIC_VOLUME = "SIGNAL_WAYBAR_MUSIC_VOLUME"
hl.env(SIGNAL_WAYBAR_MUSIC_VOLUME, 1)
