-- YAP -- Yet Another Plugin-manager
-- Simple `vim.pack`-based plugin manager for NVIM >= 0.12
--
-- Copyright (C) 2026  James C Craven
--
-- This program is free software: you can redistribute it and/or modify
-- it under the terms of the GNU General Public License as published by
-- the Free Software Foundation, either version 3 of the License, or
-- (at your option) any later version.
--
-- This program is distributed in the hope that it will be useful,
-- but WITHOUT ANY WARRANTY; without even the implied warranty of
-- MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
-- GNU General Public License for more details.
--
-- You should have received a copy of the GNU General Public License
-- along with this program.  If not, see <http://www.gnu.org/licenses/>.

---@brief
--- ## INSTALLATION
--- Place this file in your config at `$XDG_CONFIG_HOME/$NVIM_APPNAME/lua/yap.lua`,
--- and call `require 'yap'.setup()` in your `init.lua`. To install a plugin, create
--- a file under `lua/plugins` that returns a yap.Plug table (see: TERMINOLOGY).
---
--- ## QUICK START
--- First run this series of commands:
--- ```bash
--- $ cd ~/.config/nvim/lua/
--- $ curl -O https://raw.githubusercontent.com/4jamesccraven/dotfiles/refs/heads/main/modules/dots/neovim/lua/yap.lua
--- $ echo "require 'yap'.setup()" >> ../init.lua
--- $ mkdir plugins
--- ```
--- Then, add lua files under plugins. For example, to install barbar with config,
--- place this in `lua/plugins/barbar.lua`:
--- ```lua
--- return {
---     owner = 'romgrk',
---     repo = 'barbar.nvim',
---     immediate = true,
---     deps = {
---         { owner = 'nvim-tree', repo = 'nvim-web-devicons' },
---     },
---     config = function()
---         vim.keymap.set('n', '<S-tab>', ':buffernext<cr>', { noremap = true, silent = true })
---         vim.keymap.set('n', '<S-w>', ':BufferClose<CR>', { noremap = true, silent = true })
---     end
--- }
--- ```
---
--- ## UPDATING PLUGINS
--- yap exposes two user commands:
--- - `:YapUpdate`: updates currently installed plugins using `vim.pack`
--- - `:YapSync`: also updates plugins, but doesn't change the lockfile. Useful
---     for multi-system configs.
---
--- ## TERMINOLOGY
--- - spec: The ID that describes where a plugin comes from. This is usually something like "johndoe/my-thing.nvim"
--- - plug: The YAP plugin configuration. see PLUGIN SPECIFICATION
local M = {}

