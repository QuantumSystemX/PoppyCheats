local M = {}

local function valid(obj)
    if obj == nil then return false end
    local ok, result = pcall(function() return obj:IsValid() end)
    return ok and result == true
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


function M.ScanNearest(pawn, limit)
    if not valid(pawn) then
        print("[PoppyCheats] Nearest scan: player pawn unavailable\\n")
        return 0
    end
    local origin = location(pawn)
    if not origin then
        print("[PoppyCheats] Nearest scan: player location unavailable\\n")
        return 0
    end
    limit = math.max(1, math.min(tonumber(limit) or 20, 100))
    local ok, actors = pcall(function() return FindAllOf("Actor") end)
    if not ok or not actors then
        print("[PoppyCheats] Nearest scan unavailable\\n")
        return 0
    end
    local entries = {}
    for _, actor in pairs(actors) do
        if valid(actor) and actor ~= pawn then
            local pos, name = location(actor), actorName(actor)
            if pos and name then
                entries[#entries + 1] = { actor = actor, name = name, distance = distance(origin, pos), pos = pos }
            end
        end
    end
    table.sort(entries, function(a, b) return a.distance < b.distance end)
    local shown = math.min(limit, #entries)
    for i = 1, shown do
        local item = entries[i]
        print(string.format("[PoppyCheats] #%d %.1f units: %s | %.1f %.1f %.1f\\n",
            i, item.distance, item.name, item.pos.X, item.pos.Y, item.pos.Z))
    end
    print(string.format("[PoppyCheats] Nearest scan complete: listed %d of %d actors\\n", shown, #entries))
    return shown
end

function M.InspectMatches(keywords, limit)
    keywords = keywords or {}
    limit = math.max(1, math.min(tonumber(limit) or 40, 100))
    local ok, actors = pcall(function() return FindAllOf("Actor") end)
    if not ok or not actors then
        print("[PoppyCheats] World inspect unavailable\\n")
        return 0
    end
    local inspected = 0
    for _, actor in pairs(actors) do
        if valid(actor) and inspected < limit then
            local name = actorName(actor)
            local match = name ~= nil and #keywords == 0
            if name and not match then
                local candidate = lower(name)
                for _, word in ipairs(keywords) do
                    if string.find(candidate, lower(word), 1, true) then match = true; break end
                end
            end
            if match then
                inspected = inspected + 1
                local pos = location(actor)
                local collisionOk, collision = pcall(function() return actor:GetActorEnableCollision() end)
                local hiddenOk, hidden = pcall(function() return actor:IsHidden() end)
                local classOk, className = pcall(function() return actor:GetClass():GetFullName() end)
                local positionText = pos and string.format("X %.1f Y %.1f Z %.1f", pos.X, pos.Y, pos.Z) or "unavailable"
                print(string.format("[PoppyCheats] Inspect #%d: %s | class=%s | %s | collision=%s | hidden=%s\\n",
                    inspected, name, classOk and tostring(className) or "unknown", positionText,
                    collisionOk and tostring(collision) or "unknown",
                    hiddenOk and tostring(hidden) or "unknown"))
            end
        end
    end
    print(string.format("[PoppyCheats] World inspect complete: %d objects\\n", inspected))
    return inspected
end

return M
