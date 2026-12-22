vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- Not a public module, so it may be missing from other versions.
pcall(function() require("vim._core.ui2").enable({}) end)

local o = vim.opt
o.number = true
o.relativenumber = true
o.signcolumn = "yes"
o.cursorline = true
o.scrolloff = 8
o.wrap = false
o.mouse = "a"
o.clipboard = "unnamedplus"
o.undofile = true
o.ignorecase = true
o.smartcase = true
o.splitright = true
o.splitbelow = true
o.expandtab = true
o.shiftwidth = 4
o.tabstop = 4
o.list = true
o.listchars = { tab = "» ", trail = "·", nbsp = "␣" }
o.inccommand = "split"
o.updatetime = 250
o.timeoutlen = 300
o.confirm = true
o.winborder = "single"
o.completeopt = { "menuone", "noselect", "popup", "fuzzy" }
o.pumheight = 12

vim.cmd.colorscheme("grey")

local map = vim.keymap.set
map("n", "<Esc>", "<Cmd>nohlsearch<CR>")
map("n", "<C-h>", "<C-w>h")
map("n", "<C-j>", "<C-w>j")
map("n", "<C-k>", "<C-w>k")
map("n", "<C-l>", "<C-w>l")

vim.diagnostic.config({
    virtual_text = true,
    severity_sort = true,
    float = { source = true },
})

local servers = {
    lua_ls = "lua-language-server",
    bashls = "bash-language-server",
    rust_analyzer = "rust-analyzer",
}
for name, bin in pairs(servers) do
    if vim.fn.executable(bin) == 1 then
        vim.lsp.enable(name)
    end
end

local fzf
local group = vim.api.nvim_create_augroup("config", {})

vim.api.nvim_create_autocmd("LspAttach", {
    group = group,
    callback = function(ev)
        local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
        local buf = ev.buf

        map("n", "gd", fzf and fzf.lsp_definitions or vim.lsp.buf.definition, { buffer = buf, desc = "Definition" })
        if fzf then
            map("n", "grr", fzf.lsp_references, { buffer = buf, desc = "References" })
            map("n", "gri", fzf.lsp_implementations, { buffer = buf, desc = "Implementations" })
        end

        if client:supports_method("textDocument/completion") then
            vim.lsp.completion.enable(true, client.id, buf, { autotrigger = true })
        end

        if client:supports_method("textDocument/inlayHint") then
            vim.lsp.inlay_hint.enable(true, { bufnr = buf })
            map("n", "<leader>i", function()
                vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = buf }), { bufnr = buf })
            end, { buffer = buf, desc = "Toggle inlay hints" })
        end

        if not client:supports_method("textDocument/willSaveWaitUntil")
            and client:supports_method("textDocument/formatting") then
            local format = vim.api.nvim_create_augroup("config.format." .. client.name, { clear = false })
            vim.api.nvim_clear_autocmds({ group = format, buffer = buf })
            vim.api.nvim_create_autocmd("BufWritePre", {
                group = format,
                buffer = buf,
                callback = function()
                    vim.lsp.buf.format({ bufnr = buf, id = client.id, timeout_ms = 1000 })
                end,
            })
        end
    end,
})

vim.api.nvim_create_autocmd("TextYankPost", {
    group = group,
    callback = function()
        vim.hl.on_yank()
    end,
})

vim.api.nvim_create_autocmd("BufReadPost", {
    group = group,
    callback = function(ev)
        local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
        if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then
            pcall(vim.api.nvim_win_set_cursor, 0, mark)
        end
    end,
})

-- Last, because installing them needs the network and the rest doesn't need them.
local loaded, problem = pcall(function()
    vim.pack.add({
        "https://github.com/ibhagwan/fzf-lua",
        "https://github.com/nvim-mini/mini.icons",
    })

    require("mini.icons").setup()
    MiniIcons.mock_nvim_web_devicons()

    fzf = require("fzf-lua")
    fzf.setup({ fzf_colors = true })
    fzf.register_ui_select()

    map("n", "<leader>f", fzf.files, { desc = "Files" })
    map("n", "<leader>g", fzf.live_grep, { desc = "Grep" })
    map("n", "<leader>w", fzf.grep_cword, { desc = "Grep word" })
    map("n", "<leader>b", fzf.buffers, { desc = "Buffers" })
    map("n", "<leader>o", fzf.oldfiles, { desc = "Recent files" })
    map("n", "<leader>h", fzf.helptags, { desc = "Help" })
    map("n", "<leader>k", fzf.keymaps, { desc = "Keymaps" })
    map("n", "<leader>d", fzf.diagnostics_document, { desc = "Diagnostics" })
    map("n", "<leader>D", fzf.diagnostics_workspace, { desc = "Workspace diagnostics" })
    map("n", "<leader>s", fzf.lsp_document_symbols, { desc = "Symbols" })
    map("n", "<leader>S", fzf.lsp_live_workspace_symbols, { desc = "Workspace symbols" })
    map("n", "<leader>G", fzf.git_status, { desc = "Git status" })
    map("n", "<leader>r", fzf.resume, { desc = "Resume picker" })
    map("n", "<leader>/", fzf.blines, { desc = "Search buffer" })
end)
if not loaded then
    vim.notify("plugins are unavailable: " .. problem, vim.log.levels.WARN)
end
