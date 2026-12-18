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

return M
