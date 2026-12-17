local _ = require("gettext")

local VERSION = "1.0"

return {
    fullname = _("Where am I?"),
    description = _("Asks an AI what is going on in the book, without spoilers.") .. "\n\nVersion " .. VERSION,
    version = VERSION,
}
