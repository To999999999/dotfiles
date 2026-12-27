-- =============================================================================
-- Dependencies
-- =============================================================================

local map = vim.keymap.set
local devicons = require("nvim-web-devicons")

local ns = vim.api.nvim_create_namespace("directory_icons")

local group = vim.api.nvim_create_augroup("DirectoryIcons", {
    clear = true,
})


-- =============================================================================
-- Configuration
-- =============================================================================

-- nvim-tree's default glyphs
local glyphs = {
    file = "",
    symlink = "",
    folder = {
        default = "",
        empty = "",
        symlink = "",
    },
}


-- =============================================================================
-- Highlights
-- =============================================================================

local function setup_highlights()
    vim.api.nvim_set_hl(0, "NvimTreeFolderIcon", {
        fg = "#8094b4",
        ctermfg = 12,
        default = true,
    })

    vim.api.nvim_set_hl(0, "NvimTreeClosedFolderIcon", {
        link = "NvimTreeFolderIcon",
        default = true,
    })

    vim.api.nvim_set_hl(0, "NvimTreeSymlinkIcon", {
        link = "Normal",
        default = true,
    })
end


-- =============================================================================
-- Helper functions
-- =============================================================================

-- Resolve the icon and highlight group for a directory entry
local function get_icon(directory, entry)
    local is_dir = entry:sub(-1) == "/"
    local name = entry:gsub("/$", "")
    local path = vim.fs.joinpath(directory, name)
    local stat = vim.uv.fs_lstat(path)

    -- Symbolic links
    if stat and stat.type == "link" then
        local target = vim.uv.fs_stat(path)

        if is_dir or (target and target.type == "directory") then
            return glyphs.folder.symlink, "NvimTreeClosedFolderIcon"
        end

        return glyphs.symlink, "NvimTreeSymlinkIcon"
    end

    -- Directories
    if is_dir then
        local scan = vim.uv.fs_scandir(path)

        if scan and not vim.uv.fs_scandir_next(scan) then
            return glyphs.folder.empty, "NvimTreeClosedFolderIcon"
        end

        return glyphs.folder.default, "NvimTreeClosedFolderIcon"
    end

    -- Regular files
    local icon, hl = devicons.get_icon(name, nil, {
        default = true,
    })

    return icon or glyphs.file, hl or "Normal"
end

-- Decorate a directory buffer without modifying its contents
local function decorate_directory(buf)
    if vim.bo[buf].filetype ~= "directory" then
        return
    end

    local directory = vim.api.nvim_buf_get_name(buf)
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)

    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)

    for i, entry in ipairs(lines) do
        if entry ~= "" then
            local icon, hl = get_icon(directory, entry)

            vim.api.nvim_buf_set_extmark(buf, ns, i - 1, 0, {
                virt_text = { { icon .. " ", hl } },
                virt_text_pos = "inline",
            })
        end
    end
end


-- =============================================================================
-- Keymaps
-- =============================================================================

map("n", "<leader>ee", "<cmd>edit .<CR>", {
    desc = "Explore directory",
})

map("n", "<leader>et", "<cmd>tabedit .<CR>", {
    desc = "Explore in new tab",
})

map("n", "<leader>es", "<cmd>split .<CR>", {
    desc = "Explore in horizontal split",
})

map("n", "<leader>ev", "<cmd>vsplit .<CR>", {
    desc = "Explore in vertical split",
})

map("n", "<leader>ep", "<cmd>edit %:p:h<CR>", {
    desc = "Explore current file's parent directory",
})


-- =============================================================================
-- Autocommands
-- =============================================================================

-- Return to the alternate buffer from the explorer
vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = "directory",
    desc = "Set directory explorer keymaps",
    callback = function(event)
        map("n", "<leader>e", "<C-^>", {
            buffer = event.buf,
            nowait = true,
            desc = "Leave directory explorer",
        })
    end,
})

-- Decorate directory listings whenever they are rendered
vim.api.nvim_create_autocmd("User", {
    group = group,
    pattern = "DirReadPost",
    desc = "Decorate native directory explorer with icons",
    callback = function(event)
        decorate_directory(event.buf)
    end,
})

-- Restore icon highlights when changing colorscheme
vim.api.nvim_create_autocmd("ColorScheme", {
    group = group,
    desc = "Restore directory icon highlights",
    callback = setup_highlights,
})


-- =============================================================================
-- Initialization
-- =============================================================================

setup_highlights()
