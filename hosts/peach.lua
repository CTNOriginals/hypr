---@type HostVars
return {
	mainMod = "CTRL + SHIFT",
	monPrimary = "eDP-1",
	-- Single monitor: false, as nil would keep the default
	monSecondary = false,
	workspaceMoveKey = "ALT",

	-- mainMod already holds CTRL and SHIFT and the move key is ALT, so these use SUPER
	-- to stay apart from the other binds
	contextKey = "SUPER",
	placeMod = "SUPER",
	closeUndoMod = "SUPER",
	closeNowMod = "ALT",
	screenshotFullMod = "ALT",
}
