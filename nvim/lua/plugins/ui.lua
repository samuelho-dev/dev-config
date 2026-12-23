-- UI plugins: which-key, colorscheme, todo-comments, mini.nvim, vim-visual-multi, indent-blankline

return {
  -- Which-key: shows pending keybinds
  {
    'folke/which-key.nvim',
    event = 'VimEnter',
    opts = {
      delay = 0,
      icons = {
        mappings = vim.g.have_nerd_font,
        keys = vim.g.have_nerd_font and {} or {
          Up = '<Up> ',
          Down = '<Down> ',
          Left = '<Left> ',
          Right = '<Right> ',
          C = '<C-…> ',
          M = '<M-…> ',
          D = '<D-…> ',
          S = '<S-…> ',
          CR = '<CR> ',
          Esc = '<Esc> ',
          ScrollWheelDown = '<ScrollWheelDown> ',
          ScrollWheelUp = '<ScrollWheelUp> ',
          NL = '<NL> ',
          BS = '<BS> ',
          Space = '<Space> ',
          Tab = '<Tab> ',
          F1 = '<F1>',
          F2 = '<F2>',
          F3 = '<F3>',
          F4 = '<F4>',
          F5 = '<F5>',
          F6 = '<F6>',
          F7 = '<F7>',
          F8 = '<F8>',
          F9 = '<F9>',
          F10 = '<F10>',
          F11 = '<F11>',
          F12 = '<F12>',
        },
      },
      -- Document existing key chains
      spec = {
        { '<leader>s', group = '[S]earch' },
        { '<leader>r', group = '[R]eplace' },
        { '<leader>t', group = '[T]oggle' },
        { '<leader>h', group = 'Git [H]unk', mode = { 'n', 'v' } },
      },
    },
  },

  -- Upstream syntax and nesting colors; Rex supplies the terminal background.
  {
    'sainnhe/gruvbox-material',
    lazy = false,
    priority = 1000,
    config = function()
      vim.o.background = 'dark'
      vim.g.gruvbox_material_transparent_background = 1
      vim.g.gruvbox_material_disable_italic_comment = 1
      vim.cmd.colorscheme 'gruvbox-material'
    end,
  },

  -- Language queries and nesting colors are maintained by the plugin and theme.
  {
    'HiPhish/rainbow-delimiters.nvim',
    lazy = false,
    init = function()
      -- Its Vim query targets the old grammar and errors with nvim-treesitter's
      -- rewritten Vim parser. A missing query name skips the language, also in
      -- Markdown code blocks, where `blacklist` is checked too late.
      -- Remove once upstream updates the query.
      vim.g.rainbow_delimiters = { query = { vim = 'disabled' } }
    end,
  },

  -- Highlight todo, notes, etc in comments
  {
    'folke/todo-comments.nvim',
    event = 'VimEnter',
    dependencies = { 'nvim-lua/plenary.nvim' },
    opts = { signs = false },
  },

  -- Collection of various small independent plugins/modules
  {
    'echasnovski/mini.nvim',
    config = function()
      -- Better Around/Inside textobjects
      require('mini.ai').setup { n_lines = 500 }

      -- Add/delete/replace surroundings (brackets, quotes, etc.)
      require('mini.surround').setup()

      -- Simple and easy statusline
      local statusline = require 'mini.statusline'
      statusline.setup { use_icons = vim.g.have_nerd_font }

      -- Cursor location to LINE:COLUMN
      ---@diagnostic disable-next-line: duplicate-set-field
      statusline.section_location = function()
        return '%2l:%-2v'
      end
    end,
  },

  -- Multiple cursors (VS Code-style)
  {
    'mg979/vim-visual-multi',
    branch = 'master',
    event = 'VeryLazy', -- Lazy load to avoid startup impact
    init = function()
      -- Change <C-n> to <leader>m to avoid blink.cmp conflict
      vim.g.VM_maps = {
        ['Find Under'] = '<leader>m',         -- Start multi-cursor, select word under cursor
        ['Find Subword Under'] = '<leader>m', -- Same for subwords
      }

      -- Show messages in statusline instead of command line
      vim.g.VM_silent_exit = 1
    end,
  },

  -- Indent guides with scope highlighting
  {
    'lukas-reineke/indent-blankline.nvim',
    main = 'ibl',
    event = { 'BufReadPost', 'BufNewFile' }, -- Lazy load on file open
    opts = {
      indent = {
        char = '│',
        tab_char = '│',
      },
      scope = {
        enabled = true,
        show_start = true,
        show_end = false,
        injected_languages = true,
        highlight = { 'Function', 'Label' },
        priority = 1024,
      },
      exclude = {
        filetypes = {
          'help',
          'alpha',
          'dashboard',
          'neo-tree',
          'Trouble',
          'trouble',
          'lazy',
          'mason',
          'notify',
          'toggleterm',
          'lazyterm',
        },
        buftypes = {
          'terminal',
          'nofile',
          'quickfix',
          'prompt',
        },
      },
    },
  },
}