-- PLUGIN SPECIFICATION
---@class yap.Plug
---@field owner string        The owner of the git repo.
---@field repo string         The name of the git repo.
---@field site? string        The site that contains the git repo; must end with '/'.
---                               (default: https://github.com/)
---@field deps? yap.Plug[]    A list of plugins that are dependencies of this one.
---                               Deps can only contain {owner, repo, site?}.
---@field config? fun(): nil  Function that configures the plugin.
---@field immediate? boolean  Start the plugin immediately (default false).
---@field disabled? boolean   Do not install or configure the plugin. (default false).

---------------------------------------------------------------
-- USER COMMANDS
---------------------------------------------------------------
local function init_user_commands()
    -- Setup user commands for convenience.
    -- Fetch new packages.
    vim.api.nvim_create_user_command('YapUpdate', function(opts)
        local packages = vim.split(opts.args, '%s+')

        if #packages == 1 and packages[1] == "" then
            vim.pack.update(nil)
        else
            vim.pack.update(packages)
        end
    end, {
        nargs = '*',
        complete = function(arg_lead, _, _)
            ---@param p_candidate string
            ---@return boolean
            local function is_candidate(p_candidate)
                return p_candidate:sub(1, #arg_lead) == arg_lead
            end

            return vim.iter(vim.pack.get())
                :map(function(p) return p.spec.name end)
                :filter(is_candidate)
                :totable()
        end,
    })

    -- Sync to the lockfile.
    vim.api.nvim_create_user_command('YapSync', function()
        vim.pack.update(nil, { target = 'lockfile', force = true, })
    end, {})
end

---------------------------------------------------------------
-- LIB
---------------------------------------------------------------

---Show the plugin's ID/spec. If `show_site` is true, display the site as well.
---@param plug yap.Plug
---@param show_site boolean?
---@return string
local function plugin_spec(plug, show_site)
    local site = plug.site or 'https://github.com/'
    local id = plug.owner .. '/' .. plug.repo

    if show_site then return site .. id end
    return id
end

---Validates a plugin.
---@param plug yap.Plug A plugin configuration.
local function validate_plugin(plug)
    -- Ensure the plugin is a table.
    vim.validate('plug', plug, 'table')

    -- Plugin Identification
    vim.validate('owner', plug.owner, 'string')
    vim.validate('repo', plug.repo, 'string')
    vim.validate('site', plug.site, 'string', true)
    if plug.site ~= nil then
        vim.validate('site', plug.site, function(value)
            return value:sub(-1) == '/',
                plugin_spec(plug, false)
                .. ': site name must end in "/"'
        end)
    end

    -- Config and toggles.
    vim.validate('config', plug.config, 'function', true)
    vim.validate('immediate', plug.immediate, 'boolean', true)
    vim.validate('disabled', plug.disabled, 'boolean', true)

    -- Dependencies can only have a subset of yap attributes (e.g., they can't have config).
    vim.validate('deps', plug.deps, 'table', true)
    if not plug.deps then return end
    for _, dep in ipairs(plug.deps) do
        vim.validate('dependency', dep, function(value)
            local permitted_attrs = {
                owner = true,
                repo  = true,
                site  = true,
            }

            for key in pairs(value) do
                if not permitted_attrs[key] then
                    return false,
                        plugin_spec(plug, false)
                        .. 'key "' .. key .. '" not permitted in plugin dependencies.'
                end
            end

            return true
        end, true)
    end
end

---Collects plugin configurations from a provided directory.
---@param dir string The directory with the config files.
---@return yap.Plug[], boolean
local function collect_plugs(dir)
    local dir_stat = vim.uv.fs_stat(dir)
    if not dir_stat then
        return {}, true
    end

    local scan = vim.uv.fs_scandir(dir)
    if not scan then
        return {}, false
    end

    local plugs = {}
    local success = true

    while true do
        local name, _ = vim.uv.fs_scandir_next(scan)
        if not name then break end

        if name:match("%.lua$") then
            local stat = vim.uv.fs_stat(dir .. '/' .. name)

            if stat and stat.type == 'file' then
                local module = 'plugins.' .. name:gsub("%.lua$", '')
                local ok, yap_plugin = pcall(require, module)
                if not ok then
                    vim.notify(
                        'failed to load plugin config: '
                        .. module
                        .. '\n'
                        .. yap_plugin,
                        vim.log.levels.ERROR
                    )
                    success = false
                end
                if ok and yap_plugin ~= nil then
                    table.insert(plugs, yap_plugin)
                end
            end
        end
    end

    return plugs, success
end

---Accumulates unique plugin specs into a set, recursively adding dependencies.
---@param plug yap.Plug            A plugin configuration
---@param acc table<string, true>  The set of specs to install
---@return nil
local function accumulate_specs(plug, acc)
    validate_plugin(plug)
    -- Skip disabled plugins
    if plug.disabled then return end

    -- Add this plugin spec to the accumulator
    acc[plugin_spec(plug, true)] = true
    if plug.deps then -- recurse.
        for _, dep in ipairs(plug.deps) do
            accumulate_specs(dep, acc)
        end
    end
end

---Collect all unique specs from a list of yap plugins. The resultant list is sorted.
---@param plugs yap.Plug[]
---@return string[]
local function get_specs(plugs)
    -- Collect unique plugin specs for `vim.pack.add`.
    ---@type table<string, boolean>
    local acc = {}
    vim.iter(plugs):each(function(plug)
        accumulate_specs(plug, acc)
    end)

    -- Convert the accumulator to a list of specs and sort
    local specs = vim.iter(acc)
        :map(function(k, _) return k end)
        :totable()
    table.sort(specs)

    return specs
end

---Runs configurations if something about them is true.
---@param plugs yap.Plug[] A list of configurations to filter and potentially run.
---@param predicate fun(p: yap.Plug): boolean A function that determins if a plugin's config should run.
local function configure_if(plugs, predicate)
    for _, plug in ipairs(plugs) do
        -- Only enabled plugins that match the predicate and
        -- possess a configuration function should be configured
        local should_run =
            not plug.disabled
            and plug.config ~= nil
            and predicate(plug)

        if should_run then
            local ok, config_result = pcall(plug.config)
            if not ok then
                vim.notify(
                    'failed to load plugin: '
                    .. plugin_spec(plug, false)
                    .. '\n'
                    .. config_result,
                    vim.log.levels.ERROR
                )
            end
        end
    end
end

function M.setup()
    -- Setup the user commands.
    init_user_commands()

    -- Collect user configuration.
    local plugs, success = collect_plugs(vim.fn.stdpath('config') .. '/lua/plugins')
    if plugs ~= nil then
        -- Sort the list of plugins so that loading is deterministic
        table.sort(plugs, function(a, b)
            return (a.owner .. '/' .. a.repo) < (b.owner .. '/' .. b.repo)
        end)

        -- Ensure that all plugins are installed
        local specs = get_specs(plugs)
        vim.pack.add(specs)

        -- Configure plugins marked for immediate execution.
        configure_if(plugs, function(p) return p.immediate end)

        -- Wait until neovim has started to load the rest.
        vim.api.nvim_create_autocmd("VimEnter", {
            callback = function()
                configure_if(plugs, function(p) return not p.immediate end)
            end
        })
    end

    -- Remove unused plugins.
    if success then -- Skip if not all plugins were successfully loaded.
        local unused = vim.iter(vim.pack.get())
            :filter(function(x) return not x.active end)
            :map(function(x) return x.spec.name end)
            :totable()

        if not vim.tbl_isempty(unused) then
            vim.pack.del(unused)
        end
    end
end

return M
