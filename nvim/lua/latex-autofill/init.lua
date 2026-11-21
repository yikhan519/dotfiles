local Source = {}
Source.__index = Source

local word_at_cursor = vim.regex([=[[A-Za-z㐀-䶿一-鿿]\+$]=])
local limit = 20

local function in_display_math(ctx, byte_col)
  local display = false
  for _, id in ipairs(vim.fn.synstack(ctx.cursor[1], byte_col)) do
    local group = vim.fn.synIDattr(id, "name")
    if group == "texMathZoneLD" or group == "texMathZoneTD" then
      display = true
    elseif
      group == "texMathZoneLI"
      or group == "texMathZoneTI"
      or group:match("^texComment")
      or group:match("^texMathText")
      or group:match("^texMathTag")
      or group:match("^texRefArg")
    then
      return false
    end
  end
  return display
end

local function query_at_cursor(ctx)
  local before_cursor = ctx.line:sub(1, ctx.cursor[2])
  local start, finish = word_at_cursor:match_str(before_cursor)
  if not start or not in_display_math(ctx, start + 1) then
    return nil
  end

  local word = before_cursor:sub(start + 1, finish)
  local command = before_cursor:sub(1, start):match("\\+$")
  if command then
    if #command % 2 == 0 then
      return nil
    end
    return word, start - 1, true
  end
  if #word >= 3 then
    return word, start, false
  end
end

local function label_score(label, word)
  if label == word then
    return 50
  elseif vim.startswith(label, word) then
    return 20
  elseif label:find(word, 1, true) then
    return 10
  end
  return 0
end

function Source.new()
  local catalog = vim.fn.stdpath("config") .. "/lua/latex-autofill/catalog.json"
  local entries = vim.json.decode(table.concat(vim.fn.readfile(catalog), "\n")).entries
  for _, entry in ipairs(entries) do
    entry.name_lower = entry.name:lower()
    entry.english_lower = entry.english:lower()
    entry.latex_lower = entry.latex:lower()
    entry.search_text = table.concat({ entry.name, entry.english, entry.keywords, entry.category, entry.latex }, " "):lower()
    entry.keywords_list = vim.split(entry.keywords:lower(), "%s+", { trimempty = true })
  end
  return setmetatable({ entries = entries }, Source)
end

function Source:get_trigger_characters()
  return { "\\" }
end

function Source:search(query, command)
  local word = query:lower()
  local command_prefix = "\\" .. word
  local matches = {}
  for index, entry in ipairs(self.entries) do
    local position = entry.search_text:find(word, 1, true)
    if position and (command or not entry.extra) then
      local score = math.max(label_score(entry.name_lower, word), label_score(entry.english_lower, word))
      if entry.keywords_list[1] == word then
        score = score + 30
      elseif vim.tbl_contains(entry.keywords_list, word) then
        score = score + 8
      end
      if vim.startswith(entry.latex_lower, command_prefix) then
        score = score + 15
      end
      if command and vim.startswith(entry.latex, "\\" .. query) then
        -- LaTeX commands are case-sensitive, such as \Gamma and \gamma.
        score = score + 80
      end
      score = score - position * 0.01 - #entry.latex * 0.001 - (entry.extra and 12 or 0)
      matches[#matches + 1] = { entry = entry, score = score, index = index }
    end
  end
  if #matches == 0 and command then
    return vim.fn.matchfuzzy(self.entries, word, { key = "search_text", limit = limit })
  end
  table.sort(matches, function(a, b)
    if a.score == b.score then
      return a.index < b.index
    end
    return a.score > b.score
  end)

  local results = {}
  for index = 1, math.min(#matches, limit) do
    results[index] = matches[index].entry
  end
  return results
end

function Source:get_completions(ctx, callback)
  local items = {}
  local query, start_col, command = query_at_cursor(ctx)
  if query then
    local row = ctx.cursor[1] - 1
    local range = {
      start = { line = row, character = start_col },
      ["end"] = { line = row, character = ctx.cursor[2] },
    }
    local kinds = require("blink.cmp.types").CompletionItemKind
    local formats = vim.lsp.protocol.InsertTextFormat
    for index, entry in ipairs(self:search(query, command)) do
      local english = entry.english ~= "" and entry.english or nil
      items[index] = {
        label = english or entry.name,
        labelDetails = english and { description = entry.name } or nil,
        filterText = query,
        sortText = ("%02d"):format(index),
        kind = entry.snippet and kinds.Snippet or kinds.Text,
        documentation = { kind = "markdown", value = "```tex\n" .. entry.latex .. "\n```" },
        insertTextFormat = entry.snippet and formats.Snippet or formats.PlainText,
        textEdit = { newText = entry.snippet or entry.latex, range = vim.deepcopy(range) },
      }
    end
  end
  callback({ items = items, is_incomplete_forward = true, is_incomplete_backward = true })
end

return Source
