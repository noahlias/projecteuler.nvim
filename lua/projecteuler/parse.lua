local M = {}

local named_entities = {
  ["&nbsp;"] = " ",
  ["&amp;"] = "&",
  ["&quot;"] = '"',
  ["&#39;"] = "'",
  ["&lt;"] = "<",
  ["&gt;"] = ">",
  ["&le;"] = "<=",
  ["&ge;"] = ">=",
  ["&times;"] = "x",
  ["&minus;"] = "-",
}

local function trim(text)
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function decode_entities(text)
  for entity, value in pairs(named_entities) do
    text = text:gsub(entity, value)
  end

  text = text:gsub("&#(%d+);", function(code)
    local ok, char = pcall(vim.fn.nr2char, tonumber(code))
    return ok and char or ""
  end)

  text = text:gsub("&#x([%da-fA-F]+);", function(code)
    local ok, char = pcall(vim.fn.nr2char, tonumber(code, 16))
    return ok and char or ""
  end)

  return text
end

local function strip_tags(text)
  return text:gsub("<.->", "")
end

local function normalize_whitespace(text)
  text = text:gsub("\r", "")
  text = text:gsub("[ \t]+\n", "\n")
  text = text:gsub("\n[ \t]+", "\n")
  text = text:gsub("\n\n\n+", "\n\n")
  return trim(text)
end

local function html_to_text(text)
  local converted = text
    :gsub("<br%s*/?>", "\n")
    :gsub("</p>", "\n\n")
    :gsub("<p>", "")
    :gsub("</h[1-6]>", "\n\n")
    :gsub("<li>", "- ")
    :gsub("</li>", "\n")
    :gsub("</div>", "\n")
    :gsub("<div.->", "")

  converted = strip_tags(converted)
  converted = decode_entities(converted)
  return normalize_whitespace(converted)
end

local function parse_number(text)
  local cleaned = (text or ""):gsub(",", "")
  return tonumber(cleaned)
end

local function auth_error_for_progress(html)
  local title = html:match("<title>(.-)</title>") or ""

  if title:match "^About %- Project Euler$" then
    return "Project Euler auth required: saved cookie is missing, expired, or invalid"
  end

  if title:match "^Sign In %- Project Euler$" then
    return "Project Euler auth required: sign in cookie is invalid"
  end

  if title:match "^Oops!" then
    return "Project Euler progress page is unavailable for this session"
  end

  return nil
end

function M.parse_archive_page(html)
  local items = {}

  for id, title, solved_by in html:gmatch(
    '<tr><td class="id_column">(%d+)</td><td><a href="problem=%d+"[^>]->(.-)</a></td><td><div class="center">([%d,]+)</div></td></tr>'
  ) do
    table.insert(items, {
      id = tonumber(id),
      title = html_to_text(title),
      solved_by = parse_number(solved_by),
    })
  end

  if #items == 0 then
    error "failed to parse Project Euler archive page"
  end

  return {
    pages = tonumber(html:match('"pages"%s*:%s*(%d+)')) or 1,
    total = tonumber(html:match("problems 1 to (%d+)")) or items[#items].id,
    items = items,
  }
end

function M.parse_problem(html, url)
  local id = tonumber(
    html:match('<div id="problem_info"><h3>Problem (%d+)</h3></div>')
      or html:match("<title>#(%d+)")
  )
  local title = html:match("<h2>(.-)</h2>") or html:match("<title>#%d+ (.-) %- Project Euler</title>")
  local solved_by = parse_number(html:match("Solved by ([%d,]+);"))
  local difficulty = tonumber(html:match("Difficulty level:%s*(%d+)"))
  local published_on = html:match("Published on (.-); Solved by")
  local content = html:match('<div class="problem_content" role="problem">(.-)</div><br>')
    or html:match('<div class="problem_content".->(.-)</div>%s*<br>')

  if not id or not title or not content then
    error "failed to parse Project Euler problem page"
  end

  return {
    id = id,
    title = html_to_text(title),
    solved_by = solved_by,
    difficulty = difficulty,
    published_on = published_on,
    url = url,
    statement = html_to_text(content),
  }
end

function M.parse_progress(html)
  local normalized = html:gsub("\r", ""):gsub("\n", " ")

  if not normalized:match('id="progress_page"') then
    error(auth_error_for_progress(normalized) or "failed to parse Project Euler progress page")
  end

  local username = normalized:match('<div id="profile_name_box">(.-)</div>')
  local rank = normalized:match('<div id="rank_section">(.-)</div>')
  local solved_ids = {}
  local unsolved_ids = {}
  local solved_lookup = {}
  local unsolved_lookup = {}

  for classes, id in normalized:gmatch('<td class="([^"]+)".-href="problem=(%d+)".-</td>') do
    id = tonumber(id)
    if id then
      if classes:match "problem_solved" then
        if not solved_lookup[id] then
          solved_lookup[id] = true
          solved_ids[#solved_ids + 1] = id
        end
      elseif classes:match "problem_unsolved" then
        if not unsolved_lookup[id] then
          unsolved_lookup[id] = true
          unsolved_ids[#unsolved_ids + 1] = id
        end
      end
    end
  end

  if #solved_ids == 0 and #unsolved_ids == 0 then
    error "failed to parse solved and unsolved problems from Project Euler progress page"
  end

  table.sort(solved_ids)
  table.sort(unsolved_ids)

  return {
    username = username and html_to_text(username) or nil,
    rank = rank and html_to_text(rank) or nil,
    solved_ids = solved_ids,
    unsolved_ids = unsolved_ids,
    solved_lookup = solved_lookup,
    unsolved_lookup = unsolved_lookup,
    solved_count = #solved_ids,
    unsolved_count = #unsolved_ids,
  }
end

return M
