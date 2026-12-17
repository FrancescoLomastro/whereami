local M = {}

local GOOGLE_URL = "https://generativelanguage.googleapis.com/v1beta/openai"
local OPENROUTER_URL = "https://openrouter.ai/api/v1"

M.PRESETS = {
    {
        name = "Google AI Studio",
        base_url = GOOGLE_URL,
        default_model = "gemini-3-flash-preview",
    },
    {
        name = "OpenRouter",
        base_url = OPENROUTER_URL,
        default_model = "",
    },
    {
        name = "Groq",
        base_url = "https://api.groq.com/openai/v1",
        default_model = "openai/gpt-oss-120b",
    },
}

local GOOGLE_FREE = {
    ["gemini-4-hydrogen"] = true,
    ["gemini-3.8-flash"] = true,
    ["gemini-3.6-flash"] = true,
    ["gemini-3.5-flash-lite"] = true,
    ["gemini-3.1-flash-lite"] = true,
    ["gemini-3-flash-preview"] = true,
    ["gemini-2.5-flash-lite"] = true,
}

local GOOGLE_PAID = {
    ["gemini-4-carbon"] = true,
    ["gemini-4-neon"] = true,
    ["gemini-3.1-pro-preview"] = true,
    ["gemini-3.1-pro-preview-customtools"] = true,
}

local NON_CHAT_WORDS = { "embed", "tts", "image", "live", "transcribe", "audio", "moderation", "whisper", "guard" }

--- Returns the preset with the given base URL, or nil.
function M.findPresetByUrl(base_url)
    for _, preset in ipairs(M.PRESETS) do
        if preset.base_url == base_url then
            return preset
        end
    end
    return nil
end

--- Returns "free", "paid" or "unknown" for a model. Uses the price list of the provider when it has one.
function M.priceOf(base_url, id, pricing)
    if base_url == GOOGLE_URL then
        if GOOGLE_FREE[id] then
            return "free"
        end
        if GOOGLE_PAID[id] then
            return "paid"
        end
        return "unknown"
    end
    if base_url == OPENROUTER_URL and type(pricing) == "table" then
        local prompt = tonumber(pricing.prompt)
        local completion = tonumber(pricing.completion)
        if prompt == nil or completion == nil or prompt < 0 or completion < 0 then
            return "unknown"
        end
        if prompt == 0 and completion == 0 then
            return "free"
        end
        return "paid"
    end
    return "unknown"
end

--- Keeps only the entries { id, price } that can answer with text.
function M.chatModels(entries)
    local out = {}
    for _, entry in ipairs(entries) do
        if type(entry) == "table" and type(entry.id) == "string" then
            local lower = entry.id:lower()
            local keep = true
            for _, word in ipairs(NON_CHAT_WORDS) do
                if lower:find(word, 1, true) then
                    keep = false
                end
            end
            if keep then
                table.insert(out, entry)
            end
        end
    end
    return out
end

--- Sorts the entries: free first, then unknown price, then paid. Keeps the order inside each group.
function M.sortByPrice(entries)
    local free, unknown, paid = {}, {}, {}
    for _, entry in ipairs(entries) do
        if entry.price == "free" then
            table.insert(free, entry)
        elseif entry.price == "paid" then
            table.insert(paid, entry)
        else
            table.insert(unknown, entry)
        end
    end
    local out = {}
    for _, group in ipairs({ free, unknown, paid }) do
        for _, entry in ipairs(group) do
            table.insert(out, entry)
        end
    end
    return out
end

return M
