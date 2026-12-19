local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local Event = require("ui/event")
local ImageViewer = require("ui/widget/imageviewer")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local NetworkMgr = require("ui/network/manager")
local TextViewer = require("ui/widget/textviewer")
local Trapper = require("ui/trapper")
local UIManager = require("ui/uimanager")
local koutil = require("util")

local AiClient = require("ai_client")
local Book = require("whereami_book")
local Gallery = require("whereami_gallery")
local Grid = require("whereami_grid")
local ImageClient = require("image_client")
local Prompt = require("whereami_prompt")
local Settings = require("whereami_settings")

local M = {}

local MAX_SOURCE_CHARS = 6000

local review, openItem

local current_grid = nil

--- Refreshes the grid of illustrations when it is open, after the list or an image changed.
local function changed()
    if current_grid then
        current_grid:reload()
    end
end

--- Shows a message in a window.
local function showError(text)
    UIManager:show(TextViewer:new{
        title = "Illustrations",
        text = text,
    })
end

--- Deletes the leftover image of an earlier attempt that was neither saved nor discarded.
local function clearPending(ui)
    local base = Gallery.dir(ui) .. "/pending"
    os.remove(base .. ".png")
    os.remove(base .. ".jpg")
end

--- Opens a dialog asking for a name, then calls on_name with the trimmed text. An empty name is refused.
local function askName(title, default, on_name)
    local dialog
    dialog = InputDialog:new{
        title = title,
        input = default,
        buttons = {{
            {
                text = "Cancel",
                callback = function() UIManager:close(dialog) end,
            },
            {
                text = "Save",
                is_enter_default = true,
                callback = function()
                    local name = koutil.trim(dialog:getInputText())
                    if name == "" then
                        return
                    end
                    UIManager:close(dialog)
                    on_name(name)
                end,
            },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

--- Shows a window with the given rows of buttons. Each button closes the window before its action runs.
local function showActions(title, rows)
    local dialog
    local buttons = {}
    for _, row in ipairs(rows) do
        local out = {}
        for _, button in ipairs(row) do
            table.insert(out, {
                text = button.text,
                callback = function()
                    UIManager:close(dialog)
                    button.action()
                end,
            })
        end
        table.insert(buttons, out)
    end
    dialog = ButtonDialog:new{ title = title, buttons = buttons }
    UIManager:show(dialog)
end

--- Shows an image full screen. When the viewer is closed, on_close runs.
local function showImage(file, on_close)
    local viewer = ImageViewer:new{ file = file, fullscreen = true, with_title_bar = false, buttons_visible = true }
    local original = viewer.onCloseWidget
    viewer.onCloseWidget = function(self)
        original(self)
        UIManager:nextTick(on_close)
    end
    UIManager:show(viewer)
end

--- Asks the text AI for an image prompt from the passage, then the image AI for the picture, in a background process.
--- Calls on_done with { prompt, file } or with nil and an error message.
local function generate(ui, source, on_done)
    local text_cfg = Settings.getActive()
    local image_cfg = Settings.getActiveImage()
    if text_cfg.key == "" or text_cfg.model == "" then
        showError("The text AI is not configured.\nMenu: Where am I? > Provider, Token, Model.")
        return
    end
    if image_cfg.key == "" then
        showError("No image token set.\nMenu: Illustrations > Image token > Add token.")
        return
    end
    if #source > MAX_SOURCE_CHARS then
        showError(string.format("The selection is too long: %d characters, the maximum is %d.", #source, MAX_SOURCE_CHARS))
        return
    end
    clearPending(ui)
    local base = Gallery.dir(ui) .. "/pending"
    local message = Prompt.buildVisual(Book.formatMetadata(Book.getMetadata(ui)), source)
    local style = Settings.getImageStyle()
    NetworkMgr:runWhenOnline(function()
        Trapper:wrap(function()
            local completed, first, second = Trapper:dismissableRunInSubprocess(function()
                local prompt, err = AiClient.ask({ { role = "user", content = message } }, text_cfg)
                if not prompt then return nil, err end
                prompt = koutil.trim(prompt)
                local extension, image_err = ImageClient.generate(prompt .. "\n\nStyle: " .. style, image_cfg, base)
                if not extension then return nil, image_err end
                return prompt, extension
            end, "Creating the illustration... (tap to cancel)")
            if not completed then
                return
            end
            if not first then
                on_done(nil, second)
                return
            end
            on_done({ prompt = first, file = base .. "." .. second })
        end)
    end)
end

--- Generates again from the same passage, then reviews the result with the given actions.
local function retry(ui, source, make_actions)
    generate(ui, source, function(result, err)
        if not result then
            showError("Error: " .. tostring(err))
            return
        end
        review(ui, result, make_actions)
    end)
end

--- Shows the new image, then the choices that apply to it. make_actions(result) returns the rows of buttons.
function review(ui, result, make_actions)
    local function choices()
        local rows = make_actions(result)
        table.insert(rows, { { text = "View again", action = function() review(ui, result, make_actions) end } })
        showActions("Illustration ready", rows)
    end
    showImage(result.file, choices)
end

--- Returns the actions for a new illustration: save, retry, discard.
local function newActions(ui, source, position)
    local function make_actions(result)
        return {
            {
                {
                    text = "Save",
                    action = function()
                        askName("Name of the illustration", Gallery.uniqueName(ui, Gallery.defaultName(source)), function(name)
                            Gallery.add(ui, { name = name, prompt = result.prompt, source = source, position = position }, result.file)
                            changed()
                            UIManager:show(InfoMessage:new{ text = "Saved: " .. name, timeout = 2 })
                        end)
                    end,
                },
                {
                    text = "Retry",
                    action = function()
                        os.remove(result.file)
                        retry(ui, source, make_actions)
                    end,
                },
            },
            {
                {
                    text = "Discard",
                    action = function() os.remove(result.file) end,
                },
            },
        }
    end
    return make_actions
end

--- Returns the actions for a new image of a saved illustration: replace it, keep both, retry, discard.
local function retryActions(ui, item)
    local function make_actions(result)
        return {
            {
                {
                    text = "Replace the old one",
                    action = function()
                        Gallery.replaceImage(ui, item.id, result.file, result.prompt)
                        changed()
                        UIManager:show(InfoMessage:new{ text = "Replaced: " .. item.name, timeout = 2 })
                    end,
                },
                {
                    text = "Keep both",
                    action = function()
                        askName("Name of the new illustration", Gallery.uniqueName(ui, item.name), function(name)
                            Gallery.add(ui, { name = name, prompt = result.prompt, source = item.source, position = item.position }, result.file)
                            changed()
                            UIManager:show(InfoMessage:new{ text = "Saved: " .. name, timeout = 2 })
                        end)
                    end,
                },
            },
            {
                {
                    text = "Retry",
                    action = function()
                        os.remove(result.file)
                        retry(ui, item.source, make_actions)
                    end,
                },
                {
                    text = "Discard",
                    action = function() os.remove(result.file) end,
                },
            },
        }
    end
    return make_actions
end

--- Jumps to the passage an illustration was made from.
local function gotoPassage(ui, item)
    if type(item.position) ~= "string" then
        UIManager:show(InfoMessage:new{ text = "The position of this passage was not saved." })
        return
    end
    if current_grid then
        current_grid:onClose()
    end
    if ui.link then
        ui.link:addCurrentLocationToStack()
    end
    ui:handleEvent(Event:new("GotoXPointer", item.position))
end

--- Shows a saved illustration, then the actions on it: rename, retry, go to the passage, delete.
function openItem(ui, item)
    item = Gallery.get(ui, item.id) or item
    local function actions()
        showActions(item.name, {
            {
                { text = "View again", action = function() openItem(ui, item) end },
                {
                    text = "Rename",
                    action = function()
                        askName("Rename the illustration", item.name, function(name)
                            Gallery.rename(ui, item.id, name)
                            changed()
                        end)
                    end,
                },
            },
            {
                { text = "Retry", action = function() retry(ui, item.source, retryActions(ui, item)) end },
                { text = "Go to the passage", action = function() gotoPassage(ui, item) end },
            },
            {
                {
                    text = "Delete",
                    action = function()
                        UIManager:show(ConfirmBox:new{
                            text = "Delete \"" .. item.name .. "\"?",
                            ok_text = "Delete",
                            ok_callback = function()
                                Gallery.remove(ui, item.id)
                                changed()
                            end,
                        })
                    end,
                },
            },
        })
    end
    showImage(Gallery.path(ui, item), actions)
end

--- Starts an illustration from the selected passage. position is the start of the selection in the book.
function M.start(ui, source, position)
    source = koutil.trim(source or "")
    if source == "" then
        showError("Nothing is selected.")
        return
    end
    if ui.document.info.has_pages then
        showError("PDF is not supported yet.")
        return
    end
    if type(position) ~= "string" then
        position = nil
    end
    retry(ui, source, newActions(ui, source, position))
end

--- Opens the grid with the illustrations of the open book.
function M.showGrid(ui)
    if #Gallery.list(ui) == 0 then
        UIManager:show(InfoMessage:new{ text = "No illustrations in this book yet." })
        return
    end
    current_grid = Grid.show{
        title = "Illustrations",
        get_items = function() return Gallery.list(ui) end,
        get_path = function(item) return Gallery.path(ui, item) end,
        on_select = function(item) openItem(ui, item) end,
        on_close = function() current_grid = nil end,
    }
end

return M
