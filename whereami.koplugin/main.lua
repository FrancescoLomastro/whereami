local WidgetContainer = require("ui/widget/container/widgetcontainer")

local WhereAmI = WidgetContainer:extend{
    name = "whereami",
    is_doc_only = true,
}

--- Registers the plugin in the KOReader menu when the reader opens.
function WhereAmI:init()
    self.ui.menu:registerToMainMenu(self)
end

--- Adds an empty "Where am I?" entry to the menu.
function WhereAmI:addToMainMenu(menu_items)
    menu_items.whereami = {
        text = "Where am I?",
        sorting_hint = "more_tools",
        callback = function() end,
    }
end

return WhereAmI
