-- Context workspaces: 9 contexts of 10 slots each.
-- Context c, slot s -> workspace (c - 1) * 10 + s. Locked slots ignore the context.

local M = {}

local STATE_FILE = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-ctx"
-- Last slot per monitor per context, one "context monitor slot" per line
local MEMORY_FILE = STATE_FILE .. "-memory"
-- Start directory per context, one "context path" per line (written by ctx-config.sh)
local DIRS_FILE = STATE_FILE .. "-dirs"

local locked = {}
for _, s in ipairs(HOST_VARS.lockedSlots or {}) do
	locked[s] = true
end

local function readContext()
	local f = io.open(STATE_FILE, "r")
	if not f then
		return 1
	end
	local c = tonumber(f:read("*l"))
	f:close()
	return (c and c >= 1 and c <= 9) and c or 1
end

M.current = readContext()

-- Line 1: context, line 2: locked slots (read by waybar)
local function writeState()
	local f = io.open(STATE_FILE, "w")
	if f then
		f:write(M.current .. "\n" .. table.concat(HOST_VARS.lockedSlots or {}, ",") .. "\n")
		f:close()
	end
end

writeState()

-- memory[context][monitor] = slot that monitor was on when the context was left
local memory = {}

local f = io.open(MEMORY_FILE, "r")
if f then
	for line in f:lines() do
		local c, mon, slot = line:match("^(%d+) (%S+) (%d+)$")
		if c then
			c = tonumber(c)
			memory[c] = memory[c] or {}
			memory[c][mon] = tonumber(slot)
		end
	end
	f:close()
end

local function writeMemory()
	local out = io.open(MEMORY_FILE, "w")
	if out then
		for c, mons in pairs(memory) do
			for mon, slot in pairs(mons) do
				out:write(c .. " " .. mon .. " " .. slot .. "\n")
			end
		end
		out:close()
	end
end

local function writeContext()
	writeState()
	-- Lets waybar know the context changed
	hl.dispatch(hl.dsp.event("ctx>>" .. M.current))
end

function M.isLocked(slot)
	return locked[slot] == true
end

function M.ws(slot, context)
	if locked[slot] then
		return slot
	end
	return ((context or M.current) - 1) * 10 + slot
end

function M.slotOf(id)
	if not id or id < 1 then
		return nil
	end
	return (id - 1) % 10 + 1
end

function M.special(context)
	local c = context or M.current
	return c == 1 and "magic" or ("magic" .. c)
end

function M.focus(slot)
	hl.dispatch(hl.dsp.focus({ workspace = M.ws(slot) }))
end

function M.move(slot)
	local w = hl.get_active_window()
	if w and w.workspace and w.workspace.id ~= M.ws(slot) then
		require("workspace.grid").release(w)
	end
	hl.dispatch(hl.dsp.window.move({ workspace = M.ws(slot) }))
end

function M.toggleSpecial()
	hl.dispatch(hl.dsp.workspace.toggle_special(M.special()))
end

function M.moveToSpecial()
	require("workspace.grid").release(hl.get_active_window())
	hl.dispatch(hl.dsp.window.move({ workspace = "special:" .. M.special() }))
end

-- Prompts for the name and start directory of the current context
function M.configure()
	hl.exec_cmd(
		HOST_VARS.terminal
			.. " --class hypr-ctx-config -e "
			.. os.getenv("HOME")
			.. "/.config/hypr/workspace/ctx-config.sh "
			.. M.current
	)
end

function M.dir(context)
	local c = tostring(context or M.current)
	local f = io.open(DIRS_FILE, "r")
	if not f then
		return nil
	end
	for line in f:lines() do
		local lc, path = line:match("^(%d+) (.+)$")
		if lc == c then
			f:close()
			return path
		end
	end
	f:close()
	return nil
end

-- Opens the terminal in the current context's start directory, if it has one
function M.terminal()
	local dir = M.dir()
	if dir then
		hl.exec_cmd("cd '" .. dir:gsub("'", "'\\''") .. "' 2>/dev/null; " .. HOST_VARS.terminal)
	else
		hl.exec_cmd(HOST_VARS.terminal)
	end
