local autocmd = vim.api.nvim_create_autocmd
local augroup = vim.api.nvim_create_augroup

local group = augroup('CoreGroup', { clear = true })

-- Keymaps load once all startup plugins are set up
autocmd('User', {
    group = group,
    pattern = 'VeryLazy',
    once = true,
    callback = function()
        require 'tummetott.keymaps'
    end,
})

-- Hide the last entered ex command
autocmd('CmdlineLeave', {
    group = group,
    command = 'echo ""',
})

-- Whether a view should be created or loaded.
local view_check = function()
    return vim.bo.buftype == ''
        and vim.bo.modifiable
        and not vim.wo.diff
        and vim.wo.foldmethod ~= 'diff'
        and vim.fn.filereadable(vim.fn.expand('%:p')) == 1
end

-- Loads a view when opening a new buffer
autocmd('BufWinEnter', {
    group = group,
    pattern = '?*',
    callback = function()
        if not view_check() then
            return
        end
        -- HACK: Treesitter folds must be ready before we restore the view.
        -- Treesitter computes folds asynchronously for buffers larger than a
        -- few thousand lines. Force synchronous parsing here to populate the
        -- fold cache first.
        if vim.wo.foldmethod == 'expr' then
            local parser = vim.treesitter.get_parser(0)
            if parser then
                vim.g._ts_force_sync_parsing = true
                parser:parse(true)
                vim.g._ts_force_sync_parsing = false
            end
        end
        -- :mkview saves the global 'hlsearch' setting, and no 'viewoptions'
        -- flag can suppress it. This is bad and collides with my smart-hlsearch
        -- plugin, which controls that option.
        -- HACK: the setting written into the view file is ignored by restoring
        -- the previous value.
        local hlsearch = vim.o.hlsearch
        vim.cmd('silent! loadview')
        vim.o.hlsearch = hlsearch
    end,
})

-- Store a view when leaving
autocmd({ 'BufWritePre', 'BufWinLeave' }, {
    group = group,
    pattern = '?*',
    callback = function()
        if view_check() then
            vim.cmd('silent! mkview')
        end
    end,
})

-- In diffs, render a folded line as only fill chars.
-- Otherwise use the default renderer
local function sync_diff_foldtext()
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        vim.wo[win].foldtext = vim.wo[win].diff and "''" or ''
    end
end

autocmd('DiffUpdated', {
    group = group,
    callback = sync_diff_foldtext,
})

autocmd('OptionSet', {
    group = group,
    pattern = 'diff',
    callback = sync_diff_foldtext,
})

-- Resize splits if window got resized
autocmd('VimResized', {
    group = group,
    callback = function()
        local current_tab = vim.fn.tabpagenr()
        vim.cmd('tabdo wincmd =')
        vim.cmd('tabnext ' .. current_tab)
    end,
})

-- Auto create dir when saving a file, in case some intermediate directory does
-- not exist
autocmd({ 'BufWritePre' }, {
    group = group,
    callback = function(event)
        if event.match:match('^%w%w+://') then
            return
        end
        local file = vim.uv.fs_realpath(event.match) or event.match
        vim.fs.mkdir(vim.fs.dirname(file), { parents = true })
    end,
})

-- Disable diff highlights when in visual mode.
autocmd('ModeChanged', {
    group = group,
    -- Entering any visual mode (\22 is visual block mode).
    pattern = '*:[vV\22]',
    callback = function()
        -- This window local flag is set by a keymap
        if vim.w.diff_highlights_forced_off then
            return
        end
        vim.opt_local.winhl:append {
            DiffAdd = 'None',
            DiffText = 'None',
            DiffTextAdd = 'None',
            DiffChange = 'None',
        }
    end
})
autocmd('ModeChanged', {
    group = group,
    -- Leaving any visual mode.
    pattern = '[vV\22]:[^vV\22]*',
    callback = function()
        if vim.w.diff_highlights_forced_off then
            return
        end
        vim.opt_local.winhl:remove {
            'DiffAdd',
            'DiffText',
            'DiffTextAdd',
            'DiffChange',
        }
    end
})

-- Prevent accidentally saving a file named '\'.
-- When typing ":w\" by mistake, automatically do ":w" instead
autocmd('BufWriteCmd', {
    pattern = [[\\]],
    group = group,
    callback = function()
        vim.cmd('write')
    end,
    desc = "Prevent accidentally saving a file named '\\'"
})

-- Disable linenumbers in command windows (search and cmd history)
autocmd('CmdwinEnter', {
    group = group,
    callback = function()
        vim.opt_local.number = false
        vim.opt_local.relativenumber = false
    end,
    desc = 'Disable linenumbers in command windows',
})

-- Neovim's terminal has no support for the Program Status Protocol (OSC 7501),
-- which coding agents use to report their status. In host terminals that
-- support it, answer the support query and pass the reports through.
-- https://github.com/neovim/neovim/issues/42276
if vim.env.REX_BLOCK or vim.env.TERM_PROGRAM == 'ghostty' then
    autocmd('TermRequest', {
        group = group,
        callback = function(ev)
            local seq = ev.data.sequence
            if seq == '\027]7501;?' then
                vim.api.nvim_chan_send(vim.bo[ev.buf].channel, '\027]7501;?\027\\')
            elseif seq:find('^\027%]7501;') then
                vim.api.nvim_ui_send(seq .. ev.data.terminator)
            end
        end,
        desc = 'Pass the Program Status Protocol through to the host terminal',
    })
end
