package.path = package.path .. ";" .. debug.getinfo(1, "S").source:match("^@(.+)/") .. "/midorifetch_lib.lua"
local midoriFetchlib = require("midorifetch_lib")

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
    
    midoriFetchlib.display(asciiFile)
end

if arg then
    local cliArgs = {}
    for i = 1, #arg do
        cliArgs[i] = arg[i]
    end
    main(cliArgs)
end

