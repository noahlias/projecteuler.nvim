local cache = require "projecteuler.cache"
local view = require "projecteuler.view"

local M = {}

local function status_icon(item, progress)
  if not progress then
    return "󰇘"
  end

  if progress.solved_lookup and progress.solved_lookup[item.id] then
    return "󰄵"
  end

  if progress.unsolved_lookup and progress.unsolved_lookup[item.id] then
    return "󰄱"
  end

  return "󰇘"
end

local function status_prefix(item, progress)
  if not progress then
    return "guest"
  end

  if progress.solved_lookup and progress.solved_lookup[item.id] then
    return "solved"
  end

  if progress.unsolved_lookup and progress.unsolved_lookup[item.id] then
    return "open"
  end

  return "unknown"
end

local function entry_label(item, progress)
  return ("%s  %4d  %s  󰍹 %d"):format(
    status_icon(item, progress),
    item.id,
    item.title,
    item.solved_by or 0
  )
end

local function parse_entry_id(entry)
  return tonumber((entry or ""):match("(%d+)"))
end

local function preview_for(opts, entry, index, progress)
  local item = index[parse_entry_id(entry or "")]
  if not item then
    return ""
  end

  local cached = cache.get_cached_problem(opts, item.id)
  if cached then
    return view.preview(cached)
  end

  return table.concat({
    ("# %s Problem %d"):format(status_icon(item, progress), item.id),
    "",
    item.title,
    "",
    ("- Status: `%s`"):format(status_prefix(item, progress)),
    ("- Solved by: `%d`"):format(item.solved_by or 0),
    ("- Link: [Open on Project Euler](https://projecteuler.net/problem=%d)"):format(item.id),
    "",
    "Problem body not cached yet.",
    "Press <Enter> to fetch and open it.",
  }, "\n")
end

function M.open(opts, api, archive, progress)
  local items = archive.items
  local labels = {}
  local index = {}

  for _, item in ipairs(items) do
    labels[#labels + 1] = entry_label(item, progress)
    index[item.id] = item
  end

  if opts.picker == "fzf-lua" then
    local ok, fzf = pcall(require, "fzf-lua")
    if ok then
      fzf.fzf_exec(labels, {
        prompt = progress and ("󰊴 Euler %d/%d❯ "):format(progress.solved_count, archive.total) or "󰊴 Euler❯ ",
        fzf_opts = {
          ["--header"] = progress
              and "enter open  |  ctrl-s stats  |  ctrl-o browser  |  󰄵 solved  󰄱 open"
            or "enter open  |  ctrl-s stats  |  ctrl-o browser  |  guest mode",
        },
        preview = function(args)
          return preview_for(opts, args[1], index, progress)
        end,
        winopts = {
          title = progress and (" Project Euler  󰄵 %d  󰄱 %d "):format(progress.solved_count, progress.unsolved_count)
            or " Project Euler ",
          preview = {
            title = " Problem Preview ",
          },
        },
        actions = {
          ["enter"] = function(selected)
            local id = parse_entry_id(selected and selected[1])
            if id then
              api.open_problem(id)
            end
          end,
          ["ctrl-o"] = function(selected)
            local id = parse_entry_id(selected and selected[1])
            if id then
              api.open_in_browser(id)
            end
          end,
          ["ctrl-s"] = function()
            api.open_stats()
          end,
        },
      })
      return
    end
  end

  vim.ui.select(items, {
    prompt = progress and ("Project Euler %d/%d"):format(progress.solved_count, archive.total) or "Project Euler",
    format_item = function(item)
      return entry_label(item, progress)
    end,
  }, function(choice)
    if choice then
      api.open_problem(choice.id)
    end
  end)
end

return M
