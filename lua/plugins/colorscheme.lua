return {
  {
    "sainnhe/sonokai",
    init = function() -- init function runs before the plugin is loaded
      vim.opt.termguicolors = true
      vim.g.sonokai_style = "andromeda"
      vim.g.sonokai_transparent_background = 2
      vim.g.sonokai_dim_inactive_windows = 0
      vim.g.sonokai_better_performance = 0
      vim.g.sonokai_disable_terminal_colors = 0
      vim.g.sonokai_current_word = "bold"
      vim.g.sonokai_show_eob = 1
    end,
    config = function()
      vim.api.nvim_create_autocmd("ColorScheme", {
        pattern = "sonokai",
        callback = function()
          -- Make terminal and floating windows transparent
          vim.api.nvim_set_hl(0, "NormalFloat", { bg = "NONE" })
          vim.api.nvim_set_hl(0, "FloatBorder", { bg = "NONE" })
          vim.api.nvim_set_hl(0, "Terminal", { bg = "NONE" })

          -- Keep inline diffs readable against Sonokai's light cursor color.
          vim.api.nvim_set_hl(0, "GitSignsAddInline", { bg = "#465f3c" })
          vim.api.nvim_set_hl(0, "GitSignsChangeInline", { link = "GitSignsAddInline" })
          vim.api.nvim_set_hl(0, "GitSignsDeleteInline", { bg = "#713f48" })
        end,
      })
    end,
  },
  {
    "folke/tokyonight.nvim",
    lazy = false,
    priority = 1000,
    config = function()
      require("tokyonight").setup({
        style = "moon", -- The theme comes in three styles, `storm`, `moon`, a darker variant `night` and `day`
        light_style = "day", -- The theme is used when the background is set to light
        transparent = true, -- Enable this to disable setting the background color
        terminal_colors = true, -- Configure the colors used when opening a `:terminal` in [Neovim](https://github.com/neovim/neovim)
        styles = {
          -- Background styles. Can be "dark", "transparent" or "normal"
          sidebars = "dark", -- style for sidebars, see below
          floats = "dark", -- style for floating windows
        },
        sidebars = { "qf", "help" }, -- Set a darker background on sidebar-like windows. For example: `["qf", "vista_kind", "terminal", "packer"]`
        hide_inactive_statusline = false, -- Enabling this option, will hide inactive statuslines and replace them with a thin border instead. Should work with the standard **StatusLine** and **LuaLine**.
        dim_inactive = false, -- dims inactive windows
        lualine_bold = true, -- When `true`, section headers in the lualine theme will be bold
      })
    end,
  },
  -- Configure LazyVim to load a theme
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "sonokai",
    },
  },
}
