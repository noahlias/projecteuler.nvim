local cache = require "projecteuler.cache"
local config = require "projecteuler.config"
local picker = require "projecteuler.picker"
local session = require "projecteuler.session"
local view = require "projecteuler.view"

local M = {}

local state = {
  opts = nil,
  refreshing = false,
}

local function opts()
  if not state.opts then
    state.opts = config.resolve()
  end

  return state.opts
end

local function notify(message, level)
  vim.notify(message, level or vim.log.levels.INFO, { title = "Project Euler" })
end

local function check_requirements()
  if vim.fn.executable "curl" ~= 1 then
    notify("Project Euler requires `curl` in PATH", vim.log.levels.ERROR)
  end
end

local function get_cookie()
  return session.get_cookie(opts())
end

local function resolve_problem_id(id)
  if id and id ~= "" then
    return tonumber(id)
  end

  local current = vim.b.projecteuler_problem_id
  if current then
    return tonumber(current)
  end

  local bufname = vim.api.nvim_buf_get_name(0)
  return tonumber(bufname:match("projecteuler://(%d+)"))
end

local function problem_status(id)
  local progress = cache.get_cached_progress(opts())
  if not progress then
    return nil
  end

  if progress.solved_lookup and progress.solved_lookup[id] then
    return "solved"
  end

  if progress.unsolved_lookup and progress.unsolved_lookup[id] then
    return "open"
  end

  return nil
end

local function open_with_system_browser(url)
  local current_opts = opts()
  if current_opts.browser_cmd and current_opts.browser_cmd ~= "" then
    local command = current_opts.browser_cmd:gsub("%%URL%%", url)
    vim.fn.jobstart(command, { detach = true })
    return
  end

  if vim.ui.open then
    local ok = pcall(vim.ui.open, url)
    if ok then
      return
    end
  end

  if vim.fn.has "mac" == 1 then
    vim.fn.jobstart({ "open", url }, { detach = true })
    return
  end

  vim.fn.jobstart({ "xdg-open", url }, { detach = true })
end

function M.setup(user_opts)
  state.opts = config.resolve(user_opts)
  vim.fn.mkdir(state.opts.cache_dir, "p")
  check_requirements()

  vim.api.nvim_create_user_command("ProjectEuler", function()
    M.open_picker()
  end, { desc = "Browse Project Euler problems" })

  vim.api.nvim_create_user_command("ProjectEulerProblem", function(command_opts)
    local id = tonumber(command_opts.args)
    if not id then
      notify("Problem id is required", vim.log.levels.ERROR)
      return
    end

    M.open_problem(id)
  end, {
    nargs = 1,
    desc = "Open a Project Euler problem",
  })

  vim.api.nvim_create_user_command("ProjectEulerRefresh", function()
    M.refresh()
  end, { desc = "Refresh Project Euler archive cache" })

  vim.api.nvim_create_user_command("ProjectEulerOpenBrowser", function(command_opts)
    M.open_in_browser(command_opts.args)
  end, {
    nargs = "?",
    desc = "Open a Project Euler problem in the browser",
  })

  vim.api.nvim_create_user_command("ProjectEulerCookie", function()
    M.prompt_cookie()
  end, { desc = "Paste and save a Project Euler cookie" })

  vim.api.nvim_create_user_command("ProjectEulerCookieFromClipboard", function()
    M.set_cookie(vim.fn.getreg "+")
  end, { desc = "Save a Project Euler cookie from the clipboard" })

  vim.api.nvim_create_user_command("ProjectEulerCookieClear", function()
    M.clear_cookie()
  end, { desc = "Clear the saved Project Euler cookie" })

  vim.api.nvim_create_user_command("ProjectEulerStats", function()
    M.open_stats()
  end, { desc = "Show Project Euler stats" })
end

function M.refresh()
  if state.refreshing then
    notify("Project Euler refresh already running")
    return
  end

  local current_opts = opts()
  state.refreshing = true
  notify "Project Euler refresh started"

  local function fail(err)
    state.refreshing = false
    notify(err, vim.log.levels.ERROR)
  end

  cache.load_archive_async(current_opts, nil, true, function(archive)
    local cookie = get_cookie()
    if cookie then
      cache.load_progress_async(current_opts, cookie, true, function(progress)
        state.refreshing = false
        notify(
          ("Project Euler refreshed. Solved %d/%d problems."):format(
            progress.solved_count,
            archive.total
          )
        )
      end, fail)
      return
    end

    state.refreshing = false
    notify(("Project Euler archive refreshed (%d problems)."):format(archive.total))
  end, fail)
