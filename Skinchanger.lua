local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local controllers = LocalPlayer.PlayerScripts:WaitForChild("Controllers")

local equipped, favorites = {}, {}
local constructingWeapon, viewingProfile = nil, nil

local EnumLibrary, CosmeticLibrary, ItemLibrary, DataController

pcall(function()
    EnumLibrary = require(ReplicatedStorage.Modules:WaitForChild("EnumLibrary", 10))
    if EnumLibrary and EnumLibrary.WaitForEnumBuilder then
        EnumLibrary:WaitForEnumBuilder()
    end
end)

pcall(function()
    CosmeticLibrary = require(ReplicatedStorage.Modules:WaitForChild("CosmeticLibrary", 10))
end)

pcall(function()
    ItemLibrary = require(ReplicatedStorage.Modules:WaitForChild("ItemLibrary", 10))
end)

pcall(function()
    DataController = require(controllers:WaitForChild("PlayerDataController", 10))
end)

local function cloneCosmetic(name, cosmeticType, options)
    if not CosmeticLibrary or not CosmeticLibrary.Cosmetics then return nil end
    local base = CosmeticLibrary.Cosmetics[name]
    if not base then return nil end
    local data = {}
    for key, value in pairs(base) do data[key] = value end
    data.Name = name
    data.Type = data.Type or cosmeticType
    data.Seed = data.Seed or math.random(1, 1000000)
    if EnumLibrary and EnumLibrary.ToEnum then
        local success, enumId = pcall(EnumLibrary.ToEnum, EnumLibrary, name)
        if success and enumId then data.Enum, data.ObjectID = enumId, data.ObjectID or enumId end
    end
    if options then
        if options.inverted ~= nil then data.Inverted = options.inverted end
        if options.favoritesOnly ~= nil then data.OnlyUseFavorites = options.favoritesOnly end
    end
    return data
end

local saveFolder = "sneakyevil4"
local saveFile = "sneakyevil4/config.json"

local function saveConfig()
    if not writefile then return end
    pcall(function()
        local config = { equipped = {}, favorites = favorites }
        for weapon, cosmetics in pairs(equipped) do
            config.equipped[weapon] = {}
            for cosmeticType, cosmeticData in pairs(cosmetics) do
                if cosmeticData and cosmeticData.Name then
                    config.equipped[weapon][cosmeticType] = {
                        name = cosmeticData.Name,
                        seed = cosmeticData.Seed,
                        inverted = cosmeticData.Inverted,
                    }
                end
            end
        end
        makefolder(saveFolder)
        writefile(saveFile, HttpService:JSONEncode(config))
    end)
end

local function loadConfig()
    if not readfile or not isfile or not isfile(saveFile) then return end
    pcall(function()
        local config = HttpService:JSONDecode(readfile(saveFile))
        if config.equipped then
            for weapon, cosmetics in pairs(config.equipped) do
                equipped[weapon] = {}
                for cosmeticType, cosmeticData in pairs(cosmetics) do
                    local cloned = cloneCosmetic(cosmeticData.name, cosmeticType, { inverted = cosmeticData.inverted })
                    if cloned then
                        cloned.Seed = cosmeticData.seed
                        equipped[weapon][cosmeticType] = cloned
                    end
                end
            end
        end
        favorites = config.favorites or {}
    end)
end

if CosmeticLibrary then
    local originalOwnsCosmetic = CosmeticLibrary.OwnsCosmetic
    CosmeticLibrary.OwnsCosmetic = function(self, inventory, name, weapon)
        if name:find("MISSING_") then
            return originalOwnsCosmetic(self, inventory, name, weapon)
        end
        local cosmetic = CosmeticLibrary.Cosmetics and CosmeticLibrary.Cosmetics[name]
        if cosmetic and cosmetic.Type == "Skin" then return true end
        if cosmetic and (cosmetic.Type == "Charm" or name:lower():find("charm")) then return true end
        if cosmetic and (cosmetic.Type == "Dance" or cosmetic.Type == "Emote" or name:lower():find("dance") or name:lower():find("emote")) then return true end
        if cosmetic and (cosmetic.Type == "Wrap" or cosmetic.Type == "Wrapping" or name:lower():find("wrap")) then return true end
        return originalOwnsCosmetic(self, inventory, name, weapon)
    end
end

