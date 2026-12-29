local ctx = ...

function ctx.scanDescendants(root, fn, module)
	local diagnostics = ctx.core.diagnostics
	local label = module and module.Name or 'scan'
	return ctx.core.modules.Scan.run({
		root = root or workspace,
		visit = fn,
		module = module,
		spawn = task.spawn,
		wait = task.wait,
		report = function(err)
			diagnostics:report('scan', label, err)
		end,
	})
end
