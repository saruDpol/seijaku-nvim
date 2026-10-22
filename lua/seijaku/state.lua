local M = {}

local state = {
  config = nil,

  vault_dir = nil,
  index_path = nil,
  root_dir = nil,

  dirty = false,
  index = nil,

  notes_by_id = {},
  notebooks_by_id = {},
  notes_by_file = {},
  note_ids_by_target = {},
  target_paths_by_dir = {},
  note_ids_by_date = {},
  note_ids_by_notebook = {},
  calendar_counts_by_month = {},

  context = {
    last = nil,
    association = nil,
  },

  sidebar = {
    open = false,
    win = nil,
    buf = nil,
    header_win = nil,
    header_buf = nil,
    notebook_win = nil,
    notebook_buf = nil,
    tag_win = nil,
    tag_buf = nil,
    mode = "all",
    all_sort = "updated",
    all_tag = "all",
    all_notebook = "all",
    title_filter = "",
    search_active = false,
    lines = {},
    line_items = {},
    notebook_items = {},
    tag_items = {},
    selector_width = 3,
    selector_saved_winwidth = nil,
    initializing = false,
    -- A preview is optional.  Once the user closes it, list navigation must
    -- not silently recreate it; opening a note explicitly does.
    preview_dismissed = false,
    note_bufs = {},
    source_win = nil,
    preview_win = nil,
    preview_buf = nil,
    preview_note_id = nil,
    preview_desired_width = nil,
    preview_last_width = nil,
    layout_signature = nil,
    layout_columns = nil,
    full_layout_active = false,
    calendar_date = nil,
    calendar_cursor = nil,
    calendar_notes_win = nil,
    calendar_notes_buf = nil,
    calendar_notes_lines = {},
    calendar_notes_items = {},
    calendar_day_input = "",
    closing = false,
  },
}

local sidebar_defaults = vim.deepcopy(state.sidebar)
local context_defaults = vim.deepcopy(state.context)
local sidebars_by_tab = {}
local contexts_by_tab = {}

local function new_sidebar(config)
  local sidebar = vim.deepcopy(sidebar_defaults)
  sidebar.mode = config.sidebar.default_mode or "all"
  if sidebar.mode == "agenda" then
    sidebar.mode = "calendar"
  end
  if sidebar.mode ~= "all" and sidebar.mode ~= "calendar" then
    sidebar.mode = "all"
  end
  sidebar.all_sort = config.sidebar.default_all_sort or "updated"
  sidebar.calendar_date = os.date("%Y-%m-%d")
  return sidebar
end

function M.activate_tab(tab)
  if not state.config then
    return state.sidebar
  end
  tab = tab or vim.api.nvim_get_current_tabpage()
  local sidebar = sidebars_by_tab[tab]
  if not sidebar then
    sidebar = new_sidebar(state.config)
    sidebars_by_tab[tab] = sidebar
  end
  if not contexts_by_tab[tab] then
    contexts_by_tab[tab] = vim.deepcopy(context_defaults)
  end
  state.sidebar = sidebar
  state.context = contexts_by_tab[tab]
  return sidebar
end

function M.prune_tabs()
  for tab in pairs(sidebars_by_tab) do
    if not vim.api.nvim_tabpage_is_valid(tab) then
      sidebars_by_tab[tab] = nil
      contexts_by_tab[tab] = nil
    end
  end
end

function M.setup(config)
  state.config = config
  state.vault_dir = config.vault_dir
  state.index_path = config.vault_dir .. "/index.json"
  state.root_dir = vim.fn.fnamemodify(vim.loop.cwd(), ":p"):gsub("/$", "")
  sidebars_by_tab = {}
  contexts_by_tab = {}
  state.sidebar = nil
  M.activate_tab()
end

function M.get()
  if not vim.in_fast_event() then
    M.activate_tab()
  end
  return state
end

function M.mark_dirty()
  state.dirty = true
end

function M.clear_dirty()
  state.dirty = false
end

return M
