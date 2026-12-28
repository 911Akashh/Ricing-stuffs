-- Wallcraft Vertical Carousel Panel: 5-card tiered coverflow (instant preview, transition on apply)

local store = require("./store.luau")

local state = nil
local library = {}
local cursor = 1
local hoveredSlot = nil -- "-2" | "-1" | "0" | "1" | "2" | nil
local isOpen = false

local function wrapIndex(idx, total)
	if total <= 0 then
		return 1
	end
	return ((idx - 1) % total) + 1
end

local function reloadData(jumpToActive)
	state = store.loadState()
	library = store.loadLibrary()
	if #library == 0 then
		cursor = 1
		return
	end
	if jumpToActive and state and state.current ~= "" then
		for i, p in ipairs(library) do
			if p == state.current then
				cursor = i
				return
			end
		end
	end
	cursor = wrapIndex(cursor, #library)
end

local function makeLabel(props, fontFamily)
	if fontFamily and fontFamily ~= "" then
		props.fontFamily = fontFamily
	end
	return ui.label(props)
end

local function renderCarousel()
	if not isOpen then
		return
	end
	if not state then
		reloadData(true)
	end

	-- Proportional 16:9 sizing: biggest (100%) -> small (66%) -> smallest (42%)
	local centerW = store.getInt("center_width", 224)
	local centerH = math.floor(centerW * 9 / 16)

	local midW = math.floor(centerW * 0.66)
	local midH = math.floor(midW * 9 / 16)

	local farW = math.floor(centerW * 0.42)
	local farH = math.floor(farW * 9 / 16)

	local radius = store.getInt("card_radius", 10)
	local gap = store.getInt("card_gap", 6)
	local midOpacity = store.getInt("mid_opacity_percent", 60) / 100
	local farOpacity = store.getInt("outer_opacity_percent", 32) / 100

	local showProgress = store.getBool("show_progress_bar", true)
	local showHints = store.getBool("show_hints", true)
	local hoverFx = store.getBool("hover_effect", true)

	local primary = store.resolveColor(store.getString("accent_color", "primary"), "primary")
	local muted = store.resolveColor(store.getString("muted_color", "secondary"), "secondary")
	local surface = store.resolveColor(store.getString("surface_color", "surface_container"), "surface_container")
	local fontFamily = store.resolveFont(store.getString("font_family", ""))

	local innerW = centerW + 16

	-- Empty state
	if #library == 0 then
		panel.render(
			ui.column({ width = innerW, padding = 10, gap = 8, align = "center" }, {
				ui.glyph({ name = "photo-off", size = 30, color = muted }),
				makeLabel({ text = "No wallpapers found", fontSize = 14, fontWeight = "semibold", color = primary }, fontFamily),
				ui.button({ text = "Scan Library", glyph = "refresh", variant = "default", onClick = "onRescan" }),
			})
		)
		return
	end

	local total = #library
	local curPath = library[cursor]
	local isActive = (curPath == state.current)

	-- Pre-warm one step beyond the visible 5 cards for zero-lag arrow browsing
	if total > 5 then
		store.getThumbOrQueue(library[wrapIndex(cursor - 3, total)])
		store.getThumbOrQueue(library[wrapIndex(cursor + 3, total)])
	end

	local function makeSideCard(offset, w, h, baseOpacity, rad)
		local slotKey = tostring(offset)
		local idx = wrapIndex(cursor + offset, total)
		local thumb = store.getThumbOrQueue(library[idx], renderCarousel)
		local isHov = hoverFx and (hoveredSlot == slotKey)

		local props = {
			key = "vslot-" .. slotKey,
			width = w,
			height = h,
			radius = rad,
			opacity = isHov and math.min(1.0, baseOpacity + 0.35) or baseOpacity,
			onClick = function()
				cursor = idx
				renderCarousel()
			end,
		}

		if isHov then
			props.scale = 1.04
			props.border = muted
			props.borderWidth = 1
		end

		if hoverFx then
			props.onHover = function(entered)
				local active = (entered == true or entered == "true")
				local nextH = active and slotKey or nil
				if nextH ~= hoveredSlot then
					hoveredSlot = nextH
					renderCarousel()
				end
			end
		end

		return ui.row(props, {
			ui.image({
				path = thumb,
				width = w,
				height = h,
				radius = rad,
				fit = "cover",
			}),
		})
	end

	local curThumb = store.getThumbOrQueue(curPath, renderCarousel)
	local centerHover = hoverFx and (hoveredSlot == "0")

	local centerProps = {
		key = "vslot-0",
		width = centerW,
		height = centerH,
		radius = radius,
		border = primary,
		borderWidth = 2,
		onClick = "onApplyCurrent",
	}
	if centerHover then
		centerProps.scale = 1.015
	end
	if hoverFx then
		centerProps.onHover = function(entered)
			local active = (entered == true or entered == "true")
			local nextH = active and "0" or nil
			if nextH ~= hoveredSlot then
				hoveredSlot = nextH
				renderCarousel()
			end
		end
	end

	local centerCard = ui.row(centerProps, {
		ui.image({
			path = curThumb,
			width = centerW,
			height = centerH,
			radius = radius,
			fit = "cover",
		}),
	})

	-- Build vertical stack (up to 5 unique cards: -2, -1, 0, +1, +2)
	local stack = {}
	local midRad = math.max(4, radius - 2)
	local farRad = math.max(4, radius - 4)

	if total >= 5 then
		table.insert(stack, makeSideCard(-2, farW, farH, farOpacity, farRad))
	end
	if total >= 3 then
		table.insert(stack, makeSideCard(-1, midW, midH, midOpacity, midRad))
	end

	table.insert(stack, centerCard)

	if total >= 2 then
		table.insert(stack, makeSideCard(1, midW, midH, midOpacity, midRad))
	end
	if total >= 5 then
		table.insert(stack, makeSideCard(2, farW, farH, farOpacity, farRad))
	end

	-- Footer: Status/Apply Pill + Progress Bar + Counter + Hints
	local meta = {}

	local pillProps = {
		gap = 6,
		padding = 4,
		radius = 999,
		fill = surface,
		align = "center",
		onClick = "onApplyCurrent",
	}
	if isActive then
		pillProps.border = primary
		pillProps.borderWidth = 1
	end

	table.insert(
		meta,
		ui.row(pillProps, {
			ui.spacer({ width = 4 }),
			ui.glyph({
				name = isActive and "check" or "sparkles",
				size = 12,
				color = isActive and primary or muted,
			}),
			makeLabel({
				text = isActive and "ACTIVE" or "APPLY",
				fontSize = 11,
				fontWeight = "bold",
				color = isActive and primary or muted,
			}, fontFamily),
			ui.spacer({ width = 4 }),
		})
	)

	if showProgress then
		table.insert(
			meta,
			ui.progress({
				progress = cursor / total,
				fill = primary,
				track = surface,
				width = math.floor(centerW * 0.55),
				height = 3,
				radius = 2,
			})
		)
	end

	table.insert(
		meta,
		makeLabel({
			text = string.format("%d / %d", cursor, total),
			fontSize = 11,
			color = muted,
		}, fontFamily)
	)

	if showHints then
		table.insert(
			meta,
			ui.row({ gap = 8, align = "center" }, {
				makeLabel({ text = "↑ ↓ browse", fontSize = 10, color = muted }, fontFamily),
				makeLabel({ text = "·", fontSize = 10, color = muted }, fontFamily),
				makeLabel({ text = "Enter apply", fontSize = 10, color = muted }, fontFamily),
				makeLabel({ text = "·", fontSize = 10, color = muted }, fontFamily),
				makeLabel({ text = "Esc close", fontSize = 10, color = muted }, fontFamily),
			})
		)
	end

	panel.render(
		ui.column({ width = innerW, gap = 8, padding = 10, align = "center" }, {
			ui.column({ gap = gap, align = "center" }, stack),
			ui.column({ gap = 5, align = "center" }, meta),
		})
	)
end

-- ================= ACTIONS & KEYBOARD =================

function onStepPrev()
	if #library > 1 then
		cursor = wrapIndex(cursor - 1, #library)
		renderCarousel()
	end
end

function onStepNext()
	if #library > 1 then
		cursor = wrapIndex(cursor + 1, #library)
		renderCarousel()
	end
end

function onApplyCurrent()
	local target = library[cursor]
	if target then
		store.applyWallpaper(target, state)
		renderCarousel()
	end
end

function onRescan()
	store.scanLibraryAsync(function()
		reloadData(true)
		renderCarousel()
	end)
end

function onKey(chord, pressed)
	if pressed == false or pressed == "false" then
		return
	end
	if chord == "Up" or chord == "k" then
		onStepPrev()
	elseif chord == "Down" or chord == "j" then
		onStepNext()
	elseif chord == "Return" then
		onApplyCurrent()
	elseif chord == "r" then
		onRescan()
	end
end

function onOpen()
	isOpen = true
	hoveredSlot = nil
	reloadData(true)
	if #library == 0 then
		store.scanLibraryAsync(function()
			reloadData(true)
			renderCarousel()
		end)
	end
	renderCarousel()
end

function onClose()
	isOpen = false
	hoveredSlot = nil
end

function onConfigChanged()
	reloadData(false)
	renderCarousel()
end
