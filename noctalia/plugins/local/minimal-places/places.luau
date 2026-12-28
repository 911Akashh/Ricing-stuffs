-- Minimal Places: High-performance vertical app-icon launcher for Noctalia v5

local iconCache = {}
local fontCache = {}
local hoveredSlot = nil

local DEFAULTS = {
	{ label = "Files",    icon = "luciole",            cmd = "luciole",                      fallback = "folder" },
	{ label = "Terminal", icon = "foot",               cmd = "foot",                         fallback = "terminal-2" },
	{ label = "Browser",  icon = "brave-origin",       cmd = "brave-origin",                 fallback = "world" },
	{ label = "Music",    icon = "mochy-music",        cmd = "mochy-music",                  fallback = "music" },
	{ label = "Settings", icon = "preferences-system", cmd = "noctalia msg settings-toggle", fallback = "settings" },
	{ label = "Walls",    icon = "preferences-desktop-wallpaper", cmd = "noctalia msg panel-toggle local/wallcraft:carousel", fallback = "photo" },
}

local function getBool(key, fallback)
	local v = noctalia.getConfig(key)
	if v == nil then
		return fallback
	end
	return v
end

local function getString(key, fallback)
	local v = noctalia.getConfig(key)
	if v == nil or v == "" then
		return fallback
	end
	return v
end

local function getInt(key, fallback)
	local v = noctalia.getConfig(key)
	if v == nil then
		return fallback
	end
	return v
end

local function resolveColor(val, fallback)
	if val == nil or val == "" then
		val = fallback
	end
	if string.sub(val, 1, 1) == "#" then
		return val
	end
	return noctalia.getColor(val) or val
end

local function resolveFont(fontInput)
	if fontInput == "" then
		return ""
	end
	if string.find(fontInput, "/") or string.find(fontInput, "%.ttf$") or string.find(fontInput, "%.otf$") then
		if fontCache[fontInput] == nil then
			local family = noctalia.loadFont(fontInput)
			fontCache[fontInput] = family or ""
		end
		return fontCache[fontInput]
	end
	return fontInput
end

local function resolveAppIcon(iconInput, sizePx)
	if iconInput == "" or iconInput == "glyph" or iconInput == "none" then
		return nil
	end
	if string.sub(iconInput, 1, 2) == "~/" then
		local home = noctalia.getenv("HOME") or ""
		return home .. string.sub(iconInput, 2)
	end
	if string.sub(iconInput, 1, 1) == "/" then
		return iconInput
	end
	local cacheKey = iconInput .. ":" .. tostring(sizePx)
	local cached = iconCache[cacheKey]
	if cached ~= nil then
		return cached ~= false and cached or nil
	end
	local path = noctalia.appIconPath(iconInput, sizePx * 2)
	iconCache[cacheKey] = path or false
	return path
end

local function launchSlot(index)
	local def = DEFAULTS[index]
	if not def then
		return
	end
	local cmd = getString("slot" .. tostring(index) .. "_cmd", def.cmd)
	if cmd ~= "" then
		noctalia.runAsync(cmd)
	end
end

local function renderPlaces()
	-- Static launcher: zero idle polling
	noctalia.setUpdateInterval(86400000)

	local iconSize = getInt("icon_size", 34)
	local iconRadius = math.min(getInt("icon_radius", 8), math.floor(iconSize / 2))
	local itemGap = getInt("item_gap", 10)
	local tilePadding = getInt("tile_padding", 8)
	local tileRadius = getInt("tile_radius", 10)
	local widgetWidth = getInt("widget_width", 180)
	local showTiles = getBool("show_tiles", false)
	local hoverEffect = getBool("hover_effect", true)
	local showLabels = getBool("show_labels", true)
	local fontSize = getInt("font_size", 16)
	local fontWeight = getString("font_weight", "semibold")
	local showShadow = getBool("show_shadow", true)

	local labelColor = resolveColor(getString("label_color", "primary"), "primary")
	local tileColor = resolveColor(getString("tile_color", "surface_container"), "surface_container")
	local fontFamily = resolveFont(getString("font_family", ""))

	local colChildren = {}

	for i = 1, 6 do
		local def = DEFAULTS[i]
		local prefix = "slot" .. tostring(i) .. "_"
		if getBool(prefix .. "enabled", true) then
			local labelText = getString(prefix .. "label", def.label)
			local iconQuery = getString(prefix .. "icon", def.icon)
			local iconPath = resolveAppIcon(iconQuery, iconSize)
			local isHovered = hoverEffect and (hoveredSlot == i)

			local iconNode
			if iconPath then
				iconNode = ui.image({
					path = iconPath,
					width = iconSize,
					height = iconSize,
					radius = iconRadius,
					fit = "contain",
				})
			else
				iconNode = ui.glyph({
					name = def.fallback,
					size = iconSize,
					color = labelColor,
				})
			end

			local tileChildren = { iconNode }
			if showLabels and labelText ~= "" then
				local lblProps = {
					text = labelText,
					fontSize = fontSize,
					fontWeight = fontWeight,
					color = labelColor,
					shadow = showShadow,
				}
				if fontFamily ~= "" then
					lblProps.fontFamily = fontFamily
				end
				table.insert(tileChildren, ui.label(lblProps))
			end

			local tileProps = {
				key = "slot-" .. tostring(i),
				gap = 12,
				padding = tilePadding,
				radius = tileRadius,
				align = "center",
				onClick = "clickSlot" .. tostring(i),
			}

			if showLabels then
				tileProps.width = widgetWidth
			end

			if hoverEffect then
				tileProps.onHover = "hoverSlot" .. tostring(i)
				if isHovered then
					tileProps.fill = tileColor
					tileProps.scale = showLabels and 1.03 or 1.08
				elseif showTiles then
					tileProps.fill = tileColor
				end
			elseif showTiles then
				tileProps.fill = tileColor
			end

			table.insert(colChildren, ui.row(tileProps, tileChildren))
		end
	end

	local rootProps = {
		gap = itemGap,
		align = showLabels and "stretch" or "center",
	}
	if showLabels then
		rootProps.width = widgetWidth
	end

	desktopWidget.render(ui.column(rootProps, colChildren))
end

local function setHover(index, entered)
	local active = (entered == true or entered == "true")
	local nextHover = active and index or nil
	if nextHover ~= hoveredSlot then
		hoveredSlot = nextHover
		renderPlaces()
	end
end

function clickSlot1() launchSlot(1) end
function clickSlot2() launchSlot(2) end
function clickSlot3() launchSlot(3) end
function clickSlot4() launchSlot(4) end
function clickSlot5() launchSlot(5) end
function clickSlot6() launchSlot(6) end

function hoverSlot1(entered) setHover(1, entered) end
function hoverSlot2(entered) setHover(2, entered) end
function hoverSlot3(entered) setHover(3, entered) end
function hoverSlot4(entered) setHover(4, entered) end
function hoverSlot5(entered) setHover(5, entered) end
function hoverSlot6(entered) setHover(6, entered) end

function update()
	renderPlaces()
end

function onConfigChanged()
	iconCache = {}
	fontCache = {}
	hoveredSlot = nil
	renderPlaces()
end
