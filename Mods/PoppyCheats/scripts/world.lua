local M = {}
local Registry = require("actor_registry")

local function finite(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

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

local function actorKey(actor)
    local ok, address = pcall(function() return actor:GetAddress() end)
    if ok and address ~= nil then return tostring(address) end
    return tostring(actor)
end

local function location(actor)
    local ok, value = pcall(function() return actor:K2_GetActorLocation() end)
    if ok and value and finite(value.X) and finite(value.Y) and finite(value.Z) then return value end
    return nil
end

local function distance(a, b)
    if not a or not b or not finite(a.X) or not finite(a.Y) or not finite(a.Z)
        or not finite(b.X) or not finite(b.Y) or not finite(b.Z) then return nil end
    local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
    local result = math.sqrt(dx * dx + dy * dy + dz * dz)
    return finite(result) and result or nil
end

local function scanActors()
    local ok, actors = pcall(function() return Registry.GetAll() end)
    if not ok or type(actors) ~= "table" then
        print("[PoppyCheats] Cached actor registry unavailable\n")
        return nil
    end
    return actors
end

local function boundedInteger(value, defaultValue, maximum)
    value = tonumber(value)
    if not finite(value) then value = defaultValue end
    return math.max(1, math.min(math.floor(value), maximum))
end

function M.Scan(keywords, maxResults)
    keywords = keywords or {}
    if type(keywords) ~= "table" then
        print("[PoppyCheats] World scan aborted: keywords must be a table\\n")
        return 0
    end
    maxResults = boundedInteger(maxResults or 100, 100, 500)
    local actors = scanActors()
    if not actors then return 0 end
    local found, printed = 0, 0
    for _, actor in pairs(actors) do
        if valid(actor) then
            local name = actorName(actor)
            if name then
                local candidate, matches = lower(name), #keywords == 0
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
    radius = tonumber(radius) or 1500.0
    if not finite(radius) or radius <= 0 then
        print("[PoppyCheats] Nearby scan: radius must be a finite positive number\n")
        return 0
    end
    radius = math.min(radius, 1000000)
    local origin = location(pawn)
    if not origin then
        print("[PoppyCheats] Nearby scan: player location unavailable\n")
        return 0
    end
    local actors = scanActors()
    if not actors then return 0 end
    local found, printed, seen = 0, 0, {}
    local pawnKey = actorKey(pawn)
    for _, actor in pairs(actors) do
        if valid(actor) then
            local key = actorKey(actor)
            if key ~= pawnKey and not seen[key] then
                seen[key] = true
                local pos, name = location(actor), actorName(actor)
                local d = distance(origin, pos)
                if d and d <= radius and name then
                    found = found + 1
                    if printed < 100 then
                        print(string.format("[PoppyCheats] Nearby %.1f units: %s\n", d, name))
                        printed = printed + 1
                    end
                end
            end
        end
    end
    print(string.format("[PoppyCheats] Nearby scan complete: %d actors within %.1f units (%d listed)\n", found, radius, printed))
    return found
end

function M.ScanNearest(pawn, limit)
    if not valid(pawn) then
        print("[PoppyCheats] Nearest scan: player pawn unavailable\n")
        return 0
    end
    local origin = location(pawn)
    if not origin then
        print("[PoppyCheats] Nearest scan: player location unavailable\n")
        return 0
    end
    limit = boundedInteger(limit, 20, 100)
    local actors = scanActors()
    if not actors then return 0 end
    local entries, seen = {}, {}
    local pawnKey = actorKey(pawn)
    for _, actor in pairs(actors) do
        if valid(actor) then
            local key = actorKey(actor)
            if key ~= pawnKey and not seen[key] then
                seen[key] = true
                local pos, name = location(actor), actorName(actor)
                local d = distance(origin, pos)
                if pos and name and d then
                    entries[#entries + 1] = { name = name, distance = d, pos = pos }
                end
            end
        end
    end
    table.sort(entries, function(a, b) return a.distance < b.distance end)
    local shown = math.min(limit, #entries)
    for i = 1, shown do
        local item = entries[i]
        print(string.format("[PoppyCheats] #%d %.1f units: %s | %.1f %.1f %.1f\n",
            i, item.distance, item.name, item.pos.X, item.pos.Y, item.pos.Z))
    end
    print(string.format("[PoppyCheats] Nearest scan complete: listed %d of %d unique actors\n", shown, #entries))
    return shown
end

function M.InspectMatches(keywords, limit)
    keywords = keywords or {}
    if type(keywords) ~= "table" then
        print("[PoppyCheats] World inspect aborted: keywords must be a table\\n")
        return 0
    end
    limit = boundedInteger(limit, 40, 100)
    local actors = scanActors()
    if not actors then return 0 end
    local inspected, seen = 0, {}
    for _, actor in pairs(actors) do
        if inspected < limit and valid(actor) then
            local keyOk, address = pcall(function() return actor:GetAddress() end)
            local key = keyOk and address ~= nil and tostring(address) or tostring(actor)
            if not seen[key] then
                seen[key] = true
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
                    local hiddenOk, hidden = pcall(function() return actor.bHidden end)
                    local classOk, className = pcall(function() return actor:GetClass():GetFullName() end)
                    local positionText = pos and string.format("X %.1f Y %.1f Z %.1f", pos.X, pos.Y, pos.Z) or "unavailable"
                    print(string.format("[PoppyCheats] Inspect #%d: %s | class=%s | %s | collision=%s | hidden=%s\n",
                        inspected, name, classOk and tostring(className) or "unknown", positionText,
                        collisionOk and tostring(collision) or "unknown",
                        hiddenOk and tostring(hidden) or "unknown"))
                end
            end
        end
    end
    print(string.format("[PoppyCheats] World inspect complete: %d unique objects\n", inspected))
    return inspected
end

return M
