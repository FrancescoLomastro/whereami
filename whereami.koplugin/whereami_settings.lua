local DataStorage = require("datastorage")
local LuaSettings = require("luasettings")
local ImageClient = require("image_client")
local Prompt = require("whereami_prompt")
local Providers = require("whereami_providers")

local M = {}

M.DEFAULT_IMAGE_MODEL = "@cf/black-forest-labs/flux-1-schnell"
M.DEFAULT_IMAGE_STYLE = "detailed black and white ink illustration, fine linework, no color"
M.DEFAULT_QUICK_PROMPT = Prompt.DEFAULT_TEMPLATE
M.DEFAULT_PAGES_BEFORE = 3
M.DEFAULT_ANSWER_LANGUAGE = "Italian"

local settings

--- Opens the plugin settings file once and reuses it.
local function open()
    if not settings then
        settings = LuaSettings:open(DataStorage:getSettingsDir() .. "/whereami.lua")
    end
    return settings
end

--- Returns the saved quick prompt template, or the default one when none is saved.
function M.getQuickPrompt()
    local prompt = open():readSetting("quick_prompt")
    if not prompt or prompt == "" then
        return M.DEFAULT_QUICK_PROMPT
    end
    return prompt
end

--- Deletes the saved quick prompt, so the default one is used again.
function M.resetQuickPrompt()
    local s = open()
    s:delSetting("quick_prompt")
    s:flush()
end

--- Saves the quick prompt to the settings file.
function M.setQuickPrompt(text)
    local s = open()
    s:saveSetting("quick_prompt", text)
    s:flush()
end

--- Returns the language the AI answers in.
function M.getAnswerLanguage()
    local language = open():readSetting("answer_language")
    if not language or language == "" then
        return M.DEFAULT_ANSWER_LANGUAGE
    end
    return language
end

--- Saves the language the AI answers in.
function M.setAnswerLanguage(language)
    local s = open()
    s:saveSetting("answer_language", language)
    s:flush()
end

--- Returns how many pages before the current one are sent to the AI.
function M.getPagesBefore()
    local n = open():readSetting("pages_before")
    if n == nil then
        return M.DEFAULT_PAGES_BEFORE
    end
    return n
end

--- Saves how many pages before the current one are sent to the AI.
function M.setPagesBefore(n)
    local s = open()
    s:saveSetting("pages_before", n)
    s:flush()
end

--- Returns the active provider as { provider, base_url, key, model }.
function M.getActive()
    local active = open():readSetting("active")
    if type(active) == "table" and active.base_url then
        return active
    end
    local preset = Providers.PRESETS[1]
    return { provider = preset.name, base_url = preset.base_url, key = "", model = preset.default_model }
end

--- Saves the active provider.
function M.setActive(active)
    local s = open()
    s:saveSetting("active", active)
    s:flush()
end

--- Returns all saved tokens, each as { provider, base_url, key, added }.
function M.getTokens()
    return open():readSetting("tokens") or {}
end

--- Saves a token, unless the same token for the same provider is already saved.
function M.addToken(provider, base_url, key)
    local tokens = M.getTokens()
    for _, token in ipairs(tokens) do
        if token.key == key and token.base_url == base_url then
            return
        end
    end
    table.insert(tokens, { provider = provider, base_url = base_url, key = key, added = os.date("%Y-%m-%d") })
    local s = open()
    s:saveSetting("tokens", tokens)
    s:flush()
end

--- Returns the active image provider as { provider, key, model }.
function M.getActiveImage()
    local active = open():readSetting("active_image")
    if type(active) == "table" and active.key then
        return active
    end
    return { provider = ImageClient.PROVIDER, key = "", model = M.DEFAULT_IMAGE_MODEL }
end

--- Saves the active image provider.
function M.setActiveImage(active)
    local s = open()
    s:saveSetting("active_image", active)
    s:flush()
end

--- Returns all saved image tokens, each as { provider, key, added }.
function M.getImageTokens()
    return open():readSetting("image_tokens") or {}
end

--- Saves an image token, unless it is already saved.
function M.addImageToken(key)
    local tokens = M.getImageTokens()
    for _, token in ipairs(tokens) do
        if token.key == key then
            return
        end
    end
    table.insert(tokens, { provider = ImageClient.PROVIDER, key = key, added = os.date("%Y-%m-%d") })
    local s = open()
    s:saveSetting("image_tokens", tokens)
    s:flush()
end

--- Returns the cached image model entries, or an empty list.
function M.getImageModelsCache()
    local cache = open():readSetting("image_models_cache")
    if type(cache) == "table" then
        return cache
    end
    return {}
end

--- Saves the image model entries.
function M.setImageModelsCache(entries)
    local s = open()
    s:saveSetting("image_models_cache", entries)
    s:flush()
end

--- Returns the style appended to every image prompt.
function M.getImageStyle()
    local style = open():readSetting("image_style")
    if not style or style == "" then
        return M.DEFAULT_IMAGE_STYLE
    end
    return style
end

--- Saves the style appended to every image prompt.
function M.setImageStyle(style)
    local s = open()
    s:saveSetting("image_style", style)
    s:flush()
end

--- Returns the cached model ids of the given provider, or an empty list.
function M.getModelsCache(base_url)
    local cache = open():readSetting("models_cache")
    if type(cache) == "table" and cache.base_url == base_url and type(cache.ids) == "table" then
        return cache.ids
    end
    return {}
end

--- Saves the model ids of a provider.
function M.setModelsCache(base_url, ids)
    local s = open()
    s:saveSetting("models_cache", { base_url = base_url, ids = ids })
    s:flush()
end

return M
