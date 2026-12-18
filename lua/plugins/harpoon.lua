local is_windows = vim.fn.has("win32") == 1

local function normalize_path(buf_name, root)
  if buf_name == "" or buf_name:match("^%a[%w+-.]*://") then
    return buf_name
  end
  local rel = vim.fs.relpath(root, buf_name)
  if rel then
    return is_windows and rel:gsub("/", "\\") or rel
  end
  return is_windows and buf_name:gsub("/", "\\") or buf_name
end

return {
  {
    "ThePrimeagen/harpoon",
    branch = "harpoon2",
    opts = {
      menu = {
        width = vim.api.nvim_win_get_width(0) - 4,
      },
      settings = {
        save_on_toggle = true,
      },
      default = {
        create_list_item = function(config, name)
          name = name
            or normalize_path(
              vim.api.nvim_buf_get_name(vim.api.nvim_get_current_buf()),
              config.get_root_dir()
            )

          require("harpoon.logger"):log("config_default#create_list_item", name)

          local bufnr = vim.fn.bufnr(name, false)

          local pos = { 1, 0 }
          if bufnr ~= -1 then
            pos = vim.api.nvim_win_get_cursor(0)
          end

          return {
            value = name,
            context = {
              row = pos[1],
              col = pos[2],
            },
          }
        end,
        BufLeave = function(arg, list)
          local bufnr = arg.buf
          local bufname = normalize_path(
            vim.api.nvim_buf_get_name(bufnr),
            list.config.get_root_dir()
          )
          local item = list:get_by_value(bufname)

          if item then
            local pos = vim.api.nvim_win_get_cursor(0)

            require("harpoon.logger"):log(
              "config_default#BufLeave updating position",
              bufnr,
              bufname,
              item,
              "to position",
              pos
            )

            item.context.row = pos[1]
            item.context.col = pos[2]

            local Extensions = require("harpoon.extensions")
            Extensions.extensions:emit(
              Extensions.event_names.POSITION_UPDATED,
              item
            )
          end
        end,
      },
    },
    keys = function()
      local keys = {
        {
          -- "<leader>a",
          "<S-l>",
          function()
            vim.cmd('set noshellslash')
            require("harpoon"):list():add()
          end,
          desc = "Harpoon File",
        },
        {
          -- "<leader>h",
          "<S-h>",
          function()
            local harpoon = require("harpoon")
            local width = vim.api.nvim_win_get_width(0) - 4,
            vim.cmd('set noshellslash')
            harpoon.ui:toggle_quick_menu(harpoon:list())
            vim.api.nvim_win_set_width(0,width)
          end,
          desc = "Harpoon Quick Menu",
        },
      }

      -- for i = 1, 5 do
      --   table.insert(keys, {
      --     "<leader>" .. i,
      --     function()
      --       require("harpoon"):list():select(i)
      --     end,
      --     desc = "Harpoon to File " .. i,
      --   })
      -- end
      return keys
    end,
  }
}
