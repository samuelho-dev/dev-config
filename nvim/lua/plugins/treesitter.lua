-- Treesitter: syntax highlighting and code understanding
--
-- NOTE: Uses the `main` branch (rewrite for Neovim 0.11+). The legacy `master`
-- branch is incompatible with Neovim 0.12 (`node:range()` errors during markdown
-- injection parsing). The `main` branch drops the old `setup{ ensure_installed,
-- highlight, indent }` API in favor of:
--   - `require('nvim-treesitter').install(langs)` to install parsers
--   - `vim.treesitter.start()` per-buffer for highlighting (FileType autocmd)
--   - `vim.bo.indentexpr` for indentation

local ensure_installed = {
  'bash',
  'c',
  'diff',
  'html',
  'lua',
  'luadoc',
  'markdown',
  'markdown_inline',
  'query',
  'vim',
  'vimdoc',
  -- JavaScript/TypeScript
  'javascript',
  'typescript',
  'tsx',
  'jsdoc',
  -- Python
  'python',
  -- Go
  'go',
  'gomod',
  -- Common formats
  'json',
  'yaml',
  'toml',
  'css',
}

return {
  {
    'nvim-treesitter/nvim-treesitter',
    branch = 'main',
    lazy = false,
    -- `:TSUpdate` returns before parsers are built, so the headless updater quit
    -- mid-build and left old parsers behind new queries. Wait for the result.
    -- Reinstall instead of update(): one parser without a revision file (left by
    -- an interrupted install) makes update() fail for every parser.
    build = function()
      local ts = require 'nvim-treesitter'
      local done, err, ok = false, nil, nil
      ts.install(ts.get_installed(), { force = true }):await(function(e, success)
        done, err, ok = true, e, success
      end)
      local deadline = vim.uv.hrtime() + 600 * 1e9
      while not done and vim.uv.hrtime() < deadline do
        require('lazy.async').sleep(100)
      end
      if not ok then
        error('Parser update failed: ' .. tostring(err or 'timeout or failed parser, see :TSLog'))
      end
    end,
    config = function()
      require('nvim-treesitter').install(ensure_installed)

      -- Enable treesitter highlighting + indentation per buffer.
      -- The `main` branch no longer wires this automatically.
      vim.api.nvim_create_autocmd('FileType', {
        desc = 'Enable treesitter highlighting and indentation',
        callback = function(args)
          local filetype = args.match
          -- Map filetype -> parser language (handles aliases like tsx/typescriptreact)
          local lang = vim.treesitter.language.get_lang(filetype) or filetype
          -- Enable any installed parser, including languages added with :TSInstall.
          if not pcall(vim.treesitter.start, args.buf, lang) then
            return
          end
          -- Indentation (skip languages where treesitter indent misbehaves)
          if filetype ~= 'ruby' and vim.treesitter.query.get(lang, 'indents') then
            vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
          end
        end,
      })
    end,
  },
}
