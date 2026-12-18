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

	local next, wrap
	for _, w in ipairs(hl.get_workspace_windows(cur.workspace)) do
		if w.stable_id ~= cur.stable_id and w.mapped and not w.floating and not w.hidden then
			local b = box(w)
			-- Same row: overlaps the current centre line
			local inLine
			if horizontal then
				inLine = b.y <= c.cy and b.b >= c.cy
			else
				inLine = b.x <= c.cx and b.r >= c.cx
			end
			if inLine then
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
				if d >= -10 then
					if not next or d < next.d then
						next = { w = w, d = d }
					end
				elseif not wrap or d < wrap.d then
					-- Furthest window behind us is the other end of the line
					wrap = { w = w, d = d }
				end
			end
		end
	end

	local target = (next or wrap)
	if target then
		hl.dispatch(hl.dsp.focus({ window = target.w }))
	end
end

return M
