-- Expansion catalog for PoppyCheats.
-- This is metadata only: it does not pretend to load assets from other chapters.
local M = {}

M.Hands = {
    { id = "blue", name = "Blue Hand", chapter = "Chapter 1", ability = "Standard grab, pull and traversal anchor", status = "base_game" },
    { id = "red", name = "Red Hand", chapter = "Chapter 1", ability = "Standard grab, pull and electrical conduction", status = "base_game" },
    { id = "green", name = "Green Hand", chapter = "Chapter 2", ability = "Carry stored electrical charge; grapple and swing", status = "asset_and_gameplay_port_required" },
    { id = "purple", name = "Purple Rocket Hand", chapter = "Chapter 3", ability = "Launch from purple jump pads", status = "asset_and_gameplay_port_required" },
    { id = "orange_flare", name = "Orange Flare Hand", chapter = "Chapter 3", ability = "Fire flares for illumination and supported interactions", status = "asset_and_gameplay_port_required" },
    { id = "omni", name = "Omni-Hand", chapter = "Chapter 4", ability = "Access compatible high-security scanners", status = "asset_and_gameplay_port_required" },
    { id = "pressure", name = "Pressure Hand", chapter = "Chapter 5", ability = "Pressure-based interaction", status = "asset_and_gameplay_port_required" },
    { id = "conduct", name = "Conduct Hand", chapter = "Chapter 5", ability = "Electrical conduction and traversal interactions", status = "asset_and_gameplay_port_required" },
}

M.Maps = {
    { id = "game_station", name = "Game Station", chapter = "Chapter 2", status = "external_level_package_required" },
    { id = "musical_memory", name = "Musical Memory", chapter = "Chapter 2", status = "external_level_package_required" },
    { id = "wack_a_wuggy", name = "Wack-a-Wuggy", chapter = "Chapter 2", status = "external_level_package_required" },
    { id = "playcare", name = "Playcare", chapter = "Chapter 3", status = "external_level_package_required" },
    { id = "home_sweet_home", name = "Home Sweet Home", chapter = "Chapter 3", status = "external_level_package_required" },
    { id = "school", name = "Playcare School", chapter = "Chapter 3", status = "external_level_package_required" },
    { id = "playhouse", name = "Playhouse", chapter = "Chapter 3", status = "external_level_package_required" },
    { id = "safe_haven", name = "Safe Haven", chapter = "Chapter 4", status = "external_level_package_required" },
    { id = "prison", name = "Prison", chapter = "Chapter 4", status = "external_level_package_required" },
    { id = "chapter5_zones", name = "Chapter 5 Areas", chapter = "Chapter 5", status = "external_level_package_required" },
}

function M.PrintCatalog(log)
    log = log or print
    log("[PoppyCheats] === Expansion hands ===")
    for _, hand in ipairs(M.Hands) do
        log(string.format("%s | %s | %s | %s", hand.name, hand.chapter, hand.ability, hand.status))
    end
    log("[PoppyCheats] === Expansion maps ===")
    for _, map in ipairs(M.Maps) do
        log(string.format("%s | %s | %s", map.name, map.chapter, map.status))
    end
    log("[PoppyCheats] Catalog listed. No cross-chapter assets have been loaded.")
end

return M