end

-- Swaps the context numbers a and b at the start of each "context value" line in a file
local function swapLines(file, a, b)
	local f = io.open(file, "r")
	if not f then
		return
	end
	local lines = {}
	for line in f:lines() do
		local c, rest = line:match("^(%d+) (.*)$")
		c = tonumber(c)
		if c == a then
			c = b
		elseif c == b then
			c = a
		end
		table.insert(lines, c and (c .. " " .. rest) or line)
	end
	f:close()
	f = io.open(file, "w")
	if f then
		f:write(table.concat(lines, "\n") .. (#lines > 0 and "\n" or ""))
		f:close()
	end
end

-- Moves the current context to number b, swapping with b if it is in use. Windows keep
-- their layout (the workspaces are renumbered), and the name, start directory,
-- scratchpad and remembered workspaces go along. You stay with your context.
function M.moveContext(b)
	local a = M.current
	if b == a or b < 1 or b > 9 then
		return
	end

	for s = 1, 10 do
		if not locked[s] then
			local idA, idB = M.ws(s, a), M.ws(s, b)
			local hasA, hasB = hl.get_workspace(idA) ~= nil, hl.get_workspace(idB) ~= nil
			local tmp = 900 + s
			if hasA and hasB then
				hl.dispatch(hl.dsp.workspace.change_id({ workspace = idA, id = tmp }))
				hl.dispatch(hl.dsp.workspace.change_id({ workspace = idB, id = idA }))
				hl.dispatch(hl.dsp.workspace.change_id({ workspace = tmp, id = idB }))
			elseif hasA then
				hl.dispatch(hl.dsp.workspace.change_id({ workspace = idA, id = idB }))
			elseif hasB then
				hl.dispatch(hl.dsp.workspace.change_id({ workspace = idB, id = idA }))
			end
		end
	end

	-- Scratchpads: swap their windows
	local function specialWindows(c)
		local ws = hl.get_workspace("special:" .. M.special(c))
		return ws and hl.get_workspace_windows(ws) or {}
	end
	local winsA, winsB = specialWindows(a), specialWindows(b)
	for _, w in ipairs(winsA) do
		hl.dispatch(hl.dsp.window.move({ workspace = "special:" .. M.special(b), window = w, follow = false }))
	end
	for _, w in ipairs(winsB) do
		hl.dispatch(hl.dsp.window.move({ workspace = "special:" .. M.special(a), window = w, follow = false }))
	end

	memory[a], memory[b] = memory[b], memory[a]
	writeMemory()
	swapLines(STATE_FILE .. "-names", a, b)
	swapLines(DIRS_FILE, a, b)

	M.current = b
	writeContext()
end

function M.switch(context)
	if context == M.current then
		return
	end

	local focused = hl.get_active_monitor()

	-- Close this context's special workspace if it is open
	if focused and focused.active_special_workspace then
		hl.dispatch(hl.dsp.workspace.toggle_special((focused.active_special_workspace.name:gsub("^special:", ""))))
	end

	-- Remember where each monitor was in the context we leave
	local leaving = {}
	memory[M.current] = leaving

	M.current = context
	local remembered = memory[context] or {}

	-- Every monitor on an unlocked slot goes to its remembered slot in the new
	-- context, or the same slot if there is nothing remembered
	local targets = {}
	for _, m in ipairs(hl.get_monitors()) do
		local ws = m.active_workspace
		local slot = ws and M.slotOf(ws.id)
		if slot and not locked[slot] then
			leaving[m.name] = slot
			local target = remembered[m.name] or slot
			table.insert(targets, { monitor = m.name, ws = M.ws(target), focused = m.focused })
		end
	end
	writeMemory()

	-- Do the focused monitor last so focus ends up there
	table.sort(targets, function(a, b)
		return (not a.focused) and b.focused
	end)

	for _, t in ipairs(targets) do
		hl.dispatch(hl.dsp.focus({ monitor = t.monitor }))
		hl.dispatch(hl.dsp.focus({ workspace = t.ws }))
	end

	writeContext()
end

return M
