local core = require("./core.luau")

function update()
	core.render("minimal", true)
end

function onConfigChanged()
	core.render("minimal", false)
end
