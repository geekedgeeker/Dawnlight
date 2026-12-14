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
    Categories = {"Images", "Skyboxes", "Emotes", "Animations", "Models", "Skins", "World", "Audio", "Decals"},
    _entries = {},
    _byCategory = {},
    _byIdentity = {},
    _validation = {},
    _owned = {},
}

local function indexEntry(self, entry)
    if type(entry) ~= "table" or type(entry.Name) ~= "string" or entry.Name == "" then return false end
    if not entry.Id and not entry.Faces and not entry.RbxId then return false end
    if entry.Id == "rbxassetid://0" or entry.RbxId == 0 then return false end
    entry.Category = entry.Category or "World"
    local identity = entry.Category .. "/" .. entry.Name
    if self._byIdentity[identity] then return false end
    self._byIdentity[identity] = entry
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
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
    if not animator then return nil end
    local anim = Instance.new("Animation")
    anim.AnimationId = id
    local ok, track = pcall(function() return animator:LoadAnimation(anim) end)
    anim:Destroy()
    if ok and track then
        local played = pcall(function() track:Play() end)
        if not played then track:Destroy() return nil end
        table.insert(self._owned, track)
        return track
    end
    return nil
end

function Assets:ValidationStatus(entry)
    return self._validation[entry] or {State = "unverified", Detail = "Not loaded in this client"}
end

function Assets:Validate(entry)
    if type(entry) ~= "table" then return false, "invalid asset" end
    local ids = {}
    if entry.Faces then
        for _, face in ipairs({"Bk", "Ft", "Lf", "Rt", "Tp", "Dn"}) do
            if not entry.Faces[face] then return false, "missing skybox face " .. face end
            table.insert(ids, entry.Faces[face])
        end
    else
        table.insert(ids, entry.Id or ("rbxassetid://" .. tostring(entry.RbxId)))
    end
    local count, failure = 0, nil
    self._validation[entry] = {State = "loading", Detail = "ContentProvider"}
    local ok, err = pcall(function()
        game:GetService("ContentProvider"):PreloadAsync(ids, function(id, status)
            if status == Enum.AssetFetchStatus.Success then
                count = count + 1
            else
                failure = tostring(id) .. ": " .. tostring(status)
            end
        end)
    end)
    local passed = ok and not failure and count >= #ids
    self._validation[entry] = {
        State = passed and "loaded" or "failed",
        Detail = passed and "ContentProvider reported success" or tostring(failure or err or "No success callback"),
        CheckedAt = os.time(),
    }
    return passed, self._validation[entry].Detail
end

function Assets:ValidateAll(progress, cancelled)
    local passed, failed = 0, 0
    for index, entry in ipairs(self._entries) do
        if cancelled and cancelled() then return passed, failed, "cancelled" end
        local ok = self:Validate(entry)
        if ok then passed = passed + 1 else failed = failed + 1 end
        if progress then progress(index, #self._entries, entry, ok) end
        task.wait()
    end
    return passed, failed, "complete"
end

function Assets:CreateImage(entry, parent)
    if not entry or entry.Category ~= "Images" then return nil, "Select an image" end
    local ok, err = self:Validate(entry)
    if not ok then return nil, err end
    local image = Instance.new("ImageLabel")
    image.Name = "DawnlightAssetPreview"
    image.BackgroundTransparency = 1
    image.Image = entry.Id
    image.ScaleType = Enum.ScaleType.Fit
    image.Size = UDim2.fromOffset(192, 192)
    image.Parent = parent
    table.insert(self._owned, image)
    return image
end

function Assets:Destroy()
    for _, object in ipairs(self._owned) do pcall(function() object:Destroy() end) end
    self._owned = {}
end

return Assets
