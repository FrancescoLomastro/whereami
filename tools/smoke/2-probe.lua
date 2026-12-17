local ReaderUI = require("apps/reader/readerui")
local UIManager = require("ui/uimanager")
local logger = require("logger")

--- Returns true if a window on screen has a text containing `needle`.
local function windowWithText(needle)
    for _, w in ipairs(UIManager._window_stack) do
        local text = w.widget and w.widget.text
        if type(text) == "string" and text:find(needle, 1, true) then return true end
    end
    return false
end

local orig_init = ReaderUI.init
ReaderUI.init = function(self, ...)
    orig_init(self, ...)
    UIManager:scheduleIn(3, function()
        local plugin = self.whereami
        local make_button = self.highlight and self.highlight._highlight_buttons["12_whereami"]

        local button_ok, button_text = false, nil
        if make_button then
            self.highlight.selected_text = { text = "il bosco" }
            local button = make_button(self.highlight)
            button_text = button.text
            button_ok = pcall(button.callback)
        end

        local menu = {}
        local menu_ok = plugin and pcall(plugin.addToMainMenu, plugin, menu)
        local entry = menu.whereami
        local entry_ok = entry ~= nil and entry.sorting_hint == "more_tools"
            and type(entry.sub_item_table) == "table"

        logger.info("PROBE plugin:", plugin ~= nil, "button:", make_button ~= nil, button_text,
            "callback:", button_ok, "menu:", menu_ok, entry_ok)

        UIManager:scheduleIn(1.5, function()
            local shown = windowWithText("il bosco")
            logger.info("PROBE action window with selection shown:", shown)
            if plugin and make_button and button_ok and menu_ok and entry_ok and shown then
                logger.info("PROBE OK")
            end
            UIManager:quit()
        end)
    end)
end
