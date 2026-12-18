-- Recoverable close: a closed window is first hidden for closeUndoTimeout seconds, so it
-- can be brought back in the same place and size. After the timeout it really closes.

local M = {}

local HIDDEN = "special:closed"
local TIMEOUT = (HOST_VARS.closeUndoTimeout or 30) * 1000

local snapshot = require("workspace.snapshot")

-- Pending closes, newest last: { win, ws, floating, box, layout }
local stack = {}

local function box(w)
	local x, y = w.at.x or w.at[1], w.at.y or w.at[2]
	local wd, h = w.size.x or w.size[1], w.size.y or w.size[2]
	return { x = x, y = y, w = wd, h = h, r = x + wd, b = y + h, cx = x + wd / 2, cy = y + h / 2 }
end

local function hidden(w)
	return w.workspace ~= nil and w.workspace.name == HIDDEN
end

local function remove(entry)
	for i, e in ipairs(stack) do
		if e == entry then
			table.remove(stack, i)
			return
		end
	end
end

local function schedule(entry)
	hl.timer(function()
		remove(entry)
		if hidden(entry.win) then
			hl.dispatch(hl.dsp.window.close({ window = entry.win }))
		end
	end, { timeout = TIMEOUT, type = "oneshot" })
end

function M.close()
	local w = hl.get_active_window()
	if not w or not w.workspace or hidden(w) then
		return
	end
	local ws = w.workspace
	local entry = {
		win = w,
		ws = ws.special and ws.name or ws.id,
		floating = w.floating,
		box = box(w),
		-- The whole tiled layout, to put everything back exactly
		layout = not w.floating and snapshot.capture(ws) or nil,
	}
	table.insert(stack, entry)
	require("workspace.grid").release(w)
	hl.dispatch(hl.dsp.window.move({ workspace = HIDDEN, window = w, follow = false }))
	schedule(entry)
end

function M.closeNow()
	hl.dispatch(hl.dsp.window.close())
end

-- Which side of the window that took its space the closed window was on
local function side(old, cur)
	if old.w < cur.w - 10 then
		return math.abs(old.x - cur.x) < math.abs(old.r - cur.r) and "l" or "r"
	elseif old.h < cur.h - 10 then
		return math.abs(old.y - cur.y) < math.abs(old.b - cur.b) and "u" or "d"
	end
	return nil
end

-- Are the tiled windows on ws exactly the ones in layout, apart from w?
local function sameWindows(ws, layout, w)
	local want = {}
	local count = 0
	for _, it in ipairs(layout) do
		if it.win.stable_id ~= w.stable_id then
			want[it.win.stable_id] = true
			count = count + 1
		end
	end
	for _, it in ipairs(snapshot.capture(ws)) do
		if not want[it.win.stable_id] then
			return false
		end
		count = count - 1
	end
	return count == 0
end

function M.undo()
	local entry
	repeat
		entry = table.remove(stack)
	until not entry or hidden(entry.win)
	if not entry then
		return
	end
	local w, old = entry.win, entry.box
	local ws = entry.ws or hl.get_active_workspace().id

	-- If the workspace still has exactly the other windows from when it was closed,
	-- rebuild that layout as it was
	if entry.layout and sameWindows(ws, entry.layout, w) and snapshot.apply(ws, entry.layout) then
		hl.dispatch(hl.dsp.focus({ window = w }))
		return
	end

	if entry.floating then
		hl.dispatch(hl.dsp.window.move({ workspace = ws, window = w, follow = false }))
		hl.dispatch(hl.dsp.window.move({ x = old.x, y = old.y, window = w }))
		hl.dispatch(hl.dsp.window.resize({ x = old.w, y = old.h, window = w }))
		hl.dispatch(hl.dsp.focus({ window = w }))
		return
	end

	-- The layout changed meanwhile: share the old spot 50/50 with the window that now
	-- covers it, on the side the closed window was on
	local covering
	for _, other in ipairs(hl.get_workspace_windows(ws) or {}) do
		if other.mapped and not other.floating and not other.hidden then
			local b = box(other)
			if old.cx >= b.x and old.cx <= b.r and old.cy >= b.y and old.cy <= b.b then
				covering = other
				local dir = side(old, b) or (b.w >= b.h and "r" or "d")
				hl.dispatch(hl.dsp.focus({ window = other }))
				hl.dispatch(hl.dsp.layout("preselect " .. dir))
				break
			end
		end
	end
	hl.dispatch(hl.dsp.window.move({ workspace = ws, window = w, follow = false }))
	hl.dispatch(hl.dsp.focus({ window = w }))
	if covering then
		hl.dispatch(hl.dsp.layout("splitratio 1 exact"))
	end
end

-- A config reload loses the stack: windows still hidden get a new timeout and can be
-- restored onto the current workspace
local hiddenWs = hl.get_workspace(HIDDEN)
if hiddenWs then
	for _, w in ipairs(hl.get_workspace_windows(hiddenWs) or {}) do
		local entry = { win = w, floating = w.floating, box = box(w) }
		table.insert(stack, entry)
		schedule(entry)
	end
end

return M
