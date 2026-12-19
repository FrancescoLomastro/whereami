local M = {}

M.DEFAULT_TEMPLATE = [[The user is reading a book. Book metadata:
{metadata}

The user asked for your help to better understand what is going on in this part of the book. Explain to the reader what is happening in this passage. Answer in {language}.

Do not spoil anything beyond the user's current page (page 0). Use only the pages below, which give you the context needed to understand what is going on in the book. The pages are numbered relative to the user's current page: page 0 is the page the user is on, page -1 is the one before it, and so on.

{context}]]

M.VISUAL_TEMPLATE = [[The user is reading a book. Book metadata:
{metadata}

Below is a passage from the book that describes something: a character, an object, a place, a landscape or a scene. Write one prompt for an AI image generator that depicts exactly what the passage describes.

Rules:
- Use only what the passage states. Do not add plot, names or details that contradict it.
- Keep the era, culture and setting of the book.
- Be concrete: shapes, materials, colors, clothing, proportions, light, composition.
- No text, letters, captions or signatures in the image.
- English, a single paragraph, at most 120 words.
- Reply with the prompt only.

Passage:
{passage}]]

--- Builds the message that asks the text AI for an image prompt from a book passage.
function M.buildVisual(metadata, passage)
    local values = { metadata = metadata, passage = passage }
    return (M.VISUAL_TEMPLATE:gsub("{(%a+)}", function(key)
        return values[key]
    end))
end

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
