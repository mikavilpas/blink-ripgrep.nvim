-- Parse the saved output of a search command. Used by `mise run benchmark`.
--
-- Usage: nvim --clean --headless -l parse-search-output.lua <gitgrep|ripgrep|none> <file> <cwd>
--
-- "none" does everything except the parsing. It shows how much of the time is
-- spent on starting Neovim and reading the file.

local script = vim.fs.abspath(debug.getinfo(1, "S").source:sub(2))
vim.opt.runtimepath:prepend(vim.fs.dirname(vim.fs.dirname(script)))

-- selene: allow(global_usage)
local args = _G.arg -- set by nvim -l
local backend, path, cwd = args[1], args[2], args[3]

local git_grep = require("blink-ripgrep.backends.git_grep.git_grep_parser")
local ripgrep = require("blink-ripgrep.backends.ripgrep.ripgrep_parser")

local file = assert(io.open(path, "rb"))
local output = file:read("*a")
file:close()

if backend == "gitgrep" then
  git_grep.parse_output(vim.split(output, "\n"), cwd)
elseif backend == "ripgrep" then
  ripgrep.parse(vim.split(output, "\n"), cwd)
else
  assert(backend == "none", "unknown backend")
end
