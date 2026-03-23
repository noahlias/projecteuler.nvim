local M = {}

local function build_cmd(url, headers)
  local cmd = {
    "curl",
    "-L",
    "--silent",
    "--show-error",
  }

  for _, header in ipairs(headers or {}) do
    cmd[#cmd + 1] = "-H"
    cmd[#cmd + 1] = header
  end

  cmd[#cmd + 1] = url
  return cmd
end

local function curl(url, headers)
  local result = vim.system(build_cmd(url, headers), { text = true }):wait()

  if result.code ~= 0 then
    error(result.stderr ~= "" and result.stderr or ("request failed: " .. url))
  end

  return result.stdout
end

local function curl_async(url, headers, on_done, on_error)
  vim.system(build_cmd(url, headers), { text = true }, function(result)
    vim.schedule(function()
      if result.code ~= 0 then
        on_error(result.stderr ~= "" and result.stderr or ("request failed: " .. url))
        return
      end

      on_done(result.stdout)
    end)
  end)
end

local function cookie_headers(cookie)
  if not cookie or cookie == "" then
    return {}
  end

  return { "Cookie: " .. cookie }
end

function M.fetch_archive_page(opts, page, cookie)
  if page <= 1 then
    return curl(opts.archive_url, cookie_headers(cookie))
  end

  return curl(("%s;page=%d"):format(opts.archive_url, page), cookie_headers(cookie))
end

function M.fetch_archive_page_async(opts, page, cookie, on_done, on_error)
  if page <= 1 then
    curl_async(opts.archive_url, cookie_headers(cookie), on_done, on_error)
    return
  end

  curl_async(("%s;page=%d"):format(opts.archive_url, page), cookie_headers(cookie), on_done, on_error)
end

function M.fetch_problem(opts, id, cookie)
  return curl(opts.problem_url(id), cookie_headers(cookie))
end

function M.fetch_problem_async(opts, id, cookie, on_done, on_error)
  curl_async(opts.problem_url(id), cookie_headers(cookie), on_done, on_error)
end

function M.fetch_progress(opts, cookie)
  return curl(opts.progress_url, cookie_headers(cookie))
end

function M.fetch_progress_async(opts, cookie, on_done, on_error)
  curl_async(opts.progress_url, cookie_headers(cookie), on_done, on_error)
end

return M
