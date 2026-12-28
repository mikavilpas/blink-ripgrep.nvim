#!/usr/bin/env -S nvim --clean --headless -l
--MISE description="Measure the search and parser performance against a repository on disk"
--MISE deny_net=true
--MISE deny_write=true
--MISE env={TMPDIR="/tmp", NVIM_LOG_FILE="/dev/null"}
--USAGE arg "[repository]" help="Path to the repository to search in" default="."
--USAGE flag "--prefix <prefix>" help="The text to search completions for" default="con"
--USAGE flag "--runs <runs>" help="How many times to run each command (default: decided by hyperfine)"

-- The search runs in the background, but the parsing blocks the editor. That
-- makes the parsing time the more important one to keep low.

local script = vim.fs.abspath(debug.getinfo(1, "S").source:sub(2))
local plugin_root = vim.fs.dirname(vim.fs.dirname(script))
vim.opt.runtimepath:prepend(plugin_root)

-- shellescape() depends on the shell, and hyperfine expects posix quoting
vim.o.shell = "sh"

---@param message string
local function fail(message)
  -- nvim prints to stderr when running a script with -l
  print("Error: " .. message)
  os.exit(1)
end

local prefix = vim.env.usage_prefix or "con"

-- mise runs tasks in the project root, but relative paths should be resolved
-- from the directory the user is in
vim.fn.chdir(vim.env.MISE_ORIGINAL_CWD or ".")
local repository =
  vim.fs.abspath(vim.fs.normalize(vim.env.usage_repository or "."))
if vim.fn.isdirectory(repository) == 0 then
  fail("not a directory: " .. repository)
end
vim.fn.chdir(repository)
local cwd = assert(vim.uv.cwd())
local temp_dir = vim.fn.tempname()
vim.fn.mkdir(temp_dir, "p")

---@param benchmarks {name: string, command: string[]}[]
---@param extra_args? string[]
local function hyperfine(benchmarks, extra_args)
  local args = {
    "--shell=none",
    "--warmup=1",
    -- some programs do less work when they notice they write to /dev/null
    "--output=pipe",
  }
  if (vim.env.usage_runs or "") ~= "" then
    table.insert(args, "--runs=" .. vim.env.usage_runs)
  end
  vim.list_extend(args, extra_args or {})
  for _, benchmark in ipairs(benchmarks) do
    vim.list_extend(args, {
      "--command-name=" .. benchmark.name,
      table.concat(vim.tbl_map(vim.fn.shellescape, benchmark.command), " "),
    })
  end

  -- let hyperfine use the terminal directly to show its progress and colors
  local exit_code
  local handle, err = vim.uv.spawn(
    "hyperfine",
    { args = args, stdio = { 0, 1, 2 } },
    function(code)
      exit_code = code
    end
  )
  if not handle then
    fail("could not start hyperfine: " .. tostring(err))
  end
  while exit_code == nil do
    vim.uv.run("once")
  end
  if exit_code ~= 0 then
    fail("hyperfine exited with " .. exit_code)
  end
end

local config = require("blink-ripgrep").config
local searches = {}
if vim.fs.root(cwd, ".git") then
  local command = require("blink-ripgrep.backends.git_grep.gitgrep_command")
  table.insert(searches, {
    name = "gitgrep",
    command = assert(command.get_command(prefix, config)).command,
  })
else
  io.write("Skipping git grep, not a git repository\n")
end
do
  local command = require("blink-ripgrep.backends.ripgrep.ripgrep_command")
  table.insert(searches, {
    name = "ripgrep",
    command = assert(command.get_command(prefix, config)).command,
  })
end

---@param backend string
---@param output_file string
local function parse_command(backend, output_file)
  return {
    vim.v.progpath,
    "--clean",
    "--headless",
    "-l",
    vim.fs.joinpath(plugin_root, "scripts", "parse-search-output.lua"),
    backend,
    output_file,
    cwd,
  }
end

io.write(("Searching for %q in %s\n"):format(prefix, cwd))

local parsers = {}
for _, search in ipairs(searches) do
  local result = vim.system(search.command):wait()
  if result.code > 1 then
    fail(
      ("%s exited with %d: %s"):format(search.name, result.code, result.stderr)
    )
  end
  local _, line_count = result.stdout:gsub("\n", "")
  io.write(("  %s: %d lines of output\n"):format(search.name, line_count))

  local output_file = vim.fs.joinpath(temp_dir, search.name)
  local file = assert(io.open(output_file, "wb"))
  file:write(result.stdout)
  file:close()

  for _, backend in ipairs({ "none", search.name }) do
    table.insert(parsers, {
      name = backend == "none" and search.name .. " baseline (no parsing)"
        or search.name .. " parse",
      command = parse_command(backend, output_file),
    })
  end
end

io.write("\n# Search (runs in the background)\n\n")
io.flush()
hyperfine(
  vim.tbl_map(function(search)
    return { name = search.name .. " search", command = search.command }
  end, searches),
  {
    -- the search commands exit with 1 when there are no matches
    "--ignore-failure=1",
  }
)

io.write("\n# Parse (blocks the editor)\n\n")
io.flush()
local results_file = vim.fs.joinpath(temp_dir, "results.json")
hyperfine(parsers, { "--export-json=" .. results_file })

local results =
  vim.json.decode(table.concat(vim.fn.readfile(results_file), "\n")).results
io.write("\nMedian parse time without the baseline:\n")
for i, search in ipairs(searches) do
  local baseline = results[i * 2 - 1].summary.time_wall_clock
  local parse = results[i * 2].summary.time_wall_clock
  io.write(
    ("  %s: %.1f ms\n"):format(
      search.name,
      (parse.median - baseline.median) * 1000
    )
  )
end
