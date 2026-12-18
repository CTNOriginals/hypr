-- Opens new tiled windows in a gridCols x gridRows grid (host config).
-- New windows open next to the focused window: as a new column while there is room,
-- then as a new row. Once the grid around the focused window is full, a neighbouring
-- cell (and only when there is none, the focused cell) becomes a grid of its own that
-- fills the same way, recursively. Gaps at a shallower depth (after closing windows)
-- are filled first.
--
-- The current layout is read from the window positions as the closest grid pattern, the
-- new window is added to that pattern, and the layout is rebuilt with exact sizes.

local snapshot = require("workspace.snapshot")

local M = {}

local COLS = math.max(1, HOST_VARS.gridCols or 3)
local ROWS = math.max(1, HOST_VARS.gridRows or 3)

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
	local x, r = extent(list, "x", "r")
	local y, b = extent(list, "y", "b")
	local grid = { cols = {}, box = { x = x, y = y, r = r, b = b } }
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

local function cellCount(grid)
	local n = 0
	for _, col in ipairs(grid.cols) do
		n = n + #col
	end
	return n
end

-- Distance from point fx, fy to a cell's box (0 inside it), then to its center
local function distance(c, fx, fy)
	local dx = math.max(c.x - fx, 0, fx - c.r)
	local dy = math.max(c.y - fy, 0, fy - c.b)
	local center = math.abs((c.x + c.r) / 2 - fx) + math.abs((c.y + c.b) / 2 - fy)
	return dx + dy, center
end

-- The cell of grid closest to point fx, fy: column, row, distance, center distance
local function nearest(grid, fx, fy)
	local bc, br, bd, bcd
	for ci, col in ipairs(grid.cols) do
		for ri, c in ipairs(col) do
			local d, cd = distance(c, fx, fy)
			if not bd or d < bd or (d == bd and cd < bcd) then
				bc, br, bd, bcd = ci, ri, d, cd
			end
		end
	end
	return bc, br, bd, bcd
end

-- Adds a new cell to a grid next to cell ci, ri: a new column right of it while the grid
-- has room for one, otherwise below it (or in the nearest column with room)
local function columnBox(col)
	local b = { x = math.huge, y = math.huge, r = -math.huge, b = -math.huge }
	for _, c in ipairs(col) do
		b.x, b.y = math.min(b.x, c.x), math.min(b.y, c.y)
		b.r, b.b = math.max(b.r, c.r), math.max(b.b, c.b)
	end
	return b
end

