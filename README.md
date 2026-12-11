# hide-comments.nvim

Completely hide whole-line comments in Neovim — no folds, no blank lines, no markers. The code closes up around them, and one key brings them back.

Comments are found with treesitter, so it works in any language that has a parser installed. Lines are hidden with the `conceal_lines` extmark option added in Neovim 0.11.

## Features

- Hides every comment that sits on its own line(s), including multi-line block comments
- Leaves trailing comments (`code -- comment`) alone, so code is never hidden
- Keeps hidden comments up to date as you edit
- Cursor movement skips over hidden comments, so `k` from the line below a comment block lands on the line above it
- Or switch to "reveal" navigation: moving onto a hidden comment shows just that block until the cursor leaves it
- Works per buffer, across every window showing that buffer
- No setup required: a `:HideComments` command is available as soon as the plugin loads

## Requirements

- Neovim **0.11** or newer
- A treesitter parser for each language you use (`:TSInstall <language>`)

## Installation

### lazy.nvim / LazyVim

```lua
{
  "dunestorm333/hide-comments.nvim",
  cmd = "HideComments",
  keys = {
    { "<leader>c/", function() require("hide-comments").set_navigation("skip") end, desc = "Skip comments" },
    { "<leader>c?", function() require("hide-comments").toggle_navigation() end, desc = "Toggle comment skip/reveal" },
    { "<leader>c.", function() require("hide-comments").toggle() end, desc = "Toggle reveal all comments" },
  },
  opts = {},
}
```

### Status line

`require("hide-comments").status()` returns `Comments hidden (skip)` or `Comments hidden (reveal)` while comments are hidden in the current buffer, and an empty string otherwise.

With LazyVim (lualine), add a lualine spec next to the plugin spec. To keep both in one file, such as `lua/plugins/hide-comments.lua`, return them as separate entries in a list:

```lua
return {
  {
    "dunestorm333/hide-comments.nvim",
    cmd = "HideComments",
    keys = {
      { "<leader>c/", function() require("hide-comments").set_navigation("skip") end, desc = "Skip comments" },
      { "<leader>c?", function() require("hide-comments").toggle_navigation() end, desc = "Toggle comment skip/reveal" },
      { "<leader>c.", function() require("hide-comments").toggle() end, desc = "Toggle reveal all comments" },
    },
    opts = {},
  },
  {
    "nvim-lualine/lualine.nvim",
    optional = true,
    opts = function(_, opts)
      table.insert(opts.sections.lualine_x, 1, {
        function() return require("hide-comments").status() end,
        cond = function() return package.loaded["hide-comments"] ~= nil and require("hide-comments").is_hidden() end,
      })
    end,
  },
}
```

Don't nest the lualine spec inside the hide-comments spec. lazy.nvim would then read the table as a list of specs and silently drop `keys`, `cmd` and `opts`, so the keymaps would never be created.

With the built-in status line:

```lua
vim.o.statusline = "%f %h%m%r%=%{v:lua.require'hide-comments'.status()}  %l,%c  %P"
```

### Other plugin managers

Install `dunestorm333/hide-comments.nvim` as usual. Calling `setup()` is only needed to change the defaults.

## Usage

| Command | Action |
| --- | --- |
| `:HideComments` | Toggle comments in the current buffer |
| `:HideComments on` | Hide comments |
| `:HideComments off` | Show comments |
| `:HideComments navigation` | Switch between skipping and revealing hidden comments (hides comments if shown) |
| `:HideComments skip` | Cursor jumps past hidden comments (hides comments if shown) |
| `:HideComments reveal` | Moving onto a hidden comment shows that block (hides comments if shown) |

### Lua API

```lua
local hc = require("hide-comments")
hc.toggle()     -- toggle in the current buffer (or pass a buffer number)
hc.hide()
hc.show()
hc.is_hidden()  -- true / false
hc.status()     -- "Comments hidden (skip)" while hidden, "" otherwise
hc.toggle_navigation()       -- switch between "skip" and "reveal"
hc.set_navigation("reveal")  -- "skip", "reveal" or "none"
```

## Configuration

Defaults:

```lua
require("hide-comments").setup({
  -- Events that re-scan the buffer while comments are hidden
  update_events = { "TextChanged", "InsertLeave" },
  -- Keep comment lines hidden even when the cursor is on them (normal mode)
  hide_on_cursor_line = false,
  -- What happens when the cursor reaches a hidden comment:
  --   "skip"   - jump past it to the next visible line
  --   "reveal" - show that comment block until the cursor leaves it
  --   "none"   - do nothing (see hide_on_cursor_line)
  navigation = "skip",
})
```

## Notes

- Hidden lines still exist in the file, so the line-number gutter will skip numbers.
- `conceal_lines` needs `'conceallevel'` above 0. The plugin sets it to 2 in windows where it is 0.
- In `"skip"` mode the cursor never stops on a hidden comment. Switch to `"reveal"` (or show comments) to edit one.
- A "block" is a run of consecutive comment lines, such as several `--` lines in a row.
- With `navigation = "none"` and `hide_on_cursor_line = false`, only the single line under the cursor reappears.
- Counts still use real line numbers: `3k` counts the hidden lines it passes.
- The navigation mode is global: changing it affects every buffer.

## License

[MIT](LICENSE)
