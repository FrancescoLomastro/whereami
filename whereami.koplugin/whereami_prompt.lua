local M = {}

M.DEFAULT_TEMPLATE = [[The user is reading a book. Book metadata:
{metadata}

The user asked for your help to better understand what is going on in this part of the book. Explain to the reader what is happening in this passage. Answer in {language}.

Do not spoil anything beyond the user's current page (page 0). Use only the pages below, which give you the context needed to understand what is going on in the book. The pages are numbered relative to the user's current page: page 0 is the page the user is on, page -1 is the one before it, and so on.

{context}]]

--- Fills the placeholders {metadata}, {language} and {context} of a prompt template.
--- The answer language and the book text are always included exactly once: when the template
--- has no {language} or no {context}, they are appended at the end.
function M.build(template, values)
    local has_language = template:find("{language}", 1, true) ~= nil
    local has_context = template:find("{context}", 1, true) ~= nil
    local text = template:gsub("{(%a+)}", function(key)
        return values[key]
    end)
    if not has_language then
        text = text .. "\n\nAnswer in " .. values.language .. "."
    end
    if not has_context then
        text = text .. "\n\n" .. values.context
    end
    return text
end

return M
