---@class HostVars
---@field mainMod? string
---@field terminal? string
---@field fileManager? string
---@field menu? string
---@field monPrimary? string
---@field monSecondary? string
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
---@field gridOverflowFloat? boolean
---@field leaderKey? string
---@field resizeMod? string
---@field resizeStep? integer
---@field closeKey? string
---@field closeUndoTimeout? integer
HOST_VARS = {
	mainMod = "SUPER",
	terminal = "alacritty",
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

	-- New tiled windows fill a gridCols x gridRows grid, row by row
	gridCols = 3,
	gridRows = 3,
	-- Float windows that don't fit in the grid anymore
	gridOverflowFloat = true,

	-- tmux-like leader key, defaults to mainMod + H
	leaderKey = nil,
	-- In the leader: resizeMod + arrows resizes the active window by resizeStep pixels
	resizeMod = "ALT",
	resizeStep = 40,

	-- mainMod + closeKey closes a window recoverably, + CTRL brings it back,
	-- + SHIFT closes it right away
	closeKey = "Q",
	-- Seconds a closed window can still be brought back
	closeUndoTimeout = 30,
}

return HOST_VARS
