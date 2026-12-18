-- Scales the font of tiled terminals (Alacritty) down as their window gets smaller than
-- a grid cell, so small nested cells stay usable. It never goes above terminalFontSize
-- or below terminalFontMin. A terminal whose font was changed by hand (Ctrl +/-) keeps
-- it until Ctrl+0 resets it.

local M = {}

local BASE = HOST_VARS.terminalFontSize or 10.5
local MIN = HOST_VARS.terminalFontMin or 7
-- Windows of at least one grid cell keep the base size
local REF = 1 / (math.max(1, HOST_VARS.gridCols or 3) * math.max(1, HOST_VARS.gridRows or 3))
-- How fast the font shrinks with the window: half a cell gives about 81%, a ninth 52%
local CURVE = 0.3

local sent = {} -- pid: font size last sent (nil: the base size it started with)
local manual = {} -- pid: true when the font was changed by hand
-- Terminals that were already open when this loaded (a config reload): their size is
-- unknown, so it is sent once even when it is the base size
local unknown = {}
for _, w in ipairs(hl.get_windows and hl.get_windows() or {}) do
	if w.pid then
		unknown[w.pid] = true
	end
end

local function isAlacritty(pid)
	local f = io.open("/proc/" .. pid .. "/comm")
	if not f then
		return false
	end
	local name = f:read("l")
	f:close()
	return name == "alacritty"
end

local function socket(pid)
	return (os.getenv("XDG_RUNTIME_DIR") or "/tmp")
		.. "/Alacritty-"
		.. (os.getenv("WAYLAND_DISPLAY") or "wayland-0")
		.. "-"
		.. pid
		.. ".sock"
end

local function fontSize(w)
	local mon = w.workspace and w.workspace.monitor
	if not mon then
		return BASE
	end
	local wd, h = w.size.x or w.size[1], w.size.y or w.size[2]
	local share = (wd * h) / (mon.width * mon.height) / REF
	if share >= 1 then
		return BASE
	end
	local size = BASE * share ^ CURVE
	-- Half steps, so small resizes don't send a new size every time
	return math.max(MIN, math.floor(size * 2 + 0.5) / 2)
end

local function update()
	for _, mon in ipairs(hl.get_monitors()) do
		local ws = mon.active_workspace
		for _, w in ipairs(ws and hl.get_workspace_windows(ws) or {}) do
			if w.mapped and not w.floating and not w.hidden and w.pid and not manual[w.pid] and isAlacritty(w.pid) then
				local size = fontSize(w)
				if size ~= (sent[w.pid] or BASE) or unknown[w.pid] then
					sent[w.pid], unknown[w.pid] = size, nil
					hl.exec_cmd(string.format("alacritty msg --socket '%s' config font.size=%s", socket(w.pid), size))
				end
			end
		end
	end
end

-- Updates once the layout has settled, many changes in a row only update once
local scheduled = false
function M.schedule()
	if scheduled then
		return
	end
	scheduled = true
	hl.timer(function()
		scheduled = false
		update()
	end, { timeout = 150, type = "oneshot" })
end

for _, event in ipairs({ "window.open", "window.close", "window.move_to_workspace", "workspace.active" }) do
	hl.on(event, M.schedule)
end

hl.on("window.destroy", function(w)
	if w and w.pid then
		sent[w.pid], manual[w.pid] = nil, nil
	end
end)

-- Alacritty's own font size keys. Non consuming: the terminal still gets them, this only
-- notes which terminal was changed by hand.
local function setManual(on)
	return function()
		local w = hl.get_active_window()
		if w and w.pid and isAlacritty(w.pid) then
			manual[w.pid] = on or nil
			if not on then
				M.schedule()
			end
		end
	end
end
for _, key in ipairs({ "CTRL + equal", "CTRL + SHIFT + equal", "CTRL + SHIFT + plus", "CTRL + minus", "CTRL + KP_Add", "CTRL + KP_Subtract" }) do
	hl.bind(key, setManual(true), { non_consuming = true, repeating = true })
end
-- Ctrl+0 goes back to the size last sent, the scaling takes over again
hl.bind("CTRL + 0", setManual(false), { non_consuming = true })

return M
