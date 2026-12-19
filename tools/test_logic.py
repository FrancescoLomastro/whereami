import pathlib
import sys
import tempfile

from lupa import luajit21

PLUGIN = pathlib.Path(__file__).resolve().parent.parent / "whereami.koplugin"

STUBS = r"""
local tmp = ...
package.path = PLUGIN .. "/?.lua;" .. package.path

package.preload["docsettings"] = function()
    return { getSidecarDir = function(self, file) return tmp .. "/book.sdr" end }
end
package.preload["util"] = function()
    return { makePath = function(p) os.execute("mkdir -p '" .. p .. "'") return true end,
             trim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end }
end
package.preload["ffi/util"] = function()
    return { copyFile = function(a, b)
        local i = io.open(a, "rb"); local o = io.open(b, "wb"); o:write(i:read("*a")); i:close(); o:close()
    end }
end
package.preload["luasettings"] = function()
    local S = {}
    S.__index = S
    function S:open(path)
        local data = {}
        local f = io.open(path, "r")
        if f then data = dofile(path) f:close() end
        return setmetatable({ path = path, data = data }, S)
    end
    function S:readSetting(k) return self.data[k] end
    function S:saveSetting(k, v) self.data[k] = v end
    local function ser(v)
        if type(v) == "table" then
            local out = {}
            for k, x in pairs(v) do out[#out + 1] = "[" .. (type(k) == "number" and tostring(k) or string.format("%q", k)) .. "]=" .. ser(x) end
            return "{" .. table.concat(out, ",") .. "}"
        end
        return type(v) == "string" and string.format("%q", v) or tostring(v)
    end
    function S:flush()
        local f = io.open(self.path, "w")
        f:write("return " .. ser(self.data)) f:close()
    end
    return S
end

local failures = {}
local function check(name, ok)
    if not ok then failures[#failures + 1] = name end
end
local function write(path, text)
    local f = io.open(path, "wb") f:write(text) f:close()
end
local function exists(path)
    local f = io.open(path, "rb")
    if f then f:close() return true end
    return false
end

local Prompt = require("whereami_prompt")
local text = Prompt.buildVisual("Book title: X", "A bow of yew, 100% curved {metadata}.")
check("visual prompt has metadata", text:find("Book title: X", 1, true) ~= nil)
check("visual prompt keeps passage and percent", text:find("A bow of yew, 100% curved {metadata}.", 1, true) ~= nil)
check("visual prompt has no placeholder left", text:find("{passage}", 1, true) == nil)

local Gallery = require("whereami_gallery")
local ui = { document = { file = tmp .. "/book.epub" } }
check("empty list", #Gallery.list(ui) == 0)
check("default name", Gallery.defaultName("The old man had a long grey beard and") == "The old man had a")
check("default name empty", Gallery.defaultName("   ") == "Illustration")

local pending = Gallery.dir(ui) .. "/pending.png"
write(pending, "PNGDATA1")
local a = Gallery.add(ui, { name = "Bow", prompt = "p1", source = "s1", position = "xp1" }, pending)
check("add moves the file", not exists(pending) and exists(Gallery.path(ui, a)))
check("list after add", #Gallery.list(ui) == 1 and Gallery.list(ui)[1].name == "Bow")
check("get", Gallery.get(ui, a.id).prompt == "p1")
check("unique name", Gallery.uniqueName(ui, "Bow") == "Bow (2)" and Gallery.uniqueName(ui, "Valley") == "Valley")

write(pending, "PNGDATA2")
check("replace", Gallery.replaceImage(ui, a.id, pending, "p2"))
local b = Gallery.get(ui, a.id)
check("replace keeps name and sets prompt", b.name == "Bow" and b.prompt == "p2")
local f = io.open(Gallery.path(ui, b), "rb")
check("replace new content", f and f:read("*a") == "PNGDATA2")
if f then f:close() end

check("rename", Gallery.rename(ui, a.id, "Renamed bow") and Gallery.get(ui, a.id).name == "Renamed bow")
check("rename unknown id", Gallery.rename(ui, "nope", "x") == false)
local path = Gallery.path(ui, Gallery.get(ui, a.id))
check("remove", Gallery.remove(ui, a.id) and #Gallery.list(ui) == 0 and not exists(path))
check("remove unknown id", Gallery.remove(ui, "nope") == false)

package.preload["ssl.https"] = function()
    return { request = function(req)
        req.sink(HTTP_BODY)
        return 1, HTTP_CODE
    end }
end
package.preload["rapidjson"] = function()
    return { encode = function(t) return '{"prompt":"' .. t.prompt .. '"}' end,
             decode = function(s) return JSON_DECODED end }
end
package.preload["ltn12"] = function() return { source = { string = function(s) return s end } } end
package.preload["mime"] = function() return { unb64 = function(s) if s == "BAD" then return nil end return "\137PNG-decoded" end } end
package.preload["socketutil"] = function()
    return { set_timeout = function() end, reset_timeout = function() end,
             table_sink = function(t) return function(chunk) t[#t + 1] = chunk return 1 end end }
end

local Client = require("image_client")
check("splitKey ok", select(1, Client.splitKey("abc123:tok_en")) == "abc123")
check("splitKey bad", Client.splitKey("nocolon") == nil)

local base = tmp .. "/gen"
HTTP_CODE = 200
HTTP_BODY = "{json}"
JSON_DECODED = { result = { image = "AAAA" }, success = true }
local ext = Client.generate("a prompt", { key = "acc:tok", model = "@cf/x" }, base)
check("json reply gives png", ext == "png" and exists(base .. ".png"))

HTTP_BODY = "\255\216rawjpeg"
ext = Client.generate("a prompt", { key = "acc:tok", model = "@cf/x" }, base)
check("raw jpeg reply", ext == "jpg" and exists(base .. ".jpg"))

HTTP_BODY = "{json}"
JSON_DECODED = { result = { image = "BAD" } }
local none, err = Client.generate("a prompt", { key = "acc:tok", model = "@cf/x" }, base)
check("bad base64", none == nil and err ~= nil)

JSON_DECODED = nil
none, err = Client.generate("a prompt", { key = "acc:tok", model = "@cf/x" }, base)
check("unexpected reply", none == nil and err:find("Unexpected reply", 1, true) ~= nil)

HTTP_CODE = 401
none, err = Client.generate("a prompt", { key = "acc:tok", model = "@cf/x" }, base)
check("http error", none == nil and err:find("HTTP 401", 1, true) ~= nil)

none, err = Client.generate("a prompt", { key = "wrong", model = "@cf/x" }, base)
check("bad token format", none == nil and err:find("ACCOUNT_ID", 1, true) ~= nil)

check("joinKey ok", Client.joinKey(" acc1 ", " tok2 ") == "acc1:tok2")
check("joinKey empty", Client.joinKey("", "tok") == nil and Client.joinKey("acc", "  ") == nil)
check("joinKey colon or space", Client.joinKey("a:b", "tok") == nil and Client.joinKey("acc", "to ken") == nil)
package.loaded["rapidjson"].encode = function(t) if t.prompt then return '{"prompt":"' .. t.prompt .. '"}' end return "LIST:" .. #t .. ":" .. (t[1] and t[1].id or "") end
HTTP_CODE = 200
JSON_DECODED = { result = { { name = "@cf/black-forest-labs/flux-1-schnell" }, { name = "no-at-sign" }, { id = "x" } } }
check("listModels", Client.listModels({ key = "acc:tok" }) == "LIST:1:@cf/black-forest-labs/flux-1-schnell")
JSON_DECODED = nil
local none_list, list_err = Client.listModels({ key = "acc:tok" })
check("listModels unexpected reply", none_list == nil and list_err:find("Unexpected reply", 1, true) ~= nil)
HTTP_CODE = 403
none_list, list_err = Client.listModels({ key = "acc:tok" })
check("listModels refused", none_list == nil and list_err:find("HTTP 403", 1, true) ~= nil)
check("listModels bad format", Client.listModels({ key = "nocolon" }) == nil)

local Providers = require("whereami_providers")
local models = Providers.imageModels({
    { id = "@cf/black-forest-labs/flux-2-dev" },
    { id = "@cf/some/lucid-origin" },
    { id = "@cf/black-forest-labs/flux-1-schnell" },
    { id = "@cf/other/brand-new" },
    { id = 5 },
})
local order = {}
for _, m in ipairs(models) do order[#order + 1] = m.price .. ":" .. m.id:match("([^/]+)$") end
check("image models order and filter", table.concat(order, ",") == "free:flux-1-schnell,unknown:brand-new,paid:lucid-origin")

return table.concat(failures, "; ")
"""

tmp = tempfile.mkdtemp()
lua = luajit21.LuaRuntime(unpack_returned_tuples=True)
lua.globals().PLUGIN = str(PLUGIN)
failed = lua.execute(STUBS, tmp)
print("FAILED: " + failed if failed else "all logic tests passed")
sys.exit(1 if failed else 0)
