-- Places the active window on one side of its dwindle sibling, changing the split
-- direction if needed: left/right puts them side by side, up/down stacks them.

local M = {}

local function pos()
	local w = hl.get_active_window()
	if not w then
		return nil
	end
	return { x = w.at.x or w.at[1], y = w.at.y or w.at[2] }
end

-- How far the window moved towards dir (negative is away from it)
local function moved(dir, a, b)
	if dir == "left" then
		return a.x - b.x
	elseif dir == "right" then
		return b.x - a.x
	elseif dir == "up" then
		return a.y - b.y
	end
	return b.y - a.y
end

-- Swaps the two sides of the split if that puts the window towards dir.
-- Returns true if the split is already along the axis of dir.
local function swapTowards(dir)
	local before = pos()
	hl.dispatch(hl.dsp.layout("swapsplit"))
	local d = moved(dir, before, pos())
	if d > 0 then
		return true
	end
	-- Wrong way or other axis: undo
	hl.dispatch(hl.dsp.layout("swapsplit"))
	return d < 0
end

function M.place(dir)
	if not pos() then
		return
	end
	if not swapTowards(dir) then
		hl.dispatch(hl.dsp.layout("togglesplit"))
		swapTowards(dir)
	end
end

local function box(w)
	local x, y = w.at.x or w.at[1], w.at.y or w.at[2]
	local wd, h = w.size.x or w.size[1], w.size.y or w.size[2]
	return { x = x, y = y, r = x + wd, b = y + h, cx = x + wd / 2, cy = y + h / 2 }
end

-- The line we are travelling along, so going through a big window comes out on the
-- same row/column it went in on: { id = window, x = column line, y = row line }
local anchor = {}

-- Moves focus in dir along the current row or column. At the edge it wraps to the
-- other end of the same row/column instead of jumping diagonally.
function M.focus(dir)
	local cur = hl.get_active_window()
	if not cur or cur.floating or not cur.workspace then
		hl.dispatch(hl.dsp.focus({ direction = dir }))
		return
	end
	local c = box(cur)
	local horizontal = dir == "left" or dir == "right"
	local same = anchor.id == cur.stable_id
	local lineX = same and anchor.x or c.cx
	local lineY = same and anchor.y or c.cy

	-- Is a better than b? Smallest distance first (for wrapping the most negative, so the
	-- far end of the line), then the one most in line with the current window, then the
	-- most recently focused
	local function better(a, b)
		if not b then
			return true
		end
		if math.abs(a.d - b.d) > 10 then
			return a.d < b.d
		end
		if math.abs(a.perp - b.perp) > 2 then
			return a.perp < b.perp
		end
		return a.w.focus_history_id < b.w.focus_history_id
	end

	local next, wrap
	for _, w in ipairs(hl.get_workspace_windows(cur.workspace)) do
		if w.stable_id ~= cur.stable_id and w.mapped and not w.floating and not w.hidden then
			local b = box(w)
			-- Same row/column: the ranges overlap (not just touch)
			local overlap, perp
			-- perp: how far the window is from the line (0 when the line goes through it)
			if horizontal then
				overlap = math.min(c.b, b.b) - math.max(c.y, b.y)
				perp = math.max(b.y - lineY, lineY - b.b, 0) + math.abs(b.cy - lineY) / 10000
			else
				overlap = math.min(c.r, b.r) - math.max(c.x, b.x)
				perp = math.max(b.x - lineX, lineX - b.r, 0) + math.abs(b.cx - lineX) / 10000
			end
			if overlap > 2 then
				-- Distance in dir; negative means behind us (wrap candidate)
				local d
				if dir == "left" then
					d = c.x - b.r
				elseif dir == "right" then
					d = b.x - c.r
				elseif dir == "up" then
					d = c.y - b.b
				else
					d = b.y - c.b
				end
				local cand = { w = w, d = d, perp = perp }
				if d >= -10 then
					if better(cand, next) then
						next = cand
					end
				elseif better(cand, wrap) then
					wrap = cand
				end
			end
		end
	end

	local target = next or wrap
	if target then
		local t = box(target.w)
		-- Keep the line we travel along if it goes through the new window
		local function keep(line, lo, hi, centre)
			return (line >= lo and line <= hi) and line or centre
		end
		anchor = {
			id = target.w.stable_id,
			x = horizontal and t.cx or keep(lineX, t.x, t.r, t.cx),
			y = horizontal and keep(lineY, t.y, t.b, t.cy) or t.cy,
		}
		hl.dispatch(hl.dsp.focus({ window = target.w }))
	end
end

return M
