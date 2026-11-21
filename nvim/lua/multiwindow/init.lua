local M = {}

local LABELS = "123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"

local function is_editor_win(win)
  if not vim.api.nvim_win_is_valid(win) then
    return false
  end
  if vim.api.nvim_win_get_config(win).relative ~= "" then
    return false
  end
  local buf = vim.api.nvim_win_get_buf(win)
  local bt = vim.bo[buf].buftype
  return bt == "" or bt == "acwrite" or bt == "help"
end

local function editor_wins()
  local wins = {}
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if is_editor_win(win) then
      table.insert(wins, win)
    end
  end
  return wins
end

local function listed_file_bufs()
  local current = vim.api.nvim_get_current_buf()
  local bufs = { current }
  local seen = { [current] = true }

  local function add(buf)
    if not buf or buf < 1 or seen[buf] then
      return
    end
    if not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    if not vim.bo[buf].buflisted or vim.bo[buf].buftype ~= "" then
      return
    end
    seen[buf] = true
    table.insert(bufs, buf)
  end

  add(vim.fn.bufnr("#"))
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    add(buf)
  end
  return bufs
end

local function fill_windows(wins)
  local bufs = listed_file_bufs()
  for i, win in ipairs(wins) do
    local buf = bufs[i] or bufs[1]
    if buf and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_set_buf(win, buf)
    end
  end
  vim.cmd("wincmd =")
end

local function close_floats(floats)
  for _, f in ipairs(floats) do
    if vim.api.nvim_win_is_valid(f.win) then
      pcall(vim.api.nvim_win_close, f.win, true)
    end
    if vim.api.nvim_buf_is_valid(f.buf) then
      pcall(vim.api.nvim_buf_delete, f.buf, { force = true })
    end
  end
end

function M.vsplit(file)
  if file and file ~= "" then
    vim.cmd("vsplit " .. vim.fn.fnameescape(file))
  else
    vim.cmd("vsplit")
  end
end

function M.split(file)
  if file and file ~= "" then
    vim.cmd("split " .. vim.fn.fnameescape(file))
  else
    vim.cmd("split")
  end
end

function M.layout_two()
  vim.cmd("only")
  vim.cmd("vsplit")
  fill_windows(editor_wins())
  vim.cmd("wincmd h")
end

function M.layout_three()
  vim.cmd("only")
  vim.cmd("vsplit")
  vim.cmd("vsplit")
  fill_windows(editor_wins())
  vim.cmd("wincmd h")
  vim.cmd("wincmd h")
end

function M.layout_grid()
  vim.cmd("only")
  vim.cmd("vsplit")
  vim.cmd("split")
  vim.cmd("wincmd h")
  vim.cmd("split")
  fill_windows(editor_wins())
  vim.cmd("wincmd t")
end

function M.layout_term()
  if not Snacks or not Snacks.terminal then
    vim.cmd("split")
    vim.cmd("terminal")
    return
  end
  Snacks.terminal(nil, {
    cwd = vim.uv.cwd(),
    win = { position = "bottom" },
  })
end

function M.open_file_vsplit()
  if Snacks and Snacks.picker then
    Snacks.picker.files({
      title = "Open in Vertical Split",
      confirm = function(picker, item)
        picker:close()
        local file = item and (item.file or item.text)
        if file and file ~= "" then
          M.vsplit(file)
        end
      end,
    })
    return
  end

  local file = vim.fn.input("Open in vsplit: ", "", "file")
  if file ~= "" then
    M.vsplit(file)
  end
end

function M.pick()
  local wins = {}
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_config(win).relative == "" then
      table.insert(wins, win)
    end
  end

  if #wins <= 1 then
    vim.notify("Only one window is open", vim.log.levels.INFO)
    return
  end

  local labels = {}
  local floats = {}
  for i, win in ipairs(wins) do
    local ch = LABELS:sub(i, i)
    if ch == "" then
      break
    end
    labels[ch] = win
    labels[ch:lower()] = win

    local width = vim.api.nvim_win_get_width(win)
    local height = vim.api.nvim_win_get_height(win)
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { " " .. ch .. " " })
    local fwin = vim.api.nvim_open_win(buf, false, {
      relative = "win",
      win = win,
      width = 3,
      height = 1,
      row = math.max(0, math.floor(height / 2) - 1),
      col = math.max(0, math.floor(width / 2) - 1),
      style = "minimal",
      border = "rounded",
      focusable = false,
      zindex = 200,
    })
    vim.wo[fwin].winhl = "Normal:IncSearch"
    table.insert(floats, { win = fwin, buf = buf })
  end

  vim.cmd("redraw")
  local ok, key = pcall(vim.fn.getcharstr)
  close_floats(floats)
  if not ok or not key or key == "\27" then
    return
  end

  local target = labels[key]
  if target then
    vim.api.nvim_set_current_win(target)
  end
