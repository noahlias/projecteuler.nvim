local M = {}

local function status_icon(status)
  if status == "solved" then
    return "󰄵"
  end

  if status == "open" then
    return "󰄱"
  end

  return "󰇘"
end

local function status_label(status)
  if status == "solved" then
    return "Solved"
  end

  if status == "open" then
    return "Open"
  end

  return "Unknown"
end

local function open_markdown_buffer(name, lines, width_ratio)
  vim.cmd "botright vsplit"

  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_win_set_buf(win, buf)
  vim.api.nvim_buf_set_name(buf, name)

  vim.api.nvim_set_option_value("bufhidden", "wipe", { buf = buf })
  vim.api.nvim_set_option_value("buftype", "nofile", { buf = buf })
  vim.api.nvim_set_option_value("swapfile", false, { buf = buf })
  vim.api.nvim_set_option_value("modifiable", true, { buf = buf })
  vim.api.nvim_set_option_value("filetype", "markdown", { buf = buf })
  vim.api.nvim_set_option_value("readonly", false, { buf = buf })

  vim.api.nvim_set_option_value("wrap", true, { win = win })
  vim.api.nvim_set_option_value("linebreak", true, { win = win })
  vim.api.nvim_set_option_value("breakindent", true, { win = win })
  vim.api.nvim_set_option_value("number", false, { win = win })
  vim.api.nvim_set_option_value("relativenumber", false, { win = win })
  vim.api.nvim_set_option_value("signcolumn", "no", { win = win })
  vim.api.nvim_set_option_value("spell", false, { win = win })
  vim.api.nvim_set_option_value("conceallevel", 2, { win = win })

  if width_ratio then
    vim.api.nvim_win_set_width(win, math.max(60, math.floor(vim.o.columns * width_ratio)))
  end

  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.api.nvim_set_option_value("modifiable", false, { buf = buf })
  vim.api.nvim_set_option_value("readonly", true, { buf = buf })
  return buf
end

local function progress_bar(current, total, width)
  if total <= 0 then
    return "░"
  end

  local filled = math.floor((current / total) * width + 0.5)
  if filled > width then
    filled = width
  end

  return string.rep("█", filled) .. string.rep("░", width - filled)
end

local function bucket_char(solved, total)
  if solved <= 0 then
    return "░"
  end

  if solved >= total then
    return "█"
  end

  local ratio = solved / total
  if ratio >= 0.75 then
    return "▓"
  end

  if ratio >= 0.4 then
    return "▒"
  end

  return "░"
end

