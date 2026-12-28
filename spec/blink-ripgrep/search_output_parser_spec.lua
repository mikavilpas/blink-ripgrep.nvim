local parser = require("blink-ripgrep.backends.search_output_parser")
local assert = require("luassert")

---@param lines string[]
---@param cwd string
local function parse(lines, cwd)
  return parser.parse(table.concat(lines, "\n"), cwd, "gitgrep")
end

describe("search_output_parser", function()
  it("parses matches from multiple files", function()
    local output = parse({
      "dir/a file.lua\0003\00014\0Hippo1",
      "dir/a file.lua\0005\0001\0Hippo2",
      "/cwd/b.lua\0001\0002\0Hippo3",
      "",
    }, "/cwd")

    assert.same({
      files = {
        ["dir/a file.lua"] = {
          type = "gitgrep",
          path = "dir/a file.lua",
          matches = {
            Hippo1 = {
              match = { text = "Hippo1" },
              line_number = 3,
              start_col = 13,
              end_col = 19,
            },
            Hippo2 = {
              match = { text = "Hippo2" },
              line_number = 5,
              start_col = 0,
              end_col = 6,
            },
          },
        },
        ["b.lua"] = {
          type = "gitgrep",
          path = "b.lua",
          matches = {
            Hippo3 = {
              match = { text = "Hippo3" },
              line_number = 1,
              start_col = 1,
              end_col = 7,
            },
          },
        },
      },
    }, output)
  end)

  it("only includes the first occurrence of each text", function()
    local output = parse({
      "a.lua\0001\0001\0Hippo",
      "a.lua\0002\0001\0Hippo",
      "b.lua\0003\0001\0Hippo",
    }, "/cwd")

    assert.same({ "a.lua" }, vim.tbl_keys(output.files))
    assert.equal(1, output.files["a.lua"].matches.Hippo.line_number)
  end)

  it("skips lines that are not matches", function()
    local output = parse({
      "a.bin\0001\0001\0Hippo1",
      "a.bin: WARNING: stopped searching binary file after match",
      "--",
      "b.lua\0002-context line",
      "b.lua\0003\0001\0Hippo2",
      "",
      "2 matches",
      "",
    }, "/cwd")

    assert.same({ "Hippo1" }, vim.tbl_keys(output.files["a.bin"].matches))
    assert.same({ "Hippo2" }, vim.tbl_keys(output.files["b.lua"].matches))
    assert.equal(2, vim.tbl_count(output.files))
  end)

  it("handles empty output", function()
    assert.same({ files = {} }, parse({ "" }, "/cwd"))
  end)

  it("only shortens paths that are inside the cwd", function()
    local output = parse({ "/cwd-other/a.lua\0001\0001\0Hippo" }, "/cwd")
    assert.same({ "/cwd-other/a.lua" }, vim.tbl_keys(output.files))
  end)
end)
