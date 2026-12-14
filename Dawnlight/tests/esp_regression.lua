-- Run after the earlier mock scene fixture. These assertions inspect output
-- drawings; they do not claim that a Roblox client rendered any pixels.
local objects = {}
local createDrawing = Drawing.new
Drawing.new = function(kind)
    local object = createDrawing(kind)
    table.insert(objects, object)
    return object
end
local ESP = assert(loadfile(BASE .. "/src/DawnlightESP.luau"))()
ESP:Start()
stepFrames(2)
assert(ESP.Settings.Enabled == false, "Start enabled ESP")
for _, object in ipairs(objects) do assert(not object.Visible, "default drawing visible") end
ESP.Settings.Enabled = true
ESP.Settings.BoxESP = true
ESP.Settings.HealthESP = true
ESP.Settings.SkeletonESP = true
ESP.Settings.NameESP = true
ESP.Settings.TracerESP = true
ESP.Settings.HealthStyle = "RingArc"
ESP.Settings.SkeletonStyle = "Nodes"
stepFrames(3)
assert(not ESP.LastError, ESP.LastError)
local pool = ESP:GetPlayerDrawings(PlayersList[2])
assert(pool and pool.Info.Name.Visible, "enabled player labels did not draw")
assert(pool.HealthDots ~= pool.JointDots, "health and skeleton share pools")
assert(pool.HealthDots[1].Visible and pool.JointDots[1].Visible, "health/skeleton cannot render together")
assert(pool.HealthDots[1].Position ~= pool.JointDots[1].Position, "health ring overwritten by skeleton")
local styleOutputs = {}
for _, style in ipairs({"RingArc", "Pips", "HaloMeter", "CriticalBadge"}) do
    ESP.Settings.HealthStyle = style
    stepFrames(2)
    assert(not ESP.LastError, ESP.LastError)
    if style == "CriticalBadge" then
        assert(pool.HealthBar.Text.Visible and pool.HealthBar.Text.Text:find("[HP]", 1, true), "badge missing")
    else
        assert(pool.HealthDots[1].Visible, style .. " missing")
        styleOutputs[style] = {X = pool.HealthDots[1].Position.X, Y = pool.HealthDots[1].Position.Y}
    end
end
assert(styleOutputs.Pips.Y ~= styleOutputs.RingArc.Y, "Pips aliases ring layout")
ESP.Settings.MaterialChamsEnabled = true
ESP.Settings.MaterialMode = "Gold"
local part = PlayersList[2].Character:FindFirstChild("Head")
part.Material = "OriginalMaterial"
part.Color = Color3.new(0.1, 0.2, 0.3)
local originalColor = part.Color
ESP.Settings.FootstepsEnabled = true
ESP.Settings.RadarEnabled = true
ESP.Settings.ObjectESPEnabled = true
ESP:AddMapPin("regression", V3(0, 0, -20), "PIN")
ESP:AddObjectTarget(workspace._children[1], "Loot")
stepFrames(30)
assert(not ESP.LastError, ESP.LastError)
assert(part.Material ~= "OriginalMaterial", "material test did not activate")
ESP.Settings.Enabled = false
stepFrames(1)
for _, object in ipairs(objects) do
    assert(not object.Visible, "master disable left " .. object.__kind .. " visible")
end
assert(part.Material == "OriginalMaterial" and part.Color == originalColor, "master disable did not restore materials")
ESP:Destroy()
for _, object in ipairs(objects) do assert(object.__removed, "Destroy leaked " .. object.__kind) end
assert(not pcall(function() ESP:Start() end), "Destroyed ESP restarted")
print("ESP REGRESSION OK: active output, separate pools, distinct layouts, master disable, materials, destruction")
