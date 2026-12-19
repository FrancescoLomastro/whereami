local Dispatcher = require("dispatcher")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local NetworkMgr = require("ui/network/manager")
local SpinWidget = require("ui/widget/spinwidget")
local TextViewer = require("ui/widget/textviewer")
local Trapper = require("ui/trapper")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local json = require("rapidjson")
local logger = require("logger")

local AiClient = require("ai_client")
local Book = require("whereami_book")
local ImageMenu = require("image_menu")
local Illustrate = require("whereami_illustrate")
local Prompt = require("whereami_prompt")
local ProviderMenu = require("provider_menu")
local Settings = require("whereami_settings")

local WhereAmI = WidgetContainer:extend{
    name = "whereami",
    is_doc_only = true,
}

local chat = { messages = {}, viewer = nil, cfg = nil }

local showChat, showFollowUpDialog, sendMessages

--- Returns a shallow copy of a list of messages.
local function copyMessages(list)
    local out = {}
    for i, message in ipairs(list) do
        out[i] = message
    end
    return out
end

--- Sends the messages to the AI in a background process and calls on_done with the answer or the error.
local function requestAnswer(messages, cfg, on_done)
    NetworkMgr:runWhenOnline(function()
        Trapper:wrap(function()
            local completed, answer, err = Trapper:dismissableRunInSubprocess(function()
                return AiClient.ask(messages, cfg)
            end, "Asking the AI... (tap to cancel)")
            if completed then
                on_done(answer, err)
            end
        end)
    end)
end

--- Builds the chat text: one block per message, labelled You or AI. The first message (prompt and book text) is hidden.
local function renderChat(note)
    local blocks = {}
    for i, message in ipairs(chat.messages) do
        if i > 1 then
            local label = message.role == "user" and "You" or "AI"
            table.insert(blocks, label .. ":\n" .. message.content)
        end
    end
    if note then
        table.insert(blocks, note)
    end
    return table.concat(blocks, "\n\n")
end

--- Shows the chat in one window, replacing the previous one.
function showChat(note)
    if chat.viewer then
        UIManager:close(chat.viewer)
    end
    chat.viewer = TextViewer:new{
        title = "Where am I?",
        text = renderChat(note),
        buttons_table = {{
            { text = "Ask a follow-up", callback = function() showFollowUpDialog() end },
        }},
    }
    UIManager:show(chat.viewer)
end

--- Shows a plain message in a window, without a chat.
local function showError(text)
    UIManager:show(TextViewer:new{
        title = "Where am I?",
        text = text,
    })
end

