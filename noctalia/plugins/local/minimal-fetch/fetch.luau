-- Minimalist Fastfetch / Home Profile Desktop Widget for Noctalia v5

local loadedFontCache = {}
local cachedUser = nil
local cachedHost = nil
local cachedOs = nil
local cachedWm = nil
local cachedInstallEpoch = nil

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

local function trim(s)
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

local function titleCaseFirst(s)
	if s == "" then
		return s
	end
	return string.upper(string.sub(s, 1, 1)) .. string.sub(s, 2)
end

local function loadStaticInfo()
	if cachedUser == nil then
		cachedUser = noctalia.getenv("USER") or "user"
	end

	if cachedHost == nil then
		local rawHost = noctalia.readFile("/etc/hostname")
		cachedHost = (rawHost and trim(rawHost) ~= "") and trim(rawHost) or "linux"
	end

	if cachedOs == nil then
		local osRelease = noctalia.readFile("/etc/os-release")
		local pretty = nil
		if osRelease then
			pretty = string.match(osRelease, 'PRETTY_NAME="([^"]+)"')
				or string.match(osRelease, "PRETTY_NAME=([^\n]+)")
				or string.match(osRelease, 'NAME="([^"]+)"')
		end
		cachedOs = pretty or "Linux"
	end

	if cachedWm == nil then
		local wm = noctalia.getenv("XDG_CURRENT_DESKTOP")
			or noctalia.getenv("XDG_SESSION_DESKTOP")
			or noctalia.getenv("DESKTOP_SESSION")
			or ""
		wm = trim(string.match(wm, "^([^:]+)") or wm)
		cachedWm = (wm ~= "") and titleCaseFirst(wm) or "Wayland"
	end

	if cachedInstallEpoch == nil then
		local pacmanLog = noctalia.readFile("/var/log/pacman.log")
		if pacmanLog then
			local head = string.sub(pacmanLog, 1, 128)
			local y, m, d = string.match(head, "(%d%d%d%d)%-(%d%d)%-(%d%d)")
			if y and m and d then
				cachedInstallEpoch = os.time({
					year = tonumber(y),
					month = tonumber(m),
					day = tonumber(d),
					hour = 0,
					min = 0,
					sec = 0,
				})
			else
				cachedInstallEpoch = false
			end
		else
			cachedInstallEpoch = false
		end
	end
end

local function readUptime()
	local raw = noctalia.readFile("/proc/uptime")
	if not raw then
		return "unknown"
	end
	local totalSec = tonumber(string.match(raw, "^(%d+)"))
	if not totalSec then
		return "unknown"
	end

	local days = math.floor(totalSec / 86400)
	local hours = math.floor((totalSec % 86400) / 3600)
	local mins = math.floor((totalSec % 3600) / 60)

	local parts = {}
	if days > 0 then
		table.insert(parts, string.format("%dd", days))
	end
	if hours > 0 or days > 0 then
		table.insert(parts, string.format("%dh", hours))
	end
	table.insert(parts, string.format("%dm", mins))

	return table.concat(parts, " ")
end

local function formatOsAge()
	if not cachedInstallEpoch then
		return "unknown"
	end
	local days = math.max(0, math.floor((os.time() - cachedInstallEpoch) / 86400))
	if days == 1 then
		return "1 day"
	end
	return string.format("%d days", days)
end

local function resolveAvatarPath()
	local custom = getString("avatar_path", "")
	if custom ~= "" then
		return custom
	end
	local shellAvatar = noctalia.getSetting("shell.avatar_path")
	if type(shellAvatar) == "string" and shellAvatar ~= "" then
		return shellAvatar
	end
	return "~/.face"
end

