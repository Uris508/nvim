return {
    "ergodice/hamal.nvim",
    keys = {
        { "<leader>jj", function() require("hamal").split() end, mode = { "n", "o" }, desc = "hamal" },
    },
    config = function()
        local hamal = require("hamal")
        -- you can also use hamal in visual mode
        -- vim.keymap.set("v", "<leader><leader>", hamal.split)
        -- You must call hamal.setup() at least once.
        hamal.setup({
          highlights = {
              border = {
                  {
                      -- you have to set both, top and bottom
                      top = { "HamalFirstBorderTop",  { link = "ColorColumn" } },
                      bottom = { "HamalFirstBorderBottom",  { link = "Search" } },
                  },
                  { "HamalSecondBorder", {} },
              }
          },
          quit_on_unmapped_keys  = true,
        })
    end,
}
