local mainMod = HOST_VARS.mainMod
local terminal = HOST_VARS.terminal
local fileManager = HOST_VARS.fileManager
local menu = HOST_VARS.menu

-- Example binds, see https://wiki.hypr.land/Configuring/Binds/ for more
-- hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd(terminal))
local ctx = require("workspace.context")

hl.bind(mainMod .. " + T", ctx.terminal)
-- Close recoverably / bring the last closed window back / close right away
local undoclose = require("workspace.undoclose")
local closeKey = HOST_VARS.closeKey or "Q"
hl.bind(mainMod .. " + " .. closeKey, undoclose.close)
hl.bind(mainMod .. " + " .. (HOST_VARS.closeUndoMod or "CTRL") .. " + " .. closeKey, undoclose.undo)
hl.bind(mainMod .. " + " .. (HOST_VARS.closeNowMod or "SHIFT") .. " + " .. closeKey, undoclose.closeNow)
-- hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("exit"))  -- exit
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + F", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu))
-- hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())  -- dwindle
-- hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))  -- dwindle
-- hl.bind(mainMod .. " + F", hl.dsp.window.float({ action = "toggle" }))
-- hl.bind(mainMod .. " + F", hl.dsp.window.tag("semi-fullscreen"))
-- screenshot
hl.bind(
	mainMod .. " + P",
	hl.dsp.exec_cmd(
		'grim -g "$(slurp)" - | wl-copy && wl-paste > ~/Pictures/Screenshots/Screenshot-$(date +%F_%T).png | dunstify "Screenshot of the region taken" -t 1000'
	)
)
hl.bind(
	mainMod .. " + " .. (HOST_VARS.screenshotFullMod or "SHIFT") .. " + P",
	hl.dsp.exec_cmd(
		'grim - | wl-copy && wl-paste > ~/Pictures/Screenshots/Screenshot-$(date +%F_%T).png | dunstify "Screenshot of whole screen taken" -t 1000'
	)
)

hl.bind(mainMod .. " + space", hl.dsp.exec_cmd("ulauncher-toggle"))

-- Move focus with mainMod + arrow keys, wrapping within the row/column at the edge
for _, dir in ipairs({ "left", "right", "up", "down" }) do
	hl.bind(mainMod .. " + " .. dir, function()
		require("workspace.tile").focus(dir)
	end)
end

-- Swap tile with its neighbour. Swapping keeps the layout as is, moving would re-split it
hl.bind(mainMod .. "+" .. HOST_VARS.workspaceMoveKey .. " + left", hl.dsp.window.swap({ direction = "left" }))
hl.bind(mainMod .. "+" .. HOST_VARS.workspaceMoveKey .. " + right", hl.dsp.window.swap({ direction = "right" }))
hl.bind(mainMod .. "+" .. HOST_VARS.workspaceMoveKey .. " + up", hl.dsp.window.swap({ direction = "up" }))
hl.bind(mainMod .. "+" .. HOST_VARS.workspaceMoveKey .. " + down", hl.dsp.window.swap({ direction = "down" }))

-- With placeMod: put the tile on that side of its neighbour, changing side by side / stacked if needed
local tile = require("workspace.tile")
for _, dir in ipairs({ "left", "right", "up", "down" }) do
	hl.bind(mainMod .. " + " .. HOST_VARS.workspaceMoveKey .. " + " .. (HOST_VARS.placeMod or "ALT") .. " + " .. dir, function()
		tile.place(dir)
	end)
end

-- Special workspace (scratchpad), one per context
hl.bind(mainMod .. " + Y", ctx.toggleSpecial)
hl.bind(mainMod .. " + " .. HOST_VARS.workspaceMoveKey .. " + Y", ctx.moveToSpecial)

-- Name and start directory of the current context
hl.bind(mainMod .. " + " .. (HOST_VARS.contextKey or "ALT") .. " + " .. (HOST_VARS.contextConfigKey or "N"), ctx.configure)

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

for i, key in ipairs(HOST_VARS.workspaceSwitchKeys) do
	-- switch slot / move window to slot / switch context
	hl.bind(mainMod .. " + " .. key, function()
		ctx.focus(i)
	end)
	hl.bind(mainMod .. " + " .. HOST_VARS.workspaceMoveKey .. " + " .. key, function()
		ctx.move(i)
	end)
	if i <= 9 then
		hl.bind(mainMod .. " + " .. (HOST_VARS.contextKey or "ALT") .. " + " .. key, function()
			ctx.switch(i)
		end)
		-- With workspaceMoveKey: move the current context to this number (swap if used)
		hl.bind(mainMod .. " + " .. HOST_VARS.workspaceMoveKey .. " + " .. (HOST_VARS.contextKey or "ALT") .. " + " .. key, function()
			ctx.moveContext(i)
		end)
	end
end
