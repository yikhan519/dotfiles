local image_formats = { "png", "jpg", "jpeg", "webp", "gif", "bmp", "tif", "tiff", "heic", "heif", "avif", "ico" }

return {
  {
    "folke/tokyonight.nvim",
    opts = {
      style = "storm",
      transparent = false,
      styles = { sidebars = "normal", floats = "dark", keywords = { italic = true } },
      on_colors = function(c)
        c.bg, c.fg = "#292b40", "#cdd3ef"
        c.blue, c.cyan, c.green = "#91b9ed", "#88cfd3", "#c3d799"
        c.magenta, c.yellow, c.orange = "#dca6dd", "#eac78e", "#eaa78f"

        local brighten = require("tokyonight.util").brighten
        for _, color in ipairs({ "blue", "cyan", "green", "magenta", "yellow" }) do
          c.terminal[color] = c[color]
          c.terminal[color .. "_bright"] = brighten(c[color])
        end
        c.terminal.white_bright = c.fg
      end,
      on_highlights = function(h)
        h.SnacksIndentChunk = { fg = "#abb0c9" }
        h.SnacksPickerInputBorder = { fg = "#eaa78f" }
        h.WinSeparator = { fg = "#444961" }
      end,
    },
  },
  {
    "catppuccin/nvim",
    name = "catppuccin",
    init = function()
      local palette = {
        "#172e4e", "#1d3b62", "#315475", "#3f5d82", "#234d7e", "#365982", "#2b597f", "#4a6685",
        "#526c89", "#264b77", "#3a5d86", "#48688b", "#315c86", "#40668d", "#375e86", "#243f63",
      }
      vim.api.nvim_create_autocmd("ColorScheme", {
        group = vim.api.nvim_create_augroup("CatppuccinLatteTerminalColors", { clear = true }),
        pattern = "catppuccin-latte",
        callback = function()
          for index, color in ipairs(palette) do
            vim.g["terminal_color_" .. (index - 1)] = color
          end
        end,
      })
    end,
    opts = {
      term_colors = true,
      color_overrides = {
        latte = {
          base = "#ffffff",
          mantle = "#f6f7f8",
          crust = "#f0f1f3",
          surface0 = "#eef0f2",
          surface1 = "#dce8f6",
          surface2 = "#d7dce2",
          text = "#242932",
          subtext1 = "#424952",
          subtext0 = "#5f6772",
          overlay2 = "#506987",
          overlay1 = "#546d8c",
          overlay0 = "#5d7694",
          rosewater = "#1d3b62",
          flamingo = "#375e86",
          pink = "#365982",
          mauve = "#1d416d",
          red = "#233d61",
          maroon = "#36567b",
          peach = "#315c86",
          yellow = "#3f5d82",
          green = "#315475",
          teal = "#2b597f",
          sky = "#40668d",
          sapphire = "#274d78",
          blue = "#234d7e",
          lavender = "#3a5d86",
        },
      },
      highlight_overrides = {
        latte = function(c)
          return {
            Cursor = { fg = c.base, bg = c.text },
            CursorLine = { bg = c.mantle },
            LineNr = { fg = c.subtext0, bg = c.crust },
            CursorLineNr = { fg = c.text, bg = c.surface2 },
            SignColumn = { fg = c.subtext0, bg = c.crust },
            Visual = { bg = c.surface1 },
            WinSeparator = { fg = c.surface2 },
            WinBar = { fg = c.subtext1, bg = c.mantle, bold = true },
            WinBarNC = { fg = c.subtext0, bg = c.mantle },
            Removed = { fg = c.maroon },
            DiagnosticDeprecated = { sp = c.maroon, strikethrough = true },
            texCmd = { fg = "#214fbe" },
            texMathCmd = { link = "texCmd" },
            texMathSymbol = { link = "texCmd" },
            texComment = { fg = "#5d6d80" },
            texEnvArgName = { fg = "#315b7d" },
            texMathEnvArgName = { link = "texEnvArgName" },
            texEnvMArgName = { link = "texEnvArgName" },
            texDelim = { fg = c.text },
            texFileArg = { fg = c.text },
            texFilesArg = { fg = c.text },
            texFileOpt = { fg = c.text },
            texFilesOpt = { fg = c.text },
            texPartArgTitle = { fg = c.text },
            texTitleArg = { fg = c.text },
          }
        end,
      },
    },
  },
  {
    "LazyVim/LazyVim",
    opts = { colorscheme = "catppuccin-latte" },
  },
  {
    "folke/snacks.nvim",
    opts = {
      image = { enabled = true, formats = image_formats, doc = { enabled = false } },
      indent = { chunk = { enabled = true, char = { arrow = "─" } } },
      picker = {
        sources = {
          explorer = {
            layout = { layout = { position = "left", width = 30 } },
            actions = {
              open_selected = function(picker, item, action)
                local ext = item and not item.dir and item.file and vim.fn.fnamemodify(item.file, ":e"):lower()
                if ext == "pdf" or vim.tbl_contains(image_formats, ext) then
                  -- Open even from filtered results, where confirm normally just reveals the file.
                  return Snacks.picker.actions.jump(picker, item, action)
                end
                picker:action("confirm")
              end,
            },
            win = {
              list = { keys = { ["<CR>"] = "open_selected" } },
              input = { keys = { ["<CR>"] = { "open_selected", mode = { "n", "i" } } } },
            },
          },
        },
      },
    },
  },
}
