local Sequence = {}

function Sequence.run(core, host, indexPath, context)
	local index = core.loader:require(indexPath, indexPath)
	local started = 0
	for _, entry in index do
		core.registry:define({
			id = entry.id,
			category = entry.category,
			deps = entry.deps,
			init = function(ctx)
				local clock = core.clock or os.clock
				local began = clock()
				local ok, err = pcall(core.loader.run, core.loader, entry.file, entry.id, ctx)
				if core.perf then
					core.perf:module(entry.id, clock() - began, ok)
				end
				if not ok then
					error(err, 0)
				end
			end,
		})
	end
	core.registry:startAll(context, function()
		started += 1
		if started % 8 == 0 then
			host.task.wait()
		end
	end)
	return started
end

return Sequence
