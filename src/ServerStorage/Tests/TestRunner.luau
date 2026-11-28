--!strict
-- Minimal dependency-free test runner. Run from Studio (Edit mode or command bar):
--   require(game.ServerStorage.Tests.TestRunner).RunAll()
-- Every ModuleScript in this folder named *.spec returns function(t) ... end.

local TestRunner = {}

export type T = {
	it: (name: string, fn: () -> ()) -> (),
	expectEq: (actual: any, expected: any, msg: string?) -> (),
	expectTrue: (cond: any, msg: string?) -> (),
	expectNear: (actual: number, expected: number, tol: number, msg: string?) -> (),
}

function TestRunner.RunAll(): (number, number, { string })
	local passed, failed = 0, 0
	local failures: { string } = {}
	local specs = {}
	for _, child in ipairs(script.Parent:GetChildren()) do
		if child:IsA("ModuleScript") and string.match(child.Name, "%.spec$") then
			table.insert(specs, child)
		end
	end
	table.sort(specs, function(a, b)
		return a.Name < b.Name
	end)

	for _, spec in ipairs(specs) do
		local currentSuite = spec.Name
		local t: T = {
			it = function(name: string, fn: () -> ())
				local ok, err = pcall(fn)
				if ok then
					passed += 1
				else
					failed += 1
					table.insert(failures, string.format("%s > %s: %s", currentSuite, name, tostring(err)))
				end
			end,
			expectEq = function(actual: any, expected: any, msg: string?)
				if actual ~= expected then
					error(
						string.format(
							"%sexpected %s, got %s",
							if msg then msg .. ": " else "",
							tostring(expected),
							tostring(actual)
						),
						2
					)
				end
			end,
			expectTrue = function(cond: any, msg: string?)
				if not cond then
					error(msg or "expected condition to be true", 2)
				end
			end,
			expectNear = function(actual: number, expected: number, tol: number, msg: string?)
				if math.abs(actual - expected) > tol then
					error(
						string.format(
							"%sexpected %s ± %s, got %s",
							if msg then msg .. ": " else "",
							tostring(expected),
							tostring(tol),
							tostring(actual)
						),
						2
					)
				end
			end,
		}
		local ok, specFn = pcall(require, spec)
		if not ok then
			failed += 1
			table.insert(failures, spec.Name .. " failed to load: " .. tostring(specFn))
		else
			local ranOk, runErr = pcall(specFn :: any, t)
			if not ranOk then
				failed += 1
				table.insert(failures, spec.Name .. " crashed: " .. tostring(runErr))
			end
		end
	end

	print(string.format("[Tests] %d passed, %d failed", passed, failed))
	for _, f in ipairs(failures) do
		warn("[Tests] FAIL " .. f)
	end
	return passed, failed, failures
end

return TestRunner
