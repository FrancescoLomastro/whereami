local Blitbuffer = require("ffi/blitbuffer")
local ButtonTable = require("ui/widget/buttontable")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local Size = require("ui/size")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local WidgetContainer = require("ui/widget/container/widgetcontainer")

local Screen = Device.screen

local M = {}

local NAME_LINES = 2

local Cell = InputContainer:extend{
    width = nil,
    height = nil,
    content = nil,
    on_tap = nil,
}

--- Sets up the tap area of a cell and puts its content in place.
function Cell:init()
    self.dimen = Geom:new{ w = self.width, h = self.height }
    self.ges_events = {
        TapSelect = { GestureRange:new{ ges = "tap", range = self.dimen } },
    }
    self[1] = self.content
end

--- Calls the tap action of the cell.
function Cell:onTapSelect()
    self.on_tap()
    return true
end

local Grid = InputContainer:extend{
    title = "",
    get_items = nil,
    get_path = nil,
    on_select = nil,
    on_close = nil,
    page = 1,
    _images = nil,
}

--- Builds the title bar and draws the first page.
function Grid:init()
    self.covers_fullscreen = true
    self.width = Screen:getWidth()
    self.height = Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = self.width, h = self.height }
    self.ges_events = {
        Swipe = { GestureRange:new{ ges = "swipe", range = self.dimen } },
    }
    self.title_bar = TitleBar:new{
        width = self.width,
        align = "left",
        title = self.title,
        with_bottom_line = true,
        close_callback = function() self:onClose() end,
        show_parent = self,
    }
    self._images = {}
    self:update()
end

--- Frees the image widgets of the page that is on screen.
function Grid:freeImages()
    for _, widget in ipairs(self._images) do
        widget:free()
    end
    self._images = {}
end

--- Builds the thumbnail of an item: its image inside a thin frame, or a "?" when the image cannot be shown.
function Grid:buildThumbnail(item, width, height)
    local border = Size.border.thin
    local inner_w, inner_h = width - 2 * border, height - 2 * border
    local picture
    local file = io.open(self.get_path(item), "rb")
    if file then
        file:close()
        local ok, widget = pcall(ImageWidget.new, ImageWidget, {
            file = self.get_path(item),
            width = inner_w,
            height = inner_h,
            scale_factor = 0,
        })
        if ok then
            picture = widget
            table.insert(self._images, widget)
        end
    end
    if not picture then
        picture = TextWidget:new{ text = "?", face = Font:getFace("cfont", 28) }
    end
    return FrameContainer:new{
        bordersize = border,
        padding = 0,
        margin = 0,
        CenterContainer:new{
            dimen = Geom:new{ w = inner_w, h = inner_h },
            picture,
        },
    }
end

--- Builds one cell: the thumbnail with the name under it.
function Grid:buildCell(item, cell_w, name_face, name_h, gap)
    local thumbnail = self:buildThumbnail(item, cell_w, cell_w)
    local name = WidgetContainer:new{
        dimen = Geom:new{ w = cell_w, h = name_h },
        TextBoxWidget:new{
            text = item.name,
            face = name_face,
            width = cell_w,
            height = name_h,
            height_overflow_show_ellipsis = true,
            alignment = "center",
        },
    }
    return Cell:new{
        width = cell_w,
        height = cell_w + gap + name_h,
        on_tap = function() self.on_select(item) end,
        content = VerticalGroup:new{
            align = "left",
            thumbnail,
            VerticalSpan:new{ width = gap },
            name,
        },
    }
end

