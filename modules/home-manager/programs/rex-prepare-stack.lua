rex.action{
  name = "jj_prepare_stack",
  title = "Prepare JJ Stack…",
  category = "Worktrees",
  description = "Review the workspace and bookmark, then optionally rebase and advance it without publishing.",
  args = { bookmark = "string?", apply = "boolean?" },
  run = function(ctx, args)
    if not ctx.block_id then error("Open a terminal in the task workspace first.", 0) end
    if not rex.exec.session then error("Prepare JJ Stack requires Rex Server 1.0.2-preview.1 or later.", 0) end

    local function run(argv, cwd)
      local result, err = rex.exec.session(argv, { block = ctx.block_id, cwd = cwd, timeout = 8 })
      if not result then error(err, 0) end
      if result.timed_out then error("JJ stack command timed out.", 0) end
      if result.truncated then error("JJ stack command output was truncated.", 0) end
      if not result.ok then error(result.output, 0) end
      return result.output
    end

    local function read_json(argv, cwd)
      local value, err = rex.json.decode(run(argv, cwd))
      if err then error(err, 0) end
      return value
    end

    local function pick(spec)
      local id, why, detail = rex.ui.pick(spec)
      if not id and why ~= "cancelled" then error(detail or why, 0) end
      return id
    end

    local bookmark = args.bookmark
    local interactive = ctx.origin == "palette" or ctx.origin == "key"
    if not bookmark then
      if not interactive then error("Pass bookmark=<task bookmark>.", 0) end
      local items = read_json({ "jj-prepare-stack", "--list" })
      if #items == 0 then error("No task bookmark on the current JJ stack.", 0) end
      bookmark = pick{ title = "Choose a task bookmark", items = items }
      if not bookmark then return end
    end

    local plan = read_json({ "jj-prepare-stack", "--check", bookmark })
    if args.apply ~= true then
      if not interactive or args.apply == false or not (plan.rebase or plan.advance) then return plan end
      local title = plan.rebase and "Rebase onto trunk" or "Advance bookmark to @-"
      if plan.rebase and plan.advance then title = "Rebase onto trunk and advance bookmark" end
      local chosen = pick{
        title = "Prepare " .. bookmark .. "?",
        items = { { id = "apply", title = title, subtitle = plan.cwd, detail = plan.trunk:sub(1, 12) } },
      }
      if not chosen then return end
    end
    return run({ "jj-prepare-stack", "--apply", bookmark, plan.operation }, plan.cwd)
  end,
}
