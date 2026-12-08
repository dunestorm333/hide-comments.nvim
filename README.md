# hide-comments.nvim

Completely hide whole-line comments in Neovim — no folds, no blank lines, no markers. The code closes up around them, and one key brings them back.

Comments are found with treesitter, so it works in any language that has a parser installed. Lines are hidden with the `conceal_lines` extmark option added in Neovim 0.11.

## Features

- Hides every comment that sits on its own line(s), including multi-line block comments
- Leaves trailing comments (`code -- comment`) alone, so code is never hidden
- Keeps hidden comments up to date as you edit
- Works per buffer, across every window showing that buffer
- No setup required: a `:HideComments` command is available as soon as the plugin loads

## Requirements

- Neovim **0.11** or newer
- A treesitter parser for each language you use (`:TSInstall <language>`)

## Installation

### lazy.nvim / LazyVim

```lua
{
  "YOUR_USERNAME/hide-comments.nvim",
  cmd = "HideComments",
  keys = {
    { "<leader>u/", function() require("hide-comments").toggle() end, desc = "Toggle hide comments" },
  },
  opts = {},
}
```

### Other plugin managers

Install `YOUR_USERNAME/hide-comments.nvim` as usual. Calling `setup()` is only needed to change the defaults.

## Usage

| Command | Action |
| --- | --- |
| `:HideComments` | Toggle comments in the current buffer |
| `:HideComments on` | Hide comments |
| `:HideComments off` | Show comments |

### Lua API

```lua
local hc = require("hide-comments")
hc.toggle()     -- toggle in the current buffer (or pass a buffer number)
hc.hide()
hc.show()
hc.is_hidden()  -- true / false
```

## Configuration

Defaults:

```lua
require("hide-comments").setup({
  -- Events that re-scan the buffer while comments are hidden
  update_events = { "TextChanged", "InsertLeave" },
  -- Keep comment lines hidden even when the cursor is on them (normal mode)
  hide_on_cursor_line = false,
})
```

## Notes

- Hidden lines still exist in the file, so the line-number gutter will skip numbers.
- `conceal_lines` needs `'conceallevel'` above 0. The plugin sets it to 2 in windows where it is 0.
- With `hide_on_cursor_line = false`, a hidden line reappears while the cursor is on it.

## License

[MIT](LICENSE)
