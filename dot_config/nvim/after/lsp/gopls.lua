-- The lspconfig default also attaches gopls to gotmpl. This list leaves gotmpl
-- out, so treesitter alone highlights Go templates.
return {
    filetypes = { 'go', 'gomod', 'gowork' },
}
