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

local parser = require("blink-ripgrep.backends.search_output_parser")

local file = assert(io.open(path, "rb"))
local output = file:read("*a")
file:close()

if backend ~= "none" then
  assert(backend == "gitgrep" or backend == "ripgrep", "unknown backend")
  parser.parse(output, cwd, backend)
end
