local DocSettings = require("docsettings")
local LuaSettings = require("luasettings")
local ffiutil = require("ffi/util")
local koutil = require("util")

local M = {}

--- Returns the folder of the illustrations of the open book, creating it when missing.
--- It lives in the sidecar folder of the book, so it follows the book.
function M.dir(ui)
    local dir = DocSettings:getSidecarDir(ui.document.file) .. "/whereami"
    koutil.makePath(dir)
    return dir
end

--- Opens the index file of the open book.
local function openIndex(ui)
    return LuaSettings:open(M.dir(ui) .. "/index.lua")
end

--- Writes the list of illustrations to the index file.
local function save(ui, items)
    local index = openIndex(ui)
    index:saveSetting("items", items)
    index:flush()
end

--- Moves a file, copying it when a rename is not possible.
local function moveFile(from, to)
    if os.rename(from, to) then
        return
    end
    ffiutil.copyFile(from, to)
    os.remove(from)
end

--- Returns the list of illustrations of the open book, each as { id, name, file, prompt, source, position, created }.
function M.list(ui)
    return openIndex(ui):readSetting("items") or {}
end

--- Returns the illustration with the given id, or nil.
function M.get(ui, id)
    for _, item in ipairs(M.list(ui)) do
        if item.id == id then
            return item
        end
    end
    return nil
end

--- Returns the full path of the image file of an illustration.
function M.path(ui, item)
    return M.dir(ui) .. "/" .. item.file
end

--- Returns the illustration with the given id, and its position in the list.
local function find(items, id)
    for i, item in ipairs(items) do
        if item.id == id then
            return item, i
        end
    end
    return nil, nil
end

--- Returns a name that no illustration of the book uses yet, adding " (2)", " (3)", ... when needed.
function M.uniqueName(ui, name)
    local used = {}
    for _, item in ipairs(M.list(ui)) do
        used[item.name] = true
    end
    if not used[name] then
        return name
    end
    local n = 2
    while used[name .. " (" .. n .. ")"] do
        n = n + 1
    end
    return name .. " (" .. n .. ")"
end

--- Returns a first name for an illustration: the first words of the passage.
function M.defaultName(source)
    local words = {}
    for word in source:gmatch("%S+") do
        table.insert(words, word)
        if #words == 5 then
            break
        end
    end
    local name = table.concat(words, " ")
    if name == "" then
        return "Illustration"
    end
    return name
end

--- Adds an illustration from an image file. The file is moved into the archive.
--- data holds name, prompt, source and position. Returns the new item.
function M.add(ui, data, image_file)
    local items = M.list(ui)
    local id = tostring(os.time()) .. tostring(math.random(1000, 9999))
    local extension = image_file:match("%.(%w+)$") or "jpg"
    local item = {
        id = id,
        name = data.name,
        file = id .. "." .. extension,
        prompt = data.prompt,
        source = data.source,
        position = data.position,
        created = os.date("%Y-%m-%d"),
    }
    moveFile(image_file, M.path(ui, item))
    table.insert(items, item)
    save(ui, items)
    return item
end

--- Replaces the image and the prompt of an illustration, keeping its name. Returns false when the id is unknown.
function M.replaceImage(ui, id, image_file, prompt)
    local items = M.list(ui)
    local item = find(items, id)
    if not item then
        return false
    end
    local old_path = M.path(ui, item)
    local extension = image_file:match("%.(%w+)$") or "jpg"
    item.file = id .. "." .. extension
    item.prompt = prompt
    os.remove(old_path)
    moveFile(image_file, M.path(ui, item))
    save(ui, items)
    return true
end

--- Renames an illustration. Returns false when the id is unknown.
function M.rename(ui, id, name)
    local items = M.list(ui)
    local item = find(items, id)
    if not item then
        return false
    end
    item.name = name
    save(ui, items)
    return true
end

--- Deletes an illustration and its image file. Returns false when the id is unknown.
function M.remove(ui, id)
    local items = M.list(ui)
    local item, position = find(items, id)
    if not item then
        return false
    end
    os.remove(M.path(ui, item))
    table.remove(items, position)
    save(ui, items)
    return true
end

return M
