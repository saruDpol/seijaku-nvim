local M = {}

function M.is_valid_win(win)
  return win and vim.api.nvim_win_is_valid(win)
end

function M.owns_current_tab(sidebar)
  return M.is_valid_win(sidebar.win)
    and vim.api.nvim_win_get_tabpage(sidebar.win) == vim.api.nvim_get_current_tabpage()
end

function M.normal_windows()
  local result = {}
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if M.is_valid_win(win) and vim.api.nvim_win_get_config(win).relative == "" then
      table.insert(result, win)
    end
  end
  return result
end

function M.managed_windows(sidebar)
  local result = {}
  for _, win in ipairs({
    sidebar.win,
    sidebar.header_win,
    sidebar.notebook_win,
    sidebar.tag_win,
    sidebar.preview_win,
    sidebar.calendar_notes_win,
  }) do
    if M.is_valid_win(win) then
      result[win] = true
    end
  end
  return result
end

function M.external_windows(sidebar)
  local managed = M.managed_windows(sidebar)
  local result = {}
  for _, win in ipairs(M.normal_windows()) do
    if not managed[win] then
      table.insert(result, win)
    end
  end
  return result
end

function M.window_signature()
  local wins = M.normal_windows()
  table.sort(wins)
  return table.concat(wins, ",")
end

local function preview_neighbor(sidebar, position)
  local preview = sidebar.preview_win
  if not M.is_valid_win(preview) then
    return nil
  end
  local pos = vim.fn.win_screenpos(preview)
  local row, col = pos[1], pos[2]
  local bottom = row + vim.api.nvim_win_get_height(preview)
  local right = col + vim.api.nvim_win_get_width(preview)
  local best, best_edge = nil, position == "left" and math.huge or -1
  for _, win in ipairs(M.external_windows(sidebar)) do
    local candidate = vim.fn.win_screenpos(win)
    local other_row, other_col = candidate[1], candidate[2]
    local other_bottom = other_row + vim.api.nvim_win_get_height(win)
    local other_right = other_col + vim.api.nvim_win_get_width(win)
    if other_row < bottom and other_bottom > row then
      if position == "left" and other_col >= right and other_col < best_edge then
        best, best_edge = win, other_col
      elseif position ~= "left" and other_right <= col and other_right > best_edge then
        best, best_edge = win, other_right
      end
    end
  end
  return best
end

function M.rebalance_sidebar(sidebar, width, preview_width, opts)
  if not M.owns_current_tab(sidebar) then
    return
  end

  opts = opts or {}

  local min_width = vim.o.winminwidth
  local preferred_width = vim.o.winwidth
  vim.o.winminwidth = 1
  vim.o.winwidth = 1

  local sidebar_windows = {
    sidebar.win,
    sidebar.header_win,
    sidebar.notebook_win,
    sidebar.tag_win,
  }
  local selector_width = math.max(1, tonumber(sidebar.selector_width) or 3)
  local sidebar_target = width + selector_width + 1
  if M.is_valid_win(sidebar.preview_win) then
    vim.wo[sidebar.preview_win].winfixwidth = false
  end

  for _, win in ipairs(sidebar_windows) do
    if M.is_valid_win(win) then
      vim.wo[win].winfixwidth = false
    end
  end
  if M.is_valid_win(sidebar.header_win) then
    pcall(vim.api.nvim_win_set_width, sidebar.header_win, sidebar_target)
  end
  if M.is_valid_win(sidebar.notebook_win) then
    pcall(vim.api.nvim_win_set_width, sidebar.notebook_win, selector_width)
  end
  if M.is_valid_win(sidebar.tag_win) then
    pcall(vim.api.nvim_win_set_width, sidebar.tag_win, selector_width)
  end
  pcall(vim.api.nvim_win_set_width, sidebar.win, width)

  for _, win in ipairs(sidebar_windows) do
    if M.is_valid_win(win) then
      vim.wo[win].winfixwidth = true
    end
  end

  if M.is_valid_win(sidebar.preview_win) and not opts.full then
    local neighbor = preview_neighbor(sidebar, opts.position)
    if neighbor and not vim.wo[neighbor].winfixwidth then
      -- Only borrow columns from the window next to the preview. The sidebar
      -- stays fixed, while the desired preview width survives temporary
      -- squeezes caused by other splits or a smaller terminal.
      local pair_width = vim.api.nvim_win_get_width(sidebar.preview_win)
        + vim.api.nvim_win_get_width(neighbor)
      local minimum_neighbor = math.max(min_width, math.floor(pair_width / 4))
      local target = math.max(1, math.min(tonumber(preview_width) or 5, pair_width - minimum_neighbor))
      -- Resizing the preview directly makes Neovim steal columns from the
      -- selector tree despite winfixwidth. Resize its current neighbor instead.
      pcall(vim.api.nvim_win_set_width, neighbor, math.max(1, pair_width - target))
    end
  end

  sidebar.preview_last_width = M.is_valid_win(sidebar.preview_win)
    and vim.api.nvim_win_get_width(sidebar.preview_win) or nil
  sidebar.layout_signature = M.window_signature()
  sidebar.layout_columns = vim.o.columns
  vim.o.winminwidth = min_width
  vim.o.winwidth = preferred_width
end

return M
