#!/usr/bin/env lua
-- midori-fetch.lua - A fastfetch alternative in Lua
-- Works with Lua 5.1, 5.2, 5.3, 5.4, 5.5

local M = {}

-- Color codes
local COLORS = {
    reset = "\27[0m",
    bold = "\27[1m",
    red = "\27[31m",
    green = "\27[32m",
    yellow = "\27[33m",
    blue = "\27[34m",
    magenta = "\27[35m",
    cyan = "\27[36m",
    white = "\27[37m"
}

-- Read file contents, return first line or entire file
local function readFile(path, allLines)
    local file = io.open(path, "r")
    if not file then return nil end
    if allLines then
        local lines = {}
        for line in file:lines() do
            table.insert(lines, line)
        end
        file:close()
        return lines
    else
        local content = file:read("*l")
        file:close()
        return content
    end
end

-- Run command and capture output
local function runCmd(cmd)
    local handle = io.popen(cmd .. " 2>/dev/null")
    if not handle then return nil end
    local result = handle:read("*a"):gsub("\n", "")
    handle:close()
    return result ~= "" and result or nil
end

-- Get OS info from os-release
function M.getOS()
    local file = io.open("/etc/os-release", "r")
    if file then
        for line in file:lines() do
            local pretty = line:match('PRETTY_NAME="(.+)"')
            if pretty then
                file:close()
                return pretty
            end
        end
        file:close()
    end
    return runCmd("uname -s") or "Unknown"
end

-- Get kernel version
function M.getKernel()
    return readFile("/proc/sys/kernel/osrelease") or runCmd("uname -r") or "Unknown"
end

-- Get hostname
function M.getHost()
    return readFile("/etc/hostname") or runCmd("hostname") or "Unknown"
end

-- Get uptime
function M.getUptime()
    local uptime = readFile("/proc/uptime")
    if uptime then
        local seconds = tonumber(uptime:match("[%d%.]+"))
        if seconds then
            local days = math.floor(seconds / 86400)
            local hours = math.floor((seconds % 86400) / 3600)
            local mins = math.floor((seconds % 3600) / 60)
            if days > 0 then
                return string.format("%d days, %d hours, %d mins", days, hours, mins)
            else
                return string.format("%d hours, %d mins", hours, mins)
            end
        end
    end
    return "Unknown"
end

-- Get CPU info
function M.getCPU()
    local file = io.open("/proc/cpuinfo", "r")
    if file then
        for line in file:lines() do
            local model = line:match("model name%s*:%s*(.+)")
            if model then
                file:close()
                model = model:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
                model = model:gsub("[%(%)%s]*(R|TM)[%(%)%s]*", "")
                return model
            end
        end
        file:close()
    end
    return "Unknown"
end

-- Get CPU cores
function M.getCores()
    local cores = runCmd("nproc")
    return cores and cores .. " cores" or "Unknown"
end

-- Get GPU info (requires lspci)
function M.getGPU()
    local gpu = runCmd("lspci | grep -i 'vga\\|3d\\|display' | head -1 | sed 's/.*: //'")
    if gpu then
        gpu = gpu:gsub("^%s+", ""):gsub("%s+$", "")
        gpu = gpu:gsub("[%(%)%s]*(Corporation|Inc%.)[%(%)%s]*", "")
        return gpu
    end
    return "Unknown"
end

-- Get memory usage
function M.getMemory()
    local file = io.open("/proc/meminfo", "r")
    if not file then return "Unknown" end
    
    local total, free, available = 0, 0, 0
    for line in file:lines() do
        local key, value = line:match("(%w+):%s+(%d+)")
        if key and value then
            if key == "MemTotal" then total = tonumber(value) end
            if key == "MemFree" then free = tonumber(value) end
            if key == "MemAvailable" then available = tonumber(value) end
        end
    end
    file:close()
    
    if total > 0 then
        local used = total - (available > 0 and available or free)
        local gbUsed = string.format("%.1f", used / 1048576)
        local gbTotal = string.format("%.1f", total / 1048576)
        return string.format("%sGiB / %sGiB", gbUsed, gbTotal)
    end
    return "Unknown"
end

-- Get shell
function M.getShell()
    local shell = os.getenv("SHELL")
    return shell and shell:match("/([^/]+)$") or "Unknown"
end

-- Get DE/WM
function M.getDEWM()
    local desktop = os.getenv("XDG_CURRENT_DESKTOP") or os.getenv("DESKTOP_SESSION")
    if desktop then return desktop end
    
    local wms = {"awesome", "i3", "sway", "bspwm", "dwm", "openbox", "hyprland"}
    for _, w in ipairs(wms) do
        if runCmd("pgrep -x " .. w) then return w end
    end
    return "Unknown"
