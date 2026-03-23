local M = {}

local function default_cache_dir()
  return vim.fs.joinpath(vim.fn.stdpath "data", "projecteuler.nvim")
end

function M.resolve(opts)
  return vim.tbl_deep_extend("force", {
    picker = "fzf-lua",
    archive_ttl = 60 * 60 * 24,
    problem_ttl = 60 * 60 * 24 * 30,
    progress_ttl = 60 * 10,
    cache_dir = default_cache_dir(),
    archive_url = "https://projecteuler.net/archives",
    progress_url = "https://projecteuler.net/progress",
    problem_url = function(id)
      return ("https://projecteuler.net/problem=%d"):format(id)
    end,
    browser_cmd = nil,
  }, opts or {})
end

return M
