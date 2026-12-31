-- TODO: Report upstream to Rex. Exclusive modes let keys through that are
-- bound outside the mode to actions with a menu item, such as ctrl+shift+t
-- and ctrl+shift+n, although only the mode's own bindings should act. The
-- menu bar likely handles those keys before the mode sees them. Seen in
-- Rex 1.0.1 with the move mode.

---@diagnostic disable-next-line: undefined-global
local rex = rex

rex.bind('ctrl+shift+t', 'client.tab.new')
rex.bind('ctrl+shift+s', 'pane.split', { direction = 'auto' })
rex.bind('ctrl+shift+u', 'pane.split', { direction = 'down' })
rex.bind('ctrl+shift+w', 'client.close')
rex.bind('ctrl+shift+h', 'pane.focus', { direction = 'left' })
rex.bind('ctrl+shift+l', 'pane.focus', { direction = 'right' })
rex.bind('ctrl+shift+j', 'pane.focus', { direction = 'down' })
rex.bind('ctrl+shift+k', 'pane.focus', { direction = 'up' })
rex.bind('ctrl+shift+p', 'client.tab.previous')
rex.bind('ctrl+shift+n', 'client.tab.next')
rex.bind('ctrl+shift+o', 'session.switch')
rex.bind('ctrl+shift+m', 'client.mode.enter', { name = 'move' })
rex.bind('ctrl+shift+r', 'client.tab.rename')
rex.bind('ctrl+shift+z', 'pane.zoom')
rex.bind('ctrl+shift+[', 'client.prompt.previous')
rex.bind('ctrl+shift+]', 'client.prompt.next')
rex.bind('ctrl+shift+d', 'client.host.disconnect')
rex.bind('ctrl+shift+c', 'client.host.connect')
for i = 1, 9 do
    rex.bind('ctrl+shift+' .. i, 'client.tab.goto', { index = i })
end

-- Moving a pane takes repeated presses, while moving it to a new tab is
-- complete after one, so this action also leaves the move mode.
rex.action{
    name = 'move_to_new_tab',
    title = 'Move Pane to New Tab',
    run = function()
        rex.client.queue('pane.move_to_new_tab')
        rex.client.queue('client.mode.exit')
    end,
}

rex.mode('move', { exclusive = true })
rex.bind('move/h', 'pane.move', { direction = 'left' })
rex.bind('move/j', 'pane.move', { direction = 'down' })
rex.bind('move/k', 'pane.move', { direction = 'up' })
rex.bind('move/l', 'pane.move', { direction = 'right' })
rex.bind('move/[', 'client.tab.move', { direction = 'backward' })
rex.bind('move/]', 'client.tab.move', { direction = 'forward' })
rex.bind('move/t', 'move_to_new_tab')
rex.bind('move/enter', 'client.mode.exit')
rex.bind('move/esc', 'client.mode.exit')
rex.bind('move/ctrl+c', 'client.mode.exit')

-- One key brings up a terminal over whatever is in front. In Rex, it toggles
-- a scratch terminal that floats over the active tab, one per tab. Outside
-- Rex, Karabiner turns it into the quick terminal shortcut, which opens one
-- global quick terminal over any app.
rex.action{
    name = 'scratch',
    title = 'Toggle Scratch Terminal',
    run = function()
        local view = rex.session.view{}
        -- The quick terminal is the scratch terminal outside Rex, so the key
        -- closes it instead of opening a second terminal on top.
        if view.label == 'quick-terminal' then
            rex.client.queue('client.quick_terminal.toggle')
            return
        end

        local window, scratch
        for _, w in ipairs(view.windows) do
            if w.window_id == view.active_window_id then window = w end
        end
        -- The scratch terminal is the floating layer labeled scratch.
        for _, layer in ipairs(window.layers) do
            if layer.kind == 'floating' and layer.blocks[1].label == 'scratch' then scratch = layer end
        end

        if not scratch then
            local process = rex.block.call('com.superlogical.terminal', 'process', { block_id = window.focused_block_id })
            rex.session.new_layer{
                bounds = { 0.1, 0.1, 0.8, 0.8 },
                focus = true,
                layout = { block = {
                    flavor = 'com.superlogical.terminal.shell',
                    label = 'scratch',
                    options = { cwd = process.foreground.cwd },
                } },
            }
        elseif scratch.state == 'minimized' then
            rex.session.set_layer_state{ layer_id = scratch.layer_id, state = 'normal', focus = true }
        else
            -- Minimizing hides the scratch terminal and keeps its shell running.
            rex.session.set_layer_state{ layer_id = scratch.layer_id, state = 'minimized' }
        end
    end,
}
rex.bind('ctrl+shift+enter', 'scratch')

