-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here
vim.g.autoformat = false
vim.opt.title = true
vim.opt.titlestring = 'neovim - ' .. [[%{fnamemodify(getcwd(), ':t')}]]
vim.g.lazyvim_picker = "snacks"
vim.opt.timeoutlen = 40

local logo_dir = vim.fs.normalize(vim.fn.stdpath("config") .. "/doom")
local logo_files = {}
local image_exts = {
  png = true,
  jpg = true,
  jpeg = true,
  webp = true,
  gif = true,
  bmp = true,
}

if vim.uv.fs_stat(logo_dir) then
  for name, entry_type in vim.fs.dir(logo_dir) do
    if entry_type == "file" or entry_type == "link" then
      local ext = name:match("%.([^.]+)$")
      if ext and image_exts[ext:lower()] then
        table.insert(logo_files, name)
      end
    end
  end
end

local logo_file = "Gemini_Ricky.png"
if #logo_files > 0 then
  math.randomseed(os.time() + vim.fn.getpid() + (vim.uv.hrtime() % 1000000))
  logo_file = logo_files[math.random(#logo_files)]
end

local chafa_size = logo_file == "Gemini_Ricky.png" and "54x30" or "50x60"

vim.g.uris_logo_path = vim.fs.normalize(logo_dir .. "/" .. logo_file)
vim.g.uris_logo = string.format(
  "chafa %s --format symbols --symbols sextant --size %s --probe=off -d 0.15",
  vim.g.uris_logo_path,
  chafa_size
)
