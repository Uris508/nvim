local img_supported ---@type boolean?
local png_cache ---@type { path: string, data: string, width: integer?, height: integer? }?
local active_img_id ---@type integer?
local active_img_path ---@type string?
local pending_timer ---@type uv.uv_timer_t?
local very_lazy_done = false

vim.api.nvim_create_autocmd("User", {
  pattern = "VeryLazy",
  once = true,
  callback = function()
    very_lazy_done = true
  end,
})

local function supports_vim_ui_img()
  if img_supported ~= nil then
    return img_supported
  end
  if vim.g.neovide or not (vim.ui and vim.ui.img and vim.ui.img.set) then
    img_supported = false
    return false
  end
  local ok, supported = pcall(vim.ui.img._supported, { timeout = 500 })
  img_supported = ok and supported == true
  return img_supported
end

---@param data string
---@return integer?, integer?
local function png_dimensions(data)
  if #data < 24 or data:sub(1, 8) ~= "\137PNG\r\n\026\n" or data:sub(13, 16) ~= "IHDR" then
    return nil, nil
  end
  local function u32(offset)
    local b1, b2, b3, b4 = data:byte(offset, offset + 3)
    return ((b1 * 256 + b2) * 256 + b3) * 256 + b4
  end
  return u32(17), u32(21)
end

---@param path string
---@param stat uv.fs_stat.result
---@return string
local function maybe_optimize_png(path, stat)
  if stat.size <= 150000 or vim.fn.executable("magick") ~= 1 then
    return path
  end
  local cache_dir = vim.fn.stdpath("cache") .. "/snacks_ui_img"
  local key = vim.fn.sha256(string.format("%s:%d:%d", path, stat.mtime.sec, stat.size))
  local cached = vim.fs.normalize(cache_dir .. "/" .. key .. ".png")
  local cstat = vim.uv.fs_stat(cached)
  if cstat and cstat.size > 0 then
    return cached
  end
  vim.fn.mkdir(cache_dir, "p")
  local ok, res = pcall(function()
    return vim.system({
      "magick",
      path,
      "-resize",
      "600x600>",
      "-strip",
      "-colors",
      "256",
      "PNG8:" .. cached,
    }):wait(3000)
  end)
  if ok and res and res.code == 0 then
    local out_stat = vim.uv.fs_stat(cached)
    if out_stat and out_stat.size > 0 then
      return cached
    end
  end
  return path
end

---@param path? string
local function read_png(path)
  if not path then
    return nil
  end
  if png_cache and png_cache.path == path then
    return png_cache
  end
  local stat = vim.uv.fs_stat(path)
  if not stat then
    return nil
  end
  local src = maybe_optimize_png(path, stat)
  local ok, data = pcall(vim.fn.readblob, src)
  if not ok or type(data) ~= "string" or #data < 24 or data:sub(1, 8) ~= "\137PNG\r\n\026\n" then
    return nil
  end
  local width, height = png_dimensions(data)
  png_cache = { path = path, data = data, width = width, height = height }
  return png_cache
end

local function cancel_pending()
  if pending_timer then
    if not pending_timer:is_closing() then
      pending_timer:stop()
      pending_timer:close()
    end
    pending_timer = nil
  end
end

local function clear_img()
  cancel_pending()
  if active_img_id then
    pcall(vim.ui.img.del, active_img_id)
    active_img_id = nil
    active_img_path = nil
  end
end

