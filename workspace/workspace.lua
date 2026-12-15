local monprime = HOST_VARS.monPrimary
local monsecond = HOST_VARS.monSecondary or HOST_VARS.monPrimary

-- Every context: slots 1-3 on the primary monitor, 4-9 on the secondary, 10 has no rule
for c = 0, 8 do
	for s = 1, 9 do
		hl.workspace_rule({ workspace = tostring(c * 10 + s), monitor = s <= 3 and monprime or monsecond })
	end
end
