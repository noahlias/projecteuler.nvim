local parse = require "projecteuler.parse"

local function fixture_path(name)
  local root = vim.fn.expand("~/.local/share/nvim/lazy/projecteuler.nvim")
  return vim.fs.joinpath(root, "tests", "fixtures", "projecteuler", name)
end

local function read_fixture(name)
  return table.concat(vim.fn.readfile(fixture_path(name)), "\n")
end

describe("projecteuler.parse", function()
  it("parses archive pages", function()
    local parsed = parse.parse_archive_page(read_fixture "archives_page1.html")

    assert.are.same(20, parsed.pages)
    assert.are.same(979, parsed.total)
    assert.are.same(3, #parsed.items)
    assert.are.same({
      id = 1,
      title = "Multiples of 3 or 5",
      solved_by = 1035865,
    }, parsed.items[1])
  end)

  it("parses problem pages", function()
    local parsed = parse.parse_problem(
      read_fixture "problem_1.html",
      "https://projecteuler.net/problem=1"
    )

    assert.are.same(1, parsed.id)
    assert.are.same("Multiples of 3 or 5", parsed.title)
    assert.are.same(1035865, parsed.solved_by)
    assert.are.same(0, parsed.difficulty)
    assert.are.same("https://projecteuler.net/problem=1", parsed.url)
    assert.is_truthy(parsed.statement:match "below %$1000%$")
    assert.is_truthy(parsed.statement:match "sum of these multiples is %$23%$")
  end)

  it("parses authenticated progress pages", function()
    local parsed = parse.parse_progress(read_fixture "progress.html")

    assert.are.same("alias", parsed.username)
    assert.are.same("Tetrahedron", parsed.rank)
    assert.are.same(2, parsed.solved_count)
    assert.are.same(1, parsed.unsolved_count)
    assert.is_true(parsed.solved_lookup[1])
    assert.is_true(parsed.solved_lookup[3])
    assert.is_true(parsed.unsolved_lookup[2])
  end)

  it("reports auth errors for unauthenticated progress pages", function()
    local ok, err = pcall(parse.parse_progress, read_fixture "progress_unauthenticated.html")

    assert.is_false(ok)
    assert.is_truthy(tostring(err):match "auth required")
  end)
end)
