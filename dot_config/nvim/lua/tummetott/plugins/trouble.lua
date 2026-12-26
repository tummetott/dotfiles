return {
    'tummetott/trouble.nvim',
    branch = 'fix/restore-cursor-position',
    enabled = true,
    opts = {
        auto_close = true,    -- auto close when there are no items
        auto_open = false,    -- auto open when there are items
        auto_preview = false, -- automatically open preview when on an item
        auto_refresh = true,  -- auto refresh when open
        restore = true,       -- restores the last location in the list when opening
        focus = false,        -- Focus the window when opened
        follow = false,       -- Follow the current item
        indent_guides = true, -- show indent guides
        max_items = 200,      -- limit number of items that can be displayed per section
        multiline = true,     -- render multi-line messages
        pinned = false,       -- When pinned, the opened trouble window will be bound to the current buffer
        win = {
            wo = {
                -- HACK: Workaround to let heirline label the winbar
                winbar = "%{%v:lua.require'heirline'.eval_winbar()%}",
            }
        },
        -- Window options for the preview window. Can be a split, floating window,
        -- or `main` to show the preview in the main editor window.
        preview = { type = 'main' },
        -- Key mappings can be set to the name of a builtin action,
        -- or you can define your own custom action.
        keys = {
            ['?'] = 'help',
            r = 'refresh',
            R = 'toggle_refresh',
            q = 'close',
            o = 'jump_close',
            ['<esc>'] = 'cancel',
            ['<cr>'] = 'jump',
            ['<2-leftmouse>'] = 'jump',
            ['<c-s>'] = 'jump_split',
            ['<c-v>'] = 'jump_vsplit',
            ['}'] = 'next',
            [']]'] = 'next',
            ['{'] = 'prev',
            ['[['] = 'prev',
            dd = 'delete',
            d = { action = 'delete', mode = 'v' },
            i = 'inspect',
            p = 'preview',
            P = 'toggle_preview',
            ['<c-n>'] = 'next',
            ['<c-p>'] = 'prev',
        },
        modes = {
            snacks = {
                sort = { 'filename', 'pos' },
                title = false,
                groups = {
                    { 'filename', format = '{file_icon}{filename} {count}' },
                },
            },
            snacks_files = {
                sort = { 'filename', 'pos' },
                title = false,
                groups = {},
                format = '{file_icon}{filename}',
            },
            quickfix = {
                warn_no_results = false,
                sort = { 'pos', 'filename', 'severity', 'message' },
                groups = {
                    { 'filename', format = '{file_icon}{filename} {count}' },
                },
                format = '{text:ts} {pos}',
            },
            loclist = {
                warn_no_results = false,
                sort = { 'pos', 'filename', 'severity', 'message' },
                groups = {
                    { 'filename', format = '{file_icon}{filename} {count}' },
                },
                format = '{text:ts} {pos}',
            },
            todo = {
                sort = { 'pos', 'filename', 'severity', 'message' },
                groups = {
                    { 'filename', format = '{file_icon}{filename} {count}' },
                },
                format = '{todo_icon}{text} {pos}',
            },
            diagnostics = {
                groups = {
                    { 'filename', format = '{file_icon}{basename} {count}' },
                },
                sort = { 'severity', 'filename', 'pos', 'message' },
                format = '{severity_icon}{message:md} {item.source} {code} {pos}',
            },
            -- Base settings for LSP location and call hierarchy modes:
            -- lsp_definitions, lsp_references, lsp_implementations
            -- lsp_type_definitions, lsp_declarations, lsp_command
            -- lsp_incoming_calls, lsp_outgoing_calls
            lsp_base = {
                auto_refresh = false,
                groups = {
                    { 'filename', format = '{file_icon}{filename} {count}' },
                },
                -- A line is the unit of navigation, so several locations on one
                -- line should be one destination. This filter collapses several
                -- locations in one line
                filter = function(items)
                    local seen, out = {}, {}
                    for _, item in ipairs(items) do
                        local key = item.filename .. ':' .. item.pos[1]
                        if not seen[key] then
                            seen[key] = true
                            out[#out + 1] = item
                        end
                    end
                    return out
                end,
            },
            lsp_definitions = {
                title = false,
            },
            lsp_type_definitions = {
                title = false,
            },
            lsp_references = {
                title = false,
                auto_jump = false,
                params = {
                    include_declaration = true,
                    include_current = true,
                },
            },
            lsp_implementations = {
                title = false,
            },
            lsp_declarations = {
                title = false,
            },
            lsp_document_symbols = {
                desc = 'Document symbols',
                mode = 'lsp_document_symbols',
                focus = false,
                title = false,
                win = {
                    position = 'right',
                    size = 0.3,
                },
                filter = {
                    -- remove Package since luals uses it for control flow structures
                    ['not'] = { ft = 'lua', kind = 'Package' },
                    any = {
                        -- all symbol kinds for help / markdown files
                        ft = { 'help', 'markdown' },
                        -- default set of symbol kinds
                        kind = {
                            'Class',
                            'Constructor',
                            'Enum',
                            'Field',
                            'Function',
                            'Interface',
                            'Method',
                            'Module',
                            'Namespace',
                            'Package',
                            'Property',
                            'Struct',
                            'Trait',
                        },
                    },
                },
            },
        },
        icons = {
            indent        = {
                top         = '│ ',
                middle      = '├╴',
                last        = '└╴',
                fold_open   = ' ',
                fold_closed = ' ',
                ws          = '  ',
            },
            folder_closed = ' ',
            folder_open   = ' ',
            kinds         = {
                Array         = ' ',
                Boolean       = '󰨙 ',
                Class         = ' ',
                Constant      = '󰏿 ',
                Constructor   = ' ',
                Enum          = ' ',
                EnumMember    = ' ',
                Event         = ' ',
                Field         = ' ',
                File          = ' ',
                Function      = '󰊕 ',
                Interface     = ' ',
                Key           = ' ',
                Method        = '󰊕 ',
                Module        = ' ',
                Namespace     = '󰦮 ',
                Null          = ' ',
                Number        = '󰎠 ',
                Object        = ' ',
                Operator      = ' ',
                Package       = ' ',
                Property      = ' ',
                String        = ' ',
                Struct        = '󰆼 ',
                TypeParameter = ' ',
                Variable      = '󰀫 ',
            },
        },
    },
    config = function(_, opts)
        require('trouble').setup(opts)

        -- HACK: Default neovim handlers push to tagstack. Trouble does not.
        -- https://github.com/folke/trouble.nvim/issues/632
        local View = require('trouble.view')
        local jump = View.jump
        local tagstack_modes = {
            lsp_definitions = true,
            lsp_declarations = true,
            lsp_type_definitions = true,
            lsp_implementations = true,
        }

        -- Symbol destination jumps use the tag stack so <C-t> returns to the source.
        function View:jump(item, jump_opts)
            local tag
            if tagstack_modes[self.opts.mode] then
                tag = vim.api.nvim_win_call(self:main().win, function()
                    local from = vim.fn.getpos('.')
                    from[1] = vim.api.nvim_get_current_buf()
                    return { tagname = vim.fn.expand('<cword>'), from = from }
                end)
            end
            local result = jump(self, item, jump_opts)
            if result and tag then
                vim.fn.settagstack(0, { items = { tag } }, 't')
            end
            return result
        end
    end,
    cmd = { 'Trouble' },
    keys = {
        {
            '<Leader>od',
            function() require('trouble').toggle('diagnostics') end,
            desc = 'Diagnostics',
        },
        {
            '<Leader>oq',
            function() require('trouble').toggle('quickfix') end,
            desc = 'Quickfix',
        },
        {
            '<Leader>of',
            function() require('trouble').toggle('snacks_files') end,
            desc = 'File Results',
        },
        {
            '<Leader>om',
            function() require('trouble').toggle('snacks') end,
            desc = 'Match Results',
        },
        {
            '<Leader>oo',
            function() require('trouble').toggle('last') end,
            desc = 'Last List',
        },
        {
            'gO',
            function() require('trouble').toggle('lsp_document_symbols') end,
            desc = 'Document Symbols',
        },
        {
            '<tab>',
            function()
                local trouble = require('trouble')
                if trouble.is_open() then
                    trouble.next({ jump = true })
                end
            end,
            desc = 'Next Trouble Entry',
        },
        {
            '<s-tab>',
            function()
                local trouble = require('trouble')
                if trouble.is_open() then
                    trouble.prev({ jump = true })
                end
            end,
            desc = 'Previous Trouble Entry',
        },
        {
            '[q',
            function()
                local trouble = require('trouble')
                if trouble.is_open({ mode = 'quickfix' }) then
                    trouble.prev({ jump = true })
                else
                    vim.cmd('silent! cprevious')
                end
            end,
            desc = 'Previous Quickfix Entry',
        },
        {
            ']q',
            function()
                local trouble = require('trouble')
                if trouble.is_open({ mode = 'quickfix' }) then
                    trouble.next({ jump = true })
                else
                    vim.cmd('silent! cnext')
                end
            end,
            desc = 'Next Quickfix Entry',
        },
        {
            '[Q',
            function()
                local trouble = require('trouble')
                if trouble.is_open({ mode = 'quickfix' }) then
                    trouble.first({ jump = true })
                else
                    vim.cmd('silent! cfirst')
                end
            end,
            desc = 'First Quickfix Entry',
        },
        {
            ']Q',
            function()
                local trouble = require('trouble')
                if trouble.is_open({ mode = 'quickfix' }) then
                    trouble.last({ jump = true })
                else
                    vim.cmd('silent! clast')
                end
            end,
            desc = 'Last Quickfix Entry',
        },
    },
    highlights = {
        TroubleIndent = { link = 'NonText' },
        TroubleIndentFoldOpen = { fg = 'gray' },
        TroubleIndentFoldClosed = { link = 'TroubleIndentFoldOpen' },
        TroubleCount = { fg = 'foreground', bg = 'darkest_gray', bold = false },
    }
}
