 return {
  {
    'nvim-lualine/lualine.nvim',
    config = function()
      local config = require("lualine")

      local cached_branch = ""
      local function refresh_git_branch()
        if vim.b.gitsigns_head and vim.b.gitsigns_head ~= "" then
          cached_branch = "" .. vim.b.gitsigns_head
          return
        end

        local git_dir = vim.fn.finddir(".git", vim.fn.getcwd() .. ";")
        if git_dir ~= "" then
          local f = io.open(git_dir .. "/HEAD", "r")
          if f then
            local content = f:read("*l")
            f:close()
            if content then
              local branch = content:match("ref: refs/heads/(.+)")
              cached_branch = "" .. (branch or content:sub(1, 7))
              return
            end
          end
        end

        cached_branch = ""
      end

      refresh_git_branch()
      vim.api.nvim_create_autocmd({ "BufEnter", "DirChanged", "FocusGained" }, {
        group = vim.api.nvim_create_augroup("LualineGitBranchCache", { clear = true }),
        callback = refresh_git_branch,
      })

      config.setup({
        options = {
          icons_enabled = true,
          theme = 'auto',
          disabled_filetypes = {
            statusline = { 'snacks_dashboard' }, -- 隱藏底部狀態列
            winbar = { 'snacks_dashboard' },     -- 如果你有啟用頂部 winbar 也可以一併隱藏
          },
        },

        sections = {
          lualine_a = {
            {
              'mode',
              -- 1. 使用 fmt 動態改變文字內容
              fmt = function(str)
                local reg = vim.fn.reg_recording()
                if reg ~= "" then
                  return "MACRO @" .. reg
                end
                return str
              end,

              -- 2. 使用 color 動態改變顏色 (這裡範例使用紅底白字，可依喜好修改)
              color = function()
                local reg = vim.fn.reg_recording()
                if reg ~= "" then
                  return { bg = "#e06c75", fg = "#e5c07b", gui = "bold" }
                end
                return nil
              end,
            }
          },

          lualine_b = {
            {
              function()
                if vim.b.gitsigns_head and vim.b.gitsigns_head ~= "" then
                  return '' .. vim.b.gitsigns_head
                end
                return cached_branch
              end,

              -- 確保它不會在 Snacks 的浮動視窗或終端機裡胡亂顯示
              cond = function()
                return vim.bo.buftype == ""
              end,
            },

            {
              "diff",
              source = function()
                local summary = vim.b.minidiff_summary
                if summary then
                  return {
                    added = summary.add,
                    modified = summary.change,
                    removed = summary.delete,
                  }
                end
              end,
            },
            'diagnostics',
          },

          lualine_c = {
            {
              'filename',
              path = 1,
              show_filename_only = false,
            },
          },

          -- 💡 建議也補上右半邊的預設元件，否則右邊會空無一物
          lualine_x = { 'encoding', 'fileformat', 'filetype' }, -- 檔案編碼、格式、類型
          lualine_y = { 'progress' },                           -- 檔案瀏覽進度百分比
          lualine_z = { 'location' },                           -- 目前的游標行號與列號
        },
      })
    end
  }
}
