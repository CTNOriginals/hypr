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

-- The rebuild takes windows out and puts them back, which would fade and pop them out
-- and in. These animations are switched off during it; windows still move smoothly
-- into their new place. hl.animation is wrapped to remember the configured values,
-- so they can be switched back on (this module loads before the animations are set).
local QUIET = { "fadeIn", "fadeOut", "windowsIn", "windowsOut" }
local animations = {}
local animation = hl.animation
hl.animation = function(spec)
	if type(spec) == "table" and spec.leaf then
		animations[spec.leaf] = spec
	end
	return animation(spec)
end

local function quiet(on)
	for _, leaf in ipairs(QUIET) do
		local spec = animations[leaf]
		if spec and spec.enabled ~= false then
			local s = {}
			for k, v in pairs(spec) do
				s[k] = v
			end
			s.enabled = not on
			animation(s)
		end
	end
end

local function on(w, ws)
	local cur = w.workspace
	return cur and (cur.id == ws or cur.name == tostring(ws))
end

-- Takes all windows of node out of the layout but the first one, which then covers the
-- area the node had (when the node is one piece of the layout). Returns that window.
local function collapse(ws, node, x)
	if node.win then
		if node.win ~= x and not on(node.win, PARKING) then
			hl.dispatch(hl.dsp.window.move({ workspace = PARKING, window = node.win, follow = false }))
		end
		return
	end
	collapse(ws, node.a, x)
	collapse(ws, node.b, x)
end

local function build(ws, root, region, full)
	local x = first(root)
	collapse(ws, root, x)
	if not on(x, ws) then
		hl.dispatch(hl.dsp.window.move({ workspace = ws, window = x, follow = false }))
	end
	-- Only part of the layout: when x doesn't cover exactly that part, it wasn't one
	-- piece of the layout, then the whole layout is rebuilt instead
	if region and full then
		local b = box(x)
		if math.abs(b.x - region.x) > 3 or math.abs(b.y - region.y) > 3
			or math.abs(b.r - region.r) > 3 or math.abs(b.b - region.b) > 3 then
			build(ws, full)
			return
		end
	end
	grow(ws, root, x)
end

local function run(ws, root, region, full)
	quiet(true)
	local ok, err = pcall(build, ws, root, region, full)
	-- The animations start when the next frame renders, switch them back on after that
	hl.timer(function()
		quiet(false)
	end, { timeout = 100, type = "oneshot" })
	if not ok then
		error(err)
	end
	return true
end

-- Rebuilds a captured layout on workspace ws (id or name). The windows may be on any
-- workspace (e.g. hidden). Returns false if the layout can't be rebuilt.
function M.apply(ws, items)
	local root = tree(items)
	if not valid(root) then
		return false
	end
	return run(ws, root)
end

-- Builds layout tree root ({ win } or { a, b, vertical, ratio }, ratio: twice the share
-- of a). With region (a box), root is only the part of the layout in that area and the
-- rest stays as it is; when that isn't possible, the whole layout full is built.
-- Only the windows of the rebuilt part are taken out and put back.
function M.applyTree(ws, root, region, full)
	if not valid(root) or (full and not valid(full)) then
		return false
	end
	return run(ws, root, region, full)
end

return M
