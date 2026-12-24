-- The most local variables any function of a Lua file has in scope at once, from luac's listing (each local's
-- first and last instruction). Lua 5.4 refuses to load a function with more than 200 (LUAI_MAXVARS), and a
-- main chunk's top-level locals and those of a do-block still open add up. SpeedrunKit's main.lua is close.
-- Run from the repo's root (compose.yaml: docker compose run --rm locals [files]): every mod's scripts by
-- default. Prints each file's peak and its function; fails if a function is at the limit or a file doesn't parse.

local LIMIT, NEAR = 200, 190

local Files = { ... }
if #Files == 0 then
    local Find = io.popen("find . -name '*.lua' -not -path './.claude/*' -not -path './.git/*' -not -path './tools/*' | sort")
    for File in Find:lines() do Files[#Files + 1] = File end
    Find:close()
end

-- The peak of a function's locals: the most whose [first, last) instruction ranges overlap.
local function Peak(Ranges)
    local Events = {}
    for _, R in ipairs(Ranges) do
        Events[#Events + 1] = { R[1], 1 }
        Events[#Events + 1] = { R[2], -1 }
    end
    table.sort(Events, function(A, B)
        if A[1] ~= B[1] then return A[1] < B[1] end
        return A[2] < B[2] -- a local that ends at an instruction is gone before one that starts there
    end)
    local Count, Most = 0, 0
    for _, E in ipairs(Events) do
        Count = Count + E[2]
        if Count > Most then Most = Count end
    end
    return Most
end

local Failed = 0
for _, File in ipairs(Files) do
    local Listing = io.popen("luac5.4 -l -l -p '" .. File:gsub("'", "'\\''") .. "' 2>&1")
    local Text = Listing:read("a")
    Listing:close()
    if Text:find("^luac5%.4:") then
        print(File .. ": does not load: " .. Text:gsub("\n", " "))
        Failed = Failed + 1
    else
        local Best, Where, Function, Ranges = 0, "?", nil, nil
        local function Close()
            if Ranges then
                local N = Peak(Ranges)
                if N > Best then Best, Where = N, Function end
            end
            Ranges = nil
        end
        for Line in Text:gmatch("[^\n]+") do
            local Header = Line:match("^main <([^>]+)>") or Line:match("^function <([^>]+)>")
            if Header then
                Close()
                Function = Line:match("^main") and "the main chunk" or ("the function at " .. Header)
            elseif Line:match("^locals %(%d+%) for ") then
                Ranges = {}
            elseif Line:match("^upvalues %(") or Line:match("^constants %(") then
                Close()
            elseif Ranges then
                local First, Last = Line:match("^%s+%d+%s+.-%s+(%d+)%s+(%d+)%s*$")
                if First then Ranges[#Ranges + 1] = { tonumber(First), tonumber(Last) } end
            end
        end
        Close()
        local Mark = Best >= LIMIT and "  AT LUA'S LIMIT" or (Best >= NEAR and "  near Lua's limit of 200" or "")
        print(Best == 0 and (File .. ": no locals") or string.format("%s: at most %d locals at once, in %s%s", File, Best, Where, Mark))
        if Best >= LIMIT then Failed = Failed + 1 end
    end
end
os.exit(Failed == 0 and 0 or 1)
