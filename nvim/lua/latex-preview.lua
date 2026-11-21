local M = {}
local api = vim.api
local previews = {}
local namespace = api.nvim_create_namespace("latex-preview")
local placeholder = vim.fn.nr2char(0x10EEEE)

-- Kitty graphics row and column indices, in protocol order.
local diacritics = vim.split([[
0305 030D 030E 0310 0312 033D 033E 033F 0346 034A 034B 034C 0350 0351 0352 0357
035B 0363 0364 0365 0366 0367 0368 0369 036A 036B 036C 036D 036E 036F 0483 0484
0485 0486 0487 0592 0593 0594 0595 0597 0598 0599 059C 059D 059E 059F 05A0 05A1
05A8 05A9 05AB 05AC 05AF 05C4 0610 0611 0612 0613 0614 0615 0616 0617 0657 0658
0659 065A 065B 065D 065E 06D6 06D7 06D8 06D9 06DA 06DB 06DC 06DF 06E0 06E1 06E2
06E4 06E7 06E8 06EB 06EC 0730 0732 0733 0735 0736 073A 073D 073F 0740 0741 0743
0745 0747 0749 074A 07EB 07EC 07ED 07EE 07EF 07F0 07F1 07F3 0816 0817 0818 0819
081B 081C 081D 081E 081F 0820 0821 0822 0823 0825 0826 0827 0829 082A 082B 082C
082D 0951 0953 0954 0F82 0F83 0F86 0F87 135D 135E 135F 17DD 193A 1A17 1A75 1A76
1A77 1A78 1A79 1A7A 1A7B 1A7C 1B6B 1B6D 1B6E 1B6F 1B70 1B71 1B72 1B73 1CD0 1CD1
1CD2 1CDA 1CDB 1CE0 1DC0 1DC1 1DC3 1DC4 1DC5 1DC6 1DC7 1DC8 1DC9 1DCB 1DCC 1DD1
1DD2 1DD3 1DD4 1DD5 1DD6 1DD7 1DD8 1DD9 1DDA 1DDB 1DDC 1DDD 1DDE 1DDF 1DE0 1DE1
1DE2 1DE3 1DE4 1DE5 1DE6 1DFE 20D0 20D1 20D4 20D5 20D6 20D7 20DB 20DC 20E1 20E7
20E9 20F0 2CEF 2CF0 2CF1 2DE0 2DE1 2DE2 2DE3 2DE4 2DE5 2DE6 2DE7 2DE8 2DE9 2DEA
2DEB 2DEC 2DED 2DEE 2DEF 2DF0 2DF1 2DF2 2DF3 2DF4 2DF5 2DF6 2DF7 2DF8 2DF9 2DFA
2DFB 2DFC 2DFD 2DFE 2DFF A66F A67C A67D A6F0 A6F1 A8E0 A8E1 A8E2 A8E3 A8E4 A8E5
A8E6 A8E7 A8E8 A8E9 A8EA A8EB A8EC A8ED A8EE A8EF A8F0 A8F1 AAB0 AAB2 AAB3 AAB7
AAB8 AABE AABF AAC1 FE20 FE21 FE22 FE23 FE24 FE25 FE26 10A0F 10A38 1D185 1D186 1D187
1D188 1D189 1D1AA 1D1AB 1D1AC 1D1AD 1D242 1D243 1D244
]], "%s+", { trimempty = true })
for index, codepoint in ipairs(diacritics) do
  diacritics[index] = vim.fn.nr2char(tonumber(codepoint, 16))
end

local function set_lines(preview, lines)
  api.nvim_buf_clear_namespace(preview.buf, namespace, 0, -1)
  vim.bo[preview.buf].modifiable = true
  api.nvim_buf_set_lines(preview.buf, 0, -1, false, lines)
  vim.bo[preview.buf].modified = false
  vim.bo[preview.buf].modifiable = false
end

local function delete_image(preview)
  if preview.width then
    preview.terminal.request({ a = "d", d = "I", i = preview.id })
  end
end

local function clamp(value, minimum, maximum)
  return math.min(maximum, math.max(minimum, value))
end

