--[[
================================================================================
  DAWNLIGHT ASSET LIB
  --------------------------------------------------------------------------------
  A searchable registry of reusable Roblox assets: skyboxes, emotes,
  animations, character models, skins, world props, audio, decals.

  Shipped with structure + apply helpers + sample entries. The big catalogs
  (thousands of entries) load in bulk from JSON files you drop into
  Dawnlight/Assets/<Category>.json — format per entry:

      { "Name": "...", "Id": "rbxassetid://12345", "RbxId": 12345,
        "Tags": ["neon", "dark"] }

  Skybox entries carry face ids:
      { "Name": "...", "Category": "Skyboxes",
        "Faces": { "Bk": "...", "Ft": "...", "Lf": "...",
                   "Rt": "...", "Tp": "...", "Dn": "..." } }

  Usage:
      local Assets = loadfile("Dawnlight/src/DawnlightAssets.luau")()
      Assets:LoadFolderFiles()                     -- Dawnlight/Assets/*.json
      local hit = Assets:Search("sunset", "Skyboxes")[1]
      Assets:ApplySkybox(hit)
================================================================================
]]

local Assets = {
    Categories = {"Skyboxes", "Emotes", "Animations", "Models", "Skins", "World", "Audio", "Decals"},
    _entries = {},
    _byCategory = {}
}

local function indexEntry(self, entry)
    if type(entry) ~= "table" or not entry.Name then return false end
    entry.Category = entry.Category or "World"
    entry.Tags = entry.Tags or {}
    table.insert(self._entries, entry)
    self._byCategory[entry.Category] = self._byCategory[entry.Category] or {}
    table.insert(self._byCategory[entry.Category], entry)
    return true
end

function Assets:Register(entry)
    return indexEntry(self, entry)
end

function Assets:RegisterMany(list)
    local n = 0
    for _, entry in ipairs(list or {}) do
        if indexEntry(self, entry) then n = n + 1 end
    end
    return n
end

function Assets:ImportJSON(jsonString, defaultCategory)
    if not jsonString then return 0 end
    local data = nil
    if json and json.decode then
        local ok, decoded = pcall(function() return json.decode(jsonString) end)
        if ok then data = decoded end
    end
    if not data then
        local ok, decoded = pcall(function()
            return game:GetService("HttpService"):JSONDecode(jsonString)
        end)
        if ok then data = decoded end
    end
    if type(data) ~= "table" then return 0 end
    local n = 0
    for _, entry in ipairs(data) do
        if type(entry) == "table" then
            entry.Category = entry.Category or defaultCategory or "World"
            if indexEntry(self, entry) then n = n + 1 end
        end
    end
    return n
end

-- Bulk-load Dawnlight/Assets/*.json from the executor workspace (if present).
function Assets:LoadFolderFiles(folder)
    folder = folder or "Dawnlight/Assets"
    local total = 0
    if not (listfiles and readfile) then return 0 end
    local ok, files = pcall(function() return listfiles(folder) end)
    if not ok or not files then return 0 end
    for _, path in ipairs(files) do
        local p = tostring(path)
        if p:match("%.json$") then
            local category = p:match("([^/\\]+)%.json$")
            local okRead, raw = pcall(function() return readfile(p) end)
            if okRead and raw then
                total = total + self:ImportJSON(raw, category)
            end
        end
    end
    return total
end

function Assets:Search(query, category)
    query = tostring(query or ""):lower()
    local pool = category and (self._byCategory[category] or {}) or self._entries
    local out = {}
    for _, entry in ipairs(pool) do
        local hay = (entry.Name or ""):lower()
        for _, tag in ipairs(entry.Tags or {}) do
            hay = hay .. " " .. tostring(tag):lower()
        end
        if query == "" or hay:find(query, 1, true) then
            table.insert(out, entry)
        end
    end
    return out
end

function Assets:GetByName(name, category)
    local pool = category and (self._byCategory[category] or {}) or self._entries
    for _, entry in ipairs(pool) do
        if entry.Name == name then return entry end
    end
    return nil
end

function Assets:Count(category)
    if category then return #(self._byCategory[category] or {}) end
    return #self._entries
end

function Assets:Random(category)
    local pool = category and self._byCategory[category] or self._entries
    if not pool or #pool == 0 then return nil end
    return pool[math.random(#pool)]
end

--[[ Apply helpers --------------------------------------------------------------]]
function Assets:ApplySkybox(entry, skyboxInstance)
    if type(entry) ~= "table" or type(entry.Faces) ~= "table" then return false end
    local sky = skyboxInstance
    if not sky then
        local lighting = game:GetService("Lighting")
        sky = lighting:FindFirstChildOfClass("Sky")
        if not sky then
            sky = Instance.new("Sky")
            sky.Parent = lighting
        end
    end
    local ok = pcall(function()
        sky.SkyboxBk = entry.Faces.Bk or sky.SkyboxBk
        sky.SkyboxFt = entry.Faces.Ft or sky.SkyboxFt
        sky.SkyboxLf = entry.Faces.Lf or sky.SkyboxLf
        sky.SkyboxRt = entry.Faces.Rt or sky.SkyboxRt
        sky.SkyboxTp = entry.Faces.Tp or sky.SkyboxTp
        sky.SkyboxDn = entry.Faces.Dn or sky.SkyboxDn
    end)
    return ok
end

function Assets:ApplyEmote(entry, humanoid)
    local id = entry and (entry.Id or (entry.RbxId and ("rbxassetid://" .. entry.RbxId)))
    if not id then return nil end
    local char = humanoid and humanoid.Parent
    local animator = char and char:FindFirstChildOfClass("Animator")
    if not animator then return nil end
    local anim = Instance.new("Animation")
    anim.AnimationId = id
    local ok, track = pcall(function() return animator:LoadAnimation(anim) end)
    if ok and track then
        pcall(function() track:Play() end)
        return track
    end
    return nil
end

-- Sample seed entries (shape reference; replace/extend via JSON bulk import).
Assets:RegisterMany({
    { Name = "Sample Sunset Skybox", Category = "Skyboxes", Tags = { "sample", "sunset" },
      Faces = { Bk = "rbxassetid://0", Ft = "rbxassetid://0", Lf = "rbxassetid://0", Rt = "rbxassetid://0", Tp = "rbxassetid://0", Dn = "rbxassetid://0" } },
    { Name = "Sample Wave Emote", Category = "Emotes", Tags = { "sample", "wave" }, Id = "rbxassetid://0", RbxId = 0 }
})

return Assets