local function heatmap_lines(stats)
  local bucket_size = 10
  local columns = 14
  local buckets = {}
  local solved_lookup = {}

  for _, id in ipairs(stats.solved_ids or {}) do
    solved_lookup[id] = true
  end

  for start_id = 1, stats.total, bucket_size do
    local solved = 0
    local finish_id = math.min(stats.total, start_id + bucket_size - 1)

    for id = start_id, finish_id do
      if solved_lookup[id] then
        solved = solved + 1
      end
    end

    buckets[#buckets + 1] = {
      start_id = start_id,
      finish_id = finish_id,
      solved = solved,
      total = finish_id - start_id + 1,
      char = bucket_char(solved, finish_id - start_id + 1),
    }
  end

  local lines = {
    "```text",
  }

  local row = {}
  for index, bucket in ipairs(buckets) do
    row[#row + 1] = bucket.char
    if (#row == columns) or index == #buckets then
      local row_start = buckets[index - #row + 1].start_id
      local row_end = bucket.finish_id
      lines[#lines + 1] = ("%03d-%03d  %s"):format(row_start, row_end, table.concat(row, " "))
      row = {}
    end
  end

  lines[#lines + 1] = "```"
  lines[#lines + 1] = ""
  lines[#lines + 1] = "- `░` none"
  lines[#lines + 1] = "- `▒` some solved"
  lines[#lines + 1] = "- `▓` most solved"
  lines[#lines + 1] = "- `█` bucket complete"
  lines[#lines + 1] = "- each cell represents 10 problems"

  return lines
end

local function add_metadata_callout(lines, problem, status)
  table.insert(lines, "> [!INFO]")
  table.insert(lines, ("> Problem: **#%d**"):format(problem.id))
  table.insert(lines, ("> Status: **%s %s**"):format(status_icon(status), status_label(status)))

  if problem.solved_by then
    table.insert(lines, ("> Community solves: **%d**"):format(problem.solved_by))
  end

  if problem.difficulty ~= nil then
    table.insert(lines, ("> Difficulty: **%d**"):format(problem.difficulty))
  end

  if problem.published_on and problem.published_on ~= "" then
    table.insert(lines, ("> Published: %s"):format(problem.published_on))
  end

  table.insert(lines, ("> Source: [Project Euler Problem](%s)"):format(problem.url))
end

local function render_lines(problem, status)
  local lines = {
    ("# %s Problem %d: %s"):format(status_icon(status), problem.id, problem.title),
    "",
  }

  add_metadata_callout(lines, problem, status)

  vim.list_extend(lines, {
    "",
    "## 󰘦 Statement",
    "",
  })

  vim.list_extend(lines, vim.split(problem.statement, "\n", { plain = true }))

  vim.list_extend(lines, {
    "",
    "## 󰌌 Quick Links",
    "",
    ("- [Open problem page](%s)"):format(problem.url),
    ("- [Open archives](https://projecteuler.net/archives)"),
    ("- [Open recent problems](https://projecteuler.net/recent)"),
    "",
    "## 󰄾 Actions",
    "",
    "- `go` opens this problem in your browser.",
    "- `gr` refreshes this problem from Project Euler.",
    "- `q` closes this window.",
  })

  return lines
end

function M.preview(problem)
  return table.concat(render_lines(problem, problem.status), "\n")
end

function M.open(problem)
  local buf = open_markdown_buffer(("projecteuler://%d"):format(problem.id), render_lines(problem, problem.status), 0.52)
  vim.b[buf].projecteuler_problem_id = problem.id
end

function M.open_stats(stats)
  local completion = 0
  if stats.total > 0 then
    completion = (stats.solved_count / stats.total) * 100
  end

  local by_id = {}
  for _, item in ipairs((stats.archive and stats.archive.items) or {}) do
    by_id[item.id] = item
  end

  local lines = {
    "# 󰊴 Project Euler Dashboard",
    "",
    ("> [!SUMMARY]"),
    ("> Session: **%s**"):format(stats.authenticated and "Authenticated" or "Guest"),
    stats.username and ("> User: **%s**"):format(stats.username) or "> User: **Unknown**",
    stats.rank and stats.rank ~= "" and ("> Rank: **%s**"):format(stats.rank) or "> Rank: **Unavailable**",
    "",
    "## 󰄬 Progress",
    "",
    ("`%s`  **%.1f%%**"):format(progress_bar(stats.solved_count, stats.total, 24), completion),
    "",
    ("- 󰄵 Solved: **%d / %d**"):format(stats.solved_count, stats.total),
    ("- 󰄱 Open: **%d**"):format(stats.unsolved_count),
  }

  vim.list_extend(lines, {
    "",
    "## 󰆍 Commands",
    "",
    "- `:ProjectEuler` opens the full browser.",
    "- `:ProjectEulerRefresh` refreshes archive and progress data.",
    "- `:ProjectEulerCookie` updates the saved Project Euler cookie.",
    "- `:ProjectEulerCookieClear` removes the saved Project Euler cookie.",
  })

  vim.list_extend(lines, {
    "",
    "## 󰞌 Heatmap",
    "",
  })
  vim.list_extend(lines, heatmap_lines(stats))

  if stats.unsolved_ids and #stats.unsolved_ids > 0 then
    lines[#lines + 1] = ""
    lines[#lines + 1] = "## 󰄱 Next Unsolved Problems"
    lines[#lines + 1] = ""

    for index = 1, math.min(20, #stats.unsolved_ids) do
      local id = stats.unsolved_ids[index]
      local item = by_id[id]
      local title = item and item.title or "Unknown title"
      lines[#lines + 1] = ("- [Problem %d: %s](https://projecteuler.net/problem=%d)"):format(id, title, id)
    end
  end

  if stats.solved_ids and #stats.solved_ids > 0 then
    lines[#lines + 1] = ""
    lines[#lines + 1] = "## 󰄵 Recent Solved Snapshot"
    lines[#lines + 1] = ""

    local start_index = math.max(1, #stats.solved_ids - 9)
    for index = #stats.solved_ids, start_index, -1 do
      local id = stats.solved_ids[index]
      local item = by_id[id]
      local title = item and item.title or "Unknown title"
      lines[#lines + 1] = ("- [Problem %d: %s](https://projecteuler.net/problem=%d)"):format(id, title, id)
    end
  end

  open_markdown_buffer("projecteuler://stats", lines, 0.42)
end

return M
