local M = {}

local MAX_PAGE_CHARS = 20000

--- Returns the title, author, language and current chapter of the open book.
--- Missing fields are nil.
function M.getMetadata(ui)
    local props = ui.doc_props or {}
    local authors = props.authors
    if type(authors) == "table" then
        authors = table.concat(authors, ", ")
    end
    local chapter = nil
    local ok, result = pcall(function()
        local doc = ui.document
        local page = doc:getPageFromXPointer(doc:getXPointer())
        return ui.toc:getTocTitleByPage(page)
    end)
    if ok then
        chapter = result
    end
    return {
        title = props.display_title or props.title,
        author = authors,
        language = props.language,
        chapter = chapter,
    }
end

--- Formats the metadata block for the prompt. Only the fields the book has are written.
function M.formatMetadata(meta)
    local lines = {}
    if meta.title then
        table.insert(lines, "Book title: " .. meta.title)
    end
    if meta.author then
        table.insert(lines, "Author: " .. meta.author)
    end
    if meta.language then
        table.insert(lines, "Book language: " .. meta.language)
    end
    if meta.chapter and meta.chapter ~= "" then
        table.insert(lines, "Chapter: " .. meta.chapter)
    end
    if #lines == 0 then
        return "(no metadata available)"
    end
    return table.concat(lines, "\n")
end

--- Returns an xpointer for the end of the book, found by walking forward from the start of the last page.
local function documentEnd(doc, start_xp)
    local current = start_xp
    for _ = 1, MAX_PAGE_CHARS do
        local next_xp = doc:getNextVisibleChar(current)
        if not next_xp or next_xp == "" or next_xp == current then
            break
        end
        current = next_xp
    end
    return current
end

--- Returns the text of the current page and the given number of pages before it,
--- each under a numbered header: the current page is 0, the previous ones are -1, -2, ...
--- Near the start of the book there are fewer previous pages, and the text never goes past the current page.
--- Also returns the first and current page numbers. On failure returns nil and an error message.
function M.getContext(ui, pages_before)
    local doc = ui.document
    if doc.info.has_pages then
        return nil, "PDF is not supported yet"
    end
    local saved = doc:getXPointer()
    local ok, text, first_page, page = pcall(function()
        local page = doc:getPageFromXPointer(saved)
        local first_page = math.max(1, page - pages_before)
        local total = doc:getPageCount()
        local parts = {}
        for p = first_page, page do
            local start_xp = doc:getPageXPointer(p)
            local end_xp
            if p < total then
                end_xp = doc:getPageXPointer(p + 1)
            else
                end_xp = documentEnd(doc, start_xp)
            end
            local body = doc:getTextFromXPointers(start_xp, end_xp) or ""
            table.insert(parts, string.format("--- page %d ---\n%s", p - page, body))
        end
        return table.concat(parts, "\n\n"), first_page, page
    end)
    pcall(doc.gotoXPointer, doc, saved)
    if not ok then return nil, tostring(text) end
    return text, first_page, page
end

return M
