local Directory = {}
local featured = {
    {134478737307892, 10778875696, "Rob Rush", "Cash", "Money"},
    {97410220632721, 10769850944, "Dropzone", "Wins", "Kills"},
    {17625359962, 6035872082, "RIVALS", "Wins", "Level"},
    {78884249003161, 10773416193, "Voxel Wars", "Wins", "Kills"},
    {125149437999491, 10775229467, "RoSiege", "Wins", "Kills"},
    {11156779721, 3989768869, "The Survival Game", "Survivals", "Kills"},
    {99567941238278, 7008097940, "Ink Game", "Wins"},
    {920587237, 383310974, "Adopt Me!", "Bucks"},
    {2753915549, 994732206, "Blox Fruits", "Bounty", "Honor", "Level"},
    {4924922222, 1686885941, "Brookhaven RP"},
    {2788229376, 1008451066, "Da Hood", "Cash"},
    {189707, 65241, "Natural Disaster Survival", "Survivals"},
    {109983668079237, 7709344486, "Steal a Brainrot", "Cash", "Rebirths"},
    {16732694052, 5750914919, "Fisch", "Level", "Fish"},
    {1537690962, 601130232, "Bee Swarm Simulator", "Honey"},
    {11640391378, 3755164623, "BedBreak", "Wins"},
    {292439477, 113491250, "Phantom Forces", "Kills", "Rank"},
    {299659045, 115272207, "test place"},
    {5379581123, 1885216995, "Sword Fight and Flex Your Time", "Time"},
    {5595252083, 1954906532, "RF Legacy"},
    {5703705516, 2018400033, "If you OOF you get BANNED", "Time"},
    {6403373529, 2380077519, "Slap Battles", "Slaps"},
    {6808489605, 2585430167, "AIMBLOX", "Kills"},
    {6872265039, 2619619496, "BedWars", "Wins", "Kills"},
    {8542275097, 3258873704, "SkyWars", "Wins"},
    {9289724442, 3320411422, "Prop Hunt!", "Wins"},
    {9544666096, 3104101863, "Michael's Zombies", "Kills", "Points"},
    {9611608064, 3575386294, "Rift Royale", "Wins"},
    {142823291, 66654135, "Murder Mystery 2", "Level"},
    {13772394625, 4777817887, "Blade Ball", "Wins", "Kills"},
    {537413528, 210851291, "Build A Boat For Treasure", "Gold"},
    {286090429, 111958650, "Arsenal", "Kills", "Score"},
    {10449761463, 3808081382, "The Strongest Battlegrounds", "Kills"},
    {9872472334, 3647333358, "Evade", "Survivals"},
    {1962086868, 703124385, "Tower of Hell", "Level"},
    {155615604, 73885730, "Prison Life"},
    {126884695634066, 7436755782, "Grow a Garden", "Sheckles"},
    {6284583030, 2316994223, "Pet Simulator X", "Diamonds"},
    {8737899170, 3317771874, "Pet Simulator 99", "Diamonds"},
    {116495829188952, 7018190066, "Dead Rails", "Bonds"},
    {5938036553, 2132866904, "FRONTLINES", "Kills"},
    {606849621, 245662005, "Jailbreak", "Money"},
    {3956818381, 1335695570, "Ninja Legends", "Ninjitsu"},
    {4639625707, 1526814825, "War Tycoon", "Rebirths"},
    {9825515356, 3634139746, "Hood Customs", "Kills"},
    {3016661674, 1087859240, "Rogue Lineage", "Days"},
    {72920620366355, 8307114974, "Operation One", "Wins"},
}

function Directory.new(catalog)
    local self = {ByPlace = {}, ByUniverse = {}, Entries = {}}
    local function register(place, universe, title, hints)
        local id = string.format("%.0f", tonumber(place))
        local entry = {Id = id, Universe = universe, Title = title, Hints = hints,
            Search = title:lower() .. " " .. id, Label = title .. "  /  " .. id}
        self.ByPlace[id] = entry
        if universe then self.ByUniverse[universe] = entry end
    end
    for place, row in pairs(catalog or {}) do
        register(place, nil, row[1], {table.unpack(row, 2)})
    end
    for _, row in ipairs(featured) do
        register(row[1], row[2], row[3], {table.unpack(row, 4)})
    end
    for _, entry in pairs(self.ByPlace) do table.insert(self.Entries, entry) end
    table.sort(self.Entries, function(a, b) return a.Search < b.Search end)
    function self:Resolve(place, universe)
        local id = string.format("%.0f", place)
        return self.ByUniverse[universe] or self.ByPlace[id]
            or {Id = id, Title = "Place " .. id, Hints = {}, Unknown = true}
    end
    function self:Find(query)
        local result = {}
        local terms = {}
        for term in query:lower():gmatch("%S+") do table.insert(terms, term) end
        for _, entry in ipairs(self.Entries) do
            local match = true
            for _, term in ipairs(terms) do
                if not entry.Search:find(term, 1, true) then match = false break end
            end
            if match then table.insert(result, entry) end
        end
        return result
    end
    return self
end

return Directory