---@param opts? { height?: integer, width?: integer, indent?: integer, padding?: integer, zindex?: integer, cell_ratio?: number }
local function dashboard_img_section(opts)
  opts = opts or {}
  return function(self)
    local height = opts.height or 30
    local padding = opts.padding or 1
    local path = vim.g.uris_logo_path
    local png = supports_vim_ui_img() and read_png(path) or nil

    if not png then
      return {
        section = "terminal",
        cmd = vim.g.uris_logo,
        ttl = 30 * 24 * 3600,
        height = height,
        padding = padding,
      }
    end

    return {
      text = ("\n"):rep(height - 1),
      padding = padding,
      render = function(_, pos)
        local augroup = vim.api.nvim_create_augroup("snacks_dashboard_ui_img", { clear = true })

        local function place_img(force)
          if not (vim.api.nvim_buf_is_valid(self.buf) and vim.api.nvim_win_is_valid(self.win)) then
            return
          end
          if vim.api.nvim_get_current_buf() ~= self.buf or vim.api.nvim_get_current_win() ~= self.win then
            return
          end
          local info = vim.fn.getwininfo(self.win)[1]
          if not info then
            return
          end

          local base_row = info.winrow + (pos[1] - info.topline)
          local base_col = info.wincol + info.textoff + (pos[2] + 1) + (opts.indent or 0)
          local box_width = opts.width or (self.opts.width - (opts.indent or 0))
          local avail_height = math.min(height, info.height - (pos[1] - info.topline))
          if base_row < 1 or base_col < 1 or avail_height < 1 or box_width < 1 then
            clear_img()
            return
          end

          local cell_ratio = opts.cell_ratio or 2.1
          local img_w, img_h = box_width, avail_height
          if png.width and png.height and png.height > 0 then
            local aspect = png.width / png.height
            local cols_for_h = math.floor(avail_height * aspect * cell_ratio + 0.5)
            if cols_for_h <= box_width then
              img_w = math.max(1, cols_for_h)
              img_h = avail_height
            else
              img_w = box_width
              img_h = math.max(1, math.floor((box_width / cell_ratio) / aspect + 0.5))
            end
          end

          local img_opts = {
            row = base_row + math.max(0, math.floor((avail_height - img_h) / 2)),
            col = base_col + math.max(0, math.floor((box_width - img_w) / 2)),
            width = img_w,
            height = img_h,
            zindex = opts.zindex or 10,
          }

          pcall(vim.cmd.redraw)
          if not force and active_img_id and active_img_path == png.path then
            local ok = pcall(vim.ui.img.set, active_img_id, img_opts)
            if ok then
              return
            end
            clear_img()
          else
            clear_img()
          end

          local ok, id = pcall(vim.ui.img.set, png.data, img_opts)
          if ok and id then
            active_img_id = id
            active_img_path = png.path
          end
        end

        local function schedule_place(delay_ms, force)
          cancel_pending()
          local timer = assert(vim.uv.new_timer())
          pending_timer = timer
          timer:start(delay_ms, 0, function()
            if pending_timer == timer then
              pending_timer = nil
            end
            if not timer:is_closing() then
              timer:stop()
              timer:close()
            end
            vim.schedule(function()
              place_img(force)
            end)
          end)
        end

        if not very_lazy_done then
          vim.api.nvim_create_autocmd("User", {
            group = augroup,
            pattern = "VeryLazy",
            once = true,
            callback = function()
              schedule_place(100, true)
            end,
          })
          schedule_place(300, true)
        else
          schedule_place(30, false)
        end

        vim.api.nvim_create_autocmd({ "BufLeave", "WinLeave", "BufHidden" }, {
          group = augroup,
          buffer = self.buf,
          callback = clear_img,
        })
        vim.api.nvim_create_autocmd({ "BufEnter", "WinEnter" }, {
          group = augroup,
          buffer = self.buf,
          callback = function()
            schedule_place(very_lazy_done and 30 or 100, not very_lazy_done)
          end,
        })
        vim.api.nvim_create_autocmd({ "BufWipeout", "BufDelete" }, {
          group = augroup,
          buffer = self.buf,
          callback = function()
            clear_img()
            pcall(vim.api.nvim_del_augroup_by_id, augroup)
          end,
        })
        vim.api.nvim_create_autocmd("User", {
          group = augroup,
          pattern = "SnacksDashboardClosed",
          callback = function()
            clear_img()
            pcall(vim.api.nvim_del_augroup_by_id, augroup)
          end,
        })
      end,
    }
  end
end

