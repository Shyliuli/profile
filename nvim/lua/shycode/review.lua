local M = {}

local ns = vim.api.nvim_create_namespace("shycode.review")
local api = vim.api

local function git(cwd, args, input)
    local cmd = vim.list_extend({ "git", "-C", cwd }, args)
    local result = vim.system(cmd, { stdin = input }):wait()
    assert(result.code == 0, result.stderr)
    return result.stdout
end

local function text(lines)
    return #lines == 0 and "" or table.concat(lines, "\n") .. "\n"
end

local function diff_units(index_lines, buffer_lines)
    local changes = vim.text.diff(text(index_lines), text(buffer_lines), { result_type = "indices" })
    local units = {}
    for _, change in ipairs(changes) do
        local old, removed, new, added = unpack(change)
        if removed == 0 then old = old + 1 end
        if added == 0 then new = new + 1 end
        for offset = 0, math.max(removed, added) - 1 do
            local row = new + math.min(offset, added)
            units[#units + 1] = {
                index = old + math.min(offset, removed),
                row = row,
                old = offset < removed and index_lines[old + offset] or nil,
                new = offset < added and buffer_lines[row] or nil,
            }
        end
    end
    return units
end

function M.toggle()
    local buf = api.nvim_get_current_buf()
    if vim.b.review_group then
        api.nvim_del_augroup_by_id(vim.b.review_group)
        vim.b.review_group = nil
        api.nvim_buf_clear_namespace(buf, ns, 0, -1)
        vim.keymap.del("n", "[", { buffer = buf })
        vim.keymap.del("n", "]", { buffer = buf })
        vim.keymap.del("n", "u", { buffer = buf })
        return
    end

    local path = api.nvim_buf_get_name(buf)
    assert(path ~= "" and vim.bo.buftype == "", "Review needs a file")
    local root = vim.trim(git(vim.fs.dirname(path), { "rev-parse", "--show-toplevel" }))
    local rel = assert(vim.fs.relpath(root, path))
    local function entry()
        return git(root, { "--literal-pathspecs", "ls-files", "--stage", "--", rel })
    end
    local staged = entry()
    local mode, oid = staged:match("^(%d+) (%x+) 0\t")
    assert(oid or staged == "", "Resolve Git conflicts before reviewing")
    mode = mode or (vim.fn.executable(path) == 1 and "100755" or "100644")
    local raw = oid and git(root, { "cat-file", "blob", oid }) or ""
    local eol = raw:find("\r\n", 1, true) and "\r\n" or "\n"
    local final = raw == "" and vim.bo.eol or vim.endswith(raw, "\n")
    local function index_lines(content)
        if content == "" then return {} end
        local result = vim.split(content, eol, { plain = true })
        if final then table.remove(result) end
        return result
    end
    local base = index_lines(raw)

    local function lines()
        local current = api.nvim_buf_get_lines(buf, 0, -1, false)
        if #current == 1 and current[1] == "" then return {} end
        return current
    end

    local history = {}
    local units, pending, previous, sequence
    local function remember(row)
        history[#history + 1] = { row = row, sequence = sequence, oid = oid }
    end

    local function refresh(from)
        sequence = vim.fn.changenr()
        previous = lines()
        units = diff_units(base, previous)
        pending = {}
        api.nvim_buf_clear_namespace(buf, ns, 0, -1)
        local first, next_row
        for position, unit in ipairs(units) do
            local row = math.min(unit.row, math.max(1, #previous))
            pending[row] = pending[row] or position
            first = first or row
            if from and row >= from then next_row = next_row or row end
            local opts = { priority = 200 }
            if unit.new then opts.line_hl_group = "DiffAdd" end
            if unit.old then
                opts.virt_lines = { { { unit.old == "" and " " or unit.old, "ShyReviewDelete" } } }
                opts.virt_lines_above = unit.row <= #previous
            end
            api.nvim_buf_set_extmark(buf, ns, row - 1, 0, opts)
        end
        if from and first then api.nvim_win_set_cursor(0, { next_row or first, 0 }) end
    end

    local function set_index(blob)
        assert(entry() == staged, "Git index changed; toggle :diff off and on again")
        if blob then
            git(root, { "update-index", "--add", "--cacheinfo", mode, blob, rel })
        else
            git(root, { "update-index", "--force-remove", "--", rel })
        end
        oid = blob
        staged = entry()
    end

    local function stage(first, last)
        for position = last, first, -1 do
            local unit = units[position]
            if unit.old then table.remove(base, unit.index) end
            if unit.new then table.insert(base, unit.index, unit.new) end
        end
        local content = table.concat(base, eol)
        if #base > 0 and final then content = content .. eol end
        set_index(vim.trim(git(root, { "hash-object", "-w", "--stdin" }, content)))
    end

    local function undo()
        local step = history[#history]
        if not step then return vim.notify("没有可撤销的审核操作") end
        if step.oid ~= oid then
            set_index(step.oid)
            base = oid and index_lines(git(root, { "cat-file", "blob", oid })) or {}
        end
        if step.sequence ~= vim.fn.changenr() then
            vim.cmd("silent undo " .. step.sequence)
        end
        table.remove(history)
        refresh(step.row)
    end

    local function handle(accept)
        local row = api.nvim_win_get_cursor(0)[1]
        local first = pending[row]
        if not first then return vim.notify("No pending change on this line") end
        local last = math.min(first + vim.v.count1 - 1, #units)
        remember(row)
        if accept then
            stage(first, last)
        else
            for position = last, first, -1 do
                local unit = units[position]
                local finish = unit.new and unit.row or unit.row - 1
                if #previous == 0 and position == last then finish = 1 end
                api.nvim_buf_set_lines(buf, unit.row - 1, finish, true, { unit.old })
            end
        end
        refresh(row)
    end

    refresh(1)
    local opts = { buffer = buf, nowait = true }
    vim.keymap.set("n", "[", function() handle(true) end, opts)
    vim.keymap.set("n", "]", function() handle(false) end, opts)
    vim.keymap.set("n", "u", undo, opts)
    vim.b.review_group = api.nvim_create_augroup("shycode.review." .. buf, {})
    api.nvim_create_autocmd("BufReadPost", {
        group = vim.b.review_group,
        buffer = buf,
        callback = function()
            history = {}
            refresh()
        end,
    })
    api.nvim_create_autocmd({ "InsertLeave", "TextChanged" }, {
        group = vim.b.review_group,
        buffer = buf,
        callback = function()
            local current = lines()
            local edits = diff_units(previous, current)
            if #edits == 0 then return end
            local edit = edits[1]
            local position = pending[edit.row]
            remember(edit.row)
            if #edits == 1 and edit.old and edit.new and position and units[position].new then
                units[position].new = edit.new
                stage(position, position)
                refresh(edit.row)
            else
                refresh()
            end
        end,
    })
end

return M
