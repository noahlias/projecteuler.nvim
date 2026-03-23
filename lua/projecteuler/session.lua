local M = {}

local function session_path(opts)
  return vim.fs.joinpath(opts.cache_dir, "session.json")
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
  local fd = assert(vim.uv.fs_open(path, "w", 384))
  vim.uv.fs_write(fd, vim.json.encode(value), 0)
  vim.uv.fs_close(fd)
end

function M.normalize_cookie(cookie)
  local normalized = (cookie or ""):gsub("^%s*Cookie:%s*", "")
  normalized = normalized:gsub("[\r\n]", "")

  local parts = {}
  for part in normalized:gmatch "[^;]+" do
    local trimmed = part:gsub("^%s+", ""):gsub("%s+$", "")
    if trimmed ~= "" and trimmed:match "=" then
      parts[#parts + 1] = trimmed
    end
  end

  return table.concat(parts, "; ")
end

function M.load(opts)
  return read_json(session_path(opts))
end

function M.get_cookie(opts)
  local current = M.load(opts)
  return current and current.cookie or nil
end

function M.save_cookie(opts, cookie)
  vim.fn.mkdir(opts.cache_dir, "p")
  write_json(session_path(opts), {
    cookie = cookie,
    updated_at = os.time(),
  })
end

function M.clear(opts)
  vim.fn.delete(session_path(opts))
end

return M
