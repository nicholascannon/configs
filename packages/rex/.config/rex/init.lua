local pi_models = {
  sol = "openai-codex/gpt-6.2-sol",
  astra = "openai-codex/gpt-6.3-astra",
}

rex.action{
  name = "dev_session",
  title = "Dev: nvim + Claude or Pi session",
  description = "Open a session in a directory with nvim on the left and Claude or Pi on the right",
  args = { dir = "string?", model = "string?", effort = "string?" },
  run = function(ctx, args)
    local dir = args.dir or rex.ui.input{ title = "Directory" }
    if not dir or dir == "" then return end

    if dir:match("^[~/]") then
      dir = dir:gsub("^~", os.getenv("HOME"))
    else
      -- The Rex server's PATH lacks Homebrew, so rex.exec cannot find a bare "zoxide".
      local match = rex.exec({ "/opt/homebrew/bin/zoxide", "query", "--", dir })
      if not match or not match.ok then return rex.log("warn", "zoxide found no match for " .. dir) end
      dir = match.stdout:gsub("\n$", "")
    end

    local model = args.model or "opus"
    local effort = args.effort or "medium"

    -- Only prompt in the palette; `rex do dev_session dir=... model=... effort=...` skips it.
    if not args.dir then
      local pickedModel = rex.ui.pick{
        title = "Model",
        items = {
          { id = "opus", title = "Opus", subtitle = "default" },
          { id = "sonnet", title = "Sonnet" },
          { id = "sol", title = "Sol", subtitle = "Pi" },
          { id = "astra", title = "Astra", subtitle = "Pi" },
        },
      }
      if not pickedModel then return end

      local pickedEffort = rex.ui.pick{
        title = "Effort",
        items = {
          { id = "medium", title = "Medium", subtitle = "default" },
          { id = "low", title = "Low" },
          { id = "high", title = "High" },
        },
      }
      if not pickedEffort then return end

      model = args.model or pickedModel
      effort = args.effort or pickedEffort
    end

    local pi_model = pi_models[model]
    local agent_command = pi_model
      and ("pi --model %s --thinking %s"):format(pi_model, effort)
      or ("claude --model %s --effort %s"):format(model, effort)

    local session, err = rex.call("session.create", {
      initial_windows = { {
        layout = rex.layout.horizontal(
          0.67,
          rex.layout.block{
            flavor = "com.superlogical.terminal.shell",
            options = { cwd = dir, initial_input = "nvim\r" },
          },
          rex.layout.block{
            flavor = "com.superlogical.terminal.shell",
            -- `command` skips .zshrc, which adds agent binaries to PATH.
            options = { cwd = dir, initial_input = agent_command .. "\r" },
          }
        ),
      } },
    })
    if not session then return rex.log("warn", "session.create failed: " .. tostring(err)) end

    -- Needs "Remote Control" on in Rex.app's Settings > General, or the app refuses the action.
    local _, select_err = rex.call("client.perform", {
      client_id = ctx.client_id,
      action = "session.select",
      args = { session_id = session.session_id },
    })
    if select_err then rex.log("warn", "could not focus new session: " .. select_err) end
    return session
  end,
}
