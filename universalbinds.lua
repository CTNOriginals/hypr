-- Makes normal binds also work inside submaps (like the leader), so you don't have to
-- leave the leader to e.g. move focus. Load this before any binds are made.
-- Binds made inside a submap stay local to it, and a bind can opt out with
-- { submap_universal = false } (e.g. the key that enters a submap).

local bind, defineSubmap = hl.bind, hl.define_submap
local inSubmap = false

local function local_(fn)
	return function(...)
		inSubmap = true
		local ok, err = pcall(fn, ...)
		inSubmap = false
		if not ok then
			error(err)
		end
	end
end

hl.define_submap = function(name, resetOrFn, fn)
	if type(resetOrFn) == "function" then
		return defineSubmap(name, local_(resetOrFn))
	end
	return defineSubmap(name, resetOrFn, fn and local_(fn))
end

hl.bind = function(keys, dispatcher, opts)
	if not inSubmap then
		opts = opts or {}
		if opts.submap_universal == nil then
			opts.submap_universal = true
		end
	end
	return bind(keys, dispatcher, opts)
end
