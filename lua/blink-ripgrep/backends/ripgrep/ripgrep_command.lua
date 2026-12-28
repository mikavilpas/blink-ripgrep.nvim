---@class blink-ripgrep.RipgrepCommand
---@field command string[]
---@field root string
---@field additional_roots string[]
local RipgrepCommand = {}
RipgrepCommand.__index = RipgrepCommand

---@param prefix string
---@param options blink-ripgrep.Options
---@return blink-ripgrep.RipgrepCommand | nil, string? # The command to run, or an error message.
---@nodiscard
function RipgrepCommand.get_command(prefix, options)
  local cmd = {
    "rg",
    "--no-config",
    "--word-regexp",
    "--max-filesize=" .. options.backend.ripgrep.max_filesize,
    options.backend.ripgrep.search_casing,
  }

  for _, option in ipairs(options.backend.ripgrep.additional_rg_options) do
    table.insert(cmd, option)
  end

  -- The output format that the parser expects. These are after the user's
  -- options so that the user's options can't change the format.
  vim.list_extend(cmd, {
    "--no-heading",
    "--color=never",
    "--line-number",
    "--column",
    "--only-matching",
    -- use null bytes as separators because they can't be a part of file names
    "--null",
    "--field-match-separator=\\x00",
  })

  table.insert(cmd, "--")
  table.insert(cmd, prefix .. "[\\w_-]+")

  local root = vim.fs.root(0, options.project_root_marker)
  if options.backend.ripgrep.project_root_fallback then
    root = root or vim.fn.getcwd()
  end
  if root == nil then
    return nil,
      "Could not find project root, and project_root_fallback is disabled."
  end

  table.insert(cmd, root)
  for _, additional_root in
    ipairs(options.backend.ripgrep.additional_paths or {})
  do
    table.insert(cmd, additional_root)
  end

  local command = setmetatable({
    command = cmd,
    root = root,
  }, RipgrepCommand)

  return command
end

-- Print the command to :messages for debugging purposes.
function RipgrepCommand:debugify_for_shell()
  -- print the command to :messages for hacky debugging, but don't show it
  -- in the ui so that it doesn't interrupt the user's work
  local debug_cmd = vim.deepcopy(self.command)

  -- The pattern and the separator are not compatible with shell syntax, so
  -- quote them. The user should be able to copy paste the command into their
  -- posix compatible terminal.
  for i, argument in ipairs(debug_cmd) do
    if argument == self.root then
      debug_cmd[i] = vim.fn.fnameescape(argument)
    elseif argument:find("\\", 1, true) then
      debug_cmd[i] = "'" .. argument .. "'"
    end
  end

  local things = table.concat(debug_cmd, " ")
  vim.api.nvim_exec2("echomsg " .. vim.fn.string(things), {})
end

return RipgrepCommand
