-- Wallcraft Store: Fast library indexing and on-demand cached thumbnails

local M = {}

local fontCache = {}
local thumbPending = {}
local activeThumbJobs = 0
local MAX_CONCURRENT_THUMBS = 3
local scanningNow = false

function M.getBool(key, fallback)
	local v = noctalia.getConfig(key)
	if v == nil then
		return fallback
	end
	return v
end

function M.getString(key, fallback)
	local v = noctalia.getConfig(key)
	if v == nil or v == "" then
		return fallback
	end
	return v
end

function M.getInt(key, fallback)
	local v = noctalia.getConfig(key)
	if v == nil then
		return fallback
	end
	return v
end

function M.resolveColor(val, fallback)
	if val == nil or val == "" then
		val = fallback
	end
	if string.sub(val, 1, 1) == "#" then
		return val
	end
	return noctalia.getColor(val) or val
end

function M.resolveFont(fontInput)
	if not fontInput or fontInput == "" then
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

function M.trim(s)
	return (string.gsub(s or "", "^%s*(.-)%s*$", "%1"))
end

function M.expandHome(path)
	if not path or path == "" then
		return ""
	end
	if string.sub(path, 1, 2) == "~/" then
		local home = noctalia.getenv("HOME") or ""
		return home .. string.sub(path, 2)
	end
	return path
end

function M.shellQuote(s)
	return "'" .. string.gsub(s or "", "'", "'\\''") .. "'"
end

local function hashKey(str)
	local h = 5381
	for i = 1, #str do
		h = ((h * 33) + string.byte(str, i)) % 2147483647
	end
	return string.format("%08x", h)
end

function M.dataDir()
	local d = noctalia.pluginDataDir()
	if d and d ~= "" then
		return d
	end
	local home = noctalia.getenv("HOME") or "/tmp"
	return home .. "/.local/share/noctalia/plugin-data/local-wallcraft"
end

function M.thumbDir()
	local home = noctalia.getenv("HOME") or "/tmp"
	return home .. "/.cache/noctalia/wallcraft-thumbs"
end

function M.indexPath()
	return M.dataDir() .. "/library.txt"
end

function M.statePath()
	return M.dataDir() .. "/state.txt"
end

function M.activeWallpaperPath()
	local out = noctalia.focusedOutputName()
	if out then
		local p = noctalia.wallpaperPath(out)
		if p and p ~= "" then
			return p
		end
	end
	local outputs = noctalia.outputs()
	if outputs and #outputs > 0 then
		local p = noctalia.wallpaperPath(outputs[1].name)
		if p and p ~= "" then
			return p
		end
	end
	return ""
end

function M.loadState()
	local st = { current = "" }
	local raw = noctalia.readFile(M.statePath())
	if raw and raw ~= "" then
		local cur = string.match(raw, "CUR|([^\r\n]+)")
		if cur then
			st.current = cur
		end
	end
	local live = M.activeWallpaperPath()
	if live ~= "" then
		st.current = live
	end
	return st
end

function M.saveState(st)
	noctalia.writeFile(M.statePath(), "CUR|" .. (st.current or "") .. "\n")
end

function M.configuredDirs()
	local raw = M.getString("wallpaper_dirs", "")
	local dirs = {}
	if raw ~= "" then
		for part in string.gmatch(raw, "[^,]+") do
			local d = M.expandHome(M.trim(part))
			if d ~= "" then
				table.insert(dirs, d)
			end
		end
	end
	if #dirs == 0 then
		local nativeDir = noctalia.wallpaperDirectory()
		if nativeDir and nativeDir ~= "" then
			table.insert(dirs, M.expandHome(nativeDir))
		end
	end
	if #dirs == 0 then
		local home = noctalia.getenv("HOME") or ""
		if home ~= "" then
			table.insert(dirs, home .. "/Pictures/Wallpapers")
		end
	end
	return dirs
end

function M.scanLibraryAsync(onDone)
	if scanningNow then
		return false
	end
	scanningNow = true

	local dirs = M.configuredDirs()
	local quoted = {}
	for _, d in ipairs(dirs) do
		table.insert(quoted, M.shellQuote(d))
	end

	local cmd = string.format(
		"mkdir -p %s %s && find %s -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.bmp' -o -iname '*.gif' \\) 2>/dev/null | sort -u > %s",
		M.shellQuote(M.dataDir()),
		M.shellQuote(M.thumbDir()),
		table.concat(quoted, " "),
		M.shellQuote(M.indexPath())
	)

	noctalia.runAsync(cmd, function()
		scanningNow = false
		if onDone then
			onDone()
		end
	end)
	return true
end

function M.loadLibrary()
	local raw = noctalia.readFile(M.indexPath())
	if not raw or raw == "" then
		return {}
	end

	local excl = {}
	for pat in string.gmatch(M.getString("exclude_patterns", ""), "[^,]+") do
		local t = string.lower(M.trim(pat))
		if t ~= "" then
			table.insert(excl, t)
		end
	end

	local items = {}
	for line in string.gmatch(raw, "[^\r\n]+") do
		if line ~= "" then
			local blocked = false
			if #excl > 0 then
				local lower = string.lower(line)
				for _, pat in ipairs(excl) do
					if string.find(lower, pat, 1, true) then
						blocked = true
						break
					end
				end
			end
			if not blocked then
				table.insert(items, line)
			end
		end
	end
	return items
end

function M.applyWallpaper(path, st)
	if not path or path == "" then
		return false
	end
	st = st or M.loadState()
	noctalia.setWallpaper(path)
	st.current = path
	M.saveState(st)
	return true
end

function M.switchRelative(delta)
	local st = M.loadState()
	local lib = M.loadLibrary()
	if #lib == 0 then
		noctalia.runAsync((delta < 0) and "noctalia msg wallpaper-previous" or "noctalia msg wallpaper-next")
		return nil
	end
	local idx = 1
	for i, p in ipairs(lib) do
		if p == st.current then
			idx = i
			break
		end
	end
	local nextIdx = ((idx - 1 + delta) % #lib) + 1
	M.applyWallpaper(lib[nextIdx], st)
	return lib[nextIdx]
end

function M.getThumbOrQueue(imgPath, onReady)
	if not imgPath or imgPath == "" then
		return ""
	end
	local tPath = M.thumbDir() .. "/" .. hashKey(imgPath) .. ".jpg"
	local probe = noctalia.readFile(tPath)
	if probe and #probe > 0 then
		return tPath
	end

	if not thumbPending[tPath] and activeThumbJobs < MAX_CONCURRENT_THUMBS then
		thumbPending[tPath] = true
		activeThumbJobs += 1
		local qSrc = M.shellQuote(imgPath)
		local qDst = M.shellQuote(tPath)
		local qDir = M.shellQuote(M.thumbDir())
		local cmd = string.format(
			"mkdir -p %s && (command -v magick >/dev/null 2>&1 && magick %s'[0]' -auto-orient -thumbnail '512x288^' -gravity center -extent 512x288 -quality 85 %s || (command -v ffmpeg >/dev/null 2>&1 && ffmpeg -y -loglevel error -i %s -vf 'scale=512:288:force_original_aspect_ratio=increase,crop=512:288' -frames:v 1 -q:v 4 %s))",
			qDir,
			qSrc,
			qDst,
			qSrc,
			qDst
		)
		noctalia.runAsync(cmd, function()
			activeThumbJobs = math.max(0, activeThumbJobs - 1)
			thumbPending[tPath] = nil
			if onReady then
				onReady()
			end
		end)
	end

	return imgPath
end

return M
