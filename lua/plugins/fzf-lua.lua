return {
  {
    "ibhagwan/fzf-lua",
    lazy = true,
    cmd = "FzfLua",
    -- optional for icon support
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      -- calling `setup` is optional for customization
      require("fzf-lua").setup({
        "max-perf",
        winopts = {
          preview = {
            layout = "vertical",
            vertical = "up",
          },
          width = 1,
        },
      })
    end,
  },
}
