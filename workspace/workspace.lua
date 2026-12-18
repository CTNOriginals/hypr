local monprime = HOST_VARS.monPrimary
local monsecond = HOST_VARS.monSecondary or HOST_VARS.monPrimary

local primarySlots = HOST_VARS.primarySlots or 3

-- Every context: slots 1..primarySlots on the primary monitor, the rest on the secondary,
-- slot 10 has no rule
for c = 0, 8 do
	for s = 1, 9 do
		hl.workspace_rule({ workspace = tostring(c * 10 + s), monitor = s <= primarySlots and monprime or monsecond })
	end
end
