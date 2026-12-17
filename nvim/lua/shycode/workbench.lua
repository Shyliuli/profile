-- Project tree, fuzzy file/buffer switching, and the open-buffer strip.
--
-- Neovim 0.12's built-in vim.pack installs these four plugins. Revisions are
-- pinned by nvim-pack-lock.json, so a normal startup never pulls updates.

local M = {}

function M.cycle(direction)
    if vim.bo.filetype == "NvimTree" then
        for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
            local buf = vim.api.nvim_win_get_buf(win)
            if vim.bo[buf].filetype ~= "NvimTree" then
                vim.api.nvim_set_current_win(win)
                break
            end
        end
    end

    if direction > 0 then
        vim.cmd("BufferLineCycleNext")
    else
        vim.cmd("BufferLineCyclePrev")
    end
end

function M.setup()
    if vim.fn.argc() == 1 and vim.fn.isdirectory(vim.fn.argv(0)) == 1 then
        local old = vim.api.nvim_get_current_buf()
        vim.bo[old].buflisted = false
        vim.fn.chdir(vim.fn.fnamemodify(vim.fn.argv(0), ":p"))
        vim.cmd("silent! argdelete *")
        vim.cmd("enew")
    end

    vim.pack.add({
        "https://github.com/neovim/nvim-lspconfig",
        "https://github.com/nvim-tree/nvim-tree.lua",
        "https://github.com/ibhagwan/fzf-lua",
        "https://github.com/akinsho/bufferline.nvim",
    })

    require("fzf-lua").setup({
        file_icons = false,
        winopts = { border = "rounded" },
        keymap = {
            fzf = {
                -- Keep the stock binds and paste the Wayland clipboard into the query.
                [1] = true,
                ["ctrl-v"] = "transform-query:wl-paste --type text/plain --no-newline 2>/dev/null | tr '\\n\\r\\t' '   '",
            },
        },
        actions = {
            files = {
                [1] = true,
                ["ctrl-v"] = false,
            },
        },
    })

    require("nvim-tree").setup({
        view = {
            width = 28,
            number = false,
            relativenumber = false,
        },
        renderer = {
            group_empty = true,
            icons = {
                show = {
                    file = false,
                    folder = false,
                    folder_arrow = false,
                    git = false,
                    modified = false,
                    diagnostics = false,
                    bookmarks = false,
                },
            },
        },
        filters = {
            dotfiles = false,
            git_ignored = true,
            custom = { "^target$", "^node_modules$", "^.git$" },
        },
        update_focused_file = { enable = true },
    })

    require("bufferline").setup({
        options = {
            mode = "buffers",
            style = "minimal",
            always_show_bufferline = true,
            show_buffer_icons = false,
            show_buffer_close_icons = false,
            show_close_icon = false,
            separator_style = "thin",
            offsets = {
                { filetype = "NvimTree", text = "FILES", separator = true },
            },
        },
    })

    vim.api.nvim_create_autocmd("VimEnter", {
        once = true,
        callback = function()
            if vim.fn.isdirectory(".git") == 1 then
                local buf = vim.api.nvim_get_current_buf()
                if vim.api.nvim_buf_get_name(buf) == ""
                    and vim.bo[buf].buftype == ""
                    and not vim.bo[buf].modified then
                    vim.bo[buf].buflisted = false
                end
                require("nvim-tree.api").tree.toggle({ focus = false })
            end
        end,
    })
end

return M
