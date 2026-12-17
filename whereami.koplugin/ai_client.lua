local http = require("ssl.https")
local json = require("rapidjson")
local ltn12 = require("ltn12")
local socketutil = require("socketutil")

local Providers = require("whereami_providers")

local M = {}

--- Builds the full URL of an endpoint from the provider base URL.
local function endpoint(base_url, path)
    return (base_url:gsub("/+$", "")) .. path
end

--- Performs one HTTPS request. Returns the body, or nil and an error message.
local function request(method, url, key, body)
    local headers = { ["Authorization"] = "Bearer " .. key }
    local source = nil
    if body then
        headers["Content-Type"] = "application/json"
        headers["Content-Length"] = tostring(#body)
        source = ltn12.source.string(body)
    end
    local sink = {}
    socketutil:set_timeout(15, 60)
    local ok, code = http.request{
        url = url,
        method = method,
        headers = headers,
        source = source,
        sink = socketutil.table_sink(sink),
    }
    socketutil:reset_timeout()
    local reply = table.concat(sink)
    if not ok then return nil, "Network error: " .. tostring(code) end
    if code ~= 200 then return nil, "HTTP " .. tostring(code) .. ": " .. reply end
    return reply
end

--- Sends the conversation to the provider in cfg ({ base_url, key, model }).
--- Returns the answer, or nil and an error message.
function M.ask(messages, cfg)
    local body = json.encode({ model = cfg.model, messages = messages })
    local reply, err = request("POST", endpoint(cfg.base_url, "/chat/completions"), cfg.key, body)
    if not reply then return nil, err end
    local parsed, data = pcall(json.decode, reply)
    if not parsed or type(data) ~= "table" or not data.choices then
        return nil, "Unexpected reply: " .. reply
    end
    return data.choices[1].message.content
end

--- Fetches the models of a provider as a JSON list of { id, price }, or nil and an error message.
function M.listModels(base_url, key)
    local reply, err = request("GET", endpoint(base_url, "/models"), key, nil)
    if not reply then return nil, err end
    local parsed, data = pcall(json.decode, reply)
    if not parsed or type(data) ~= "table" or type(data.data) ~= "table" then
        return nil, "Unexpected reply: " .. reply:sub(1, 200)
    end
    local entries = {}
    for _, model in ipairs(data.data) do
        if type(model) == "table" and type(model.id) == "string" then
            local id = model.id:gsub("^models/", "")
            table.insert(entries, { id = id, price = Providers.priceOf(base_url, id, model.pricing) })
        end
    end
    return json.encode(entries)
end

return M
