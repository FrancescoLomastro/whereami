local InputDialog = require("ui/widget/inputdialog")
local UIManager = require("ui/uimanager")
local koutil = require("util")

local Providers = require("whereami_providers")
local Settings = require("whereami_settings")

local M = {}

local TAGS = { free = "  [free]", paid = "  [paid]", unknown = "" }

--- Shows the first and last characters of a token.
local function maskKey(key)
    if #key <= 8 then
        return "****"
    end
    return key:sub(1, 4) .. "..." .. key:sub(-4)
end

--- Makes a provider active, reusing a saved token for its URL when there is one.
local function useProvider(preset)
    local key = ""
    for _, token in ipairs(Settings.getTokens()) do
        if token.base_url == preset.base_url then
            key = token.key
            break
        end
    end
    Settings.setActive({ provider = preset.name, base_url = preset.base_url, key = key, model = preset.default_model })
end

--- Makes a saved token active, with the default model of its provider when the provider changes.
local function useToken(token)
    local active = Settings.getActive()
    local model = active.model
    if active.base_url ~= token.base_url then
        local preset = Providers.findPresetByUrl(token.base_url)
        model = preset and preset.default_model or ""
    end
    Settings.setActive({ provider = token.provider, base_url = token.base_url, key = token.key, model = model })
end

--- Sets the model of the active provider.
local function setModel(id)
    local active = Settings.getActive()
    active.model = id
    Settings.setActive(active)
end

--- Opens a dialog to save a new token for the active provider.
local function showAddTokenDialog(touchmenu, refresh_models)
    local active = Settings.getActive()
    local dialog
    dialog = InputDialog:new{
        title = "API token for " .. active.provider,
        input = "",
        buttons = {{
            {
                text = "Cancel",
                callback = function() UIManager:close(dialog) end,
            },
            {
                text = "Save",
                is_enter_default = true,
                callback = function()
                    local key = koutil.trim(dialog:getInputText())
                    UIManager:close(dialog)
                    if key == "" then
                        return
                    end
                    Settings.addToken(active.provider, active.base_url, key)
                    Settings.setActive({ provider = active.provider, base_url = active.base_url, key = key, model = active.model })
                    if touchmenu then
                        touchmenu:updateItems()
                    end
                    refresh_models(touchmenu, true)
                end,
            },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

--- Returns the three menu entries: Provider, Token and Model. refresh_models loads the model list.
function M.entries(refresh_models)
    local provider_entry = {
        text_func = function()
            return "Provider: " .. Settings.getActive().provider
        end,
        sub_item_table_func = function()
            local items = {}
            for _, preset in ipairs(Providers.PRESETS) do
                table.insert(items, {
                    text = preset.name,
                    checked_func = function()
                        return Settings.getActive().base_url == preset.base_url
                    end,
                    keep_menu_open = true,
                    callback = function(touchmenu)
                        useProvider(preset)
                        if touchmenu then
                            touchmenu:updateItems()
                        end
                        refresh_models(touchmenu, true)
                    end,
                })
            end
            return items
        end,
    }

    local token_entry = {
        text_func = function()
            local key = Settings.getActive().key
            if key == "" then
                return "Token: not set"
            end
            return "Token: " .. maskKey(key)
        end,
        sub_item_table_func = function()
            local items = {}
            for _, token in ipairs(Settings.getTokens()) do
                table.insert(items, {
                    text = token.provider .. " " .. maskKey(token.key) .. " (" .. (token.added or "") .. ")",
                    checked_func = function()
                        return Settings.getActive().key == token.key
                    end,
                    keep_menu_open = true,
                    callback = function(touchmenu)
                        useToken(token)
                        if touchmenu then
                            touchmenu:updateItems()
                        end
                        refresh_models(touchmenu, true)
                    end,
                })
            end
            table.insert(items, {
                text = "Test active token",
                keep_menu_open = true,
                callback = function(touchmenu)
                    refresh_models(touchmenu)
                end,
            })
            table.insert(items, {
                text = "Add token",
                keep_menu_open = true,
                callback = function(touchmenu)
                    showAddTokenDialog(touchmenu, refresh_models)
                end,
            })
            return items
        end,
    }

    local model_entry = {
        text_func = function()
            local model = Settings.getActive().model
            if model == "" then
                return "Model: not set"
            end
            return "Model: " .. model
        end,
        sub_item_table_func = function()
            local active = Settings.getActive()
            local items = {
                {
                    text = "Refresh list",
                    keep_menu_open = true,
                    callback = function(touchmenu)
                        refresh_models(touchmenu)
                    end,
                },
            }
            local models = Providers.sortByPrice(Providers.chatModels(Settings.getModelsCache(active.base_url)))
            for _, entry in ipairs(models) do
                local id = entry.id
                table.insert(items, {
                    text = id .. (TAGS[entry.price] or ""),
                    checked_func = function()
                        return Settings.getActive().model == id
                    end,
                    keep_menu_open = true,
                    callback = function(touchmenu)
                        setModel(id)
                        if touchmenu then
                            touchmenu:updateItems()
                        end
                    end,
                })
            end
            return items
        end,
    }

    return { provider_entry, token_entry, model_entry }
end

return M
