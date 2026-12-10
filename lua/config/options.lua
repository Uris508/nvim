-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here
vim.g.autoformat = false
vim.opt.title = true
vim.opt.titlestring = 'neovim - ' .. [[%{fnamemodify(getcwd(), ':t')}]]
vim.g.lazyvim_picker = "snacks"
vim.opt.timeoutlen = 40

local hr = tonumber(os.date("%H", os.time()))
local logo_file = "Gemini_Ricky.png"
local chafa_size = "54x30"

if hr > 8 and hr <= 10 then
  logo_file = "Gemini_Generated_sandy.png"
  chafa_size = "50x60"
elseif hr > 10 and hr <= 12 then
  logo_file = "Gemini_Generated_Krabs.png"
  chafa_size = "50x60"
elseif hr > 12 and hr <= 14 then
  logo_file = "Gemini_Generated_Patrick.png"
  chafa_size = "50x60"
elseif hr > 14 and hr <= 15 then
  logo_file = "Gemini_Generated_SpongeBob.png"
  chafa_size = "50x60"
elseif hr > 15 and hr <= 16 then
  logo_file = "SpongeBob2.png"
  chafa_size = "50x60"
elseif hr > 16 and hr <= 18 then
  logo_file = "Gemini_Generated_Squidward.png"
  chafa_size = "50x60"
elseif hr > 18 and hr <= 21 then
  logo_file = "Gemini_Generated_Plankton.png"
  chafa_size = "50x60"
elseif hr > 21 and hr <= 23 then
  logo_file = "Gemini_Generated_FlyingDutchman.png"
  chafa_size = "50x60"
end

vim.g.uris_logo_path = vim.fs.normalize(vim.fn.stdpath("config") .. "/doom/" .. logo_file)
vim.g.uris_logo = string.format(
  "chafa %s --format symbols --symbols sextant --size %s --probe=off -d 0.15",
  vim.g.uris_logo_path,
  chafa_size
)