if DataController then
    local originalGet = DataController.Get
    DataController.Get = function(self, key)
        local data = originalGet(self, key)
        if key == "CosmeticInventory" then
            local proxy = {}
            if data and CosmeticLibrary then
                for k, v in pairs(data) do
                    local cosmetic = CosmeticLibrary.Cosmetics[k]
                    if cosmetic and (
                        cosmetic.Type == "Skin" or
                        cosmetic.Type == "Charm" or k:lower():find("charm") or
                        cosmetic.Type == "Dance" or cosmetic.Type == "Emote" or k:lower():find("dance") or k:lower():find("emote") or
                        cosmetic.Type == "Wrap" or cosmetic.Type == "Wrapping" or k:lower():find("wrap")
                    ) then
                        proxy[k] = v
                    end
                end
            end
            return setmetatable(proxy, {
                __index = function(t, k)
                    if not CosmeticLibrary then return nil end
                    local cosmetic = CosmeticLibrary.Cosmetics[k]
                    if cosmetic and (
                        cosmetic.Type == "Skin" or
                        cosmetic.Type == "Charm" or k:lower():find("charm") or
                        cosmetic.Type == "Dance" or cosmetic.Type == "Emote" or k:lower():find("dance") or k:lower():find("emote") or
                        cosmetic.Type == "Wrap" or cosmetic.Type == "Wrapping" or k:lower():find("wrap")
                    ) then
                        return true
                    end
                    return nil
                end,
            })
        end
        if key == "FavoritedCosmetics" then
            local result = data and table.clone(data) or {}
            for weapon, favs in pairs(favorites) do
                result[weapon] = result[weapon] or {}
                for name, isFav in pairs(favs) do
                    result[weapon][name] = isFav
                end
            end
            return result
        end
        return data
    end

    local originalGetWeaponData = DataController.GetWeaponData
    DataController.GetWeaponData = function(self, weaponName)
        local data = originalGetWeaponData(self, weaponName)
        if not data then return nil end
        local merged = {}
        for key, value in pairs(data) do merged[key] = value end
        merged.Name = weaponName
        if equipped[weaponName] then
            for cosmeticType, cosmeticData in pairs(equipped[weaponName]) do
                if cosmeticType == "Skin" then merged[cosmeticType] = cosmeticData end
                if cosmeticType == "Charm" then merged[cosmeticType] = cosmeticData end
                if cosmeticType == "Wrap" then merged[cosmeticType] = cosmeticData end
            end
        end
        return merged
    end
end

if hookmetamethod and CosmeticLibrary and DataController then
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local dataRemotes = remotes and remotes:FindFirstChild("Data")
    local equipRemote = dataRemotes and dataRemotes:FindFirstChild("EquipCosmetic")
    local favoriteRemote = dataRemotes and dataRemotes:FindFirstChild("FavoriteCosmetic")

    if equipRemote then
        local oldNamecall
        oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
            if getnamecallmethod() ~= "FireServer" then return oldNamecall(self, ...) end
            local args = { ... }

            if self == equipRemote then
                local weaponName, cosmeticType, cosmeticName, options = args[1], args[2], args[3], args[4] or {}
                if cosmeticType ~= "Skin" and cosmeticType ~= "Charm" and cosmeticType ~= "Wrap" then
                    return oldNamecall(self, ...)
                end
                if cosmeticName and cosmeticName ~= "None" and cosmeticName ~= "" then
                    local inventory = DataController:Get("CosmeticInventory")
                    if inventory and rawget(inventory, cosmeticName) then
                        return oldNamecall(self, ...)
                    end
                end
                equipped[weaponName] = equipped[weaponName] or {}
                if not cosmeticName or cosmeticName == "None" or cosmeticName == "" then
                    equipped[weaponName][cosmeticType] = nil
                    if not next(equipped[weaponName]) then equipped[weaponName] = nil end
                else
                    local cloned = cloneCosmetic(cosmeticName, cosmeticType, {
                        inverted = options.IsInverted,
                        favoritesOnly = options.OnlyUseFavorites,
                    })
                    if cloned then equipped[weaponName][cosmeticType] = cloned end
                end
                task.defer(function()
                    pcall(function() DataController.CurrentData:Replicate("WeaponInventory") end)
                    task.wait(0.2)
                    saveConfig()
                end)
                return
            end

            if self == favoriteRemote then
                local cosmetic = CosmeticLibrary.Cosmetics[args[2]]
                if cosmetic and (cosmetic.Type == "Skin" or cosmetic.Type == "Charm" or cosmetic.Type == "Wrap") then
                    favorites[args[1]] = favorites[args[1]] or {}
                    favorites[args[1]][args[2]] = args[3] or nil
                    saveConfig()
                    task.spawn(function()
                        pcall(function() DataController.CurrentData:Replicate("FavoritedCosmetics") end)
                    end)
                end
                return
            end

            return oldNamecall(self, ...)
        end)
    end
end

local ClientItem
pcall(function()
    ClientItem = require(LocalPlayer.PlayerScripts.Modules.ClientReplicatedClasses.ClientFighter.ClientItem)
end)

