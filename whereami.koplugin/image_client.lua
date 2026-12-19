local http = require("ssl.https")
local json = require("rapidjson")
local ltn12 = require("ltn12")
local mime = require("mime")
local socketutil = require("socketutil")

local M = {}

M.PROVIDER = "Cloudflare Workers AI"

--- Splits a saved image token written as ACCOUNT_ID:API_TOKEN. Returns nil when the format is wrong.
function M.splitKey(key)
    local account, token = key:match("^([^:%s]+):(%S+)$")
    return account, token
end

--- Joins the account ID and the API token into the form saved in the settings.
--- Returns nil when one of them is empty or contains spaces or, for the account ID, a colon.
function M.joinKey(account, token)
    account = account:match("^%s*(.-)%s*$")
    token = token:match("^%s*(.-)%s*$")
    if account == "" or token == "" or account:find("[:%s]") or token:find("%s") then
        return nil
    end
    return account .. ":" .. token
end

--- Fetches the text-to-image models of the account as a JSON list of { id }, or nil and an error message.
--- A successful answer also proves that the account ID and the token are accepted.
function M.listModels(cfg)
    local account, token = M.splitKey(cfg.key)
    if not account then
        return nil, "The token is not saved as ACCOUNT_ID:API_TOKEN"
    end
    local sink = {}
    socketutil:set_timeout(15, 30)
    local ok, code = http.request{
        url = "https://api.cloudflare.com/client/v4/accounts/" .. account .. "/ai/models/search?task=Text-to-Image&per_page=100",
        method = "GET",
        headers = { ["Authorization"] = "Bearer " .. token },
        sink = socketutil.table_sink(sink),
    }
    socketutil:reset_timeout()
    local reply = table.concat(sink)
    if not ok then return nil, "Network error: " .. tostring(code) end
    if code ~= 200 then return nil, "HTTP " .. tostring(code) .. ": " .. reply:sub(1, 300) end
    local parsed, data = pcall(json.decode, reply)
    if not parsed or type(data) ~= "table" or type(data.result) ~= "table" then
        return nil, "Unexpected reply: " .. reply:sub(1, 200)
    end
    local entries = {}
    for _, model in ipairs(data.result) do
        if type(model) == "table" and type(model.name) == "string" and model.name:find("^@") then
            table.insert(entries, { id = model.name })
        end
    end
    return json.encode(entries)
end

--- Returns "png" or "jpg" from the first bytes of an image, or nil when it is neither.
local function imageExtension(bytes)
    if bytes:sub(1, 4) == "\137PNG" then
        return "png"
    end
    if bytes:sub(1, 2) == "\255\216" then
        return "jpg"
    end
    return nil
end

--- Generates an image from a prompt with Cloudflare Workers AI, using cfg ({ key, model }).
--- The image is written to path_base followed by its extension. Returns the extension, or nil and an error message.
function M.generate(prompt, cfg, path_base)
    local account, token = M.splitKey(cfg.key)
    if not account then
        return nil, "The image token must be written as ACCOUNT_ID:API_TOKEN"
    end
    local url = "https://api.cloudflare.com/client/v4/accounts/" .. account .. "/ai/run/" .. cfg.model
    local body = json.encode({ prompt = prompt })
    local sink = {}
    socketutil:set_timeout(15, 120)
    local ok, code = http.request{
        url = url,
        method = "POST",
        headers = {
            ["Authorization"] = "Bearer " .. token,
            ["Content-Type"] = "application/json",
            ["Content-Length"] = tostring(#body),
        },
        source = ltn12.source.string(body),
        sink = socketutil.table_sink(sink),
    }
    socketutil:reset_timeout()
    local reply = table.concat(sink)
    if not ok then return nil, "Network error: " .. tostring(code) end
    if code ~= 200 then return nil, "HTTP " .. tostring(code) .. ": " .. reply:sub(1, 300) end

    local bytes = reply
    if not imageExtension(reply) then
        local parsed, data = pcall(json.decode, reply)
        local encoded = parsed and type(data) == "table" and type(data.result) == "table" and data.result.image
        if type(encoded) ~= "string" then
            return nil, "Unexpected reply: " .. reply:sub(1, 200)
        end
        bytes = mime.unb64(encoded)
        if not bytes then return nil, "The image could not be decoded" end
    end
    local extension = imageExtension(bytes)
    if not extension then return nil, "The reply is not a PNG or JPEG image" end

    local file, err = io.open(path_base .. "." .. extension, "wb")
    if not file then return nil, "Cannot write the image: " .. tostring(err) end
    file:write(bytes)
    file:close()
    return extension
end

return M