local function renderFetch()
	noctalia.setUpdateInterval(30000)
	loadStaticInfo()

	local avatarPath = resolveAvatarPath()
	local avatarSize = getInt("avatar_size", 88)
	local avatarRadius = math.min(getInt("avatar_radius", 44), math.floor(avatarSize / 2))
	local borderWidth = getInt("avatar_border_width", 2)

	local showUserHost = getBool("show_user_host", false)
	local showOs = getBool("show_os", true)
	local showWm = getBool("show_wm", true)
	local showOsAge = getBool("show_os_age", true)
	local showUptime = getBool("show_uptime", true)
	local showDatetime = getBool("show_datetime", true)
	local datetimePill = getBool("datetime_pill", true)
	local use24h = getBool("use_24h", true)
	local showShadow = getBool("show_shadow", true)

	local fontSize = getInt("font_size", 13)
	local titleSize = math.floor(fontSize * 1.55)
	local primaryColor = resolveColor(getString("accent_color", "primary"), "primary")
	local mutedColor = resolveColor(getString("muted_color", "secondary"), "secondary")
	local pillBgColor = resolveColor(getString("pill_bg_color", "surface_container"), "surface_container")
	local fontFamily = getString("font_family", "")

	local infoLines = {
		makeLabel({
			text = cachedUser,
			fontSize = titleSize,
			fontWeight = "bold",
			color = primaryColor,
			shadow = showShadow,
		}, fontFamily),
	}

	if showUserHost then
		table.insert(
			infoLines,
			makeLabel({
				text = cachedUser .. "@" .. cachedHost,
				fontSize = fontSize,
				fontWeight = "normal",
				color = mutedColor,
				shadow = showShadow,
			}, fontFamily)
		)
	end

	if showOs then
		table.insert(
			infoLines,
			makeLabel({
				text = "OS  -  " .. cachedOs,
				fontSize = fontSize,
				fontWeight = "normal",
				color = mutedColor,
				shadow = showShadow,
			}, fontFamily)
		)
	end

	if showWm then
		table.insert(
			infoLines,
			makeLabel({
				text = "WM  -  " .. cachedWm,
				fontSize = fontSize,
				fontWeight = "normal",
				color = mutedColor,
				shadow = showShadow,
			}, fontFamily)
		)
	end

	if showOsAge then
		table.insert(
			infoLines,
			makeLabel({
				text = "OS Age  -  " .. formatOsAge(),
				fontSize = fontSize,
				fontWeight = "normal",
				color = mutedColor,
				shadow = showShadow,
			}, fontFamily)
		)
	end

	if showUptime then
		table.insert(
			infoLines,
			makeLabel({
				text = "Uptime  -  " .. readUptime(),
				fontSize = fontSize,
				fontWeight = "normal",
				color = mutedColor,
				shadow = showShadow,
			}, fontFamily)
		)
	end

	if showDatetime then
        local dtStr = os.date("%A, %d/%m")
        
		if datetimePill then
			table.insert(
				infoLines,
				ui.row({
					background = pillBgColor,
					border = mutedColor,
					borderWidth = 1,
					radius = 8,
					padding = 4,
					align = "center",
				}, {
					ui.spacer({ width = 4 }),
					makeLabel({
						text = dtStr,
						fontSize = fontSize,
						fontWeight = "normal",
						color = primaryColor,
						shadow = false,
					}, fontFamily),
					ui.spacer({ width = 4 }),
				})
			)
		else
			table.insert(
				infoLines,
				makeLabel({
					text = dtStr,
					fontSize = fontSize,
					fontWeight = "normal",
					color = mutedColor,
					shadow = showShadow,
				}, fontFamily)
			)
		end
	end

	local avatarProps = {
		path = avatarPath,
		width = avatarSize,
		height = avatarSize,
		radius = avatarRadius,
		fit = "cover",
	}
	if borderWidth > 0 then
		avatarProps.border = primaryColor
		avatarProps.borderWidth = borderWidth
	end

	desktopWidget.render(
		ui.row({ gap = 16, align = "center" }, {
			ui.image(avatarProps),
			ui.column({ gap = 4, align = "start" }, infoLines),
		})
	)
end

function update()
	renderFetch()
end

function onConfigChanged()
	renderFetch()
end
