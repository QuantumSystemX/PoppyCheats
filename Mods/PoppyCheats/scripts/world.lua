local M = {}

local function valid(obj)
    return obj ~= nil and obj.IsValid and obj:IsValid()
end

local function lower(value)
    return string.lower(tostring(value or ""))
end

local function actorName(actor)
    local ok, value = pcall(function() return actor:GetFullName() end)
    return ok and tostring(value) or nil
end

local function location(actor)
    local ok, value = pcall(function() return actor:K2_GetActorLocation() end)
    if ok and value then return value end
    return nil
end

local function distance(a, b)
    local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function M.Scan(keywords, maxResults)
    keywords = keywords or {}
    maxResults = maxResults or 100
    local found, printed = 0, 0
    local ok, actors = pcall(function() return FindAllOf("Actor") end)
    if not ok or not actors then
        print("[PoppyCheats] World scan unavailable: FindAllOf(Actor) failed\n")
        return 0
    end
    for _, actor in pairs(actors) do
        if valid(actor) then
            local name = actorName(actor)
            if name then
                local candidate = lower(name)
                local matches = #keywords == 0
                for _, word in ipairs(keywords) do
                    if string.find(candidate, lower(word), 1, true) then matches = true; break end
                end
                if matches then
                    found = found + 1
                    if printed < maxResults then
                        local pos = location(actor)
                        if pos then
                            print(string.format("[PoppyCheats] World match: %s | X %.1f Y %.1f Z %.1f\n", name, pos.X, pos.Y, pos.Z))
                        else
                            print("[PoppyCheats] World match: " .. name .. " | location unavailable\n")
                        end
                        printed = printed + 1
                    end
                end
            end
        end
    end
    print(string.format("[PoppyCheats] World scan complete: %d matches (%d listed)\n", found, printed))
    return found
end

function M.ScanNearby(pawn, radius)
    if not valid(pawn) then
        print("[PoppyCheats] Nearby scan: player pawn unavailable\n")
        return 0
    end
    local origin = location(pawn)
    if not origin then
        print("[PoppyCheats] Nearby scan: player location unavailable\n")
        return 0
    end
    radius = tonumber(radius) or 1500.0
    local ok, actors = pcall(function() return FindAllOf("Actor") end)
    if not ok or not actors then
        print("[PoppyCheats] Nearby scan unavailable\n")
        return 0
    end
    local found = 0
    for _, actor in pairs(actors) do
        if valid(actor) and actor ~= pawn then
            local pos = location(actor)
            local name = actorName(actor)
            if pos and name then
                local d = distance(origin, pos)
                if d <= radius then
                    found = found + 1
                    print(string.format("[PoppyCheats] Nearby %.1f units: %s\n", d, name))
                end
            end
        end
    end
    print(string.format("[PoppyCheats] Nearby scan complete: %d actors within %.1f units\n", found, radius))
    return found
end

return M
