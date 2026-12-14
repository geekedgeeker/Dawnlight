local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Session = {}
local boards = {
    [6035872082] = "Duel card",
    [10769850944] = "Drop log",
    [10773416193] = "Voxel survey",
    [10775229467] = "Side report",
}

local function duration(seconds)
    local n = math.max(0, math.floor(seconds))
    return string.format("%02d:%02d:%02d", math.floor(n / 3600), math.floor(n / 60) % 60, n % 60)
end

local function copy(ui, text)
    if type(setclipboard) == "function" and pcall(setclipboard, text) then
        ui:Notify("Clipboard", "Copied")
    else
        print(text)
        ui:Notify("Clipboard unavailable", "Printed to console")
    end
end

local function directoryPanel(tab, ui, directory)
    local section = tab:Section("Place directory")
    local results, page, choices = directory.Entries, 1, {}
    local size = 12
    local selector, count, detail
    local function describe(label)
        local entry = choices[label]
        if not entry then detail:SetLabel("Try a shorter name or a place ID.") return end
        local notes = boards[entry.Universe] or (entry.Universe == 10778875696 and "Rob Rush module" or "Shared tools")
        detail:SetLabel(entry.Title .. "\n" .. notes .. "   /   " .. entry.Id)
    end
    local function display(n)
        local pages = math.max(1, math.ceil(#results / size))
        page = math.clamp(n, 1, pages)
        local labels = {}
        choices = {}
        for i = (page - 1) * size + 1, math.min(page * size, #results) do
            local entry = results[i]
            table.insert(labels, entry.Label)
            choices[entry.Label] = entry
        end
        if #labels == 0 then labels[1] = "No matches" end
        count:SetLabel(string.format("%d places     /     Page %d of %d", #results, page, pages))
        selector:SetOptions(labels)
        ui:Set("Browse.Selection", labels[1])
        describe(labels[1])
    end
    section:AddInput("Browse.Filter", "Find by name or ID", "", function(query)
        results = directory:Find(query)
        display(1)
    end)
    count = section:AddText("")
    selector = section:AddDropdown("Browse.Selection", "Results", {"Loading"}, "Loading", describe)
    detail = section:AddText("")
    section:AddButton("Previous page", function() display(page - 1) end)
    section:AddButton("Next page", function() display(page + 1) end)
    section:AddButton("Copy Roblox link", function()
        local entry = choices[ui:Get("Browse.Selection")]
        if entry then copy(ui, "https://www.roblox.com/games/" .. entry.Id) end
    end)
    display(1)
end

local function readStats(player)
    local values = {}
    local folder = player:FindFirstChild("leaderstats")
    if folder then
        for _, item in ipairs(folder:GetChildren()) do
            if item:IsA("IntValue") or item:IsA("NumberValue") then
                local value = item.Value
                if value == value and math.abs(value) < math.huge then values[item.Name] = value end
            end
        end
    end
    return values
end

function Session.choose(values, hints, choice)
    if choice ~= "Auto" then return choice, values[choice] end
    local names = {}
    for key in pairs(values) do table.insert(names, key) end
    table.sort(names)
    for _, hint in ipairs(hints) do
        for _, key in ipairs(names) do
            if key:lower() == hint:lower() then return key, values[key] end
        end
    end
    return names[1], values[names[1]]
end

local function mountBoard(ui, player, entry)
    local name = boards[entry.Universe]
    if not name then return end
    local section = ui:Tab(entry.Title):Section("FIRST LIGHT   /   " .. name)
    local label = section:AddText("Ready")
    local refresh
    if name == "Voxel survey" then
        local origin
        local function position()
            local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
            return root and root.Position
        end
        refresh = function()
            if not origin then label:SetLabel("Mark the first corner, then move to the opposite corner.") return end
            local here = position()
            if not here then label:SetLabel("Waiting for character") return end
            local d, unit = here - origin, ui:Get("Survey.Unit")
            local function cells(n) return 1 + math.floor(math.abs(n) / unit + 0.5) end
            local x, y, z = cells(d.X), cells(d.Y), cells(d.Z)
            label:SetLabel(string.format("%d × %d × %d cells\nFloor %d   /   Solid %d", x, y, z, x*z, x*y*z))
        end
        section:AddSliderInt("Survey.Unit", "Studs per cell", 1, 20, 4, refresh)
        section:AddButton("Mark first corner", function() origin = position() refresh() end)
        section:AddButton("Clear survey", function() origin = nil refresh() end)
    elseif name == "Drop log" then
        local start, best, kills, last
        local function count()
            local stats = readStats(player)
            return stats.Kills or stats.Eliminations
        end
        refresh = function()
            if not start then label:SetLabel(last or "Start a drop to time survival.") return end
            local now = count()
            local gain = now and kills and now >= kills and tostring(now - kills) or "—"
            label:SetLabel(duration(tick() - start) .. "   /   Kills gained: " .. gain)
        end
        section:AddButton("Start drop", function()
            if start then return end
            start, kills = tick(), count()
            refresh()
        end)
        section:AddButton("Finish drop", function()
            if not start then return end
            refresh()
            best = math.max(best or 0, tick() - start)
            last, start = label.Spec.Label .. "\nLongest drop: " .. duration(best), nil
            refresh()
        end)
    else
        local duel = name == "Duel card"
        local history = {}
        if not duel then section:AddDropdown("Siege.Side", "Current side", {"Attack", "Defense"}, "Attack") end
        local function record(win)
            table.insert(history, {Win = win, Side = ui:Get("Siege.Side")})
            refresh()
        end
        refresh = function()
            local wins, streak, attacks, attackWins = 0, 0, 0, 0
            for _, round in ipairs(history) do
                if round.Win then wins, streak = wins + 1, streak + 1 else streak = 0 end
                if round.Side == "Attack" then
                    attacks = attacks + 1
                    if round.Win then attackWins = attackWins + 1 end
                end
            end
            if duel then
                label:SetLabel(string.format("%d W  /  %d L  /  %.0f%%\nWin streak: %d", wins, #history - wins,
                    100 * wins / math.max(#history, 1), streak))
            else
                label:SetLabel(string.format("Attack: %d/%d won\nDefense: %d/%d won", attackWins, attacks,
                    wins - attackWins, #history - attacks))
            end
        end
        section:AddButton(duel and "Duel won" or "Round won", function() record(true) end)
        section:AddButton(duel and "Duel lost" or "Round lost", function() record(false) end)
        section:AddButton("Undo last result", function() if #history > 0 then table.remove(history) refresh() end end)
        section:AddButton("Clear results", function() history = {} refresh() end)
    end
    refresh()
    section:AddButton("Copy report", function() copy(ui, entry.Title .. "\n" .. label.Spec.Label) end)
    local live = name == "Voxel survey" or name == "Drop log"
    return {Name = name, Label = label, Update = live and refresh or nil}
end

function Session.start(ctx, directory, entry)
    local ui, player = ctx.UI, Players.LocalPlayer
    local tab = ui:Tab("Games")
    local profile = "place_" .. entry.Id
    local current = tab:Section("Now playing")
    current:AddText(entry.Title)
    current:AddText(string.format("Place %.0f   /   %s", game.PlaceId,
        entry.Unknown and "Universal" or boards[entry.Universe] or (ctx.GameModule and "Dedicated" or "Shared tools")))
    current:AddButton("Save game profile", function() ui:SaveConfig(profile) end)
    current:AddButton("Load game profile", function()
        local ok, reason = ui:LoadConfig(profile)
        if not ok and type(reason) == "string" then ui:Notify("Profile", reason) end
    end)
    current:AddButton("Copy place ID", function() copy(ui, string.format("%.0f", game.PlaceId)) end)
    current:AddButton("Copy server ID", function() copy(ui, tostring(game.JobId)) end)
    current:AddButton("Copy username", function() copy(ui, player.Name) end)
    current:AddButton("Copy my profile link", function()
        copy(ui, "https://www.roblox.com/users/" .. tostring(player.UserId) .. "/profile")
    end)
    directoryPanel(tab, ui, directory)

    local progress = tab:Section("Session goals")
    local state = {Elapsed = 0, Splits = {}, Samples = {}, Age = 0}
    state.Board = mountBoard(ui, player, entry)
    local summary = progress:AddText("Tracking off")
    local function resetMetric()
        state.Metric, state.Base, state.Start, state.Reached = nil, nil, nil, false
    end
    progress:AddToggle("Session.Track", "Track progress", false, function(on)
        resetMetric()
        summary:SetLabel(on and "Waiting for a numeric leaderboard stat" or "Tracking off")
    end)
    progress:AddDropdown("Session.Stat", "Leaderboard stat", function()
        local names = {}
        for name in pairs(readStats(player)) do table.insert(names, name) end
        table.sort(names)
        table.insert(names, 1, "Auto")
        return names
    end, "Auto", resetMetric)
    progress:AddSliderInt("Session.Goal", "Target gain", 1, 1000000, 100, function() state.Reached = false end)
    progress:AddToggle("Session.GoalAlert", "Notify on goal", false)
    progress:AddButton("Reset baseline", resetMetric)
    progress:AddButton("Copy progress", function() copy(ui, summary.Spec.Label) end)

    local clock = tab:Section("Run timer")
    local time = clock:AddText("00:00:00   /   Ready")
    local function showClock()
        time:SetLabel(string.format("%s   /   %s\n%d splits   /   Best %s", duration(state.Elapsed),
            ui:Get("Session.Clock") and "Running" or "Paused", #state.Splits,
            state.Best and string.format("%.2f s", state.Best) or "—"))
    end
    clock:AddToggle("Session.Clock", "Run stopwatch", false, showClock)
    local function split()
        local lap = state.Elapsed - (state.Last or 0)
        if lap <= 0 or #state.Splits >= 1000 then return end
        state.Last = state.Elapsed
        state.Best = math.min(state.Best or lap, lap)
        table.insert(state.Splits, string.format("%03d   %.2f s   (+%.2f)", #state.Splits + 1, state.Elapsed, lap))
        showClock()
    end
    clock:AddToggle("Session.AutoSplit", "Split when tracked stat increases", false)
    clock:AddButton("Record split", split)
    clock:AddButton("Copy split history", function() copy(ui, table.concat(state.Splits, "\n")) end)
    clock:AddButton("Reset stopwatch", function()
        state.Elapsed, state.Splits, state.Last, state.Best = 0, {}, nil, nil
        showClock()
    end)

    local perf = tab:Section("Frame time")
    local timings = perf:AddText("Sampling off")
    local lighting = game:GetService("Lighting")
    local shadows
    local function setLowShadows(on)
        if on and shadows == nil then
            shadows = lighting.GlobalShadows
            lighting.GlobalShadows = false
        elseif not on and shadows ~= nil then
            lighting.GlobalShadows = shadows
            shadows = nil
        end
    end
    function state:Destroy()
        setLowShadows(false)
    end
    perf:AddToggle("Session.LowShadows", "Disable global shadows", false, setLowShadows)
    perf:AddToggle("Session.Profiling", "Measure frame time", false, function(on)
        state.Samples = {}
        timings:SetLabel(on and "Sampling…" or "Sampling off")
    end)
    perf:AddButton("Copy performance summary", function() copy(ui, entry.Title .. "\n" .. timings.Spec.Label) end)
    local tools = tab:Section("Workspace")
    tools:AddToggle("Session.HUD", "Session overlay", false, function(on)
        if not on then ui:_panel("Session", "", false, 0) end
    end)
    if not ctx.GameModule then
        tools:AddToggle("Session.Players", "Player panel", false, function(v) ui:SetPlayerListVisible(v) end)
        tools:AddToggle("Session.Server", "Server panel", false, function(v) ui:SetServerInfoVisible(v) end)
        tools:AddToggle("Session.AntiAFK", "Anti-AFK", false, function(v) ctx.Core:SetAntiAFK(v) end)
        tools:AddToggle("Session.Preview", "ESP settings panel", false, function(v) ui:SetPreviewVisible(v) end)
        tools:AddButton("Rejoin place", function() ctx.Core:ServerHop(ctx.ReloadSource) end)
        tools:AddButton("Rejoin current server", function()
            game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, game.JobId, player)
        end)
        ui:AddConfigControls(ui:Tab("Config"):Section("Configs"))
    end
    local function sample()
        local key, value = Session.choose(readStats(player), entry.Hints, ui:Get("Session.Stat"))
        if value == nil then
            summary:SetLabel("No numeric stat available. Waiting for leaderboard…")
            return
        end
        if key ~= state.Metric then
            resetMetric()
            state.Metric, state.Base, state.Start = key, value, state.Age
            state.Previous = value
        end
        if ui:Get("Session.Clock") and ui:Get("Session.AutoSplit") and value > state.Previous then split() end
        state.Previous = value
        local gain, goal = value - state.Base, ui:Get("Session.Goal")
        local rate = gain * 60 / math.max(1, state.Age - state.Start)
        local eta = rate > 0 and duration((goal - gain) * 60 / rate) or "—"
        summary:SetLabel(string.format("%s   %.2f   /   %+.2f\n%.1f per min   /   %.1f%%   /   %s",
            key, value, gain, rate, 100 * gain / goal, gain >= goal and "Complete" or ("ETA " .. eta)))
        if gain >= goal and not state.Reached then
            state.Reached = true
            if ui:Get("Session.GoalAlert") then ui:Notify("Goal reached", key .. " +" .. goal) end
        end
    end
    local elapsed = 0
    ui:_connect(RunService.Heartbeat, function(dt)
        local flags = ui.Values
        if flags["Session.Clock"] then state.Elapsed = state.Elapsed + dt end
        if flags["Session.Profiling"] and #state.Samples < 1024 then
            table.insert(state.Samples, dt * 1000)
        end
        elapsed = elapsed + dt
        if elapsed < 1 then return end
        state.Age, elapsed = state.Age + elapsed, 0
        if state.Board and state.Board.Update and (ui.Visible or flags["Session.HUD"]) then state.Board.Update() end
        if flags["Session.Track"] then sample() end
        if flags["Session.Clock"] then showClock() end
        local samples = state.Samples
        if #samples > 0 then
            table.sort(samples)
            timings:SetLabel(string.format("Median %.2f ms   /   p95 %.2f ms\nWorst %.2f ms   /   %d samples",
                samples[math.ceil(#samples / 2)], samples[math.ceil(#samples * 0.95)], samples[#samples], #samples))
            state.Samples = {}
        end
        if flags["Session.HUD"] then
            ui:_panel("Session", table.concat({entry.Title, time.Spec.Label, summary.Spec.Label, timings.Spec.Label,
                state.Board and state.Board.Label.Spec.Label}, "\n"), true, 0)
        end
    end)
    return state
end

return Session
