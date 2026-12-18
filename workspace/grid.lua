-- Opens new tiled windows in a gridCols x gridRows grid (host config), filled row by row:
-- e.g. for 3x3 windows 1-3 side by side, 4-6 below them, 7-9 below those. Windows that
-- don't fit float when gridOverflowFloat is set, otherwise dwindle places them.
-- It steers dwindle (focus + preselect), so the other tiling binds keep working.

local M = {}

local COLS = math.max(1, HOST_VARS.gridCols or 3)
local ROWS = math.max(1, HOST_VARS.gridRows or 3)
local OVERFLOW_FLOAT = HOST_VARS.gridOverflowFloat ~= false

local function xy(v)
	return v.x or v[1], v.y or v[2]
end

-- Tiled windows of a workspace grouped into columns (left to right, top to bottom)
local function columns(ws, skip)
	local wins = {}
	for _, w in ipairs(hl.get_workspace_windows(ws)) do
		if (not skip or w.stable_id ~= skip.stable_id) and w.mapped and not w.floating and not w.hidden then
			local x, y = xy(w.at)
			local wd, h = xy(w.size)
			table.insert(wins, { win = w, x = x, y = y, w = wd, h = h })
		end
	end
	table.sort(wins, function(a, b)
		if math.abs(a.x - b.x) > 2 then
			return a.x < b.x
		end
		return a.y < b.y
	end)
	local cols = {}
	for _, w in ipairs(wins) do
		local last = cols[#cols]
		if last and math.abs(last[1].x - w.x) <= 2 then
			table.insert(last, w)
		else
			table.insert(cols, { w })
		end
	end
	return cols, #wins
end

-- Grid cells are filled row by row; a new row goes below the window above it
local pending = {}

local function onOpenEarly(w)
	local ws = w.workspace
	if not ws or ws.special or w.floating then
		return
	end
	-- Only steer on a workspace that is on screen, focusing a window elsewhere would switch to it
	local mon = ws.monitor
	if not mon or not mon.active_workspace or mon.active_workspace.id ~= ws.id then
		return
	end
	local cols, n = columns(ws, w)
	if n == 0 then
		return
	end
	if n >= COLS * ROWS then
		if OVERFLOW_FLOAT then
			pending[w.stable_id] = "float"
		end
		return
	end
	local target, dir
	if n < COLS then
		-- First row: next to the rightmost window
		target, dir = cols[#cols][1].win, "r"
	else
		-- Later rows: below the bottom window of the column this cell is in
		local col = cols[n % COLS + 1] or cols[#cols]
		target, dir = col[#col].win, "d"
	end
	hl.dispatch(hl.dsp.focus({ window = target }))
	hl.dispatch(hl.dsp.layout("preselect " .. dir))
	pending[w.stable_id] = "tile"
end

-- Makes all columns the same width and the windows in a column the same height
function M.equalize(ws)
	local cols = columns(ws)
	if #cols == 0 then
		return
	end
	local left = cols[1][1].x
	local lastCol = cols[#cols]
	local right = lastCol[1].x + lastCol[1].w
	local sumW = 0
	for _, col in ipairs(cols) do
		sumW = sumW + col[1].w
	end
	local gapX = #cols > 1 and (right - left - sumW) / (#cols - 1) or 0
	local colW = math.floor((right - left - gapX * (#cols - 1)) / #cols)

	for _, col in ipairs(cols) do
		local top = col[1].y
		local bottom = col[#col].y + col[#col].h
		local sumH = 0
		for _, w in ipairs(col) do
			sumH = sumH + w.h
		end
		local gapY = #col > 1 and (bottom - top - sumH) / (#col - 1) or 0
		local rowH = math.floor((bottom - top - gapY * (#col - 1)) / #col)
		for _, w in ipairs(col) do
			hl.dispatch(hl.dsp.window.resize({ x = colW, y = rowH, window = w.win }))
		end
	end
end

local function onOpen(w)
	local mode = pending[w.stable_id]
	pending[w.stable_id] = nil
	if mode == "float" then
		hl.dispatch(hl.dsp.window.float({ action = "enable", window = w }))
		hl.dispatch(hl.dsp.window.center({ window = w }))
	elseif mode == "tile" and w.workspace then
		M.equalize(w.workspace)
	end
end

hl.on("window.open_early", onOpenEarly)
hl.on("window.open", onOpen)

return M