end

-- Get disk usage for root
function M.getDisk()
    local df = runCmd("df -h / | tail -1")
    if df then
        local used, total, perc = df:match("(%d+[A-Z])%s+(%d+[A-Z])%s+(%d+%%)")
        if used and total then
            return string.format("%s / %s (%s)", used, total, perc or "?")
        end
    end
    return "Unknown"
end

-- Get terminal
function M.getTerminal()
    return os.getenv("TERM") or os.getenv("TERM_PROGRAM") or "Unknown"
end

-- Get username
function M.getUser()
    return os.getenv("USER") or "Unknown"
end

-- Read ASCII art file
local function readAsciiArt(filepath)
    if not filepath then return nil, 0 end
    local file = io.open(filepath, "r")
    if not file then return nil, 0 end
    local lines = {}
    local maxLen = 0
    for line in file:lines() do
        local strippedLen = line:gsub("\27%[[%d;]+m", ""):len()
        if strippedLen > maxLen then maxLen = strippedLen end
        table.insert(lines, line)
    end
    file:close()
    return lines, maxLen
end

-- Pad string to width
local function padToWidth(str, width)
    local strippedLen = str:gsub("\27%[[%d;]+m", ""):len()
    return str .. string.rep(" ", math.max(0, width - strippedLen))
end

-- Color label
local function colorLabel(label)
    return COLORS.cyan .. COLORS.bold .. label .. COLORS.reset
end

-- Main display function
function M.display(asciiFile)
    local info = {
        { label = "OS", value = M.getOS() },
        { label = "Host", value = M.getHost() },
        { label = "Kernel", value = M.getKernel() },
        { label = "Uptime", value = M.getUptime() },
        { label = "Shell", value = M.getShell() },
        { label = "DE/WM", value = M.getDEWM() },
        { label = "Terminal", value = M.getTerminal() },
        { label = "CPU", value = M.getCPU() },
        { label = "Cores", value = M.getCores() },
        { label = "GPU", value = M.getGPU() },
        { label = "Memory", value = M.getMemory() },
        { label = "Disk", value = M.getDisk() }
    }
    
    local asciiLines, asciiWidth = readAsciiArt(asciiFile)
    
    if not asciiLines then
        print(COLORS.magenta .. COLORS.bold .. " " .. M.getUser() .. "@" .. M.getHost() .. COLORS.reset)
        print(COLORS.white .. " " .. string.rep("-", (#M.getUser() + #M.getHost() + 1)) .. COLORS.reset)
        for _, item in ipairs(info) do
            print(string.format("  %s: %s", colorLabel(item.label), COLORS.white .. item.value .. COLORS.reset))
        end
        return
    end
    
    local header = COLORS.magenta .. COLORS.bold .. M.getUser() .. "@" .. M.getHost() .. COLORS.reset
    print(" " .. header)
    print(COLORS.white .. " " .. string.rep("-", #M.getUser() + #M.getHost() + 1) .. COLORS.reset)
    
    local maxLines = math.max(#asciiLines, #info)
    for i = 1, maxLines do
        local asciiPart = ""
        local infoPart = ""
        
        if asciiLines[i] then
            asciiPart = " " .. padToWidth(asciiLines[i], asciiWidth)
        else
            asciiPart = " " .. string.rep(" ", asciiWidth)
        end
        
        if info[i] then
            infoPart = string.format("  %s: %s", colorLabel(info[i].label), COLORS.white .. info[i].value .. COLORS.reset)
        end
        
        print(asciiPart .. infoPart)
    end
    
    print("")
    io.write("  ")
    for i = 30, 37 do
        io.write(string.format("\27[%dm▓▓\27[0m", i))
    end
    print("")
end

-- CLI entry point using global arg table (works in all Lua versions)
local function main(cliArgs)
    local asciiFile = nil
    
    for _, argVal in ipairs(cliArgs) do
        if argVal == "-h" or argVal == "--help" then
            print("Usage: midori-fetch.lua [ascii_file]")
            print("  ascii_file: Path to ASCII art file to display")
            print("  -h, --help: Show this help")
            os.exit(0)
        else
            asciiFile = argVal
        end
    end
    
    M.display(asciiFile)
end

-- Execute as script - use global 'arg' table which exists in all Lua versions
-- when run from command line
if arg then
    local cliArgs = {}
    for i = 1, #arg do
        cliArgs[i] = arg[i]
    end
    main(cliArgs)
end

return M

