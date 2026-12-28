local M = {}

---@class(exact) blink-ripgrep.SearchOutput
---@field files table<string, blink-ripgrep.MatchedFile>

---@class(exact) blink-ripgrep.MatchedFile
---@field type "gitgrep" | "ripgrep" the backend that found the matches
---@field matches table<string,blink-ripgrep.Match>
---@field path string the path of the file

---@class blink-ripgrep.Match
---@field line_number number
---@field start_col number
---@field end_col number
---@field match {text: string} the matched text

-- Parse the output of `git grep` or `rg`. Both are told to print each match on
-- its own line, with null bytes between the fields:
--
--   other-file.lua\0003\00014\0Hippopotamus234
--
-- Each matched text is only included once, for the first file it is found in.
-- There is no useful way to display the same match multiple times.
--
-- PERF: this blocks the editor and runs for every match in the project. Most
-- matches are duplicates, so only the text is extracted before checking for
-- that. Work that is only needed for displaying a single item belongs in the
-- documentation rendering.
---@param output string
---@param cwd string
---@param type "gitgrep" | "ripgrep"
---@return blink-ripgrep.SearchOutput
function M.parse(output, cwd, type)
  local find, sub = string.find, string.sub
  local cwd_prefix = cwd .. "/"

  ---@type table<string, blink-ripgrep.MatchedFile>
  local files = {}
  ---@type table<string, boolean>
  local seen_texts = {}

  local line_start = 1
  while true do
    local path_end = find(output, "\0", line_start, true)
    local line_number_end = path_end and find(output, "\0", path_end + 1, true)
    local column_end = line_number_end
      and find(output, "\0", line_number_end + 1, true)
    if not column_end then
      break
    end

    local line_end = find(output, "\n", line_start, true) or (#output + 1)

    -- Skip lines that are not matches. For example, ripgrep prints a warning
    -- when it finds out that a file it has printed matches for is binary.
    if column_end < line_end then
      local text = sub(output, column_end + 1, line_end - 1)

      if not seen_texts[text] then
        seen_texts[text] = true

        local path = sub(output, line_start, path_end - 1)
        if sub(path, 1, #cwd_prefix) == cwd_prefix then
          path = sub(path, #cwd_prefix + 1)
        end

        local file = files[path]
        if not file then
          file = { type = type, matches = {}, path = path }
          files[path] = file
        end

        local line_number =
          tonumber(sub(output, path_end + 1, line_number_end - 1))
        local column =
          tonumber(sub(output, line_number_end + 1, column_end - 1))
        local start_col = assert(column) - 1
        file.matches[text] = {
          match = { text = text },
          start_col = start_col,
          end_col = start_col + #text,
          line_number = assert(line_number),
        }
      end
    end

    line_start = line_end + 1
  end

  return { files = files }
end

return M
