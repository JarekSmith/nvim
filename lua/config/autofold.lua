-- Auto-fold functions/methods on file open; leave classes and inner blocks open.
-- Uses nvim-treesitter-textobjects' `@function.outer` captures, so it works for any
-- language that has a textobjects query (C#, Lua, TS/JS, Python, Go, ...).
local M = {}

local function function_ranges(buf)
  local ok, parser = pcall(vim.treesitter.get_parser, buf)
  if not ok or not parser then
    return {}
  end
  -- the plugin is lazy-loaded; its queries aren't on the runtimepath until it loads
  pcall(function() require("lazy").load({ plugins = { "nvim-treesitter-textobjects" } }) end)
  local query = vim.treesitter.query.get(parser:lang(), "textobjects")
  if not query then
    return {}
  end
  local root = parser:parse()[1]:root()

  local ranges = {}
  for id, node in query:iter_captures(root, buf) do
    if query.captures[id] == "function.outer" then
      local sr, _, er = node:range()
      if er > sr then
        ranges[#ranges + 1] = { sr + 1, er + 1 } -- 1-based lines
      end
    end
  end
  table.sort(ranges, function(a, b)
    return a[1] < b[1] or (a[1] == b[1] and a[2] > b[2])
  end)

  -- Keep only outermost functions; nested ones (local functions, lambdas) stay open
  -- so they're expanded when you open the parent.
  local top, last_end = {}, 0
  for _, r in ipairs(ranges) do
    if r[1] > last_end then
      top[#top + 1] = r
      last_end = r[2]
    end
  end
  return top
end

-- Close the outermost fold that ends on the function's last line without extending
-- past it. That's the method body (or the whole method, depending on the fold provider),
-- never the enclosing class.
local function close_function(sr, er)
  if vim.fn.foldlevel(er) == 0 then
    return
  end
  local prev
  for _ = 1, 20 do
    vim.cmd(er .. "foldclose")
    local s, e = vim.fn.foldclosed(er), vim.fn.foldclosedend(er)
    if s == -1 or s == prev then
      return
    end
    if e > er or s < sr then
      vim.cmd(er .. "foldopen") -- overshot into an enclosing fold; step back one level
      return
    end
    prev = s
  end
end

function M.apply(buf, win, attempt)
  attempt = attempt or 1
  if not (vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_win_is_valid(win)) then
    return
  end
  if vim.b[buf].autofold_done or vim.api.nvim_win_get_buf(win) ~= buf then
    return
  end
  if vim.wo[win].foldmethod ~= "expr" then
    -- treesitter hasn't configured folds yet; retry briefly
    if attempt < 10 then
      vim.defer_fn(function() M.apply(buf, win, attempt + 1) end, 50)
    end
    return
  end

  local ranges = function_ranges(buf)
  if #ranges == 0 then
    return
  end

  vim.api.nvim_win_call(win, function()
    vim.wo.foldlevel = 99 -- start fully open, then close just the functions
    vim.cmd("normal! zx") -- force fold recompute
    -- folds may not be computed yet; wait until the first function has one
    if vim.fn.foldlevel(ranges[1][2]) == 0 then
      if attempt < 10 then
        vim.defer_fn(function() M.apply(buf, win, attempt + 1) end, 50)
      end
      return
    end
    local view = vim.fn.winsaveview()
    for _, r in ipairs(ranges) do
      close_function(r[1], r[2])
    end
    vim.fn.winrestview(view)
    vim.b[buf].autofold_done = true
  end)
end

function M.setup()
  local group = vim.api.nvim_create_augroup("autofold_functions", { clear = true })
  vim.api.nvim_create_autocmd("BufWinEnter", {
    group = group,
    callback = function(ev)
      if vim.bo[ev.buf].buftype ~= "" then
        return
      end
      local win = vim.api.nvim_get_current_win()
      vim.defer_fn(function() M.apply(ev.buf, win) end, 50)
    end,
  })
  -- autocmds.lua loads on VeryLazy, after the file from `nvim foo.cs` is already open
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local buf = vim.api.nvim_win_get_buf(win)
    if vim.bo[buf].buftype == "" then
      M.apply(buf, win)
    end
  end
end

return M
