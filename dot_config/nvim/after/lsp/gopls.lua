-- Go templates get their highlighting from treesitter. Semantic tokens from
-- gopls would cover them in a single color.
return {
    filetypes = { 'go', 'gomod', 'gowork' },
}
