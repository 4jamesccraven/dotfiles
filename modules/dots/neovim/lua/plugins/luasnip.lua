return {
    owner = 'L3MON4D3',
    repo = 'LuaSnip',
    config = function()
        local ls = require 'luasnip'

        ls.config.setup({
            enable_autosnippets = true,
        })

        require 'config.map' ({ 'i', 's' }, '<Tab>', function()
            if ls.expand_or_jumpable() then
                ls.expand_or_jump()
            else
                vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('<Tab>', true, false, true), 'n', false)
            end
        end)

        local snip = ls.snippet
        local t = ls.text_node
        local i = ls.insert_node
        local f = ls.function_node
        local pfx = require 'luasnip.extras.postfix'.postfix

        ---Returns text from an arbitrary command.
        ---@param cmd string the command to run
        ---@return string?
        local function shell_cmd(cmd)
            local handle = io.popen(cmd)
            if not handle then return end
            local result = handle:read("*a")
            handle:close()
            return result:gsub('%s+$', '')
        end

        local function comment_string()
            local cs = vim.bo.commentstring

            if cs == '' then
                local option = vim.filetype.get_option(vim.bo.filetype, 'commentstring')
                cs = type(option) == 'string' and option or ''
            end

            if cs == '' then
                cs = '# %s'
            end

            return cs
        end

        ---Create a function node that determines the comment string prefix or
        ---suffix for the current filetype.
        ---@param which "prefix" | "suffix" | "separator-prefix" | "suffix-padded" | "separator"
        local function cmt(which)
            return f(function(args)
                ---@type string
                local cs = comment_string()
                ---@type string, string
                local prefix, suffix = cs:match('^(.-)%%s(.-)$')
                prefix, suffix = prefix or '', suffix or ''

                if which == 'suffix' then
                    return suffix
                end

                if which == 'prefix' then
                    return prefix
                end

                local sep_prefix = prefix:match('%-%s+$')
                    and prefix:gsub('%s+$', '') or prefix
                local sep_suffix = suffix:match('^%s+%-')
                    and suffix:gsub('^%s+', '') or suffix

                if which == 'separator-prefix' then
                    return sep_prefix
                end

                local border = sep_prefix
                    .. string.rep('-', 60)
                    .. sep_suffix

                if which == 'separator' then
                    return border
                end

                if which == 'suffix-padded' then
                    if suffix == '' then return '' end

                    local lead = ' '
                    local content = (args[1] and args[1][1]) or ''
                    local line = sep_prefix .. lead .. content .. suffix

                    local padding = math.max(
                        0,
                        vim.fn.strdisplaywidth(border) - vim.fn.strdisplaywidth(line)
                    )

                    return string.rep(' ', padding) .. suffix
                end

                return which
            end, which == 'suffix-padded' and { 1 } or {})
        end

        ls.add_snippets('all', {
            -- Short Date
            snip('dt', {
                f(function() return shell_cmd('date +%D') end)
            }),
            -- Long Date
            snip('date', {
                f(function() return shell_cmd('date "+%d %B, %Y"') end)
            }),
            -- Shebang
            snip({
                trig = '^#!/',
                trigEngine = 'pattern',
                snippetType = 'autosnippet',
            }, {
                t('#!/usr/bin/env '),
                i(1, 'bash'),
                t({ '', '' }),
                i(0)
            }),
            snip({
                trig = '^!!sep',
                trigEngine = 'pattern',
                snippetType = 'autosnippet',
            }, {
                cmt('separator'),
                t({ '', '' }),
                cmt('separator-prefix'),
                t(' '),
                i(1),
                cmt('suffix-padded'),
                t({ '', '' }),
                cmt('separator'),
                i(0),
            })
        })

        ls.add_snippets('nix', {
            -- Module docstring
            snip({
                trig = '^!!mod',
                trigEngine = 'pattern',
                snippetType = 'autosnippet',
            }, {
                t({ '/*', '  ====[ ' }),
                i(1),
                t({ ' ]====', '  :: ' }),
                i(2, 'dotfile'),
                t({ '', '', '  ' }),
                i(3),
                t({ '', '*/', '' }),
                i(0),
            }),

            -- Function docstring
            snip({
                trig = '^!!fn',
                trigEngine = 'pattern',
                snippetType = 'autosnippet',
            }, {
                t({ '/*', '  ' }),
                i(1, 'func'),
                t(' :: '),
                i(2, 'int -> string'),
                t({ '', '', '  ' }),
                i(3),
                t({ '.', '*/', '' }),
                i(0),
            }),

            -- File-level Function Parameter
            snip({
                trig = '^f}',
                trigEngine = 'pattern',
                snippetType = 'autosnippet'
            }, {
                t('{ '),
                i(1),
                t({ '... }:', '', '' }),
                i(0),
            }),

            snip({
                trig = '!!pkgs',
                snippetType = 'autosnippet',
            }, {
                t({
                    'builtins.attrValues {',
                    '  inherit ('
                }),
                i(1, 'pkgs'),
                t({
                    ')',
                    '    '
                }),
                i(2),
                t({
                    '',
                    '    ;',
                    '};'
                }),
                i(0)
            }),

            -- List using `with pkgs;`
            snip({
                trig = 'w]',
                snippetType = 'autosnippet',
            }, {
                t('with '),
                i(1, 'pkgs'),
                t({ '; [', '  ' }),
                i(2),
                t({ '', ']' }),
                i(0),
            }),

            -- Multiline string
            snip({
                trig = "s'",
                snippetType = 'autosnippet',
            }, {
                t({ "''", '  ' }),
                i(0),
                t({ '', "''" })
            }),

            -- Multiline comment
            snip({
                trig = '/%*',
                trigEngine = 'pattern',
                snippetType = 'autosnippet'
            }, {
                t({ '/*' }),
                i(0),
                t({ '*/' }),
            }),
        })

        ls.add_snippets('python', {
            snip({
                trig = '^main',
                trigEngine = 'pattern',
                snippetType = 'autosnippet',
            }, {
                t({ 'def main() -> None:', '    ' }),
                i(0, '...'),
                t({ '', '', 'if __name__ == \'__main__\':', '    main()' }),
            }),
            snip({
                trig = 'def ',
                snippetType = 'autosnippet',
            }, {
                t('def '),
                i(1, 'fn'),
                t('('),
                i(2),
                t(') -> '),
                i(3, 'None'),
                t({ ':', '    ' }),
                i(0, '...')
            }),
        })

        ls.add_snippets('haskell', {
            pfx('.fn', {
                f(function(_, parent)
                    return parent.snippet.env.POSTFIX_MATCH .. ' :: '
                end),
                i(1, 'a -> b'),
                t({ '', '' }),
                f(function(_, parent)
                    return parent.snippet.env.POSTFIX_MATCH .. ' = '
                end),
                i(0, 'undefined'),
            })
        })
    end
}