--- Rebuilds the whole screen for the current page.
function Grid:update()
    self:freeImages()
    local items = self.get_items()
    local landscape = self.width > self.height
    local cols = landscape and 4 or 3
    local gap = Screen:scaleBySize(10)
    local cell_w = math.floor((self.width - (cols + 1) * gap) / cols)
    local name_face = Font:getFace("cfont", 16)
    local probe = TextWidget:new{ text = "Ag", face = name_face }
    local line_h = probe:getSize().h
    probe:free()
    local name_h = NAME_LINES * line_h
    local cell_h = cell_w + gap + name_h

    local count = #items
    local title_h = self.title_bar:getSize().h
    local footer_probe = ButtonTable:new{
        width = self.width - 2 * Size.padding.default,
        buttons = {{ { text = "Page" } }},
        show_parent = self,
    }
    local footer_h = footer_probe:getSize().h
    local area_h = self.height - title_h - footer_h
    local rows = math.max(1, math.floor((area_h - gap) / (cell_h + gap)))
    local per_page = rows * cols
    local page_count = math.max(1, math.ceil(count / per_page))
    self.page = math.min(math.max(1, self.page), page_count)

    local grid = VerticalGroup:new{ align = "left", VerticalSpan:new{ width = gap } }
    local used = gap
    if count == 0 then
        table.insert(grid, TextWidget:new{ text = "  No illustrations in this book yet", face = name_face })
        used = used + line_h
    end
    local first = (self.page - 1) * per_page + 1
    local last = math.min(count, first + per_page - 1)
    local index = first
    while index <= last do
        local row = HorizontalGroup:new{ align = "top", HorizontalSpan:new{ width = gap } }
        for _ = 1, cols do
            if index <= last then
                table.insert(row, self:buildCell(items[index], cell_w, name_face, name_h, gap))
                table.insert(row, HorizontalSpan:new{ width = gap })
                index = index + 1
            end
        end
        table.insert(grid, row)
        table.insert(grid, VerticalSpan:new{ width = gap })
        used = used + cell_h + gap
    end

    local page = self.page
    local footer = ButtonTable:new{
        width = self.width - 2 * Size.padding.default,
        buttons = {{
            {
                text = "Previous",
                enabled = page > 1,
                callback = function() self:goToPage(page - 1) end,
            },
            {
                text = string.format("Page %d of %d", page, page_count),
                enabled = false,
            },
            {
                text = "Next",
                enabled = page < page_count,
                callback = function() self:goToPage(page + 1) end,
            },
        }},
        zero_sep = true,
        show_parent = self,
    }

    self[1] = FrameContainer:new{
        background = Blitbuffer.COLOR_WHITE,
        bordersize = 0,
        padding = 0,
        margin = 0,
        width = self.width,
        height = self.height,
        VerticalGroup:new{
            align = "left",
            self.title_bar,
            grid,
            VerticalSpan:new{ width = math.max(0, area_h - used) },
            CenterContainer:new{
                dimen = Geom:new{ w = self.width, h = footer_h },
                footer,
            },
        },
    }
    UIManager:setDirty(self, function()
        return "partial", self.dimen
    end)
end

--- Shows another page of the grid.
function Grid:goToPage(page)
    self.page = page
    self:update()
end

--- Rebuilds the grid after the list of illustrations changed.
function Grid:reload()
    self:update()
end

--- Turns the page with a horizontal swipe.
function Grid:onSwipe(_, ges)
    if ges.direction == "west" then
        self:goToPage(self.page + 1)
        return true
    end
    if ges.direction == "east" then
        self:goToPage(self.page - 1)
        return true
    end
    return false
end

--- Closes the grid and tells the owner.
function Grid:onClose()
    UIManager:close(self)
    if self.on_close then
        self.on_close()
    end
    return true
end

--- Frees the thumbnails and asks for a refresh of the screen below.
function Grid:onCloseWidget()
    self:freeImages()
    UIManager:setDirty(nil, function()
        return "flashui", self.dimen
    end)
end

--- Opens the grid. opts holds title, get_items (returns the list), get_path (image path of an item),
--- on_select (called with the tapped item) and on_close. Returns the grid widget.
function M.show(opts)
    local grid = Grid:new{
        title = opts.title,
        get_items = opts.get_items,
        get_path = opts.get_path,
        on_select = opts.on_select,
        on_close = opts.on_close,
    }
    UIManager:show(grid)
    return grid
end

return M
