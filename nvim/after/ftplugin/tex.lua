vim.opt_local.number = true
vim.opt_local.relativenumber = false
vim.opt_local.cursorline = true
vim.opt_local.cursorlineopt = "both"

local reset = "setlocal number< relativenumber< cursorline< cursorlineopt<"
vim.b.undo_ftplugin = vim.b.undo_ftplugin and (vim.b.undo_ftplugin .. " | " .. reset) or reset
