local M = {}

function M.open()
    local height = math.max(10, math.floor(vim.o.lines * 0.35))

    vim.cmd("botright " .. height .. "split")
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_win_set_buf(0, buf)
    vim.fn.jobstart({ "codex" }, { term = true })
    vim.cmd.startinsert()
end

return M