end

local function show_problem(problem, id)
  problem.status = problem_status(id)
  view.open(problem)
  vim.keymap.set("n", "q", "<cmd>close<cr>", {
    buffer = true,
    silent = true,
    desc = "Close Project Euler window",
  })
  vim.keymap.set("n", "go", function()
    M.open_in_browser(id)
  end, {
    buffer = true,
    silent = true,
    desc = "Open current Project Euler problem in browser",
  })
  vim.keymap.set("n", "gr", function()
    M.open_problem(id, true)
  end, {
    buffer = true,
    silent = true,
    desc = "Refresh current Project Euler problem",
  })
end

function M.open_problem(id, force)
  local current_opts = opts()

  if not force then
    local cached = cache.get_cached_problem(current_opts, id)
    if cached then
      show_problem(cached, id)
      return
    end
  end

  notify(("Fetching Project Euler problem %d..."):format(id))
  cache.load_problem_async(current_opts, id, nil, force == true, function(problem)
    show_problem(problem, id)
  end, function(err)
    notify(err, vim.log.levels.ERROR)
  end)
end

function M.get_progress(force)
  local cookie = get_cookie()
  if not cookie then
    return nil
  end

  local current_opts = opts()
  local ok, result = pcall(cache.load_progress, current_opts, cookie, force == true)
  if not ok then
    notify(result, vim.log.levels.ERROR)
    return nil
  end

  return result
end

function M.get_stats(force)
  local archive = cache.load_archive(opts(), force == true)
  local progress = M.get_progress(force)
  local solved_count = progress and progress.solved_count or 0
  local unsolved_count = archive.total - solved_count

  return {
    authenticated = progress ~= nil,
    username = progress and progress.username or nil,
    rank = progress and progress.rank or nil,
    solved_count = solved_count,
    unsolved_count = unsolved_count,
    solved_ids = progress and progress.solved_ids or {},
    unsolved_ids = progress and progress.unsolved_ids or {},
    total = archive.total,
    archive = archive,
    progress = progress,
  }
end

function M.open_stats()
  local ok, result = pcall(M.get_stats, false)
  if not ok then
    notify(result, vim.log.levels.ERROR)
    return
  end

  view.open_stats(result)
end

function M.open_in_browser(id)
  local problem_id = resolve_problem_id(id)
  if not problem_id then
    notify("Problem id is required", vim.log.levels.ERROR)
    return
  end

  open_with_system_browser(opts().problem_url(problem_id))
end

function M.open_picker()
  local current_opts = opts()
  local ok, result = pcall(function()
    local archive = cache.load_archive(current_opts, false)
    local progress = M.get_progress(false)
    picker.open(current_opts, M, archive, progress)
  end)
  if not ok then
    notify(result, vim.log.levels.ERROR)
  end
end

function M.clear_cookie()
  local current_opts = opts()
  session.clear(current_opts)
  cache.clear_progress(current_opts)
  notify "Project Euler cookie cleared"
end

function M.set_cookie(cookie)
  local normalized = session.normalize_cookie(cookie)
  if normalized == "" then
    notify("Cookie value is empty", vim.log.levels.ERROR)
    return
  end

  local current_opts = opts()
  local ok, parsed = pcall(cache.load_progress, current_opts, normalized, true)
  if not ok then
    notify(parsed, vim.log.levels.ERROR)
    return
  end

  session.save_cookie(current_opts, normalized)
  notify(
    ("Authenticated%s. Solved %d problems."):format(
      parsed.username and (" as " .. parsed.username) or "",
      parsed.solved_count
    )
  )
end

function M.prompt_cookie()
  local clipboard = session.normalize_cookie(vim.fn.getreg "+")
  vim.ui.input({
    prompt = "Project Euler Cookie: ",
    default = clipboard,
  }, function(input)
    if input and input ~= "" then
      M.set_cookie(input)
    end
  end)
end

return M
