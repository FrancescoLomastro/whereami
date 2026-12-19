local _ = require("gettext")

local VERSION = "1.1"

return {
    fullname = _("Where am I?"),
    description = _("Asks an AI what is going on in the book, without spoilers, and illustrates descriptions.") .. "\n\nVersion " .. VERSION,
    version = VERSION,
}
