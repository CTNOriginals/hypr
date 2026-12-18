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

-- Is the layout a plain grid of columns? False when windows were split or moved by hand
-- (e.g. two windows side by side inside one cell); the grid then leaves it alone.
local function regular(cols)
	for i, col in ipairs(cols) do
		for _, w in ipairs(col) do
			if math.abs(w.w - col[1].w) > 3 then
				return false
			end
		end
		local nextCol = cols[i + 1]
		if nextCol and col[1].x + col[1].w > nextCol[1].x + 2 then
			return false
		end
	end
	return true
end

-- Grid cells are filled row by row; a new row goes below the window above it.
-- After closing windows, the emptiest column is filled first.
-- Returns the window to split and the direction, or nil when the grid can't take a
-- window anymore without rebuilding it (a column is missing while others are stacked).
local function slot(ws, skip)
	local cols = columns(ws, skip)
	if #cols < COLS then
		for _, c in ipairs(cols) do
			if #c > 1 then
				return nil
			end
		end
		-- Not all columns exist yet: new column next to the rightmost window
		return cols[#cols][1].win, "r"
	end
	-- Below the bottom window of the column with the fewest windows (leftmost on a tie)
	local col = cols[1]
	for _, c in ipairs(cols) do
		if #c < #col then
			col = c
		end
	end
	return col[#col].win, "d"
end

local function preselect(target, dir)
	hl.dispatch(hl.dsp.focus({ window = target }))
	hl.dispatch(hl.dsp.layout("preselect " .. dir))
end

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
	if not regular(cols) then
		return
	end
	local target, dir = slot(ws, w)
	if target then
		preselect(target, dir)
		pending[w.stable_id] = "tile"
	else
		pending[w.stable_id] = "rebuild"
	end
end

-- Rebuilds the grid from scratch: takes all tiled windows out (keeping their order, the
-- new window last) and puts them back one by one in grid order
function M.rebuild(ws, newest)
	local order = {}
	for _, col in ipairs((columns(ws, newest))) do
		for _, w in ipairs(col) do
			table.insert(order, w)
		end
	end
	-- Row by row, left to right
	table.sort(order, function(a, b)
		if math.abs(a.y - b.y) > 2 then
			return a.y < b.y
		end
		return a.x < b.x
	end)
	local wins = {}
	for _, w in ipairs(order) do
		table.insert(wins, w.win)
	end
	table.insert(wins, newest)

	for i = 2, #wins do
		hl.dispatch(hl.dsp.window.move({ workspace = "special:gridtmp", window = wins[i], follow = false }))
	end
	for i = 2, #wins do
		local target, dir = slot(ws)
		if target then
			preselect(target, dir)
		end
		hl.dispatch(hl.dsp.window.move({ workspace = ws.id, window = wins[i], follow = false }))
	end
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
	elseif mode and w.workspace then
		if mode == "rebuild" then
			M.rebuild(w.workspace, w)
		end
		M.equalize(w.workspace)
		hl.dispatch(hl.dsp.focus({ window = w }))
	end
end

hl.on("window.open_early", onOpenEarly)
hl.on("window.open", onOpen)

return M
