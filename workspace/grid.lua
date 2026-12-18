-- Opens new tiled windows in a gridCols x gridRows grid (host config), filled row by row:
-- e.g. for 3x3 windows 1-3 side by side, 4-6 below them, 7-9 below those. Once the grid
-- is full, the cells fill up the same way in rounds: every cell (in reading order) splits
-- in halves, then thirds, and so on, each cell becoming a grid of its own, recursively.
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
			local x, _ = extent(cellItems, "x", "r")
			local y, _ = extent(cellItems, "y", "b")
			local cell = { x = x, y = y }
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

local function count(cell)
	if cell.leaf or cell.new then
		return 1
	end
	local n = 0
	for _, col in ipairs(cell.grid.cols) do
		for _, c in ipairs(col) do
			n = n + count(c)
		end
	end
	return n
end

-- Adds a new cell to a grid: a new column while there is room for one, then below the
-- column with the fewest cells. A full grid passes it on to its emptiest cell (first in
-- reading order on a tie); a single window cell becomes a grid of its own.
local function insert(grid)
	local cells = {}
	for _, col in ipairs(grid.cols) do
		for _, c in ipairs(col) do
			table.insert(cells, c)
		end
	end
	if #cells < COLS * ROWS then
		if #grid.cols < COLS then
			table.insert(grid.cols, { { new = true } })
			return
		end
		local col = grid.cols[1]
		for _, c in ipairs(grid.cols) do
			if #c < #col then
				col = c
			end
		end
		table.insert(col, { new = true })
		return
	end
	table.sort(cells, function(a, b)
		if math.abs(a.y - b.y) > 2 then
			return a.y < b.y
		end
		return a.x < b.x
	end)
	local target = cells[1]
	for _, c in ipairs(cells) do
		if count(c) < count(target) then
			target = c
		end
	end
	if target.leaf then
		target.grid = { cols = { { { leaf = target.leaf } }, { { new = true } } } }
		target.leaf = nil
		return
	end
	insert(target.grid)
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
	insert(grid)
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
