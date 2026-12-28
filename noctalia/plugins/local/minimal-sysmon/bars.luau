local core = require("./core.luau")

function update()
	core.render("bars", true)
end

function onConfigChanged()
	core.render("bars", false)
end
