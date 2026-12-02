-- Oghoule's Warpath : registre des modules (v1.50, refonte de l'architecture)
-- Chaque fichier du moteur publie ce qu'il offre aux autres dans ns.Mod.<Fichier> (ex. ns.Mod.Route.WP),
-- a la fin du fichier. Les autres le lisent par un alias en tete : local Route = ns.Mod.Route
-- Les tables sont creees a la demande : un fichier peut prendre l'alias avant que le module soit charge
-- (les appels, eux, se font en jeu, une fois tout charge).
-- ns.ModIndex[nom] = module qui publie ce nom : sert a ns.CoreEnv (Core.lua) pour retrouver les anciens noms
-- (outils de test, /run), sans chercher dans tous les modules.
local ADDON, ns = ...

local index = {}
ns.ModIndex = index

-- v1.58 : dossier des images, suit le nom du dossier de l'addon (version Alliance : autre dossier, rien a changer)
ns.MEDIA = "Interface\\AddOns\\" .. (ADDON or "OghoulesWarpath") .. "\\Media\\"

local function newModule()
    return setmetatable({}, { __newindex = function(t, k, v) index[k] = t; rawset(t, k, v) end })
end

ns.Mod = setmetatable({}, { __index = function(t, name)
    local m = newModule()
    rawset(t, name, m)
    return m
end })

-- v1.58 : veille du camp oppose (Warpath et Highroad installes ensemble). TOUT ecouteur d'evenements et
-- toute minuterie de l'addon passent par ces aides : ns.Sleep() (Events.lua, a la connexion d'un perso de
-- l'autre camp) les coupe tous d'un coup. Sans elles, chaque module continuait en cachette (double
-- « Victoire ! » en PvP, journal et chronique ecrits par Highroad sur un perso Horde, rapport du 2026-12-01).
-- archi.py refuse un RegisterEvent ou un C_Timer.NewTicker qui ne passe pas par ici.
local frames, tickers = {}, {}
-- Ecouteur d'evenements : cree (args de CreateFrame, "Frame" par defaut) ou cadre existant a surveiller.
function ns.EventFrame(kind, ...)
    local f = kind
    if type(kind) ~= "table" then f = CreateFrame(kind or "Frame", ...) end
    frames[#frames + 1] = f
    return f
end
-- Minuterie repetee : ne fait rien en veille, et coupee par ns.Sleep()
function ns.Ticker(sec, fn)
    if not (C_Timer and C_Timer.NewTicker) then return nil end
    local t = C_Timer.NewTicker(sec, function()
        local S = ns.State
        if S and S.asleep then return end
        fn()
    end)
    tickers[#tickers + 1] = t
    return t
end
function ns.Sleep()
    for _, f in ipairs(frames) do
        if f.UnregisterAllEvents then pcall(f.UnregisterAllEvents, f) end
    end
    for _, t in ipairs(tickers) do
        if t and t.Cancel then pcall(t.Cancel, t) end
    end
end
