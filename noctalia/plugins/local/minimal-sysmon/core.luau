-- Shared renderer for Minimal System Monitor (Graph, Bars, Minimal)

local M = {}

local MAX_SAMPLES = 30
local cpuHistory = { 0, 0 }
local ramHistory = { 0, 0 }
local loadedFontCache = {}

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
		if loadedFontCache[fontInput] == nil then
			local family = noctalia.loadFont(fontInput)
			loadedFontCache[fontInput] = family or ""
		end
		return loadedFontCache[fontInput]
	end
	return fontInput
end

local function makeLabel(props, fontFamily)
	local resolved = resolveFont(fontFamily)
	if resolved ~= "" then
		props.fontFamily = resolved
	end
	return ui.label(props)
end

local function clamp01(val)
	if val < 0 then
		return 0
	elseif val > 1 then
		return 1
	end
	return val
end

local function pushSample(history, normValue)
	table.insert(history, clamp01(normValue))
	while #history > MAX_SAMPLES do
		table.remove(history, 1)
	end
end

function M.render(mode, recordSample)
	noctalia.setUpdateInterval(2000)

	local showTemp = getBool("show_temp", true)
	local showDisk = getBool("show_disk", false)
	local showShadow = getBool("show_shadow", true)
	local fontSize = getInt("font_size", 14)
	local width = (mode == "minimal") and getInt("minimal_width", 200) or getInt("widget_width", 220)
	local primaryColor = resolveColor(getString("accent_color", "primary"), "primary")
	local mutedColor = resolveColor(getString("muted_color", "secondary"), "secondary")
	local trackColor = resolveColor(getString("track_color", "surface_container"), "surface_container")
	local fontFamily = getString("font_family", "")

	local stats = noctalia.systemStats()
	if stats == nil then
		desktopWidget.render(
			ui.row({ width = width, align = "center" }, {
				makeLabel({
					text = "SYSMON  DISABLED",
					fontSize = fontSize,
					fontWeight = "normal",
					color = mutedColor,
					shadow = showShadow,
				}, fontFamily),
			})
		)
		return
	end

	local cpuPct = (stats.cpu and stats.cpu.usagePercent) or 0
	local ramPct = (stats.ram and stats.ram.usagePercent) or 0
	local tempC = stats.cpu and stats.cpu.tempC or nil

	local diskPct = nil
	if showDisk then
		local disk = noctalia.diskStats("/")
		if disk and disk.usagePercent ~= nil then
			diskPct = disk.usagePercent
		end
	end

	if mode == "graph" and recordSample then
		pushSample(cpuHistory, cpuPct / 100)
		pushSample(ramHistory, ramPct / 100)
	end

	local cpuText = string.format("%d%%", math.floor(cpuPct + 0.5))
	local ramText = string.format("%d%%", math.floor(ramPct + 0.5))
	local tempText = tempC ~= nil and string.format("%d°C", math.floor(tempC + 0.5)) or nil
	local diskText = diskPct ~= nil and string.format("%d%%", math.floor(diskPct + 0.5)) or nil

	-- MINIMAL (Values Only)
	if mode == "minimal" then
		local cpuGroup = {
			makeLabel({ text = "CPU", fontSize = fontSize, fontWeight = "normal", color = mutedColor, shadow = showShadow }, fontFamily),
			makeLabel({ text = cpuText, fontSize = fontSize, fontWeight = "normal", color = primaryColor, shadow = showShadow }, fontFamily),
		}

		local ramGroup = {
			makeLabel({ text = "RAM", fontSize = fontSize, fontWeight = "normal", color = mutedColor, shadow = showShadow }, fontFamily),
			makeLabel({ text = ramText, fontSize = fontSize, fontWeight = "normal", color = primaryColor, shadow = showShadow }, fontFamily),
		}

		local rowItems = {
			ui.row({ gap = 6, align = "center" }, cpuGroup),
			ui.spacer({ flexGrow = 1 }),
			ui.row({ gap = 6, align = "center" }, ramGroup),
		}

		if showDisk and diskText ~= nil then
			table.insert(rowItems, ui.spacer({ flexGrow = 1 }))
			table.insert(
				rowItems,
				ui.row({ gap = 6, align = "center" }, {
					makeLabel({ text = "DSK", fontSize = fontSize, fontWeight = "normal", color = mutedColor, shadow = showShadow }, fontFamily),
					makeLabel({ text = diskText, fontSize = fontSize, fontWeight = "normal", color = primaryColor, shadow = showShadow }, fontFamily),
				})
			)
		end

		desktopWidget.render(ui.row({ width = width, align = "center" }, rowItems))
		return
	end

	-- PROGRESS BARS
	if mode == "bars" then
		local function metricRow(title, valueText, normVal, fillColor)
			return ui.column({ width = width, gap = 4 }, {
				ui.row({ width = width, align = "center" }, {
					makeLabel({ text = title, fontSize = fontSize, fontWeight = "normal", color = mutedColor, shadow = showShadow }, fontFamily),
					ui.spacer({ flexGrow = 1 }),
					makeLabel({ text = valueText, fontSize = fontSize, fontWeight = "normal", color = primaryColor, shadow = showShadow }, fontFamily),
				}),
				ui.progress({
					progress = clamp01(normVal),
					fill = fillColor,
					track = trackColor,
					radius = 3,
					width = width,
					height = 6,
				}),
			})
		end

		local cpuValueLabel = (showTemp and tempText ~= nil) and (cpuText .. "  " .. tempText) or cpuText

		local rows = {
			metricRow("CPU", cpuValueLabel, cpuPct / 100, primaryColor),
			metricRow("RAM", ramText, ramPct / 100, mutedColor),
		}

		if showDisk and diskPct ~= nil then
			table.insert(rows, metricRow("DSK", diskText, diskPct / 100, mutedColor))
		end

		desktopWidget.render(ui.column({ width = width, gap = 10 }, rows))
		return
	end

	-- LIVE GRAPH
	local headerLeft = {
		makeLabel({ text = "CPU", fontSize = fontSize, fontWeight = "normal", color = mutedColor, shadow = showShadow }, fontFamily),
		makeLabel({ text = cpuText, fontSize = fontSize, fontWeight = "normal", color = primaryColor, shadow = showShadow }, fontFamily),
	}
	if showTemp and tempText ~= nil then
		table.insert(headerLeft, makeLabel({ text = tempText, fontSize = fontSize, fontWeight = "normal", color = mutedColor, shadow = showShadow }, fontFamily))
	end

	local headerRight = {
		makeLabel({ text = "RAM", fontSize = fontSize, fontWeight = "normal", color = mutedColor, shadow = showShadow }, fontFamily),
		makeLabel({ text = ramText, fontSize = fontSize, fontWeight = "normal", color = primaryColor, shadow = showShadow }, fontFamily),
	}

	local graphChildren = {
		ui.row({ width = width, align = "center" }, {
			ui.row({ gap = 6, align = "center" }, headerLeft),
			ui.spacer({ flexGrow = 1 }),
			ui.row({ gap = 6, align = "center" }, headerRight),
		}),
		ui.graph({
			values = cpuHistory,
			values2 = ramHistory,
			color = primaryColor,
			color2 = mutedColor,
			lineWidth = 2,
			fillOpacity = 0.18,
			width = width,
			height = 54,
		}),
	}

	if showDisk and diskText ~= nil then
		table.insert(
			graphChildren,
			ui.row({ width = width, align = "center" }, {
				makeLabel({ text = "DSK", fontSize = math.max(10, fontSize - 2), fontWeight = "normal", color = mutedColor, shadow = showShadow }, fontFamily),
				ui.spacer({ flexGrow = 1 }),
				makeLabel({ text = diskText, fontSize = math.max(10, fontSize - 2), fontWeight = "normal", color = primaryColor, shadow = showShadow }, fontFamily),
			})
		)
	end

	desktopWidget.render(ui.column({ width = width, gap = 6 }, graphChildren))
end

return M
