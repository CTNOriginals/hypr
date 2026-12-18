-- Opens new tiled windows in a gridCols x gridRows grid (host config).
-- New windows open next to the focused window: as a new column while there is room,
-- then as a new row. Once the grid around the focused window is full, its cell becomes
-- a grid of its own that fills the same way, recursively.
--
-- The current layout is read from the window positions as the closest grid pattern, the
-- new window is added to that pattern, and the layout is rebuilt with exact sizes.

local snapshot = require("workspace.snapshot")

local M = {}

local COLS = math.max(1, HOST_VARS.gridCols or 3)
local ROWS = math.max(1, HOST_VARS.gridRows or 3)

-- Size of the virtual area the target layout is computed in (only the ratios matter)
local AREA = 1000000

local function items(ws, skip)
	local list = {}
	for _, w in ipairs(hl.get_workspace_windows(ws) or {}) do
		if (not skip or w.stable_id ~= skip.stable_id) and w.mapped and not w.floating and not w.hidden then
			local x, y = w.at.x or w.at[1], w.at.y or w.at[2]
			local wd, h = w.size.x or w.size[1], w.size.y or w.size[2]
			table.insert(list, { win = w, box = { x = x, y = y, r = x + wd, b = y + h } })
		end
	end
	return list
end

-- Splits items into the strips a straight line can separate, in order.
-- vertical: strips side by side (columns), otherwise stacked (rows)
local function strips(list, vertical)
	local lo, hi = vertical and "x" or "y", vertical and "r" or "b"
	table.sort(list, function(a, b)
		return a.box[lo] < b.box[lo]
	end)
	local out = {}
	local cur, curHi
	for _, it in ipairs(list) do
		if cur and it.box[lo] < curHi - 2 then
			table.insert(cur, it)
			curHi = math.max(curHi, it.box[hi])
		else
			cur = { it }
			curHi = it.box[hi]
			table.insert(out, cur)
		end
	end
	return out
end

local function extent(list, lo, hi)
	local min, max = math.huge, -math.huge
	for _, it in ipairs(list) do
		min = math.min(min, it.box[lo])
		max = math.max(max, it.box[hi])
	end
	return min, max
end

-- More strips than the grid has room for: merge them into n, keeping the lines closest
-- to an even split
local function merge(groups, n, vertical)
	if #groups <= n then
		return groups
	end
	local lo, hi = vertical and "x" or "y", vertical and "r" or "b"
	local all = {}
	for _, g in ipairs(groups) do
		for _, it in ipairs(g) do
			table.insert(all, it)
		end
	end
	local min, max = extent(all, lo, hi)
	-- Line k lies between groups k and k + 1
	local lines = {}
	for k = 1, #groups - 1 do
		local _, gHi = extent(groups[k], lo, hi)
		local nLo = extent(groups[k + 1], lo, hi)
		lines[k] = (gHi + nLo) / 2
	end
	local keep = {}
	for i = 1, n - 1 do
		local want = min + i * (max - min) / n
		local best
		for k, pos in ipairs(lines) do
			if not keep[k] and (not best or math.abs(pos - want) < math.abs(lines[best] - want)) then
				best = k
			end
		end
		keep[best] = true
	end
	local out, cur = {}, {}
	for k, g in ipairs(groups) do
		for _, it in ipairs(g) do
			table.insert(cur, it)
		end
		if keep[k] or k == #groups then
			table.insert(out, cur)
			cur = {}
		end
	end
	return out
end

-- Reads items as the closest grid pattern. A cell is { leaf = item } or { grid = node },
-- a grid is { cols = { { cell, ... }, ... } }. Returns nil for a layout that can't be cut
-- into strips at all.
local function parse(list)
	local colStrips = strips(list, true)
	if #colStrips == 1 and #strips(list, false) == 1 then
		return nil
	end
	local grid = { cols = {} }
	for _, colItems in ipairs(merge(colStrips, COLS, true)) do
		local col = {}
		local rows = merge(strips(colItems, false), ROWS, false)
		for _, cellItems in ipairs(rows) do
			local x, r = extent(cellItems, "x", "r")
			local y, b = extent(cellItems, "y", "b")
			local cell = { x = x, y = y, r = r, b = b }
			if #cellItems == 1 then
				cell.leaf = cellItems[1]
			else
				cell.grid = parse(cellItems)
				if not cell.grid then
					return nil
				end
			end
			table.insert(col, cell)
		end
		table.insert(grid.cols, col)
	end
	return grid
end

-- The path from the root grid to win's cell: a list of { grid, col, row }
local function find(grid, win)
	for ci, col in ipairs(grid.cols) do
		for ri, cell in ipairs(col) do
			if cell.leaf and cell.leaf.win.stable_id == win.stable_id then
				return { { grid = grid, col = ci, row = ri } }
			end
			if cell.grid then
				local path = find(cell.grid, win)
				if path then
					table.insert(path, 1, { grid = grid, col = ci, row = ri })
					return path
				end
			end
		end
	end
end

local function cellCount(grid)
	local n = 0
	for _, col in ipairs(grid.cols) do
		n = n + #col
	end
	return n
end

