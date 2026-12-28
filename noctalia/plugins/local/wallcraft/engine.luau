-- Wallcraft Headless IPC Router (0% idle CPU, no timers)

local store = require("./store.luau")
local initialized = false

function update()
	noctalia.setUpdateInterval(86400000)
	if not initialized then
		initialized = true
		if #(store.loadLibrary()) == 0 then
			store.scanLibraryAsync()
		end
	end
end

function onIpc(event)
	if event == "toggle" or event == "open" then
		noctalia.togglePanel("local/wallcraft:carousel")
	elseif event == "next" then
		store.switchRelative(1)
	elseif event == "prev" or event == "previous" then
		store.switchRelative(-1)
	elseif event == "rescan" then
		store.scanLibraryAsync()
	end
end
