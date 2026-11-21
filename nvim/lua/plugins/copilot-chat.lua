return {
  {
    "CopilotC-Nvim/CopilotChat.nvim",
    enabled = false,
    opts = {
      auto_insert_mode = false,
      insert_at_end = true,
      window = {
        layout = "vertical",
        width = 0.35,
      },
    },
    keys = {
      {
        "<leader>aa",
        function()
          require("CopilotChat").toggle()
        end,
        desc = "Toggle Copilot Chat",
        mode = { "n", "x" },
      },
      {
        "<D-l>",
        function()
          require("CopilotChat").toggle()
        end,
        desc = "Toggle Copilot Chat",
        mode = { "n", "x", "i" },
      },
    },
  },
}