-- Can a cell of a grid at depth d (the root is 0) take a window without making a grid
-- deeper than maxDepth? A single window cell can split into a grid one level deeper.
local function room(cell, d, maxDepth)
	if cell.leaf then
		return d < maxDepth
	end
	if d + 1 <= maxDepth and cellCount(cell.grid) < COLS * ROWS then
		return true
	end
	for _, col in ipairs(cell.grid.cols) do
		for _, c in ipairs(col) do
			if room(c, d + 1, maxDepth) then
				return true
			end
		end
	end
	return false
end

-- The cell of grid closest to point fx, fy that passes ok: column, row
local function nearest(grid, fx, fy, ok)
	local bc, br, bd
	for ci, col in ipairs(grid.cols) do
		for ri, c in ipairs(col) do
			if ok(c) then
				local d = math.abs((c.x + c.r) / 2 - fx) + math.abs((c.y + c.b) / 2 - fy)
				if not bd or d < bd then
					bc, br, bd = ci, ri, d
				end
			end
		end
	end
	return bc, br
end

-- Adds a new cell to a grid next to cell ci, ri: a new column right of it while the grid
-- has room for one, otherwise below it (or in the nearest column with room)
local function addNear(g, ci, ri)
	if #g.cols < COLS then
		table.insert(g.cols, ci + 1, { { new = true } })
		return
	end
	-- Nearest column with room, to the right on a tie
	local best
	for c = 1, #g.cols do
		if #g.cols[c] < ROWS then
			local d, bd = math.abs(c - ci), best and math.abs(best - ci)
			if not best or d < bd or (d == bd and c > ci) then
				best = c
			end
		end
	end
	local col = g.cols[best]
	table.insert(col, math.min(ri + 1, #col + 1), { new = true })
end

local function split(cell)
	cell.grid = { cols = { { { leaf = cell.leaf } }, { { new = true } } } }
	cell.leaf = nil
end

-- Puts the new window into cell ci, ri of grid g (at depth d), as close to fx, fy as
-- possible without making a grid deeper than maxDepth
local function place(g, ci, ri, d, maxDepth, fx, fy)
	local cell = g.cols[ci][ri]
	if cell.leaf then
		split(cell)
		return
	end
	local sub = cell.grid
	if d + 1 <= maxDepth and cellCount(sub) < COLS * ROWS then
		addNear(sub, nearest(sub, fx, fy, function()
			return true
		end))
		return
	end
	local c, r = nearest(sub, fx, fy, function(x)
		return room(x, d + 1, maxDepth)
	end)
	place(sub, c, r, d + 1, maxDepth, fx, fy)
end

-- Adds the new cell next to the focused window, in the grid that holds it. When that
-- grid is full, the nearest cell around it that still has room at the same depth takes
-- it, so the windows spread out before going deeper. Only when there is no such cell,
-- the focused window's cell becomes a grid of its own, split in halves.
local function insert(grid, focus, fx, fy)
	local path = find(grid, focus)
	if not path then
		return false
	end
	local depth = #path - 1
	local last = path[#path]
	if cellCount(last.grid) < COLS * ROWS then
		addNear(last.grid, last.col, last.row)
		return true
	end
	for level = #path - 1, 1, -1 do
		local p = path[level]
		local c, r = nearest(p.grid, fx, fy, function(x)
			return x ~= p.grid.cols[p.col][p.row] and room(x, level - 1, depth)
		end)
		if c then
			place(p.grid, c, r, level - 1, depth, fx, fy)
			return true
		end
	end
	split(last.grid.cols[last.col][last.row])
	return true
end

-- Gives every window its box in the target layout: even columns, even cells per column
local function layout(grid, x, y, w, h, out)
	local colW = w / #grid.cols
	for i, col in ipairs(grid.cols) do
		local cx = x + (i - 1) * colW
		local cellH = h / #col
		for j, cell in ipairs(col) do
			local cy = y + (j - 1) * cellH
			local box = { x = cx, y = cy, r = cx + colW, b = cy + cellH }
			if cell.leaf then
				table.insert(out, { win = cell.leaf.win, box = box })
			elseif cell.new then
				out.new = box
			else
				layout(cell.grid, cx, cy, colW, cellH, out)
			end
		end
	end
	return out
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
	local list = items(ws, w)
	if #list == 0 then
		return
	end
	local grid = parse(list)
	if not grid then
		return
	end
	-- The window focused last on this workspace (the new one isn't focused yet)
	local focus = list[1]
	for _, it in ipairs(list) do
		if it.win.focus_history_id < focus.win.focus_history_id then
			focus = it
		end
	end
	local fx, fy = (focus.box.x + focus.box.r) / 2, (focus.box.y + focus.box.b) / 2
	if not insert(grid, focus.win, fx, fy) then
		return
	end
	pending[w.stable_id] = layout(grid, 0, 0, AREA, AREA, {})
end

local function onOpen(w)
	local plan = pending[w.stable_id]
	pending[w.stable_id] = nil
	if not plan or not w.workspace or w.floating then
		return
	end
	table.insert(plan, { win = w, box = plan.new })
	plan.new = nil
	snapshot.apply(w.workspace.id, plan)
	hl.dispatch(hl.dsp.focus({ window = w }))
end

hl.on("window.open_early", onOpenEarly)
hl.on("window.open", onOpen)

return M
