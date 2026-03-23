local fetch = require "projecteuler.fetch"
local parse = require "projecteuler.parse"

local M = {}

local function ensure_dir(path)
  vim.fn.mkdir(path, "p")
end

local function read_json(path)
  local fd = vim.uv.fs_open(path, "r", 420)
  if not fd then
    return nil
  end

  local stat = vim.uv.fs_fstat(fd)
  local content = stat and vim.uv.fs_read(fd, stat.size, 0) or nil
  vim.uv.fs_close(fd)

  if not content or content == "" then
    return nil
  end

  return vim.json.decode(content)
end

local function write_json(path, value)
  local fd = assert(vim.uv.fs_open(path, "w", 420))
  vim.uv.fs_write(fd, vim.json.encode(value), 0)
  vim.uv.fs_close(fd)
end

local function is_fresh(path, ttl)
  local stat = vim.uv.fs_stat(path)
  if not stat then
    return false
  end

  return (os.time() - stat.mtime.sec) < ttl
end

local function archive_cache_path(opts)
  return vim.fs.joinpath(opts.cache_dir, "archives.json")
end

local function progress_cache_path(opts)
  return vim.fs.joinpath(opts.cache_dir, "progress.json")
end

local function problems_dir(opts)
  return vim.fs.joinpath(opts.cache_dir, "problems")
end

local function problem_cache_path(opts, id)
  return vim.fs.joinpath(problems_dir(opts), ("%d.json"):format(id))
end

local function normalize_archive(entries)
  table.sort(entries, function(left, right)
    return left.id < right.id
  end)

  return entries
end

local function make_lookup(ids)
  local lookup = {}

  for _, id in ipairs(ids or {}) do
    lookup[id] = true
  end

  return lookup
end

local function hydrate_progress(progress)
  if not progress then
    return nil
  end

  progress.solved_lookup = make_lookup(progress.solved_ids)
  progress.unsolved_lookup = make_lookup(progress.unsolved_ids)
  progress.solved_count = progress.solved_count or #(progress.solved_ids or {})
  progress.unsolved_count = progress.unsolved_count or #(progress.unsolved_ids or {})
  return progress
end

local function progress_for_storage(progress)
  return {
    username = progress.username,
    rank = progress.rank,
    solved_ids = progress.solved_ids,
    unsolved_ids = progress.unsolved_ids,
    solved_count = progress.solved_count,
    unsolved_count = progress.unsolved_count,
    refreshed_at = progress.refreshed_at,
  }
end

function M.load_archive(opts, force)
  ensure_dir(opts.cache_dir)

  local cache_file = archive_cache_path(opts)
  if not force and is_fresh(cache_file, opts.archive_ttl) then
    local cached = read_json(cache_file)
    if cached and cached.items then
      return cached
    end
  end

  local first_page = parse.parse_archive_page(fetch.fetch_archive_page(opts, 1))
  local items = vim.deepcopy(first_page.items)

  for page = 2, first_page.pages do
    local parsed = parse.parse_archive_page(fetch.fetch_archive_page(opts, page))
    vim.list_extend(items, parsed.items)
  end

  local payload = {
    refreshed_at = os.time(),
    pages = first_page.pages,
    total = first_page.total,
    items = normalize_archive(items),
  }

  write_json(cache_file, payload)
  return payload
end

function M.load_archive_async(opts, cookie, force, on_done, on_error)
  ensure_dir(opts.cache_dir)

  local cache_file = archive_cache_path(opts)
  if not force and is_fresh(cache_file, opts.archive_ttl) then
    local cached = read_json(cache_file)
    if cached and cached.items then
      on_done(cached)
      return
    end
  end

  fetch.fetch_archive_page_async(opts, 1, cookie, function(first_html)
    local ok, first_page = pcall(parse.parse_archive_page, first_html)
    if not ok then
      on_error(first_page)
      return
    end

    local items = vim.deepcopy(first_page.items)
    local page = 2

    local function finish()
      local payload = {
        refreshed_at = os.time(),
        pages = first_page.pages,
        total = first_page.total,
        items = normalize_archive(items),
      }

      local ok_write, err = pcall(write_json, cache_file, payload)
      if not ok_write then
        on_error(err)
        return
      end

      on_done(payload)
    end

    local function step()
      if page > first_page.pages then
        finish()
        return
      end

      fetch.fetch_archive_page_async(opts, page, cookie, function(page_html)
        local ok_page, parsed = pcall(parse.parse_archive_page, page_html)
        if not ok_page then
          on_error(parsed)
          return
        end

        vim.list_extend(items, parsed.items)
        page = page + 1
        step()
      end, on_error)
    end

    step()
  end, on_error)
end

function M.get_cached_progress(opts)
  return hydrate_progress(read_json(progress_cache_path(opts)))
end

function M.load_progress(opts, cookie, force)
  ensure_dir(opts.cache_dir)

  local cache_file = progress_cache_path(opts)
  if not force and is_fresh(cache_file, opts.progress_ttl) then
    local cached = hydrate_progress(read_json(cache_file))
    if cached then
      return cached
    end
  end

  local parsed = parse.parse_progress(fetch.fetch_progress(opts, cookie))
  parsed.refreshed_at = os.time()
  write_json(cache_file, progress_for_storage(parsed))
  return hydrate_progress(parsed)
end

function M.load_progress_async(opts, cookie, force, on_done, on_error)
  ensure_dir(opts.cache_dir)

  local cache_file = progress_cache_path(opts)
  if not force and is_fresh(cache_file, opts.progress_ttl) then
    local cached = hydrate_progress(read_json(cache_file))
    if cached then
      on_done(cached)
      return
    end
  end

  fetch.fetch_progress_async(opts, cookie, function(html)
    local ok, parsed = pcall(parse.parse_progress, html)
    if not ok then
      on_error(parsed)
      return
    end

    parsed.refreshed_at = os.time()
    local ok_write, err = pcall(write_json, cache_file, progress_for_storage(parsed))
    if not ok_write then
      on_error(err)
      return
    end

    on_done(hydrate_progress(parsed))
  end, on_error)
end

function M.clear_progress(opts)
  vim.fn.delete(progress_cache_path(opts))
end

function M.get_cached_problem(opts, id)
  return read_json(problem_cache_path(opts, id))
end

function M.load_problem(opts, id, force)
  ensure_dir(opts.cache_dir)
  ensure_dir(problems_dir(opts))

  local cache_file = problem_cache_path(opts, id)
  if not force and is_fresh(cache_file, opts.problem_ttl) then
    local cached = read_json(cache_file)
    if cached then
      return cached
    end
  end

  local parsed = parse.parse_problem(fetch.fetch_problem(opts, id), opts.problem_url(id))
  parsed.refreshed_at = os.time()
  write_json(cache_file, parsed)
  return parsed
end

function M.load_problem_async(opts, id, cookie, force, on_done, on_error)
  ensure_dir(opts.cache_dir)
  ensure_dir(problems_dir(opts))

  local cache_file = problem_cache_path(opts, id)
  if not force and is_fresh(cache_file, opts.problem_ttl) then
    local cached = read_json(cache_file)
    if cached then
      on_done(cached)
      return
    end
  end

  fetch.fetch_problem_async(opts, id, cookie, function(html)
    local ok, parsed = pcall(parse.parse_problem, html, opts.problem_url(id))
    if not ok then
      on_error(parsed)
      return
    end

    parsed.refreshed_at = os.time()
    local ok_write, err = pcall(write_json, cache_file, parsed)
    if not ok_write then
      on_error(err)
      return
    end

    on_done(parsed)
  end, on_error)
end

return M
