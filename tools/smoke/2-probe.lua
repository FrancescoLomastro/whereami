local ReaderUI = require("apps/reader/readerui")
local UIManager = require("ui/uimanager")
local DataStorage = require("datastorage")
local logger = require("logger")

local failures = {}
local function check(name, ok)
    if not ok then
        table.insert(failures, name)
        logger.info("PROBE FAIL:", name)
    end
end

local function count(text, needle)
    local n, from = 0, 1
    while true do
        local i, j = text:find(needle, from, true)
        if not i then return n end
        n = n + 1
        from = j + 1
    end
end

local function headers(text)
    local list = {}
    for h in text:gmatch("%-%-%- page (%-?%d+) %-%-%-") do table.insert(list, h) end
    return table.concat(list, ",")
end

local function page0Body(text)
    return text:match(".*%-%-%- page 0 %-%-%-\n(.*)$") or ""
end

local orig_init = ReaderUI.init
ReaderUI.init = function(self, ...)
    orig_init(self, ...)
    UIManager:scheduleIn(3, function()
        local Book = require("whereami_book")
        local Prompt = require("whereami_prompt")
        local Settings = require("whereami_settings")
        local AiClient = require("ai_client")
        local doc = self.document
        local total = doc:getPageCount()
        local plugin = self.whereami
        check("plugin loaded", plugin ~= nil)
        check("version visible in the description", plugin.version ~= nil
            and plugin.description:find("Version " .. plugin.version, 1, true) ~= nil)

        doc:gotoPage(1)
        local t1 = Book.getContext(self, 3)
        check("page 1 has only page 0", headers(t1) == "0" and #page0Body(t1) > 500)
        doc:gotoPage(2)
        check("page 2 has -1,0", headers((Book.getContext(self, 3))) == "-1,0")
        doc:gotoPage(10)
        check("page 10 has -3..0", headers((Book.getContext(self, 3))) == "-3,-2,-1,0")
        doc:gotoPage(total)
        local tl = Book.getContext(self, 3)
        local last_body = page0Body(tl)
        check("last page has -3..0", headers(tl) == "-3,-2,-1,0")
        check("last page text not empty", #last_body > 20)
        check("last page ends with the last sentence", last_body:find("poi torna al presente.", 1, true) ~= nil)
        check("N=0 on last page", headers((Book.getContext(self, 0))) == "0")
        doc:gotoPage(5)
        local t5 = Book.getContext(self, 2)
        check("no text after current page", t5:find("Paragrafo 62.", 1, true) == nil and t5:find("Paragrafo 61.", 1, true) ~= nil)

        local meta = Book.getMetadata(self)
        local metadata = Book.formatMetadata(meta)
        local values = { metadata = metadata, language = "Italian", context = t5 }
        local msg = Prompt.build(Prompt.DEFAULT_TEMPLATE, values)
        check("language once", count(msg, "Italian") == 1)
        check("no leftover placeholders", msg:find("{", 1, true) == nil)
        check("metadata fields", msg:find("Book title: Libro di Prova", 1, true) and msg:find("Author: Autore Test", 1, true)
            and msg:find("Book language: it", 1, true))
        check("order metadata < answer language < pages", msg:find("Book title", 1, true) < msg:find("Answer in Italian", 1, true)
            and msg:find("Answer in Italian", 1, true) < msg:find("--- page", 1, true))
        check("context once", count(msg, "--- page 0 ---") == 1)
        local plain = Prompt.build("Explain.", values)
        check("template without placeholders: language and context once",
            count(plain, "Answer in Italian.") == 1 and count(plain, "--- page 0 ---") == 1)
        local only_context = Prompt.build("{context}", values)
        check("template with only context: language once", count(only_context, "Italian") == 1)
        local literal = Prompt.build("{context}", { metadata = "M", language = "Italian", context = "{metadata}" })
        check("book text is not re-substituted", literal:find("{metadata}", 1, true) ~= nil)
        check("no language line in metadata", metadata:find("Italian", 1, true) == nil)
        check("metadata without language", Book.formatMetadata({ title = "T" }) == "Book title: T")
        check("metadata empty", Book.formatMetadata({}) == "(no metadata available)")

        check("default prompt", Settings.getQuickPrompt() == Settings.DEFAULT_QUICK_PROMPT)
        Settings.setQuickPrompt("abc")
        Settings.setQuickPrompt(Settings.getQuickPrompt())
        Settings.setQuickPrompt(Settings.getQuickPrompt())
        check("saved prompt does not grow", Settings.getQuickPrompt() == "abc")
        Settings.resetQuickPrompt()
        check("reset restores default", Settings.getQuickPrompt() == Settings.DEFAULT_QUICK_PROMPT)
        local f = io.open(DataStorage:getSettingsDir() .. "/whereami.lua", "r")
        local file_text = f and f:read("*a") or ""
        if f then f:close() end
        check("reset removes the saved key", file_text:find("quick_prompt", 1, true) == nil)

        local menu = {}
        self.whereami:addToMainMenu(menu)
        local quick_item
        for _, item in ipairs(menu.whereami.sub_item_table) do
            if item.text == "Quick prompt" then quick_item = item end
        end
        Settings.setQuickPrompt("custom")
        pcall(quick_item.callback)

        UIManager:scheduleIn(1, function()
            local dialog
            for _, w in ipairs(UIManager._window_stack) do
                if w.widget and w.widget.title == "Quick prompt" then dialog = w.widget end
            end
            check("dialog opens", dialog ~= nil)
            if dialog then
                check("dialog shows the saved prompt without suffix", dialog:getInputText() == "custom")
                check("dialog describes placeholders", dialog.description and dialog.description:find("{language}", 1, true) ~= nil)
                for _, row in ipairs(dialog.buttons) do
                    for _, b in ipairs(row) do
                        if b.text == "Reset" then pcall(b.callback) end
                    end
                end
                check("dialog Reset restores default", Settings.getQuickPrompt() == Settings.DEFAULT_QUICK_PROMPT)
            end

            AiClient.ask = function(messages)
                local content = messages[1].content
                logger.info("PROBE SENT chars:", #content, "italian:", count(content, "Italian"),
                    "page0 chars:", #page0Body(content), "later text absent:", content:find("Paragrafo 62.", 1, true) == nil)
                return "answer"
            end
            Settings.setActive({ provider = "Groq", base_url = "https://api.groq.com/openai/v1", key = "k", model = "m" })
            local make = self.highlight._highlight_buttons["12_whereami"]
            doc:gotoPage(5)
            pcall(make(self.highlight).callback)
            UIManager:scheduleIn(4, function()
                doc:gotoPage(total)
                pcall(make(self.highlight).callback)
                UIManager:scheduleIn(4, function()
                    logger.info("PROBE failures:", #failures == 0 and "none" or table.concat(failures, "; "))
                    if #failures == 0 then logger.info("PROBE OK") end
                    UIManager:quit()
                end)
            end)
        end)
    end)
end