if ClientItem and ClientItem._CreateViewModel and CosmeticLibrary then
    local originalCreateViewModel = ClientItem._CreateViewModel
    ClientItem._CreateViewModel = function(self, viewmodelRef)
        local weaponName = self.Name
        local weaponPlayer = self.ClientFighter and self.ClientFighter.Player
        constructingWeapon = (weaponPlayer == LocalPlayer) and weaponName or nil
        if weaponPlayer == LocalPlayer and equipped[weaponName] and viewmodelRef then
            local dataKey = self:ToEnum("Data")
            local skinKey = self:ToEnum("Skin")
            local nameKey = self:ToEnum("Name")
            local charmKey = self:ToEnum("Charm")
            local wrapKey = self:ToEnum("Wrap")
            if viewmodelRef[dataKey] then
                if equipped[weaponName].Skin then
                    viewmodelRef[dataKey][skinKey] = equipped[weaponName].Skin
                    viewmodelRef[dataKey][nameKey] = equipped[weaponName].Skin.Name
                end
                if equipped[weaponName].Charm then
                    viewmodelRef[dataKey][charmKey] = equipped[weaponName].Charm
                end
                if equipped[weaponName].Wrap then
                    viewmodelRef[dataKey][wrapKey] = equipped[weaponName].Wrap
                end
            elseif viewmodelRef.Data then
                if equipped[weaponName].Skin then
                    viewmodelRef.Data.Skin = equipped[weaponName].Skin
                    viewmodelRef.Data.Name = equipped[weaponName].Skin.Name
                end
                if equipped[weaponName].Charm then
                    viewmodelRef.Data.Charm = equipped[weaponName].Charm
                end
                if equipped[weaponName].Wrap then
                    viewmodelRef.Data.Wrap = equipped[weaponName].Wrap
                end
            end
        end
        local result = originalCreateViewModel(self, viewmodelRef)
        constructingWeapon = nil
        return result
    end
end

local viewModelModule = LocalPlayer.PlayerScripts.Modules.ClientReplicatedClasses.ClientFighter.ClientItem:FindFirstChild("ClientViewModel")
if viewModelModule and CosmeticLibrary then
    local ClientViewModel = require(viewModelModule)
    local originalNew = ClientViewModel.new
    ClientViewModel.new = function(replicatedData, clientItem)
        local weaponPlayer = clientItem.ClientFighter and clientItem.ClientFighter.Player
        local weaponName = constructingWeapon or clientItem.Name
        if weaponPlayer == LocalPlayer and equipped[weaponName] then
            local ReplicatedClass = require(ReplicatedStorage.Modules.ReplicatedClass)
            local dataKey = ReplicatedClass:ToEnum("Data")
            replicatedData[dataKey] = replicatedData[dataKey] or {}
            local cosmetics = equipped[weaponName]
            if cosmetics.Skin then
                replicatedData[dataKey][ReplicatedClass:ToEnum("Skin")] = cosmetics.Skin
            end
            if cosmetics.Charm then
                replicatedData[dataKey][ReplicatedClass:ToEnum("Charm")] = cosmetics.Charm
            end
            if cosmetics.Wrap then
                replicatedData[dataKey][ReplicatedClass:ToEnum("Wrap")] = cosmetics.Wrap
            end
        end
        return originalNew(replicatedData, clientItem)
    end
end

if ItemLibrary then
    local originalGetViewModelImage = ItemLibrary.GetViewModelImageFromWeaponData
    ItemLibrary.GetViewModelImageFromWeaponData = function(self, weaponData, highRes)
        if not weaponData then return originalGetViewModelImage(self, weaponData, highRes) end
        local weaponName = weaponData.Name
        local shouldShowSkin = (weaponData.Skin and equipped[weaponName] and weaponData.Skin == equipped[weaponName].Skin)
            or (viewingProfile == LocalPlayer and equipped[weaponName] and equipped[weaponName].Skin)
        if shouldShowSkin and equipped[weaponName] and equipped[weaponName].Skin then
            local skinInfo = self.ViewModels[equipped[weaponName].Skin.Name]
            if skinInfo then
                return skinInfo[highRes and "ImageHighResolution" or "Image"] or skinInfo.Image
            end
        end
        return originalGetViewModelImage(self, weaponData, highRes)
    end
end

pcall(function()
    local EmoteController = require(controllers:WaitForChild("EmoteController", 10))
    if EmoteController and EmoteController.GetEmotes and CosmeticLibrary then
        local originalGetEmotes = EmoteController.GetEmotes
        EmoteController.GetEmotes = function(self)
            local emotes = originalGetEmotes(self)
            for name, cosmetic in pairs(CosmeticLibrary.Cosmetics) do
                if cosmetic and (cosmetic.Type == "Dance" or cosmetic.Type == "Emote" or name:lower():find("dance") or name:lower():find("emote")) then
                    if not emotes[name] then
                        emotes[name] = {
                            Name = name,
                            Type = cosmetic.Type,
                            ObjectID = cosmetic.ObjectID,
                            Enum = cosmetic.Enum,
                        }
                    end
                end
            end
            return emotes
        end
    end
end)

pcall(function()
    local ViewProfile = require(LocalPlayer.PlayerScripts.Modules.Pages.ViewProfile)
    if ViewProfile and ViewProfile.Fetch then
        local originalFetch = ViewProfile.Fetch
        ViewProfile.Fetch = function(self, targetPlayer)
            viewingProfile = targetPlayer
            return originalFetch(self, targetPlayer)
        end
    end
end)

loadConfig()
