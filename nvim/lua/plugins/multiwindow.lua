-- Local multi-window plugin. Code: lua/multiwindow/init.lua
return {
  {
    name = "multiwindow",
    dir = vim.fn.stdpath("config") .. "/lua/multiwindow",
    lazy = false,
    config = function()
      require("multiwindow").setup()
    end,
  },
}
