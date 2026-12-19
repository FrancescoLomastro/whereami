local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local MultiInputDialog = require("ui/widget/multiinputdialog")
local NetworkMgr = require("ui/network/manager")
local Trapper = require("ui/trapper")
local UIManager = require("ui/uimanager")
local json = require("rapidjson")
local koutil = require("util")

local ImageClient = require("image_client")
local Providers = require("whereami_providers")
local Illustrate = require("whereami_illustrate")
local Settings = require("whereami_settings")

local M = {}

local TAGS = { free = "  [light]", paid = "  [heavy]", unknown = "" }

--- Shows the first and last characters of a token.
local function maskKey(key)
    if #key <= 8 then
        return "****"
    end
    return key:sub(1, 4) .. "..." .. key:sub(-4)
end

--- Opens a dialog with one text field. on_save receives the trimmed text.
local function showTextDialog(title, input, hint, on_save)
    local dialog
    dialog = InputDialog:new{
        title = title,
        input = input,
        input_hint = hint,
        buttons = {{
            {
                text = "Cancel",
                callback = function() UIManager:close(dialog) end,
            },
            {
                text = "Save",
                is_enter_default = true,
                callback = function()
                    local text = koutil.trim(dialog:getInputText())
                    UIManager:close(dialog)
                    if text ~= "" then
                        on_save(text)
                    end
                end,
            },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

--- Opens a dialog with two fields, Account ID and API token. on_save receives the joined key.
local function showTokenDialog(on_save)
    local dialog
    dialog = MultiInputDialog:new{
        title = "Token for " .. ImageClient.PROVIDER,
        fields = {
            { description = "Account ID", text = "", hint = "Account ID" },
            { description = "API token", text = "", hint = "API token" },
        },
        buttons = {{
            {
                text = "Cancel",
                id = "close",
                callback = function() UIManager:close(dialog) end,
            },
            {
                text = "Save",
                callback = function()
                    local fields = dialog:getFields()
                    local key = ImageClient.joinKey(fields[1] or "", fields[2] or "")
                    if not key then
                        UIManager:show(InfoMessage:new{
                            text = "Account ID and API token are both required, without spaces. The Account ID cannot contain a colon.",
                        })
                        return
                    end
                    UIManager:close(dialog)
                    on_save(key)
                end,
            },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

--- Loads the image models of the account in a background process and saves them in the cache.
--- A successful answer also proves the token works. When silent, nothing is shown on success or when there is no token.
local function refreshImageModels(touchmenu, silent)
    local active = Settings.getActiveImage()
    if active.key == "" then
        if not silent then
            UIManager:show(InfoMessage:new{ text = "No image token set." })
        end
        return
    end
    NetworkMgr:runWhenOnline(function()
        Trapper:wrap(function()
            local completed, ids_json, err = Trapper:dismissableRunInSubprocess(function()
                return ImageClient.listModels(active)
            end, "Loading image models... (tap to cancel)")
            if not completed then
                return
            end
            if not ids_json then
                UIManager:show(InfoMessage:new{ text = "The token does not work or the models could not be loaded:\n" .. tostring(err) })
                return
            end
            local entries = Providers.imageModels(json.decode(ids_json))
            Settings.setImageModelsCache(entries)
            if not silent then
                UIManager:show(InfoMessage:new{
                    text = "Token works for " .. active.provider .. ".\nImage models found: " .. tostring(#entries),
                })
            end
            if touchmenu then
                touchmenu:updateItems()
            end
        end)
    end)
end

--- Returns the menu entries for the illustrations: the archive of the book, token, model and style.
function M.entries(ui)
    local archive_entry = {
        text = "Illustrations of this book",
        sub_item_table_func = function()
            return Illustrate.menuItems(ui)
        end,
    }

    local token_entry = {
        text_func = function()
            local key = Settings.getActiveImage().key
            if key == "" then
                return "Image token: not set"
            end
            return "Image token: " .. maskKey(key)
        end,
        sub_item_table_func = function()
            local items = {}
            for _, token in ipairs(Settings.getImageTokens()) do
                table.insert(items, {
                    text = token.provider .. " " .. maskKey(token.key) .. " (" .. (token.added or "") .. ")",
                    checked_func = function()
                        return Settings.getActiveImage().key == token.key
                    end,
                    keep_menu_open = true,
                    callback = function(touchmenu)
                        local active = Settings.getActiveImage()
                        active.key = token.key
                        Settings.setActiveImage(active)
                        if touchmenu then
                            touchmenu:updateItems()
                        end
                        refreshImageModels(touchmenu, true)
                    end,
                })
            end
            table.insert(items, {
                text = "Test active token",
                keep_menu_open = true,
                callback = function(touchmenu)
                    refreshImageModels(touchmenu)
                end,
            })
            table.insert(items, {
                text = "Add token",
                keep_menu_open = true,
                callback = function(touchmenu)
                    showTokenDialog(function(key)
                        Settings.addImageToken(key)
                        local active = Settings.getActiveImage()
                        active.key = key
                        Settings.setActiveImage(active)
                        if touchmenu then
                            touchmenu:updateItems()
                        end
                        refreshImageModels(touchmenu, true)
                    end)
                end,
            })
            return items
        end,
    }

    local model_entry = {
        text_func = function()
            return "Image model: " .. Settings.getActiveImage().model
        end,
        sub_item_table_func = function()
            local items = {
                {
                    text = "Refresh list",
                    keep_menu_open = true,
                    callback = function(touchmenu)
                        refreshImageModels(touchmenu)
                    end,
                },
                {
                    text = "Other model (type the id)",
                    keep_menu_open = true,
                    callback = function(touchmenu)
                        showTextDialog("Image model", Settings.getActiveImage().model, Settings.DEFAULT_IMAGE_MODEL, function(model)
                            local active = Settings.getActiveImage()
                            active.model = model
                            Settings.setActiveImage(active)
                            if touchmenu then
                                touchmenu:updateItems()
                            end
                        end)
                    end,
                },
            }
            for _, entry in ipairs(Settings.getImageModelsCache()) do
                local id = entry.id
                table.insert(items, {
                    text = id .. (TAGS[entry.price] or ""),
                    checked_func = function()
                        return Settings.getActiveImage().model == id
                    end,
                    keep_menu_open = true,
                    callback = function(touchmenu)
                        local active = Settings.getActiveImage()
                        active.model = id
                        Settings.setActiveImage(active)
                        if touchmenu then
                            touchmenu:updateItems()
                        end
                    end,
                })
            end
            return items
        end,
    }

    local style_entry = {
        text = "Illustration style",
        keep_menu_open = true,
        callback = function()
            showTextDialog("Illustration style", Settings.getImageStyle(), Settings.DEFAULT_IMAGE_STYLE, Settings.setImageStyle)
        end,
    }

    return { archive_entry, token_entry, model_entry, style_entry }
end

return M
