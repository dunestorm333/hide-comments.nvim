-- hide-comments.nvim
-- Completely hides whole-line comments using treesitter + conceal_lines (Neovim 0.11+).

local M = {}

local ns = vim.api.nvim_create_namespace("hide_comments")

M.config = {
  -- Events that re-scan the buffer while comments are hidden
  update_events = { "TextChanged", "InsertLeave" },
  -- Keep comment lines hidden even when the cursor is on them (normal mode)
  hide_on_cursor_line = false,
  -- What happens when the cursor reaches a hidden comment:
  --   "skip"   - jump past it to the next visible line
  --   "reveal" - show that comment block until the cursor leaves it
  --   "none"   - do nothing (see hide_on_cursor_line)
  navigation = "skip",
}

local function line(buf, row)
  return vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""
end

local function resolve(buf)
  return (buf == nil or buf == 0) and vim.api.nvim_get_current_buf() or buf
end

local function cursor_row(win)
  return vim.api.nvim_win_get_cursor(win)[1] - 1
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
--- In "reveal" mode the block under the cursor is left visible.
local function apply(buf)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  vim.b[buf].hide_comments_revealed = nil
  local ok, parser = pcall(vim.treesitter.get_parser, buf)
  if not ok or not parser then
    vim.notify("hide-comments: no treesitter parser for this buffer", vim.log.levels.WARN)
    return false
  end

  local keep
  if M.config.navigation == "reveal" and buf == vim.api.nvim_get_current_buf() then
    keep = cursor_row(0)
  end

  -- Collect whole-line comment ranges, then merge adjacent ones into blocks
  local ranges = {}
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
          table.insert(ranges, { sr, er })
        end
        return
      end
      for child in node:iter_children() do
        walk(child)
      end
    end
    walk(tree:root())
  end)

  table.sort(ranges, function(a, b)
    return a[1] < b[1]
  end)
  local blocks = {}
  for _, r in ipairs(ranges) do
    local prev = blocks[#blocks]
    if prev and r[1] <= prev[2] + 1 then
      prev[2] = math.max(prev[2], r[2])
    else
      table.insert(blocks, { r[1], r[2] })
    end
  end

  for _, b in ipairs(blocks) do
    local sr, er = b[1], b[2]
    if keep and sr <= keep and keep <= er then
      vim.b[buf].hide_comments_revealed = { sr, er }
    else
      vim.api.nvim_buf_set_extmark(buf, ns, sr, 0, {
        end_row = er,
        end_col = #line(buf, er),
        conceal_lines = "",
      })
    end
  end
  return true
end

--- Return the 0-based start/end rows of the hidden range containing `row`, if any.
local function hidden_range(buf, row)
  local marks = vim.api.nvim_buf_get_extmarks(buf, ns, { row, 0 }, { row, -1 }, { overlap = true, details = true })
  for _, m in ipairs(marks) do
    local sr, er = m[2], m[4].end_row or m[2]
    if sr <= row and row <= er then
      return sr, er
    end
  end
end

--- If the cursor landed on a hidden line, move it to the nearest visible line
--- in the direction it was travelling (or the other way at the buffer edge).
local function skip_hidden(buf, win)
  local row = cursor_row(win)
  local prev = vim.w[win].hide_comments_prev_row
  local last = vim.api.nvim_buf_line_count(buf) - 1

  local function find(dir)
    local r = row
    while true do
      local sr, er = hidden_range(buf, r)
      if not sr then
        return r
      end
      r = dir < 0 and sr - 1 or er + 1
      if r < 0 or r > last then
        return nil
      end
    end
  end

  local dir = (prev and row < prev) and -1 or 1
  local target = find(dir) or find(-dir)
  if target and target ~= row then
    vim.api.nvim_win_call(win, function()
      -- Keep the desired column, like a normal j/k would
      local curswant = vim.fn.winsaveview().curswant
      local col = vim.fn.virtcol2col(win, target + 1, curswant + 1)
      vim.fn.winrestview({ lnum = target + 1, col = math.max(col - 1, 0), curswant = curswant })
    end)
  end
end

--- Show the comment block under the cursor; hide it again once the cursor leaves.
local function reveal_at_cursor(buf, win)
  local row = cursor_row(win)
  local rev = vim.b[buf].hide_comments_revealed
  if rev and rev[1] <= row and row <= rev[2] then
    return -- still inside the revealed block
  end
  if rev or hidden_range(buf, row) then
    apply(buf)
  end
end

local function on_cursor_moved(buf, win)
  local mode = M.config.navigation
  if mode == "skip" then
    skip_hidden(buf, win)
  elseif mode == "reveal" then
    reveal_at_cursor(buf, win)
  end
  vim.w[win].hide_comments_prev_row = cursor_row(win)
end

function M.is_hidden(buf)
  return vim.b[resolve(buf)].comments_hidden == true
end

--- Status line text: "Comments hidden (<mode>)" while comments are hidden,
--- otherwise an empty string.
function M.status(buf)
  if not M.is_hidden(buf) then
    return ""
  end
  return "Comments hidden (" .. M.config.navigation .. ")"
end

local function redraw_status()
  vim.cmd("redrawstatus!")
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
  vim.api.nvim_create_autocmd("CursorMoved", {
    group = group,
    buffer = buf,
    callback = function()
      on_cursor_moved(buf, vim.api.nvim_get_current_win())
    end,
  })
  if buf == vim.api.nvim_get_current_buf() then
    on_cursor_moved(buf, vim.api.nvim_get_current_win())
  end
  redraw_status()
end

function M.show(buf)
  buf = resolve(buf)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  pcall(vim.api.nvim_del_augroup_by_name, "hide_comments_" .. buf)
  vim.b[buf].comments_hidden = false
  vim.b[buf].hide_comments_revealed = nil
  redraw_status()
end

function M.toggle(buf)
  if M.is_hidden(buf) then
    M.show(buf)
  else
    M.hide(buf)
  end
end

--- Set what happens when the cursor reaches a hidden comment: "skip", "reveal" or "none".
--- Also hides comments in the current buffer if they are showing.
function M.set_navigation(mode)
  if mode ~= "skip" and mode ~= "reveal" and mode ~= "none" then
    vim.notify("hide-comments: navigation must be 'skip', 'reveal' or 'none'", vim.log.levels.ERROR)
    return
  end
  M.config.navigation = mode
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(b) and M.is_hidden(b) then
      apply(b) -- re-hide a revealed block when leaving "reveal" mode
    end
  end
  local buf = vim.api.nvim_get_current_buf()
  if M.is_hidden(buf) then
    on_cursor_moved(buf, vim.api.nvim_get_current_win())
  else
    M.hide(buf) -- changing the mode implies wanting comments hidden
  end
  redraw_status()
  vim.notify("hide-comments: navigation = " .. mode)
end

--- Switch between "skip" and "reveal".
function M.toggle_navigation()
  M.set_navigation(M.config.navigation == "skip" and "reveal" or "skip")
end

--- Optional: override the default configuration.
function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", M.config, opts or {})
end

return M
