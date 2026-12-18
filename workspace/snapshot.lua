-- Captures the tiled layout of a workspace and rebuilds it exactly later, including
-- sizes. Works for any dwindle layout: it is cut into halves (a straight line through
-- the whole area) recursively and rebuilt top-down by splitting windows.

local M = {}

local PARKING = "special:layouttmp"

local function box(w)
	local x, y = w.at.x or w.at[1], w.at.y or w.at[2]
	local wd, h = w.size.x or w.size[1], w.size.y or w.size[2]
	return { x = x, y = y, r = x + wd, b = y + h }
end

-- Tiled windows of a workspace as { win, box }
function M.capture(ws)
	local items = {}
	for _, w in ipairs(hl.get_workspace_windows(ws) or {}) do
		if w.mapped and not w.floating and not w.hidden then
			table.insert(items, { win = w, box = box(w) })
		end
	end
	return items
end

-- Splits items by a straight cut. vertical: a line top to bottom (left | right)
local function cut(items, vertical)
	local lo, hi = vertical and "x" or "y", vertical and "r" or "b"
	local edges = {}
	for _, it in ipairs(items) do
		table.insert(edges, it.box[hi])
	end
	table.sort(edges)
	for _, e in ipairs(edges) do
		local a, b = {}, {}
		local ok = true
		for _, it in ipairs(items) do
			if it.box[hi] <= e + 2 then
				table.insert(a, it)
			elseif it.box[lo] >= e - 2 then
				table.insert(b, it)
			else
				ok = false
				break
			end
		end
		if ok and #a > 0 and #b > 0 then
			return a, b
		end
	end
	return nil
end

local function extent(items, vertical)
	local lo, hi = vertical and "x" or "y", vertical and "r" or "b"
	local min, max = math.huge, -math.huge
	for _, it in ipairs(items) do
		min = math.min(min, it.box[lo])
		max = math.max(max, it.box[hi])
	end
	return min, max
end

-- Binary tree: leaf { win } or { a, b, vertical, ratio }
local function tree(items)
	if #items == 1 then
		return { win = items[1].win }
	end
	for _, vertical in ipairs({ true, false }) do
		local a, b = cut(items, vertical)
		if a then
			local aMin, aMax = extent(a, vertical)
			local bMin, bMax = extent(b, vertical)
			local share = ((aMax + bMin) / 2 - aMin) / (bMax - aMin)
			return { a = tree(a), b = tree(b), vertical = vertical, ratio = 2 * share }
		end
	end
	return nil
end

local function first(node)
	while not node.win do
		node = node.a
	end
	return node.win
end

local function valid(node)
	if not node then
		return false
	end
	if node.win then
		return true
	end
	return valid(node.a) and valid(node.b)
end

-- Splits window x (which covers node's area) until it matches node
local function grow(ws, node, x)
	if node.win then
		return
	end
	local y = first(node.b)
	hl.dispatch(hl.dsp.focus({ window = x }))
	hl.dispatch(hl.dsp.layout("preselect " .. (node.vertical and "r" or "d")))
	hl.dispatch(hl.dsp.window.move({ workspace = ws, window = y, follow = false }))
	hl.dispatch(hl.dsp.focus({ window = x }))
	hl.dispatch(hl.dsp.layout(string.format("splitratio %.4f exact", node.ratio)))
	grow(ws, node.a, x)
	grow(ws, node.b, y)
end

-- Rebuilds a captured layout on workspace ws (id or name). The windows may be on any
-- workspace (e.g. hidden). Returns false if the layout can't be rebuilt.
function M.apply(ws, items)
	local root = tree(items)
	if not valid(root) then
		return false
	end
	local x = first(root)
	for _, it in ipairs(items) do
		if it.win ~= x then
			hl.dispatch(hl.dsp.window.move({ workspace = PARKING, window = it.win, follow = false }))
		end
	end
	local cur = x.workspace
	if not cur or (cur.id ~= ws and cur.name ~= tostring(ws)) then
		hl.dispatch(hl.dsp.window.move({ workspace = ws, window = x, follow = false }))
	end
	grow(ws, root, x)
	return true
end

return M
