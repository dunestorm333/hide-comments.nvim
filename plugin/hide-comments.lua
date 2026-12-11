if vim.g.loaded_hide_comments then
  return
end
vim.g.loaded_hide_comments = true

vim.api.nvim_create_user_command("HideComments", function(args)
  local hc = require("hide-comments")
  local action = args.args ~= "" and args.args or "toggle"
  local fn = ({
    toggle = hc.toggle,
    on = hc.hide,
    off = hc.show,
    navigation = hc.toggle_navigation,
    skip = function()
      hc.set_navigation("skip")
    end,
    reveal = function()
      hc.set_navigation("reveal")
    end,
  })[action]
  if not fn then
    vim.notify(
      "hide-comments: unknown argument '" .. action .. "' (use toggle, on, off, navigation, skip or reveal)",
      vim.log.levels.ERROR
    )
    return
  end
  fn(0)
end, {
  nargs = "?",
  complete = function()
    return { "toggle", "on", "off", "navigation", "skip", "reveal" }
  end,
  desc = "Hide, show or toggle whole-line comments, or change cursor navigation",
})