end

function M.help()
  local lines = {
    " 多窗口",
    "",
    " 分屏",
    "   Space |          左右分屏",
    "   Space -          上下分屏",
    "   Cmd \\            左右分屏",
    "   Space wf         选一个文件，在右侧打开",
    "",
    " 布局",
    "   Space w2         两列（并排看两个文件）",
    "   Space w3         三列",
    "   Space w4         四宫格",
    "   Space we         下方打开终端",
    "",
    " 跳转 / 关闭",
    "   Ctrl h/j/k/l     左 / 下 / 上 / 右",
    "   Space wa         按数字跳到窗口",
    "   Space wd         关闭当前窗口",
    "   Space wm         最大化当前窗口",
    "   鼠标点击          也能切换窗口",
    "",
    " 标签页",
    "   Space Tab Tab    新标签页",
    "   Space Tab ]      下一个标签页",
    "   Space Tab [      上一个标签页",
    "",
    " 命令: :WinTwo  :WinThree  :WinGrid  :WinTerm  :WinPick  :WinFile",
    "",
    " 按 q 关闭这份说明",
  }

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "markdown"

  local width = 58
  local height = #lines
  local fwin = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1),
    col = math.max(0, math.floor((vim.o.columns - width) / 2)),
    style = "minimal",
    border = "rounded",
    title = " Multi-window ",
    title_pos = "center",
    zindex = 200,
  })
  vim.wo[fwin].winhl = "Normal:Normal"

  vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf, nowait = true, silent = true })
  vim.keymap.set("n", "<Esc>", "<cmd>close<cr>", { buffer = buf, nowait = true, silent = true })
end

local layouts = {
  two = M.layout_two,
  three = M.layout_three,
  grid = M.layout_grid,
  term = M.layout_term,
}

function M.setup()
  if vim.g.multiwindow_loaded then
    return
  end
  vim.g.multiwindow_loaded = true

  vim.opt.mouse = "a"
  vim.opt.splitright = true
  vim.opt.splitbelow = true

  vim.api.nvim_create_user_command("WinTwo", M.layout_two, { desc = "Two-column layout" })
  vim.api.nvim_create_user_command("WinThree", M.layout_three, { desc = "Three-column layout" })
  vim.api.nvim_create_user_command("WinGrid", M.layout_grid, { desc = "2x2 grid layout" })
  vim.api.nvim_create_user_command("WinTerm", M.layout_term, { desc = "Editor + terminal" })
  vim.api.nvim_create_user_command("WinPick", M.pick, { desc = "Pick a window" })
  vim.api.nvim_create_user_command("WinFile", M.open_file_vsplit, { desc = "Open file in vertical split" })
  vim.api.nvim_create_user_command("WinHelp", M.help, { desc = "Multi-window help" })
  vim.api.nvim_create_user_command("WinLayout", function(opts)
    local fn = layouts[opts.args]
    if not fn then
      vim.notify("Usage: :WinLayout two|three|grid|term", vim.log.levels.WARN)
      return
    end
    fn()
  end, {
    nargs = 1,
    complete = function()
      return { "two", "three", "grid", "term" }
    end,
    desc = "Apply a window layout",
  })

  local map = function(mode, lhs, rhs, desc)
    vim.keymap.set(mode, lhs, rhs, { desc = desc, silent = true })
  end

  map("n", "<leader>w2", M.layout_two, "Two Columns")
  map("n", "<leader>w3", M.layout_three, "Three Columns")
  map("n", "<leader>w4", M.layout_grid, "2x2 Grid")
  map("n", "<leader>we", M.layout_term, "Editor + Terminal")
  map("n", "<leader>wa", M.pick, "Pick Window")
  map("n", "<leader>wf", M.open_file_vsplit, "Open File in VSplit")
  map("n", "<leader>w?", M.help, "Window Help")

  map({ "n", "i" }, "<D-\\>", function()
    M.vsplit()
  end, "Split Right")
  map({ "n", "i" }, "<D-2>", M.layout_two, "Two Columns")
  map({ "n", "i" }, "<D-3>", M.layout_three, "Three Columns")
end

return M