local function viewport(preview)
  local size = preview.terminal.size()
  return {
    cols = api.nvim_win_get_width(preview.win),
    rows = api.nvim_win_get_height(preview.win),
    cell_width = size.cell_width > 0 and size.cell_width or 9,
    cell_height = size.cell_height > 0 and size.cell_height or 18,
  }
end

local function draw(preview)
  if not preview.width or not api.nvim_win_is_valid(preview.win) then
    return
  end

  local pane = viewport(preview)
  local aspect = (preview.width / pane.cell_width) / (preview.height / pane.cell_height)
  local fit_cols = preview.fit_width and pane.cols or clamp(math.floor(pane.rows * aspect), 1, pane.cols)
  local fit_rows = math.max(1, math.floor(fit_cols / aspect + 0.5))
  if not preview.fit_width then
    fit_rows = math.min(fit_rows, pane.rows)
  end
  local zoom = math.min(preview.zoom, #diacritics / math.max(fit_cols, fit_rows))
  local cols = math.max(1, math.floor(fit_cols * zoom + 0.5))
  local rows = math.max(1, math.floor(fit_rows * zoom + 0.5))
  local visible_cols = math.min(cols, pane.cols)
  local visible_rows = math.min(rows, pane.rows)
  local padding = math.floor((pane.cols - visible_cols) / 2)

  local max_left, max_top = cols - visible_cols, rows - visible_rows
  local center_left = math.floor(max_left / 2)
  local center_top = preview.fit_width and 0 or math.floor(max_top / 2)
  local left = clamp(center_left + preview.pan_x, 0, max_left)
  local top = clamp(center_top + preview.pan_y, 0, max_top)
  preview.pan_x, preview.pan_y = left - center_left, top - center_top

  vim.wo[preview.win].winbar = (" PDF %d/%d  %.0f%%%% %%= +/- 缩放  0 整页  w 适宽 ")
    :format(preview.page, preview.pages, zoom * 100)
  if preview.placed_cols ~= cols or preview.placed_rows ~= rows then
    preview.terminal.request({ a = "p", U = 1, C = 1, i = preview.id, p = 1, c = cols, r = rows })
    preview.placed_cols, preview.placed_rows = cols, rows
  end
  local highlight = "LatexPreview" .. preview.id
  api.nvim_set_hl(0, highlight, { fg = preview.id, nocombine = true })
  set_lines(preview, vim.fn['repeat']({ "" }, visible_rows))

  for row = 1, visible_rows do
    local cells = {}
    for col = 1, visible_cols do
      cells[col] = placeholder .. diacritics[top + row] .. diacritics[left + col]
    end
    api.nvim_buf_set_extmark(preview.buf, namespace, row - 1, 0, {
      virt_text = { { table.concat(cells), highlight } },
      virt_text_win_col = padding,
    })
  end
  api.nvim_win_set_cursor(preview.win, { 1, 0 })
end

local function png_dimension(png, offset)
  local a, b, c, d = png:byte(offset, offset + 3)
  return ((a * 256 + b) * 256 + c) * 256 + d
end

local function show_page(preview, png, page, pages)
  delete_image(preview)
  preview.width, preview.height = png_dimension(png, 17), png_dimension(png, 21)
  preview.page, preview.pages, preview.requested = page, pages, page
  preview.placed_cols, preview.placed_rows = nil, nil
  local encoded = vim.base64.encode(png)
  for start = 1, #encoded, 4096 do
    local request = { data = encoded:sub(start, start + 4095), m = start + 4095 < #encoded and 1 or 0 }
    if start == 1 then
      request.a, request.t, request.f, request.i = "t", "d", 100, preview.id
    end
    preview.terminal.request(request)
  end
  draw(preview)
end

local render_pdf = [[
PdfPath (r) file runpdfbegin
/Pages pdfpagecount def
/Page RequestedPage Pages min def
/PageInfo Page pdfgetpage def
PageInfo /MediaBox get aload pop
/Top exch def /Right exch def /Bottom exch def /Left exch def
/PageWidth Right Left sub abs def
/PageHeight Top Bottom sub abs def
PageInfo /UserUnit known {
  /Unit PageInfo /UserUnit get def
  /PageWidth PageWidth Unit mul def
  /PageHeight PageHeight Unit mul def
} if
PageInfo /Rotate known {
  PageInfo /Rotate get 180 mod 0 ne {
    PageWidth PageHeight
    /PageWidth exch def /PageHeight exch def
  } if
} if
/Scale PreviewWidth PageWidth div def
FitToWidth not { /Scale Scale PreviewHeight PageHeight div min def } if
/Scale Scale PreviewZoom mul 4096 PageWidth PageHeight max div min def
% Render at twice the final resolution for antialiasing with DownScaleFactor=2.
/Dpi Scale 144 mul def
<< /HWResolution [ Dpi Dpi ] >> setpagedevice
(pdf-preview:) print Page = Pages = flush
PageInfo pdfshowpage runpdfend quit
]]

local function refresh(preview, force)
  if not api.nvim_win_is_valid(preview.win) then
    return
  end
  local pdf = preview.pdf
  if force or not pdf or not vim.uv.fs_stat(pdf) then
    local ok, file = pcall(api.nvim_buf_call, preview.source, function()
      return vim.fn.eval("b:vimtex.compiler.get_file('pdf')")
    end)
    pdf = ok and file ~= "" and file or nil
    preview.pdf = pdf
  end
  local stat = pdf and vim.uv.fs_stat(pdf)
  if not stat then
    if force and not preview.width then
      set_lines(preview, { "等待 PDF。在左侧保存 .tex 开始编译。" })
    end
    return
  end
  local pane = viewport(preview)
  local width = math.max(1, math.floor(pane.cols * pane.cell_width + 0.5))
  local height = math.max(1, math.floor(pane.rows * pane.cell_height + 0.5))
  local version = ("%s:%d:%d:%d:%dx%d:%.2f:%s")
    :format(pdf, stat.size, stat.mtime.sec, stat.mtime.nsec, width, height, preview.zoom, tostring(preview.fit_width))
  if not force and preview.version == version then
    return
  end
  preview.version = version
  if preview.job then
    preview.job:kill(15)
  end

  local job
  job = vim.system({
    preview.gs,
    "-q",
    "-dSAFER",
    "-dBATCH",
    "-dNOPAUSE",
    "-dPDFSTOPONERROR",
    "-sDEVICE=png16m",
    "-dDownScaleFactor=2",
    "-sOutputFile=%stdout",
    "-sstdout=%stderr",
    "--permit-file-read=" .. pdf,
    "-sPdfPath=" .. pdf,
    "-dRequestedPage=" .. preview.requested,
    "-dPreviewWidth=" .. width,
    "-dPreviewHeight=" .. height,
    "-dPreviewZoom=" .. preview.zoom,
    "-dFitToWidth=" .. tostring(preview.fit_width),
    "-c",
    render_pdf,
  }, { timeout = 10000 }, vim.schedule_wrap(function(result)
    if preview.job ~= job or not api.nvim_win_is_valid(preview.win) then
      return
    end
    preview.job = nil
    local page, pages = (result.stderr or ""):match("pdf%-preview:(%d+)\n(%d+)")
    local png = result.stdout or ""
    if result.code ~= 0 or not page or #png < 24 or png:sub(1, 8) ~= "\137PNG\r\n\26\n" then
      preview.requested = preview.page
      if force then
        vim.notify("PDF 预览渲染失败。可在预览窗按 r 重试。", vim.log.levels.WARN)
      end
      return
    end
    show_page(preview, png, tonumber(page), tonumber(pages))
  end))
  preview.job = job
end

function M.toggle()
  local tab = api.nvim_get_current_tabpage()
  local existing = previews[tab]
  if existing and api.nvim_win_is_valid(existing.win) then
    api.nvim_win_close(existing.win, false)
    return
  end
  if vim.env.ZELLIJ or vim.env.TMUX or (vim.env.TERM_PROGRAM ~= "ghostty" and vim.env.TERM ~= "xterm-ghostty") then
    vim.notify("PDF 分屏需要直接在 Ghostty 中运行。", vim.log.levels.WARN)
    return
  end
  local gs = vim.fn.exepath("gs")
  if gs == "" then
    vim.notify("找不到 Ghostscript（gs），无法渲染 PDF。", vim.log.levels.WARN)
    return
  end

  local editor = api.nvim_get_current_win()
  local buf = api.nvim_create_buf(false, true)
  local preview = {
    buf = buf,
    source = api.nvim_get_current_buf(),
    gs = gs,
    terminal = require("snacks.image.terminal"),
    id = 0xE00000 + (vim.fn.getpid() * 37 + buf) % 0x100000,
    page = 1,
    pages = 1,
    requested = 1,
    fit_width = true,
    zoom = 1,
    pan_x = 0,
    pan_y = 0,
  }
  previews[tab] = preview
  preview.win = api.nvim_open_win(buf, false, { split = "right", win = editor })
  local available = api.nvim_win_get_width(editor) + api.nvim_win_get_width(preview.win)
  api.nvim_win_set_width(preview.win, math.floor(available / 2))
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].modifiable = false
  local wo = vim.wo[preview.win]
  wo.wrap, wo.number, wo.relativenumber, wo.cursorline, wo.list = false, false, false, false, false
  wo.signcolumn, wo.statuscolumn, wo.foldcolumn, wo.scrolloff = "no", "", "0", 0
  wo.winbar, wo.winfixbuf = " PDF ", true

  local group = api.nvim_create_augroup("LatexPreview" .. buf, { clear = true })
  local timer = assert(vim.uv.new_timer())
  local function cleanup()
    previews[tab] = nil
    timer:close()
    if preview.job then
      preview.job:kill(15)
      preview.job = nil
    end
    delete_image(preview)
    api.nvim_del_augroup_by_id(group)
  end
  api.nvim_create_autocmd("BufWipeout", { group = group, buffer = buf, once = true, callback = cleanup })
  api.nvim_create_autocmd("VimLeavePre", { group = group, once = true, callback = cleanup })
  api.nvim_create_autocmd("WinResized", { group = group, callback = function() draw(preview) end })
  timer:start(700, 700, vim.schedule_wrap(function() refresh(preview) end))

  local function page_by(step)
    local page = math.min(preview.pages, math.max(1, preview.requested + step))
    if page ~= preview.requested then
      preview.requested = page
      refresh(preview, true)
    end
  end
  vim.keymap.set("n", "j", function() page_by(1) end, { buffer = buf, desc = "Next PDF page" })
  vim.keymap.set("n", "k", function() page_by(-1) end, { buffer = buf, desc = "Previous PDF page" })
  local function zoom_by(step)
    preview.zoom = clamp(preview.zoom + step, 0.5, 3)
    draw(preview)
  end
  vim.keymap.set("n", "+", function() zoom_by(0.25) end, { buffer = buf, desc = "Zoom in PDF" })
  vim.keymap.set("n", "=", function() zoom_by(0.25) end, { buffer = buf, desc = "Zoom in PDF" })
  vim.keymap.set("n", "-", function() zoom_by(-0.25) end, { buffer = buf, desc = "Zoom out PDF" })
  local function fit(width)
    preview.fit_width = width
    preview.zoom, preview.pan_x, preview.pan_y = 1, 0, 0
    draw(preview)
  end
  vim.keymap.set("n", "0", function() fit(false) end, { buffer = buf, desc = "Fit PDF page to pane" })
  vim.keymap.set("n", "w", function() fit(true) end, { buffer = buf, desc = "Fit PDF width to pane" })

  for _, motion in ipairs({ { "<Left>", -6, 0 }, { "<Right>", 6, 0 }, { "<Up>", 0, -3 }, { "<Down>", 0, 3 } }) do
    vim.keymap.set("n", motion[1], function()
      preview.pan_x = preview.pan_x + motion[2]
      preview.pan_y = preview.pan_y + motion[3]
      draw(preview)
    end, { buffer = buf, desc = "Pan PDF view" })
  end
  vim.keymap.set("n", "r", function() refresh(preview, true) end, { buffer = buf, desc = "Refresh PDF" })
  vim.keymap.set("n", "q", function()
    api.nvim_win_close(preview.win, false)
    if api.nvim_win_is_valid(editor) then
      api.nvim_set_current_win(editor)
    end
  end, { buffer = buf, desc = "Close PDF preview" })
  set_lines(preview, { "正在加载 PDF…" })
  refresh(preview, true)
end

return M
