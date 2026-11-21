-- LazyVim: VimTeX + texlab, using the existing MacTeX and Skim.
local needs_vimtex_compat = vim.fn.has("nvim-0.12") == 1 and vim.fn.has("nvim-0.12.4") == 0

return {
  { import = "lazyvim.plugins.extras.lang.tex" },
  {
    "lervag/vimtex",
    -- This revision's compile and SyncTeX output were tested with Neovim 0.12.0.
    commit = needs_vimtex_compat and "cedc0a172e40d0d1d49670dd0d936d6e2df61de7" or nil,
    init = function()
      if needs_vimtex_compat then
        vim.g.vimtex_version_check = 0
      end

      -- macOS GUI/terminal sessions do not always inherit the TeX PATH.
      local texbin = "/Library/TeX/texbin"
      if vim.fn.isdirectory(texbin) == 1 then
        vim.env.PATH = texbin .. ":" .. (vim.env.PATH or "")
      end
      vim.g.tex_flavor = "latex"
      vim.g.vimtex_view_method = "skim"
      vim.g.vimtex_view_automatic = 0
      vim.g.vimtex_view_skim_sync = 1
      vim.g.vimtex_view_skim_activate = 0
      vim.g.vimtex_compiler_method = "latexmk"
      vim.g.vimtex_quickfix_mode = 0
      vim.g.vimtex_compiler_latexmk_engines = { _ = "-xelatex" }
      vim.g.vimtex_compiler_latexmk = {
        options = {
          "-verbose", "-file-line-error", "-synctex=1", "-interaction=nonstopmode",
        },
      }

      vim.api.nvim_create_autocmd("BufWritePost", {
        group = vim.api.nvim_create_augroup("LatexCompileOnSave", { clear = true }),
        pattern = "*.tex",
        desc = "Start continuous LaTeX compilation on save",
        callback = function(event)
          vim.api.nvim_buf_call(event.buf, function()
            if vim.fn.exists(":VimtexCompile") == 2 then
              vim.cmd("silent VimtexCompile!")
            end
          end)
        end,
      })
    end,
    keys = {
      { "<leader>lc", "<cmd>VimtexCompile<cr>", desc = "LaTeX: start/stop continuous build", ft = "tex" },
      { "<leader>lv", function() require("latex-preview").toggle() end, desc = "LaTeX: PDF split", ft = "tex" },
      { "<leader>le", "<cmd>VimtexErrors<cr>", desc = "LaTeX: errors", ft = "tex" },
      { "<leader>lt", "<cmd>VimtexTocOpen<cr>", desc = "LaTeX: table of contents", ft = "tex" },
      { "<leader>li", "<cmd>VimtexInfo<cr>", desc = "LaTeX: project info", ft = "tex" },
    },
  },
  {
    "saghen/blink.cmp",
    opts = function(_, opts)
      opts.sources.per_filetype = opts.sources.per_filetype or {}
      local tex_sources = opts.sources.per_filetype.tex or { inherit_defaults = true }
      table.insert(tex_sources, "latex_autofill")
      opts.sources.per_filetype.tex = tex_sources
      opts.sources.providers = opts.sources.providers or {}
      opts.sources.providers.latex_autofill = {
        name = "LaTeX Autofill",
        module = "latex-autofill",
        score_offset = 30,
      }

      local tab = opts.keymap["<Tab>"] or {
        LazyVim.cmp.map({ "snippet_forward", "ai_nes", "ai_accept" }),
        "fallback",
      }
      opts.keymap["<Tab>"] = vim.list_extend({
        function(cmp)
          local item = cmp.get_selected_item()
          if item and item.source_id == "latex_autofill" then
            return cmp.accept()
          end
        end,
      }, tab)
    end,
  },
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        texlab = {
          settings = {
            texlab = {
              -- VimTeX owns continuous compilation; avoid two competing builders.
              build = { onSave = false },
              chktex = { onOpenAndSave = false, onEdit = false },
            },
          },
        },
      },
    },
  },
}