--- Opens a dialog to type a follow-up question.
function showFollowUpDialog()
    local dialog
    dialog = InputDialog:new{
        title = "Follow-up question",
        input = "",
        allow_newline = true,
        buttons = {{
            {
                text = "Cancel",
                callback = function() UIManager:close(dialog) end,
            },
            {
                text = "Send",
                is_enter_default = true,
                callback = function()
                    local question = dialog:getInputText()
                    UIManager:close(dialog)
                    if question:match("^%s*$") then return end
                    local messages = copyMessages(chat.messages)
                    table.insert(messages, { role = "user", content = question })
                    sendMessages(messages)
                end,
            },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

--- Sends the messages with the provider of the conversation, then updates the chat. The conversation is kept only if the answer arrives.
function sendMessages(messages)
    if chat.viewer then
        UIManager:close(chat.viewer)
        chat.viewer = nil
    end
    requestAnswer(messages, chat.cfg, function(answer, err)
        if not answer then
            showChat("Error: " .. tostring(err))
            return
        end
        table.insert(messages, { role = "assistant", content = answer })
        chat.messages = messages
        showChat()
    end)
end

--- Starts a new conversation with the quick prompt and the book context.
local function askInBackground(ui)
    local active = Settings.getActive()
    if active.key == "" then
        showError("No token set for " .. active.provider .. ".\nMenu: Where am I? > Token > Add token.")
        return
    end
    if active.model == "" then
        showError("No model set.\nMenu: Where am I? > Model > Refresh list.")
        return
    end
    local context, first_page, current_page = Book.getContext(ui, Settings.getPagesBefore())
    if not context then
        showError("Could not read the book text: " .. tostring(first_page))
        return
    end
    local message = Prompt.build(Settings.getQuickPrompt(), {
        metadata = Book.formatMetadata(Book.getMetadata(ui)),
        language = Settings.getAnswerLanguage(),
        context = context,
    })
    logger.info("whereami pages sent:", first_page, "to", current_page, "(current page)")
    logger.info("whereami message:\n" .. message)
    chat.messages = {}
    chat.cfg = { base_url = active.base_url, key = active.key, model = active.model }
    sendMessages({ { role = "user", content = message } })
end

--- Loads the model list of the active provider and saves it in the cache.
--- When silent, nothing is shown on success or when there is no token.
local function refreshModels(touchmenu, silent)
    local active = Settings.getActive()
    if active.key == "" then
        if not silent then
            showError("No token set for " .. active.provider .. ".")
        end
        return
    end
    NetworkMgr:runWhenOnline(function()
        Trapper:wrap(function()
            local completed, ids_json, err = Trapper:dismissableRunInSubprocess(function()
                return AiClient.listModels(active.base_url, active.key)
            end, "Loading models... (tap to cancel)")
            if not completed then
                return
            end
            if not ids_json then
                showError("Could not load models: " .. tostring(err))
                return
            end
            local entries = json.decode(ids_json)
            Settings.setModelsCache(active.base_url, entries)
            if not silent then
                UIManager:show(InfoMessage:new{
                    text = "Token works for " .. active.provider .. ".\nModels found: " .. tostring(#entries),
                })
            end
            if touchmenu then
                touchmenu:updateItems()
            end
        end)
    end)
end

--- Opens a dialog to edit the quick prompt.
local function showQuickPromptDialog()
    local dialog
    dialog = InputDialog:new{
        title = "Quick prompt",
        description = "Placeholders: {metadata} {language} {context}",
        input = Settings.getQuickPrompt(),
        allow_newline = true,
        fullscreen = true,
        buttons = {{
            {
                text = "Cancel",
                callback = function() UIManager:close(dialog) end,
            },
            {
                text = "Reset",
                callback = function()
                    Settings.resetQuickPrompt()
                    UIManager:close(dialog)
                end,
            },
            {
                text = "Save",
                is_enter_default = true,
                callback = function()
                    Settings.setQuickPrompt(dialog:getInputText())
                    UIManager:close(dialog)
                end,
            },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

--- Opens a dialog to set the language the AI answers in.
local function showLanguageDialog()
    local dialog
    dialog = InputDialog:new{
        title = "Answer language",
        input = Settings.getAnswerLanguage(),
        buttons = {{
            {
                text = "Cancel",
                callback = function() UIManager:close(dialog) end,
            },
            {
                text = "Save",
                is_enter_default = true,
                callback = function()
                    Settings.setAnswerLanguage(dialog:getInputText())
                    UIManager:close(dialog)
                end,
            },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

--- Opens the +/- dialog that sets how many pages before the current one are sent.
local function showPagesDialog(touchmenu_instance)
    UIManager:show(SpinWidget:new{
        title_text = "Pages before the current one",
        value = Settings.getPagesBefore(),
        value_min = 0,
        value_max = 10,
        value_step = 1,
        default_value = Settings.DEFAULT_PAGES_BEFORE,
        callback = function(spin)
            Settings.setPagesBefore(spin.value)
            if touchmenu_instance then
                touchmenu_instance:updateItems()
            end
        end,
    })
end

--- Registers the plugin actions so they can be bound to gestures, the Quick Menu and profiles.
function WhereAmI:onDispatcherRegisterActions()
    Dispatcher:registerAction("whereami_gallery", {
        category = "none",
        event = "WhereAmIGallery",
        title = "Where am I: illustrations of this book",
        reader = true,
    })
    Dispatcher:registerAction("whereami_ask", {
        category = "none",
        event = "WhereAmIAsk",
        title = "Where am I: ask about this page",
        reader = true,
    })
end

--- Opens the grid with the saved illustrations of the current book.
function WhereAmI:onWhereAmIGallery()
    Illustrate.showGrid(self.ui)
    return true
end

--- Starts the quick question about the current page.
function WhereAmI:onWhereAmIAsk()
    askInBackground(self.ui)
    return true
end

--- Registers the menu entry and the button in the text selection popup.
function WhereAmI:init()
    self:onDispatcherRegisterActions()
    self.ui.menu:registerToMainMenu(self)
    if self.ui.highlight then
        local ui = self.ui
        self.ui.highlight:addToHighlightDialog("12_whereami", function(this)
            return {
                text = "Where am I?",
                callback = function()
                    this:onClose()
                    askInBackground(ui)
                end,
            }
        end)
        self.ui.highlight:addToHighlightDialog("13_whereami_illustrate", function(this)
            return {
                text = "Illustrate",
                callback = function()
                    local selected = this.selected_text or {}
                    local text, position = selected.text, selected.pos0
                    this:onClose()
                    Illustrate.start(ui, text, position)
                end,
            }
        end)
    end
end

--- Adds the entry and its settings to the KOReader menu.
function WhereAmI:addToMainMenu(menu_items)
    local items = ProviderMenu.entries(refreshModels)
    table.insert(items, {
        text = "Quick prompt",
        keep_menu_open = true,
        callback = showQuickPromptDialog,
    })
    table.insert(items, {
        text_func = function()
            return "Answer language: " .. Settings.getAnswerLanguage()
        end,
        keep_menu_open = true,
        callback = showLanguageDialog,
    })
    table.insert(items, {
        text_func = function()
            return "Pages before: " .. tostring(Settings.getPagesBefore())
        end,
        keep_menu_open = true,
        callback = showPagesDialog,
    })
    menu_items.whereami = {
        text = "Where am I?",
        sorting_hint = "more_tools",
        sub_item_table = items,
    }
    menu_items.whereami_illustrations = {
        text = "Illustrations",
        sorting_hint = "more_tools",
        sub_item_table = ImageMenu.entries(self.ui),
    }
end

return WhereAmI