-- Returns the part that changed: the grid when a column was added, otherwise only the
-- column ({ column, parent }), with the area it covers
local function addNear(g, ci, ri)
	if #g.cols < COLS then
		table.insert(g.cols, ci + 1, { { new = true } })
		return g, g.box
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
	local box = columnBox(col)
	table.insert(col, math.min(ri + 1, #col + 1), { new = true })
	return { column = col, parent = g }, box
end

local function split(cell)
	cell.grid = { cols = { { { leaf = cell.leaf } }, { { new = true } } } }
	cell.leaf = nil
end

-- Every place the new window could go: added to a grid that isn't full, or splitting a
-- single window cell into a grid of its own. depth is how deep the new window would end
-- up (the root grid is 0), d and cd its distance from the focused window.
local function candidates(grid, depth, fx, fy, out)
	if cellCount(grid) < COLS * ROWS then
		local ci, ri, d, cd = nearest(grid, fx, fy)
		table.insert(out, { depth = depth, d = d, cd = cd, add = grid, col = ci, row = ri })
	end
	for _, col in ipairs(grid.cols) do
		for _, cell in ipairs(col) do
			if cell.leaf then
				local d, cd = distance(cell, fx, fy)
				table.insert(out, { depth = depth + 1, d = d, cd = cd, split = cell })
			else
				candidates(cell.grid, depth + 1, fx, fy, out)
			end
		end
	end
	return out
end

-- Puts the new window where it ends up the least deep, so gaps fill and windows spread
-- out before cells go deeper; among those, the place closest to the focused window.
-- In the grid holding the focused window that is next to it; when that grid is full, a
-- neighbouring cell splits; only when none can, the focused window's cell splits.
local function insert(grid, fx, fy)
	local best
	for _, c in ipairs(candidates(grid, 0, fx, fy, {})) do
		if
			not best
			or c.depth < best.depth
			or (c.depth == best.depth and (c.d < best.d or (c.d == best.d and c.cd < best.cd)))
		then
			best = c
		end
	end
	if not best then
		return nil
	end
	-- Returns the part of the grid that changed and the area it covers
	if best.add then
		return addNear(best.add, best.col, best.row)
	end
	split(best.split)
	local c = best.split
	return c.grid, { x = c.x, y = c.y, r = c.r, b = c.b }
end

-- Layout tree for snapshot.applyTree: even columns side by side, even cells stacked in
-- each column. newWin takes the place of the new cell.
local function chain(parts, vertical)
	local node = parts[#parts]
	for i = #parts - 1, 1, -1 do
		node = { a = parts[i], b = node, vertical = vertical, ratio = 2 / (#parts - i + 1) }
	end
	return node
end

local toTree

local function cellTree(cell, newWin)
	if cell.leaf then
		return { win = cell.leaf.win }
	elseif cell.new then
		return { win = newWin }
	end
	return toTree(cell.grid, newWin)
end

local function columnTree(col, newWin)
	local cells = {}
	for _, cell in ipairs(col) do
		table.insert(cells, cellTree(cell, newWin))
	end
	return chain(cells, false)
end

function toTree(grid, newWin)
	local cols = {}
	for _, col in ipairs(grid.cols) do
		table.insert(cols, columnTree(col, newWin))
	end
	return chain(cols, true)
end

-- Tree of a changed part: a grid, a column ({ column }) or a cell
local function partTree(part, newWin)
	if part.cols then
		return toTree(part, newWin)
	elseif part.column then
		return columnTree(part.column, newWin)
	end
	return cellTree(part, newWin)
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
	local target, region = insert(grid, fx, fy)
	if not target then
		return
	end
	pending[w.stable_id] = { grid = grid, target = target, region = region }
end

local function onOpen(w)
	local plan = pending[w.stable_id]
	pending[w.stable_id] = nil
	if not plan or not w.workspace or w.floating then
		return
	end
	-- Only the changed part is rebuilt, the rest of the layout stays as it is
	local full = toTree(plan.grid, w)
	if plan.target == plan.grid then
		snapshot.applyTree(w.workspace.id, full)
	else
		snapshot.applyTree(w.workspace.id, partTree(plan.target, w), plan.region, full)
	end
	hl.dispatch(hl.dsp.focus({ window = w }))
end

-- Takes win's cell out of the grid. A column without cells goes away, and a cell whose
-- grid has one window left becomes that window again. Returns the part that changed (a
-- grid or a cell) and the area it covers.
local function remove(grid, win)
	for ci, col in ipairs(grid.cols) do
		for ri, cell in ipairs(col) do
			if cell.leaf and cell.leaf.win.stable_id == win.stable_id then
				local box = columnBox(col)
				table.remove(col, ri)
				if #col == 0 then
					table.remove(grid.cols, ci)
					return grid, grid.box
				end
				return { column = col, parent = grid }, box
			end
			if cell.grid then
				local inner = cell.grid
				local target, region = remove(inner, win)
				if target then
					if cellCount(inner) == 1 then
						local only = inner.cols[1][1]
						cell.leaf, cell.grid = only.leaf, only.grid
						if target == inner or target.parent == inner then
							target, region = cell, { x = cell.x, y = cell.y, r = cell.r, b = cell.b }
						end
					end
					return target, region
				end
			end
		end
	end
end

-- Brings a grid that lost its shape back to the fill pattern: when it has fewer columns
-- than its cells could fill, or columns differ by more than one cell, its cells are laid
-- out again row by row in reading order. Cells keep their windows, so clusters stay
-- together; this goes for the grids inside cells too. Reshaped grids go into changed.
local function normalize(grid, changed)
	local cells = {}
	local min, max = math.huge, 0
	for _, col in ipairs(grid.cols) do
		min, max = math.min(min, #col), math.max(max, #col)
		for _, cell in ipairs(col) do
			table.insert(cells, cell)
			if cell.grid then
				normalize(cell.grid, changed)
			end
		end
	end
	local c = math.min(#cells, COLS)
	if #grid.cols >= c and max - min <= 1 then
		return
	end
	table.insert(changed, grid)
	table.sort(cells, function(a, b)
		if math.abs(a.y - b.y) > 2 then
			return a.y < b.y
		end
		return a.x < b.x
	end)
	grid.cols = {}
	for i = 1, c do
		grid.cols[i] = {}
	end
	for k, cell in ipairs(cells) do
		table.insert(grid.cols[(k - 1) % c + 1], cell)
	end
end

-- Call before a tiled window leaves its workspace (closed, hidden or moved). The windows
-- left behind keep their cells, so clusters stay together, and the layout is rebuilt as
-- an even grid once the window is gone.
function M.release(w)
	local ws = w and w.workspace
	if not ws or ws.special or w.floating or not w.mapped then
		return
	end
	local mon = ws.monitor
	if not mon or not mon.active_workspace or mon.active_workspace.id ~= ws.id then
		return
	end
	local grid = parse(items(ws))
	if not grid then
		return
	end
	local target, region = remove(grid, w)
	if not target then
		return
	end
	-- A root grid of one cell holding a grid is that grid
	local whole = target == grid
	while cellCount(grid) == 1 and grid.cols[1][1].grid do
		grid = grid.cols[1][1].grid
		whole = true
	end
	local changed = {}
	normalize(grid, changed)
	-- Only the changed part is rebuilt, unless reshaping reached outside of it
	for _, g in ipairs(changed) do
		if g == target.parent then
			target, region = g, g.box
			whole = whole or g == grid
		end
	end
	for _, g in ipairs(changed) do
		local b = g.box
		if b.x < region.x - 3 or b.y < region.y - 3 or b.r > region.r + 3 or b.b > region.b + 3 then
			whole = true
		end
	end
	local full = toTree(grid)
	local sub = not whole and partTree(target) or nil
	local plan = {}
	local function leaves(node)
		if node.win then
			table.insert(plan, node.win.stable_id)
		else
			leaves(node.a)
			leaves(node.b)
		end
	end
	leaves(full)
	if #plan < 2 then
		return
	end
	local wsId, gone = ws.id, w.stable_id
	hl.timer(function()
		-- Only when exactly the planned windows are left
		local left, n = {}, 0
		for _, it in ipairs(items(wsId)) do
			left[it.win.stable_id] = true
			n = n + 1
		end
		if left[gone] or n ~= #plan then
			return
		end
		for _, id in ipairs(plan) do
			if not left[id] then
				return
			end
		end
		local active = hl.get_active_window()
		if sub then
			snapshot.applyTree(wsId, sub, region, full)
		else
			snapshot.applyTree(wsId, full)
		end
		if active then
			hl.dispatch(hl.dsp.focus({ window = active }))
		end
	end, { timeout = 20, type = "oneshot" })
end

hl.on("window.open_early", onOpenEarly)
hl.on("window.open", onOpen)
hl.on("window.close", M.release)

return M
