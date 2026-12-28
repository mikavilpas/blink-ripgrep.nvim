local parser = require("blink-ripgrep.backends.git_grep.git_grep_parser")
local assert = require("luassert")

describe("git_grep_parser", function()
  it("parses matches from multiple files", function()
    local output = parser.parse_output({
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
    local output = parser.parse_output({
      "a.lua\0001\0001\0Hippo",
      "a.lua\0002\0001\0Hippo",
      "b.lua\0003\0001\0Hippo",
    }, "/cwd")

    assert.same({ "a.lua" }, vim.tbl_keys(output.files))
    assert.equal(1, output.files["a.lua"].matches.Hippo.line_number)
  end)

  it("raises an error for malformed lines", function()
    assert.has_error(function()
      parser.parse_output({ "a.lua\0001\0Hippo" }, "/cwd")
    end)
  end)
end)
