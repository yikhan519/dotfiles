vim.api.nvim_create_autocmd("BufReadCmd", {
  group = vim.api.nvim_create_augroup("PdfPageViewer", { clear = true }),
  pattern = "*.[pP][dD][fF]",
  callback = function(event)
    require("latex-preview").open_pdf(event.buf)
  end,
})
