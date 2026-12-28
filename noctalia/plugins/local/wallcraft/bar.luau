-- Wallcraft Bar Entry: Tiny rounded thumbnail (or glyph) to toggle the vertical carousel

local store = require("./store.luau")

local function renderBar()
	noctalia.setUpdateInterval(60000)

	local st = store.loadState()
	local showThumb = store.getBool("bar_show_thumb", true)
	local primary = store.resolveColor(store.getString("accent_color", "primary"), "primary")

	local cur = st.current ~= "" and st.current or store.activeWallpaperPath()
	local thumb = (cur ~= "") and store.getThumbOrQueue(cur, renderBar) or ""

	if showThumb and thumb ~= "" then
		barWidget.render(
			ui.row({
				padding = 2,
				radius = 6,
				align = "center",
				tooltip = "Open Wallpaper Switcher",
				onClick = "onOpenCarousel",
			}, {
				ui.image({
					path = thumb,
					width = 24,
					height = 16,
					radius = 4,
					fit = "cover",
				}),
			})
		)
	else
		barWidget.render(
			ui.button({
				glyph = "photo",
				tooltip = "Open Wallpaper Switcher",
				variant = "ghost",
				color = primary,
				onClick = "onOpenCarousel",
			})
		)
	end
end

function onOpenCarousel() noctalia.togglePanel("local/wallcraft:carousel") end
function onClick() onOpenCarousel() end
function update() renderBar() end
function onConfigChanged() renderBar() end
