-- hide-comments.nvim
-- Completely hides whole-line comments using treesitter + conceal_lines (Neovim 0.11+).

local M = {}

local ns = vim.api.nvim_create_namespace("hide_comments")

M.config = {
  -- Events that re-scan the buffer while comments are hidden
  update_events = { "TextChanged", "InsertLeave" },
  -- Keep comment lines hidden even when the cursor is on them (normal mode)
  hide_on_cursor_line = false,
}

local function line(buf, row)
  return vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""
end

local function resolve(buf)
  return (buf == nil or buf == 0) and vim.api.nvim_get_current_buf() or buf
end

local function prepare_window(win)
  if vim.wo[win].conceallevel == 0 then
    vim.wo[win].conceallevel = 2 -- conceal_lines needs conceallevel > 0
  end
  if M.config.hide_on_cursor_line and not vim.wo[win].concealcursor:find("n") then
    vim.wo[win].concealcursor = vim.wo[win].concealcursor .. "n"
  end
end

--- Scan the buffer and conceal every whole-line comment.
local function apply(buf)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local ok, parser = pcall(vim.treesitter.get_parser, buf)
  if not ok or not parser then
    vim.notify("hide-comments: no treesitter parser for this buffer", vim.log.levels.WARN)
    return false
  end
  parser:parse(true)
  parser:for_each_tree(function(tree)
    local function walk(node)
      if node:type():find("comment") then
        local sr, sc, er, ec = node:range()
        if ec == 0 and er > sr then -- range ends at the start of the next line
          er = er - 1
          ec = #line(buf, er)
        end
        -- Only hide comments that occupy whole lines (skip trailing `code -- comment`)
        if line(buf, sr):sub(1, sc):match("^%s*$") and line(buf, er):sub(ec + 1):match("^%s*$") then
          vim.api.nvim_buf_set_extmark(buf, ns, sr, 0, {
            end_row = er,
            end_col = #line(buf, er),
            conceal_lines = "",
          })
        end
        return
      end
      for child in node:iter_children() do
        walk(child)
      end
    end
    walk(tree:root())
  end)
  return true
end

function M.is_hidden(buf)
  return vim.b[resolve(buf)].comments_hidden == true
end

function M.hide(buf)
  buf = resolve(buf)
  if vim.fn.has("nvim-0.11") == 0 then
    vim.notify("hide-comments: requires Neovim 0.11 or newer", vim.log.levels.ERROR)
    return
  end
  if not apply(buf) then
    return
  end
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    prepare_window(win)
  end
  vim.b[buf].comments_hidden = true

  local group = vim.api.nvim_create_augroup("hide_comments_" .. buf, { clear = true })
  vim.api.nvim_create_autocmd(M.config.update_events, {
    group = group,
    buffer = buf,
    callback = function()
      apply(buf)
    end,
  })
  -- Buffer opened in another window: make sure conceal works there too
  vim.api.nvim_create_autocmd("BufWinEnter", {
    group = group,
    buffer = buf,
    callback = function()
      prepare_window(vim.api.nvim_get_current_win())
    end,
  })
end

function M.show(buf)
  buf = resolve(buf)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  pcall(vim.api.nvim_del_augroup_by_name, "hide_comments_" .. buf)
  vim.b[buf].comments_hidden = false
end

function M.toggle(buf)
  if M.is_hidden(buf) then
    M.show(buf)
  else
    M.hide(buf)
  end
end

--- Optional: override the default configuration.
function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", M.config, opts or {})
end

return M
