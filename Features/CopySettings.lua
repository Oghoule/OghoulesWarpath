-- Oghoule's Warpath : copier les reglages d'un autre personnage (v1.65, refonte de l'audit)
-- Les reglages vivent dans WarpathCharDB (par perso). Chaque perso laisse une copie de ses REGLAGES seulement
-- (liste KEYS ci-dessous) dans WarpathDropDB._sets (par compte), a la connexion et a la deconnexion.
-- Options > Extras propose la liste des autres persos ; copier ne touche jamais a la progression
-- (guide, etapes faites, quetes ignorees, journal...) ni au parcours (DB.route).
local ADDON, ns = ...
local State = ns.State
local Core = ns.Mod.Core
local Skin = ns.Mod.Skin
-- noms propres a ce fichier
local KEYS, STYLE_KEYS, Me, Snapshot, Save, List, CopyFrom

-- Reglages copies (tout le reste de WarpathCharDB est de la progression ou de l'etat)
KEYS = {
    -- fenetre, fleche, carte, minicarte, messages
    "scale", "textScale", "fadeCombat", "locked", "mini", "upHidden", "wpos", "optScale", "arrowScale",
    "ownArrow", "gameWP", "wp", "mapPath", "mapPin", "mmAngle", "mmHide", "mmPath", "mmPin", "targets",
    "msgLevel", "chatLevel", "tips", "hearthTips", "zonesAll",
    -- automatisations, itineraire, propositions
    "autoQuest", "itemBtn", "near", "flyAuto", "useFlights", "bagRemind", "dgPick", "trainer", "trainerPins",
    "noClassAsk", "noDungeonAsk", "noProfAsk",
    -- extras
    "chronBanner", "lvupShow", "lvupHideUI", "pvpShot", "teamShare", "teamAsk",
}
-- style de jeu (DB.style) : seulement ces champs
STYLE_KEYS = { "elite", "xpMode", "noEscort", "prudent" }

local function deep(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = deep(x) end
    return t
end

function Me()
    local n = UnitName and UnitName("player")
    local r = GetRealmName and GetRealmName()
    if not n then return nil end
    return n .. "-" .. (r or "?")
end

function Snapshot()
    local DB = State.DB
    if not DB then return nil end
    local v = {}
    for _, k in ipairs(KEYS) do if DB[k] ~= nil then v[k] = deep(DB[k]) end end
    if type(DB.style) == "table" then
        local st = {}
        for _, k in ipairs(STYLE_KEYS) do st[k] = DB.style[k] end
        v.style = st
    end
    return v
end

function Save()
    local me = Me()
    if not (me and WarpathDropDB and State.DB) or State.asleep then return end
    WarpathDropDB._sets = WarpathDropDB._sets or {}
    local _, cls = UnitClass and UnitClass("player")
    WarpathDropDB._sets[me] = { cls = cls, lvl = UnitLevel and UnitLevel("player") or 0,
        t = time and time() or 0, v = Snapshot() }
end

-- autres persos qui ont laisse leurs reglages, du plus recent au plus ancien : { key, name, cls, lvl }
function List()
    local out, me = {}, Me()
    for k, e in pairs((WarpathDropDB and WarpathDropDB._sets) or {}) do
        if k ~= me and type(e) == "table" and type(e.v) == "table" then
            out[#out + 1] = { key = k, name = k:match("^([^-]+)") or k, cls = e.cls, lvl = e.lvl or 0, t = e.t or 0 }
        end
    end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out
end

function CopyFrom(key)
    local e = WarpathDropDB and WarpathDropDB._sets and WarpathDropDB._sets[key]
    local DB = State.DB
    if not (DB and type(e) == "table" and type(e.v) == "table") then return false end
    for _, k in ipairs(KEYS) do DB[k] = deep(e.v[k]) end
    if type(e.v.style) == "table" then
        DB.style = DB.style or {}
        for _, k in ipairs(STYLE_KEYS) do DB.style[k] = e.v.style[k] end
    end
    Save()
    Core.say(Core.T("copyDone", key:match("^([^-]+)") or key), true)
    -- plusieurs reglages (taille, minicarte, fleche) ne s'appliquent qu'au chargement : on propose de recharger
    if StaticPopupDialogs and StaticPopup_Show then
        StaticPopupDialogs.WARPATH_COPYSETS = StaticPopupDialogs.WARPATH_COPYSETS or {
            button1 = YES or "Oui", button2 = NO or "Non", timeout = 0, whileDead = true, hideOnEscape = true,
            OnAccept = function() if ReloadUI then ReloadUI() end end,
        }
        StaticPopupDialogs.WARPATH_COPYSETS.text = Core.T("copyReload")
        StaticPopup_Show("WARPATH_COPYSETS")
    elseif Skin and Skin.Refresh then
        pcall(Skin.Refresh, true)
    end
    return true
end

-- copie a jour a la connexion et a la deconnexion (les SavedVariables s'ecrivent a la deconnexion ou au /reload)
do
    local fr = ns.EventFrame()
    fr:RegisterEvent("PLAYER_LOGIN"); fr:RegisterEvent("PLAYER_LOGOUT")
    fr:SetScript("OnEvent", function(_, e)
        -- a la connexion : un peu plus tard, une fois la veille du camp oppose decidee (Events.lua)
        if e == "PLAYER_LOGIN" and C_Timer and C_Timer.After then C_Timer.After(3, function() pcall(Save) end)
        else pcall(Save) end
    end)
end

do
    local M = ns.Mod.CopySettings
    M.SettingsList = List
    M.SettingsCopy = CopyFrom
    M.SettingsSave = Save
end