return {
  "folke/snacks.nvim",
  priority = 1000,
  lazy = false,

  opts = {
    styles = {
      blame_line = {
        width = 0.95,
        height = 0.8,
        border = true,
        title = " Git Blame ",
        title_pos = "center",
        ft = "git",
      },
    },
    picker = {
      sources = {
        grep = {
          actions = {
            toggle_live_for_file_type = function(picker) -- [[Override]]
              picker.opts.live = false
              picker.input:set()
              picker.input:update()
              local value = "file:'."
              vim.api.nvim_put({ value }, "c", true, true)
            end,
            toggle_keyword = function(picker) -- [[Override]]
              local value = ""
              vim.api.nvim_win_call(picker.input.win.win, function()
                value = vim.api.nvim_get_current_line()
                if value:match("^\\b.*\\b$") then
                    value = value:sub(3, -3)
                else
                  value = "\\b"..value.."\\b"
                end
                vim.api.nvim_set_current_line(value)
              end)
            end,
          },
        },
        grep_word = {
          actions = {
            toggle_live_for_file_type = function(picker) -- [[Override]]
              picker.opts.live = false
              picker.input:set()
              picker.input:update()
              local value = "file:'."
              vim.api.nvim_put({ value }, "c", true, true)
            end,
          },
        },
      },
      layouts = {
        vertical = {
          layout = {
            backdrop = false,
            width = 0.95,
            min_width = 80,
            height = 0.9,
            min_height = 30,
            box = "vertical",
            border = "rounded",
            title = "{title} {live} {flags}",
            title_pos = "center",
            { win = "preview", title = "{preview}", height = 0.6, border = "none" },
            { win = "input", height = 1, border = "top" },
            { win = "list", border = "top" },
          },
        },
      },
      layout = {
        cycle = false,
        preset = "vertical",
      },
      formatters = {
          file = {
            truncate = 180,
          },
      },
      win = {
        -- input window
        input = {
          keys = {
            -- to close the picker on ESC instead of going to normal mode,
            -- add the following keymap to your config
            -- ["<Esc>"] = { "close", mode = { "n", "i" } },
            ["<c-w>"] = { "cycle_win", mode = { "i", "n" } },
            ["<c-t>"] = { "toggle_live_for_file_type", mode = { "i", "n" } },
            ["<c-b>"] = { "toggle_keyword", mode = { "i", "n" } },
            ["<c-u>"] = { function() 
              local value = ""
              value = vim.api.nvim_get_current_line()
              value = string.lower(value)
              vim.api.nvim_set_current_line(value)
            end , mode = { "i", "n" } },
          },
        },
        list = {
            keys = {
              ["<c-w>"] = { "cycle_win", mode = { "i", "n" } },
            },
        },
        preview = {
            keys = {
              ["<c-w>"] = { "cycle_win", mode = { "i", "n" } },
            },
        },
      },
    },
    dashboard = { ---@class snacks.dashboard.Config
      ---@field sections snacks.dashboard.Section
      ---@field formats table<string, snacks.dashboard.Text|fun(item:snacks.dashboard.Item, ctx:snacks.dashboard.Format.ctx):snacks.dashboard.Text>

      width = 60,
      row = nil, -- dashboard position. nil for center
      col = nil, -- dashboard position. nil for center
      pane_gap = 4, -- empty columns between vertical panes
      autokeys = "1234567890abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ", -- autokey sequence
      -- These settings are used by some built-in sections
      preset = {
        -- Defaults to a picker that supports `fzf-lua`, `telescope.nvim` and `mini.pick`
        ---@type fun(cmd:string, opts:table)|nil
        pick = nil,
        -- Used by the `keys` section to show keymaps.
        -- Set your curstom keymaps here.
        -- When using a function, the `items` argument are the default keymaps.
        ---@type snacks.dashboard.Item[]
        keys = {
          { icon = " ", key = "f", desc = "Find File", action = ":lua Snacks.dashboard.pick('files')" },
          { icon = " ", key = "n", desc = "New File", action = ":ene | startinsert" },
          { icon = " ", key = "g", desc = "Find Text", action = ":lua Snacks.dashboard.pick('live_grep')" },
          { icon = " ", key = "r", desc = "Recent Files", action = ":lua Snacks.dashboard.pick('oldfiles')" },
          {
            icon = " ",
            key = "c",
            desc = "Config",
            action = ":lua Snacks.dashboard.pick('files', {cwd = vim.fn.stdpath('config')})",
          },
          { icon = " ", key = "s", desc = "Restore Session", section = "session" },
          { icon = "󰒲 ", key = "l", desc = "Lazy", action = ":Lazy", enabled = package.loaded.lazy ~= nil },
          { icon = " ", key = "q", desc = "Quit", action = ":qa" },
        },
        -- Used by the `header` section
        header = [[
   ___  ___  ________  ___  ________  ___      ___ ___  _____ ______  
  |\  \|\  \|\   __  \|\  \|\   ____\|\  \    /  /|\  \|\   _ \  _   \    
  \ \  \\\  \ \  \|\  \ \  \ \  \___|\ \  \  /  / | \  \ \  \\\__\ \  \   
   \ \  \\\  \ \   _  _\ \  \ \_____  \ \  \/  / / \ \  \ \  \\|__| \  \  
    \ \  \\\  \ \  \\  \\ \  \|____|\  \ \    / /   \ \  \ \  \    \ \  \ 
     \ \_______\ \__\\ _\\ \__\____\_\  \ \__/ /     \ \__\ \__\    \ \__\
      \|_______|\|__|\|__|\|__|\_________\|__|/       \|__|\|__|     \|__|
                             \|_________|                                
        ]],
      },
      sections = {
        dashboard_img_section({
          height = 30,
          padding = 1,
          cell_ratio = 2.1,
        }),
        {
          pane = 2,
          {section = "header" },
          { section = "keys", gap = 1, padding = 1 },
          -- { pane = 2, icon = " ", title = "Recent Files", section = "recent_files", indent = 2, padding = 1 },
          { section = "startup" },
        },
      },
    },
  },
}