-- Runs chezmoi apply in a floating terminal and reloads this configuration.
-- The float closes on success and waits for Enter after a failure so its
-- output can be read.
rex.bind('ctrl+shift+a', function()
    rex.session.new_layer{
        bounds = { 0.1, 0.1, 0.8, 0.8 },
        focus = true,
        layout = rex.layout.block{
            flavor = 'com.superlogical.terminal.shell',
            options = {
                cwd = os.getenv('HOME'),
                command = { 'zsh', '-c', 'chezmoi apply && rex config reload || read -r' },
            },
        },
    }
    return true
end)

-- Opens the focused terminal's screen and scrollback in Neovim.
rex.bind('ctrl+shift+e', function()
    local output = assert(rex.block.call('com.superlogical.terminal', 'format', { trim = true, unwrap = true }))
    local path = os.tmpname()
    local file = assert(io.open(path, 'w'))
    file:write(output.content)
    file:close()
    rex.session.new_layer{
        bounds = { 0.1, 0.1, 0.8, 0.8 },
        focus = true,
        layout = rex.layout.block{
            flavor = 'com.superlogical.terminal.shell',
            options = { command = { 'sh', '-c', 'nvim + "$1"; rm -f "$1"', 'sh', path } },
        },
    }
    return true
end)

-- Check whether a path exists, including Unix sockets.
local function exists(path)
    return os.rename(path, path) ~= nil
end

-- The running agent forwards, by session. Every rex -S call opens a new SSH
-- connection, which the agent has to sign, so the forwards are tracked here
-- and stopped locally.
local agent_forwards = {}

-- Toggle forwarding the local SSH agent to the focused remote session.
rex.action{
    name = 'forward_agent',
    title = 'Toggle SSH Agent Forwarding',
    run = function(ctx)
        if not ctx.server then
            error('The focused session runs on this Mac, so there is no remote host to forward the agent to.', 0)
        end

        -- rex forward ssh-agent stops cleanly on an interrupt, as with ctrl+c.
        local running = agent_forwards[ctx.session_id]
        if running and running:running() then
            running:kill('SIGINT')
            agent_forwards[ctx.session_id] = nil
            return
        end

        -- Resolve the CLI from REX_APP because the server has a minimal PATH.
        local app = os.getenv('REX_APP')
        local cli = app and app .. '/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex'
        if not (cli and exists(cli)) then
            error('This action needs the server of Rex for Mac.', 0)
        end

        -- Prefer Secretive over the default SSH agent.
        local secretive = os.getenv('HOME') .. '/Library/Containers/com.maxgoedjen.Secretive.SecretAgent/Data/socket.ssh'
        local agent = exists(secretive) and secretive or os.getenv('SSH_AUTH_SOCK')
        if not (agent and exists(agent)) then
            error('No SSH agent is running: start Secretive, or set SSH_AUTH_SOCK.', 0)
        end

        local started, start_err = rex.exec.start(
            { cli, '-S', ctx.server, 'forward', 'ssh-agent', '--agent', agent, '-s', ctx.session_id },
            { detach = true }
        )
        if not started then
            error('rex forward could not start: ' .. tostring(start_err), 0)
        end
        agent_forwards[ctx.session_id] = started
    end,
}
rex.bind('ctrl+shift+f', 'forward_agent')
