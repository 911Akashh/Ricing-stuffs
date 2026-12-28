local core = require("./core.luau")

function update()
	core.render("graph", true)
end

function onConfigChanged()
	core.render("graph", false)
end
