-- Esc exits Terminal mode and returns to Normal mode.
vim.keymap.set("t", "<Esc>", "<C-\\><C-n>", { silent = true })
-- Esc clears search highlighting (:nohlsearch).
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>")

-- Create and navigate tabs with Ctrl-w bindings. (similar to tmux)
vim.keymap.set("n", "<C-w>t", "<cmd>tabnew<CR>", {
	desc = "New tab",
})
vim.keymap.set("n", "<C-w>n", "<cmd>tabnext<CR>", {
	desc = "Next tab",
})
vim.keymap.set("n", "<C-w>p", "<cmd>tabprevious<CR>", {
	desc = "Previous tab",
})
for i = 1, 9 do
	vim.keymap.set("n", "<C-w>" .. i, i .. "gt", {
		desc = "Go to tab " .. i,
	})
end

-- Clear multicursor with ctrl+q instead of the ctrl+l default cause ctrl+l is used by "tmux and window" navigation (going right)
vim.keymap.set("n", "<C-q>", function()
    local ns = vim.api.nvim_create_namespace("nvim.multicursor")
    vim.api.nvim_buf_clear_namespace(0, ns, 0, -1)
end, {
    desc = "Clear multicursors",
})
