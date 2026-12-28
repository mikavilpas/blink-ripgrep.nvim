local GitGrepParser = {}

-- TODO these types are just copies of the Ripgrep types, they should be shared

---@class(exact) blink-ripgrep.GitgrepOutput
---@field files table<string, blink-ripgrep.GitgrepFile>

---@class(exact) blink-ripgrep.GitgrepFile
---@field type "gitgrep"
---@field matches table<string,blink-ripgrep.Match>
---@field path string the path of the file

-- Each matched text is only included once, for the first file it is found in.
-- There is no useful way to display the same match multiple times.
--
-- PERF: this blocks the editor and runs for every match in the project, so
-- avoid doing anything expensive here. Work that is only needed for displaying
-- a single item belongs in the documentation rendering.
---@param lines string[]
---@param cwd string
function GitGrepParser.parse_output(lines, cwd)
  ---@type blink-ripgrep.GitgrepOutput
  local output = { files = {} }

  ---@type table<string, boolean>
  local seen_texts = {}

  for _, line in ipairs(lines) do
    if line ~= "" then
      -- example line:
      -- other-file.lua\\0003\\00014\\0Hippopotamus234
      --
      -- (%z matches a null byte, %Z matches anything else)
      local filename, line_number, column, text =
        line:match("^(%Z+)%z(%d+)%z(%d+)%z(%Z*)$")
      if not filename then
        error("Unexpected parts in line: " .. line)
      end

      if not seen_texts[text] then
        seen_texts[text] = true

        local relative_filename = filename
        if filename:sub(1, #cwd) == cwd then
          relative_filename = filename:sub(#cwd + 2)
        end

        local file = output.files[relative_filename]
        if not file then
          file = {
            type = "gitgrep",
            matches = {},
            path = relative_filename,
          }
          output.files[relative_filename] = file
        end

        local start_col = assert(tonumber(column)) - 1
        file.matches[text] = {
          match = { text = text },
          start_col = start_col,
          end_col = start_col + #text,
          line_number = assert(tonumber(line_number)),
        }
      end
    end
  end

  return output
end

return GitGrepParser
