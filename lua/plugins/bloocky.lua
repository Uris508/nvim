return
{
    "atiladefreitas/bloocky",
    cmd = {
        "Bloocky",
        "BloockyToggle",
        "BloockySidebar",
        "BloockySidebarToggle",
        "BloockyAdd",
        "BloockyShare",
        "BloockyServe",
        "BloockyServeStop",
        "BloockySync",
        "BloockySyncStatus",
    },
    config = function()
        require("bloocky").setup({
            -- your custom config here (optional)
        })
    end,
}

