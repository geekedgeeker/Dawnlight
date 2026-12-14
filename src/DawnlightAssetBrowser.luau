-- Asset browser controller. Asset listing and loading status remain separate.
-- A valid file on disk is not evidence that ContentProvider loaded it.
return function(ui, assets)
    local browser = {
        Page = 1,
        PageSize = 24,
        Results = {},
        Selected = nil,
        Validating = false,
        Cancelled = false,
        Preview = nil,
        PreviewGeneration = 0,
    }

    local section = ui:Tab("Assets"):Section("Catalog")
    local queryKey = "Assets.Query"
    local categoryKey = "Assets.Category"
    local selectedKey = "Assets.Selected"
    local loadedOnlyKey = "Assets.LoadedOnly"

    local function categoryOptions()
        local result = {"All"}
        for _, name in ipairs(assets.Categories) do
            if assets:Count(name) > 0 then
                table.insert(result, name)
            end
        end
        return result
    end

    local function pageOptions()
        local result = {}
        local start = (browser.Page - 1) * browser.PageSize + 1
        local finish = math.min(start + browser.PageSize - 1, #browser.Results)
        for index = start, finish do
            table.insert(result, browser.Results[index].Name)
        end
        return result
    end

    local function selectedEntry()
        local name = ui:Get(selectedKey)
        for _, entry in ipairs(browser.Results) do
            if entry.Name == name then return entry end
        end
        return nil
    end

    local function closePreview()
        browser.PreviewGeneration = browser.PreviewGeneration + 1
        if browser.Preview then
            browser.Preview:Destroy()
            browser.Preview = nil
        end
    end

    local function refresh(resetPage)
        if resetPage then browser.Page = 1 end
        local category = ui:Get(categoryKey)
        if category == "All" then category = nil end
        local results = assets:Search(ui:Get(queryKey), category)
        browser.Results = {}
        for _, entry in ipairs(results) do
            if not ui:Get(loadedOnlyKey) or assets:ValidationStatus(entry).State == "loaded" then
                table.insert(browser.Results, entry)
            end
        end
        local pages = math.max(1, math.ceil(#browser.Results / browser.PageSize))
        browser.Page = math.clamp(browser.Page, 1, pages)
        local options = pageOptions()
        local spec = ui._specByKey[selectedKey]
        if spec then
            spec.Options = options
            ui.Values[selectedKey] = options[1]
        end
        ui:_refreshDynamicOptions(true)
        if spec then ui:_syncWidget(spec) end
        return pages
    end

    section:AddInput(queryKey, "Search assets (Enter)", "", function()
        refresh(true)
    end)

    section:AddDropdown(categoryKey, "Category", categoryOptions, "All", function()
        refresh(true)
    end)

    section:AddToggle(loadedOnlyKey, "Only loaded in this client", false, function()
        refresh(true)
    end)

    refresh(true)
    section:AddDropdown(selectedKey, "Asset", pageOptions, pageOptions()[1], function()
        browser.Selected = selectedEntry()
    end)

    section:AddButton("Previous page", function()
        browser.Page = math.max(browser.Page - 1, 1)
        local pages = refresh(false)
        ui:Notify("Assets", "Page " .. browser.Page .. " / " .. pages)
    end)

    section:AddButton("Next page", function()
        browser.Page = browser.Page + 1
        local pages = refresh(false)
        ui:Notify("Assets", "Page " .. browser.Page .. " / " .. pages)
    end)

    section:AddButton("Asset details", function()
        local entry = selectedEntry()
        if not entry then
            ui:Notify("Assets", "No matching asset selected")
            return
        end
        local status = assets:ValidationStatus(entry)
        local detail = table.concat({
            entry.Name,
            entry.Id or "Multi-face asset",
            tostring(entry.Width or "?") .. " x " .. tostring(entry.Height or "?"),
            "File check: " .. tostring(entry.Validation or "not checked"),
            "Client load: " .. status.State,
            status.Detail,
        }, "\n")
        print("[Dawnlight asset]\n" .. detail)
        ui:Notify("Asset details", detail, 12)
    end)

    section:AddButton("Copy asset URI", function()
        local entry = selectedEntry()
        if not entry then error("Select an asset first") end
        if not setclipboard then error("Clipboard API unavailable") end
        setclipboard(entry.Id or "")
        ui:Notify("Assets", "Copied " .. entry.Name)
    end)

    local previewSection = ui:Tab("Assets"):Section("Preview")
    previewSection:AddText("Previews are opt-in. Opening a preview does not change the game world.")

    previewSection:AddButton("Load and preview selected image", function()
        local entry = selectedEntry()
        if not entry then error("Select an asset first") end
        if entry.Category ~= "Images" then error("Selected asset is not an image") end
        if not ui._library then
            error("Image preview requires the Standard GUI renderer")
        end
        closePreview()
        local generation = browser.PreviewGeneration
        local parent = ui._library.ScreenGui
        task.spawn(function()
            local ok, err = assets:Validate(entry)
            if generation ~= browser.PreviewGeneration or ui._destroyed then return end
            if not parent.Parent then return end
            if not ok then
                ui:Notify("Asset unavailable", err, 8)
                return
            end
            local frame = Instance.new("Frame")
            frame.Name = "DawnlightAssetPreview"
            frame.Size = UDim2.fromOffset(280, 300)
            frame.Position = UDim2.new(0.5, -140, 0.5, -150)
            frame.BackgroundColor3 = ui.Theme.Panel
            frame.BorderColor3 = ui.Theme.Accent
            frame.ZIndex = 50
            frame.Parent = parent
            browser.Preview = frame

            local image = Instance.new("ImageLabel")
            image.BackgroundTransparency = 1
            image.Position = UDim2.fromOffset(12, 38)
            image.Size = UDim2.fromOffset(256, 226)
            image.ScaleType = Enum.ScaleType.Fit
            image.Image = entry.Id
            image.ZIndex = 51
            image.Parent = frame

            local close = Instance.new("TextButton")
            close.Size = UDim2.new(1, -8, 0, 28)
            close.Position = UDim2.fromOffset(4, 4)
            close.Text = "ASSET PREVIEW  /  CLOSE"
            close.BackgroundColor3 = ui.Theme.Panel
            close.TextColor3 = ui.Theme.Accent
            close.Font = Enum.Font.Code
            close.TextSize = 14
            close.ZIndex = 52
            close.Parent = frame
            close.Activated:Connect(closePreview)

            local status = Instance.new("TextLabel")
            status.BackgroundTransparency = 1
            status.Size = UDim2.new(1, -8, 0, 28)
            status.Position = UDim2.new(0, 4, 1, -30)
            status.Text = "ContentProvider: loaded"
            status.TextColor3 = ui.Theme.Text
            status.Font = Enum.Font.Code
            status.TextSize = 12
            status.ZIndex = 51
            status.Parent = frame
        end)
    end)

    previewSection:AddButton("Close preview", closePreview)
    previewSection:AddButton("Validate selected asset", function()
        local entry = selectedEntry()
        if not entry then error("Select an asset first") end
        task.spawn(function()
            local ok, detail = assets:Validate(entry)
            if ui._destroyed then return end
            ui:Notify(ok and "Asset loaded" or "Asset failed", entry.Name .. "\n" .. detail, 8)
        end)
    end)

    local validation = ui:Tab("Assets"):Section("Client validation")
    validation:AddText(tostring(assets:Count()) .. " catalog entries. File validation and client loading are reported separately.")
    validation:AddButton("Validate entire catalog", function()
        if browser.Validating then
            ui:Notify("Assets", "Validation already running")
            return
        end
        browser.Validating = true
        browser.Cancelled = false
        task.spawn(function()
            local ok, err = pcall(function()
                local passed, failed, state = assets:ValidateAll(function(index, total)
                    if index % 24 == 0 and not ui._destroyed then
                        ui:Notify("Asset validation", index .. " / " .. total)
                    end
                end, function()
                    return browser.Cancelled or ui._destroyed
                end)
                if not ui._destroyed then
                    ui:Notify("Asset validation " .. state,
                        passed .. " loaded, " .. failed .. " failed", 12)
                    refresh(false)
                end
            end)
            browser.Validating = false
            if not ok and not ui._destroyed then ui:_error("Asset validation", err) end
        end)
    end)

    validation:AddButton("Cancel validation", function()
        browser.Cancelled = true
    end)

    validation:AddButton("Print validation report", function()
        local counts = {loaded = 0, failed = 0, unverified = 0, loading = 0}
        for _, entry in ipairs(assets:Search("")) do
            local status = assets:ValidationStatus(entry)
            counts[status.State] = counts[status.State] + 1
            print(status.State, entry.Id, status.Detail)
        end
        ui:Notify("Validation report",
            counts.loaded .. " loaded / " .. counts.failed .. " failed / "
                .. counts.unverified .. " unverified")
    end)

    validation:AddButton("Export validation JSON", function()
        if not writefile then error("Filesystem unavailable") end
        local report = {}
        for _, entry in ipairs(assets:Search("")) do
            table.insert(report, {
                Name = entry.Name,
                Id = entry.Id,
                FileValidation = entry.Validation,
                Runtime = assets:ValidationStatus(entry),
            })
        end
        local encoded = game:GetService("HttpService"):JSONEncode(report)
        if makefolder then pcall(function() makefolder("Dawnlight") end) end
        writefile("Dawnlight/asset-runtime-validation.json", encoded)
        ui:Notify("Assets", "Saved Dawnlight/asset-runtime-validation.json")
    end)

    return browser
end
