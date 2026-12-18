---@class HostVars
---@field mainMod? string
---@field terminal? string
---@field terminalFontSize? number
---@field terminalFontMin? number
---@field fileManager? string
---@field menu? string
---@field monPrimary? string
---@field monSecondary? string|false
---@field gapsIn? number
---@field gapsOut? number
---@field borderSize? number
---@field workspaceSwitchKeys? string[]
---@field workspaceMoveKey? string
---@field lockedSlots? integer[]
---@field primarySlots? integer
---@field contextKey? string
---@field contextConfigKey? string
---@field gridCols? integer
---@field gridRows? integer
---@field leaderKey? string
---@field resizeMod? string
---@field resizeStep? integer
---@field placeMod? string
---@field closeKey? string
---@field closeUndoMod? string
---@field closeNowMod? string
---@field screenshotFullMod? string
---@field closeUndoTimeout? integer
HOST_VARS = {
	mainMod = "SUPER",
	terminal = "alacritty",
	-- Tiled terminals smaller than a grid cell scale their font down from
	-- terminalFontSize (the size in the alacritty config) to at least terminalFontMin
	terminalFontSize = 10.5,
	terminalFontMin = 7,
	fileManager = "dolphin",
	menu = "hyprlauncher",
	monPrimary = "DP-1",
	monSecondary = "DVI-I-1",

	gapsIn = 2,
	gapsOut = 5,
	borderSize = 1,

	workspaceSwitchKeys = {
		"KP_End",
		"KP_Down",
		"KP_Next",
		"KP_Left",
		"KP_Begin",
		"KP_Right",
		"KP_Home",
		"KP_Up",
		"KP_Prior",
		"KP_Insert",
	},
	workspaceMoveKey = "CTRL",

	-- Context workspaces
	-- Slots that stay the same in every context
	lockedSlots = {},
	-- Slots 1..primarySlots go on monPrimary, the rest (except 10) on monSecondary
	primarySlots = 3,
	-- mainMod + contextKey + workspace key switches context
	contextKey = "ALT",
	-- mainMod + contextKey + contextConfigKey sets the context name and start directory
	contextConfigKey = "N",

	-- New tiled windows fill a gridCols x gridRows grid, row by row, then each cell
	-- fills up as a grid of its own
	gridCols = 3,
	gridRows = 3,

	-- tmux-like leader key, defaults to mainMod + H
	leaderKey = nil,
	-- In the leader: resizeMod + arrows resizes the active window by resizeStep pixels
	resizeMod = "ALT",
	resizeStep = 40,

	-- mainMod + workspaceMoveKey + placeMod + arrows puts a tile on that side of its
	-- neighbour (without placeMod it swaps)
	placeMod = "ALT",

	-- mainMod + closeKey closes a window recoverably, + closeUndoMod brings it back,
	-- + closeNowMod closes it right away
	closeKey = "Q",
	closeUndoMod = "CTRL",
	closeNowMod = "SHIFT",

	-- mainMod + P screenshots a region, + screenshotFullMod the whole screen
	screenshotFullMod = "SHIFT",
	-- Seconds a closed window can still be brought back
	closeUndoTimeout = 30,
}

return HOST_VARS
