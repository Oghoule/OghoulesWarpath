-- Oghoule's Warpath : moteur (Commands.lua) - voir Core.lua
local ADDON, ns = ...
-- v1.50 : etat partage du guide (Core.lua, ns.State)
local State = ns.State
local Core = ns.Mod.Core -- v1.50 : module
local Perf = ns.Mod.Perf -- v1.50 : module
-- v1.50 : module ns.Mod.Commands (publie en fin de fichier pour les autres fichiers)
local BugWindow, ShowWelcome
local Tutorial = ns.Mod.Tutorial -- v1.50 : module
local Choice = ns.Mod.Choice -- v1.52 : ecran de choix du parcours
local DungeonSheet = ns.Mod.DungeonSheet -- v1.50 : module
local Quartermaster = ns.Mod.Quartermaster -- v1.50 : module
local PvP = ns.Mod.PvP -- v1.50 : module
local Chronicle = ns.Mod.Chronicle -- v1.50 : module
local Journal = ns.Mod.Journal -- v1.50 : module
local LevelUp = ns.Mod.LevelUp -- v1.53 : bilan par niveau
local Group = ns.Mod.Group -- v1.53 : mode equipe
local Window = ns.Mod.Window -- v1.50 : module
local Skin = ns.Mod.Skin -- v1.50 : module
local Flow = ns.Mod.Flow -- v1.50 : module
local Near = ns.Mod.Near -- v1.50 : module
local Est = ns.Mod.Est -- v1.50 : module
local Route = ns.Mod.Route -- v1.50 : module
-- v1.50 : noms propres a ce fichier (sortis de DECL, Core.lua)
local ListGuides, ShowNews

------------------------------------------------------------------
-- Commandes
------------------------------------------------------------------
function ListGuides()
    local keys = {}
    for k in pairs(Core.Guides) do if not Core.IS_DUNGEON[k] then keys[#keys + 1] = k end end
    table.sort(keys)
    for _, k in ipairs(keys) do
        Core.say(string.format("  %s%s - %s", k, k == State.DB.guide and Core.T("active") or "", Core.Title(Core.Guides[k])))
    end
    Core.say(Core.T("dList"))
    Core.say(Core.T("guideHelp"))
end

SLASH_WARPATH1 = "/warpath"
SLASH_WARPATH2 = "/hg"
SLASH_WARPATH3 = "/wpath"
SlashCmdList["WARPATH"] = function(msg)
    if not State.DB or not Core.f then return end
    local cmd, arg = (msg or ""):match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "" or cmd == "toggle" then
        Window.ShowGuide(State.DB.shown == false)
    elseif cmd == "compact" or cmd == "mini" then
        Window.ToggleMini()
    elseif cmd == "parcours" or cmd == "path" then
        -- v1.52 : parcours Bande de guerre (warband, donjons imbriques) / Eclaireur (scout, classique) ;
        -- sans argument : l'ecran de choix (UI/Choice.lua). Changer de parcours ne perd rien (tout est recalcule).
        -- vanguard / avant-garde : nom du parcours dans Highroad (version Alliance), accepte des deux cotes
        local a = (arg or ""):lower()
        local want = (a == "warband" or a == "bande" or a == "vanguard" or a == "avant-garde") and "warband" or ((a == "scout" or a == "eclaireur" or a == "éclaireur") and "scout") or nil
        if want then
            Choice.SetRoute(want)
        elseif a == "" then
            Choice.ShowChoice()
        else
            Core.say(Core.T("routeUsage", Core.T(Core.Parcours() == "warband" and "routeWarband" or "routeScout")))
        end
    elseif cmd == "art" then
        -- v1.52 : images personnelles de l'ecran de parcours (Media/Choix*.tga, hors Git), par compte
        -- (pas une bascule : /warpath art = oui, /warpath art off = non ; tape deux fois, on restait sans images)
        if WarpathDropDB then WarpathDropDB._artPerso = ((arg or ""):lower() ~= "off") or nil end
        Core.say(Core.T(WarpathDropDB and WarpathDropDB._artPerso and "artOn" or "artOff"))
    elseif cmd == "intendance" or cmd == "quartermaster" or cmd == "qm" then
        if arg == "stop" or arg == "quitter" or arg == "quit" then Quartermaster.QMQuit() else Quartermaster.QMOpen() end
    elseif cmd == "skip" or cmd == "ignore" then
        Flow.Ignore()
    elseif cmd == "unskip" then
        if arg == "all" or arg == "tout" then
            wipe(State.DB.ignored); wipe(State.DB.seen); State.DB.lvlWait = nil; Core.say(Core.T("unskipAll"))
        elseif tonumber(arg) then
            State.DB.ignored[tonumber(arg)] = nil; Core.say(Core.T("unskipOne", arg))
        else
            local list = {}
            for id in pairs(State.DB.ignored) do list[#list + 1] = tostring(id) end
            table.sort(list)
            Core.say(Core.T("ignoredList", #list > 0 and table.concat(list, ", ") or Core.T("none")))
            Core.say(Core.T("unskipHelp"))
        end
        Flow.Advance(); Skin.Refresh(true)
    elseif cmd == "next" then
        Flow.Peek(1)
    elseif cmd == "prev" then
        Flow.Peek(-1)
    elseif cmd == "now" or cmd == "sync" then
        State.peek = nil; if Route.optCache then Route.optCache.key = nil end; Flow.Advance(); Skin.Refresh(true)
        if State.steps then
            if State.current > #State.steps then Core.say(Core.T("doneByQuests", Core.Title(State.G)))
            else Core.say(Core.T("stepNow", State.current, #State.steps)) end
        end
    elseif cmd == "trajet" or cmd == "route" then
        -- detail du trajet vers l'etape affichee : a pied (chemin reel) contre le meilleur vol connu
        local st = State.steps and State.steps[State.peek or State.focus or State.current]
        local here = Route.PlayerWP()
        local dest = st and st.m and st.x and Route.WP(st.m, st.x, st.y)
        if not (here and dest) then Core.say(Core.T("routeNone")); return end
        if here[3] ~= dest[3] then Core.say(Core.T("routeOther")); return end
        local walk = Route.Walk(here, dest)
        local fl, c = Route.BestFlight(here, dest, (State.DB.useFlights ~= false) and Route.KnownFlights() or {})
        Core.say(Core.T("routeWalk", math.floor(walk / Est.RUN / 60 + 0.5), math.floor(Route.Dist(here[1], here[2], dest[1], dest[2]) + 0.5)))
        if fl then Core.say(Core.T("routeFly", fl.from.name, fl.to.name, math.floor(c / Est.RUN / 60 + 0.5)))
        else Core.say(Core.T("routeNoFly")) end
    elseif cmd == "goto" then
        local n = tonumber(arg)
        if State.steps and n and n >= 1 and n <= #State.steps then
            State.peek = (n ~= State.current) and n or nil; Skin.Refresh(true)
        else
            Core.say(Core.T("gotoHelp"))
        end
    elseif cmd == "guide" then
        if arg == "" then ListGuides()
        elseif arg:lower() == "auto" then
            State.DB.manual = nil
            local k = Flow.AutoPick()
            if k then Flow.SetGuide(k) end
        elseif Core.IS_DUNGEON[arg:lower()] then Flow.StartDungeon(arg:lower())
        elseif Flow.SetGuide(arg:lower()) then State.DB.manual = true
        else Core.say(Core.T("unknownGuide", arg)); ListGuides() end
    elseif cmd == "options" or cmd == "config" or cmd == "o" then
        ns.UI.ToggleOptions()
    elseif cmd == "perf" then
        Perf.PerfStart(tonumber(arg))   -- v1.47 : mesure des performances (60 s par defaut)
    elseif cmd == "fleche" or cmd == "flèche" or cmd == "arrow" or cmd == "apparence" or cmd == "appearance" then
        ns.UI.OpenOptionsTab(4)   -- v1.52 : onglet Guidage (fleche, trajets, cartes)
    elseif cmd == "lang" or cmd == "langue" or cmd == "language" then
        local l = arg:lower()
        if l == "fr" or l == "en" then ns.UI.SetLang(l) else ns.UI.SetLang(Core.Lang() == "fr" and "en" or "fr") end
    elseif cmd == "minimap" then
        State.DB.mmHide = not State.DB.mmHide
        if ns.UI.mm then ns.UI.mm:SetShown(not State.DB.mmHide) end
        Core.say(State.DB.mmHide and Core.T("mmHidden") or Core.T("mmShown"))
    elseif cmd == "donjon" or cmd == "dungeon" or cmd == "d" then
        local a = arg:lower()
        if a == "" then Flow.ListDungeons()
        elseif a == "stop" then Flow.StopDungeon()
        elseif a == "fiche" or a == "sheet" or a == "quetes" or a == "quests" or a:match("^fiche ") or a:match("^sheet ") or a:match("^quests ") then
            local k = a:match("^%S+%s+(%S+)")
            if not ((k and DungeonSheet.DungeonSheetOpen and DungeonSheet.DungeonSheetOpen(k)) or (not k and DungeonSheet.DungeonSheetDefault and DungeonSheet.DungeonSheetDefault())) then Core.say(Core.T("dsNone")) end
        elseif a == "reset" then wipe(State.DB.dAnswer); wipe(State.DB.dLater); Core.say(Core.T("dReset")); Flow.CheckDungeons()
        elseif Core.IS_DUNGEON[a] then Flow.StartDungeon(a)
        else Core.say(Core.T("unknownDungeon", arg)); Flow.ListDungeons() end
    elseif cmd == "wp" then
        State.DB.wp = not State.DB.wp
        if not State.DB.wp then Route.ClearWaypoint() end
        State.lastWP = nil
        Skin.Refresh(true)
        Core.say(State.DB.wp and Core.T("wpOn") or Core.T("wpOff"))
    elseif cmd == "here" then
        local zone = GetRealZoneText and GetRealZoneText() or "?"
        local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        local pos = mapID and ns.MapAPI.PlayerPos(mapID, "player")
        if pos then
            local x, y = pos:GetXY()
            Core.say(Core.T("here", zone, x * 100, y * 100, mapID))
        else
            Core.say(Core.T("noPos", zone))
        end
    elseif cmd == "bug" and arg == "" and BugWindow then
        BugWindow()
    elseif cmd == "bug" then
        -- signalement : enregistre ou tu en es (envoie ensuite le fichier WTF\Account\...\SavedVariables\OghoulesWarpath.lua)
        local g = State.DB.guide
        local i = g and State.DB.step[g]
        local s = g and Core.Guides[g] and i and Core.Guides[g].steps[i]
        local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        local pos = mapID and ns.MapAPI.PlayerPos(mapID, "player")
        local x, y = 0, 0
        if pos then x, y = pos:GetXY() end
        WarpathDropDB._bugs = WarpathDropDB._bugs or {}
        local b = WarpathDropDB._bugs
        if #b >= 100 then table.remove(b, 1) end
        b[#b + 1] = { when = date and date("%Y-%m-%d %H:%M") or "", v = Core.VERSION, guide = g, step = i,
            id = s and s.id, text = s and Core.StepText(s), map = mapID, x = math.floor(x * 1000) / 10, y = math.floor(y * 1000) / 10,
            lvl = UnitLevel("player"), race = State.myRace, class = State.myClass, note = arg ~= "" and arg or nil }
        Core.say(Core.T("bugSaved", #b))
    elseif cmd == "passage" or cmd == "pass" then
        Near.PassageCmd(arg)
    elseif cmd == "diag" and arg ~= "plus" and arg ~= "more" then
        -- version courte : ce qui sert a comprendre un souci en jeu (grotte, position, specialisation)
        local function yn(v) return v and ("|cff9cc7a8" .. Core.T("yes") .. "|r") or ("|cffc24a3e" .. Core.T("no") .. "|r") end
        local zone = State.G and Core.Title(State.G):gsub("%s*%b()", ""):gsub("%s+%d+%-%d+$", "") or "?"
        Core.say(Core.T("dgxHead", Core.VERSION, zone, State.current or 0, State.steps and #State.steps or 0))
        local c = Near.CaveDiag and Near.CaveDiag() or {}
        Core.say("|cffcdbb8e" .. Core.T("dgxCave") .. "|r")
        Core.say("   " .. Core.T("dgxWhere", c.indoors and ("|cff9cc7a8" .. Core.T("diagIn") .. "|r") or Core.T("diagOut")))
        Core.say("   " .. Core.T("dgxCaveStep", yn(c.cave)))
        if c.cave then
            if c.entry then
                Core.say("   " .. Core.T("dgxEntry", yn(true), c.dist and Core.T("dist", c.dist) or "?", Core.T(c.own and "dgxByYou" or "dgxByOthers")))
            else
                Core.say("   " .. Core.T("dgxEntry", yn(false), "-", Core.T("dgxLearn")))
            end
        end
        if c.indoors then Core.say("   " .. Core.T("dgxExit", yn(c.exitKnown))) end
        local AIM = { pass = "dgxAimPass", zone = "dgxAimZone", enter = "dgxAimEnter", exit = "dgxAimExit", obj = "dgxAimObj", corpse = "dgxAimCorpse", step = "dgxAimStep" }
        Core.say("   " .. Core.T("dgxAim", Core.T(AIM[c.aim] or "dgxAimStep")))
        local pm, px, py = Route.PlayerPos()
        Core.say(Core.T("dgxPos", Est.MAPNAME[pm] or tostring(pm), px and string.format("%.1f, %.1f", px, py) or "?"))
        local spec = Est.MySpec and Est.MySpec()
        Core.say(Core.T("dgxSpec", tostring(spec or "?"), math.floor((Est.KillTime()) + 0.5)))
        -- v1.62 : etapes « Donjon » a venir et leur etat (bouton « Prochain donjon »)
        if State.steps then
            local parts = {}
            for j = (State.current or 1) + 1, #State.steps do
                local s = State.steps[j]
                if s.t == "dungeon" and s.dg then
                    local st = not Core.Applies(s) and "x" or tostring(State.doneCache[j] or "-")
                    local dq = Core.DungeonStepQuests(s.dg)
                    local n = 0
                    for _, q in ipairs(dq or {}) do if Core.logById[q] ~= nil then n = n + 1 end end
                    parts[#parts + 1] = s.dg .. "@" .. j .. "=" .. st .. "(" .. n .. "/" .. #(dq or {}) .. ")"
                end
            end
            Core.say(Core.T("dgxNextDg", Core.Parcours(), #parts > 0 and table.concat(parts, " ") or "-"))
        end
        Core.say("|cff8c7f62" .. Core.T("dgxMore") .. "|r")
    elseif cmd == "diag" then
        -- version complete (/warpath diag plus) : API du jeu, talents, donnees
        -- ce que le jeu fournit a l'addon (pour verifier ce qui marche sur Forever)
        local function yn(v) return v and "|cff9cc7a8OK|r" or "|cffc24a3eNON|r" end
        local okS, sp = pcall(function() return GetSpecialization and GetSpecialization() end)
        local okT, tab = pcall(function()
            if not GetTalentTabInfo then return "absente" end
            local r = { GetTalentTabInfo(1) }
            for k = 1, math.min(#r, 6) do r[k] = tostring(r[k]) end
            return table.concat(r, "|", 1, math.min(#r, 6))
        end)
        local apis = {}
        for _, n in ipairs({ "GetNumTalentTabs", "GetTalentInfo", "GetSpecializationInfo", "IsPlayerSpell" }) do apis[#apis + 1] = n .. "=" .. (_G[n] and "oui" or "non") end
        for _, n in ipairs({ "C_ClassTalents", "C_Traits", "C_SpecializationInfo", "C_Talent" }) do apis[#apis + 1] = n .. "=" .. (_G[n] and "oui" or "non") end
        Core.say("API talents : " .. table.concat(apis, ", "))
        local okC2, cs = pcall(function() return C_SpecializationInfo and C_SpecializationInfo.GetSpecialization and C_SpecializationInfo.GetSpecialization() end)
        local trees, why = Est.TraitTrees()
        local tl = {}
        for t, tr in ipairs(trees or {}) do tl[#tl + 1] = t .. ":" .. tostring(tr.id) .. " (" .. tr.n .. " noeuds, " .. tr.spent .. " pts)" end
        Core.say("C_SpecializationInfo=" .. tostring(okC2 and cs) .. " ; traits " .. tostring(why) .. " ; arbres " .. (#tl > 0 and table.concat(tl, ", ") or "aucun"))
        local spec = Est.MySpec and Est.MySpec()
        Core.say(Core.T("diagHead", Core.VERSION))
        Core.say(Core.T("diagSpec", tostring(okS and sp), tostring(okT and tab), tostring(spec), math.floor((Est.KillTime()) + 0.5)))
        local indoors = IsIndoors and IsIndoors()
        local pm, px, py = Route.PlayerPos()
        Core.say(Core.T("diagPos", tostring(pm), px and string.format("%.1f, %.1f", px, py) or "?", indoors and Core.T("diagIn") or Core.T("diagOut"),
            yn(Route.PlayerWP() ~= nil)))
        local s = State.steps and State.steps[State.current]
        local q = s and Core.Ids(s)[1]
        local objs = q and C_QuestLog and C_QuestLog.GetQuestObjectives and select(2, pcall(C_QuestLog.GetQuestObjectives, q))
        local o1 = type(objs) == "table" and objs[1]
        Core.say(Core.T("diagQuest", tostring(q), o1 and (tostring(o1.text) .. " " .. tostring(o1.numFulfilled) .. "/" .. tostring(o1.numRequired)) or "-",
            yn(C_Item and C_Item.GetItemCount)))
        local own = WarpathDropDB and WarpathDropDB._caves or {}
        local nC = 0; for _, v in pairs(own) do if type(v) == "table" then nC = nC + 1 end end
        local nB = 0; for _ in pairs(ns.BakedCaves or {}) do nB = nB + 1 end
        local wm = 0; for _ in pairs((ns.ClassTrainers or {}).WEAPON or {}) do wm = wm + 1 end
        Core.say((Core.Lang() == "en" and "Step item: " or "Objet de l'étape : ") ..tostring(ns.Comfort and ns.Comfort.ItemDiag and select(2, pcall(ns.Comfort.ItemDiag))))
        Core.say(Core.T("diagData", nC, nB, wm, (GetLocale and GetLocale()) or "?", Core.Lang()))
    elseif cmd == "classe" or cmd == "class" then
        local list = Flow.ClassQuestList()
        local n = tonumber(arg)
        if n and list[n] and list[n].q and not list[n].done then Flow.AskChain(list[n].q, true); return end
        if #list == 0 then Core.say(Core.T("classNone")); return end
        for k, c in ipairs(list) do
            Core.say(string.format("  %d. %s%s (%s)|r%s", k, (c.done or c.alt) and "|cff8c7f62" or "|cffcdbb8e", c.label or c.name, c.lvl2 > c.lvl and (c.lvl .. "-" .. c.lvl2) or tostring(c.lvl), c.done and (" - " .. Core.T("classDone")) or c.alt and (" - " .. Core.T("classAlt")) or ""))
        end
    elseif cmd == "tisser" or cmd == "weave" then
        -- v1.47 : /warpath tisser <id> integre une chaine de classe au guide ; « off » les retire toutes
        if arg == "off" then Flow.Unweave(nil); return end
        local q = tonumber(arg)
        if q then Flow.Weave(q); return end
        local n = 0
        for wq in pairs(State.DB.woven or {}) do n = n + 1; Core.say("  " .. wq .. " " .. (Est.EST[wq] and Est.EST[wq].n or "?")) end
        if n == 0 then Core.say(Core.T("wovenNone")) end
    elseif cmd == "tuto" or cmd == "tutorial" or cmd == "visite" or cmd == "tour" then
        Tutorial.ShowTutorial(true)
    elseif cmd == "news" or cmd == "nouveautes" or cmd == "quoi" then
        if not ShowNews(true) then Core.say(Core.T("newsNone")) end
    elseif cmd == "chronique" or cmd == "chronicle" or cmd == "chron" then
        Chronicle.ChronShow(arg == "now" and 0 or nil)
    elseif cmd == "niveau" or cmd == "level" or cmd == "lvl" then
        LevelUp.LvReport(arg)
    elseif (cmd == "apercu" or cmd == "aperçu" or cmd == "preview") and (arg:match("^niveau") or arg:match("^level")) then
        -- v1.53 : la cinematique de montee de niveau ; un nombre apres = numero d'animation du perso a essayer
        -- « fin » / « final » = la version du niveau 60
        -- « cam 1.5 » = recul de la camera a essayer (alors pas de numero d'animation)
        local cam = tonumber(arg:match("cam%s*([%d%.]+)"))
        local anim = (not cam) and tonumber(arg:match("(%d+)")) or nil
        if not LevelUp.LvPreview(anim, arg:match("fin") ~= nil, cam) then Core.say(Core.T("lvNone")) end
    elseif cmd == "apercu" or cmd == "aperçu" or cmd == "preview" then
        -- v1.42 : montre tout de suite la banniere de la Chronique et le « Quoi de neuf » (fondus, reflet),
        -- sans rien changer aux sauvegardes
        if not (Chronicle.ChronPreview and Chronicle.ChronPreview()) then Core.say(Core.T("chPreviewNone")) end
        Skin.Toast(Core.T("popNews"), Core.T("newsToast", Core.VERSION), function() ShowNews(true) end)
    elseif cmd == "pvp" then
        PvP.PvPReport(arg)
    elseif cmd == "temps" or cmd == "time" or cmd == "xp" then
        Journal.JournalReport((arg or ""):lower())
    elseif cmd == "partage" or cmd == "share" then
        if arg == "off" then WarpathDropDB._share = false elseif arg == "on" then WarpathDropDB._share = true end
        local np = 0
        for _ in pairs(WarpathDropDB._from or {}) do np = np + 1 end
        Core.say(Core.T("shareState", ns.ShareOn() and Core.T("shareOn") or Core.T("shareOff"), np))
    elseif cmd == "equipe" or cmd == "équipe" or cmd == "team" then
        -- v1.53 : mode equipe : ce que l'addon sait de chaque coequipier ; on / off ; test / test off
        Group.Report((arg or ""):lower())
    elseif cmd == "reset" then
        wipe(State.DB.ignored); wipe(State.DB.seen); wipe(State.DB.done); State.DB.manual = nil; State.DB.lvlWait = nil
        local k = Flow.AutoPick()
        if k then Flow.SetGuide(k) end
        Core.say(Core.T("resetDone"))
    elseif (cmd == "aide" or cmd == "help") and arg and (arg:lower() == "plus" or arg:lower() == "more") then
        -- v1.65 : liste complete (depannage, diag, perf, passage...)
        Core.say(Core.T("cmdsMore"))
    else
        -- v1.65 : aide courte (commandes de joueur) ; le reste : /warpath aide plus
        Core.say(Core.T("cmds"))
    end
end

------------------------------------------------------------------
-- Raccourcis clavier (Echap > Raccourcis > AddOns > Oghoule's Warpath) : voir Bindings.xml
------------------------------------------------------------------
-- v1.41 : pendant une commande /warpath, les messages s'affichent toujours (meme si le chat est reduit)
do
    local raw = SlashCmdList["WARPATH"]
    SlashCmdList["WARPATH"] = function(msg)
        if State.asleep then   -- v1.58 : personnage de l'autre camp
            local n = Core.D.FACTION_NAME or {}
            Core.say(Core.T("asleep", (Core.Lang() == "en" and n.en or n.fr) or "?"), true)
            return
        end
        State.inCommand = true
        local ok, err = pcall(raw, msg)
        State.inCommand = false
        if not ok then Core.say(Core.T("errInternal", tostring(err)), "error") end
    end
end

_G.BINDING_HEADER_WARPATH = "Oghoule's Warpath"
-- v1.46 : noms des raccourcis selon la langue du jeu (lus avant les sauvegardes, donc pas la langue de l'addon)
do
    local fr = (GetLocale and GetLocale() == "frFR")
    local function B(f, e) return fr and f or e end
    _G.BINDING_NAME_WARPATH_OK = B("Valider / passer l'étape", "Confirm / skip the step")
    _G.BINDING_NAME_WARPATH_PREV = B("Voir l'étape précédente", "Show the previous step")
    _G.BINDING_NAME_WARPATH_NEXT = B("Voir l'étape suivante", "Show the next step")
    _G.BINDING_NAME_WARPATH_TOGGLE = B("Afficher / cacher le guide", "Show / hide the guide")
    _G.BINDING_NAME_WARPATH_OPTIONS = B("Ouvrir les options", "Open the options")
    _G.BINDING_NAME_WARPATH_NOW = B("Revenir à l'étape actuelle", "Back to the current step")
    _G.BINDING_NAME_WARPATH_MINI = B("Mode compact / normal", "Compact / normal mode")
    _G["BINDING_NAME_CLICK WarpathTarget1:LeftButton"] = B("Cibler la 1re cible de l'étape", "Target the step's 1st target")
    _G["BINDING_NAME_CLICK WarpathTarget2:LeftButton"] = B("Cibler la 2e cible de l'étape", "Target the step's 2nd target")
end
_G.WarpathBinding = function(action)
    if State.asleep then return end   -- v1.58 : personnage de l'autre camp
    if action == "ok" then Flow.Ignore()
    elseif action == "prev" then Flow.Peek(-1)
    elseif action == "next" then Flow.Peek(1)
    elseif action == "now" then Flow.BackToNow()
    elseif action == "toggle" then SlashCmdList.WARPATH("toggle")
    elseif action == "mini" then Window.ToggleMini()
    elseif action == "options" then SlashCmdList.WARPATH("options") end
end

-- Premier lancement : courte presentation
-- Quoi de neuf : les nouveautes depuis la derniere version que tu as vue (une fois par compte)
local NEWS = {
    { v = "1.65", fr = "Plus de quêtes entre les niveaux 30 et 37 : Desolace s'étoffe (Catch of the Day, la caravane Gizelton, Portals of the Legion, et la boucle d'Ethel Rethor aussi en Bande de guerre). Nouvelle zone Alterac Mountains (Tarren Mill) entre Desolace et Dustwallow : les quêtes d'Alterac, plus Gol'dir, Bracers of Binding et Frostmaw (prise à Thunder Bluff). Elles n'ouvrent plus le guide Arathi. Quelques quêtes prises en passant : Thundering Hearts (Undercity, Stormheart en Thousand Needles), les livraisons de Kravel (Hemet Nesingwary, Wharfmaster Dizzywig) et Alliance Relations (Takata).",
      en = "More quests between levels 30 and 37: Desolace grows (Catch of the Day, the Gizelton caravan, Portals of the Legion, and the Ethel Rethor loop in the Warband route too). New Alterac Mountains zone (Tarren Mill) between Desolace and Dustwallow: the Alterac quests, plus Gol'dir, Bracers of Binding and Frostmaw (picked up in Thunder Bluff). They no longer open the Arathi guide. A few quests picked up on the way: Thundering Hearts (Undercity, Stormheart in Thousand Needles), Kravel's deliveries (Hemet Nesingwary, Wharfmaster Dizzywig) and Alliance Relations (Takata)." },
    { v = "1.65", fr = "Plus de quêtes entre les niveaux 35 et 45 : deux nouvelles zones, Swamp of Sorrows (Stonard, après Stranglethorn) et Badlands (Kargath, après Arathi), et une quinzaine de quêtes en plus dans The Riverglades (Powderfuse Port, Na'zok, Gelinda, et quatre élites pour les groupes). L'arrêt à Undercity passe au début d'Arathi.",
      en = "More quests between levels 35 and 45: two new zones, Swamp of Sorrows (Stonard, after Stranglethorn) and Badlands (Kargath, after Arathi), and about fifteen more quests in The Riverglades (Powderfuse Port, Na'zok, Gelinda, and four elites for groups). The Undercity stop moves to the start of Arathi." },
    { v = "1.65", fr = "Plus de farm du niveau 1 au niveau 32 : les étapes « Vise le niveau » des guides 1-32 sont retirées, remplacées par des quêtes. Stonetalon : Letter to Jin'Zil, Jin'Zil's Forest Magic et Cenarius' Legacy (Stonetalon Peak). The Sacred Flame (Thunder Bluff, Ashenvale, Freewind), Steelsnap, la chaîne Elixir of Agony jusqu'au bout (Hillsbrad), et le camp Forever de Gloomrise en Mulgore (4 quêtes) au passage à Thunder Bluff. Éclaireur en plus : Isha Awak, A New Ore Sample, Gerenzo Wrenchwhistle, Deepmoss Spider Eggs, Bloodfury Bloodline, Her Name Is Olgra, Test of Strength, Pigments for Paints, Sacred Fire. Bande de guerre : Razorfen Kraul au début de Thousand Needles, Scarlet Monastery (Graveyard et Library) pendant Hillsbrad, Ordanus et The Den.",
      en = "No more grinding from level 1 to 32: the \"Aim for level\" steps of the 1-32 guides are gone, replaced by quests. Stonetalon: Letter to Jin'Zil, Jin'Zil's Forest Magic and Cenarius' Legacy (Stonetalon Peak). The Sacred Flame (Thunder Bluff, Ashenvale, Freewind), Steelsnap, the full Elixir of Agony chain (Hillsbrad), and the Forever camp of Gloomrise in Mulgore (4 quests) when you pass through Thunder Bluff. Scout also: Isha Awak, A New Ore Sample, Gerenzo Wrenchwhistle, Deepmoss Spider Eggs, Bloodfury Bloodline, Her Name Is Olgra, Test of Strength, Pigments for Paints, Sacred Fire. Warband: Razorfen Kraul at the start of Thousand Needles, Scarlet Monastery (Graveyard and Library) during Hillsbrad, Ordanus and The Den." },
    { v = "1.65", fr = "Moins de farm : plus d'étape « Vise le niveau 35 » à la fin de Desolace, ni d'étape « niveau conseillé » à l'entrée des zones 35-60. Tu peux arriver un peu plus bas, les quêtes suffisent. Quand une quête demande un niveau que tu n'as pas encore, OK la saute et le guide continue (il ne te dit plus de tuer des monstres).",
      en = "Less grinding: no more \"Aim for level 35\" step at the end of Desolace, nor \"recommended level\" steps when entering the 35-60 zones. You may arrive a bit lower; the quests are enough. When a quest needs a level you don't have yet, OK skips it and the guide moves on (it no longer tells you to kill mobs)." },
    { v = "1.65", fr = "Mise à jour de la base de Questie. Azshara (Éclaireur) : Transmuted Tincture demande maintenant la chaîne de Furze (5 quêtes, faites avec Legashi : le chaudron est dans le camp). Hyjal : Grain of Memory se prend à Undercity à la fin des Eastern Plaguelands, avant Sawyer's Legacy. Bande de guerre : Saving the Best for Last retirée (elle demande maintenant toute la chaîne de Valthalak, de fin de jeu).",
      en = "Questie database update. Azshara (Scout): Transmuted Tincture now needs Furze's chain (5 quests, done with Legashi: the cauldron is in the camp). Hyjal: Grain of Memory is picked up in Undercity at the end of the Eastern Plaguelands, before Sawyer's Legacy. Warband: Saving the Best for Last removed (it now needs the whole Valthalak chain, endgame content)." },
    { v = "1.65", fr = "Options > Extras : messages du chat en trois niveaux, Essentiel (actions bloquées, changement de zone ou de guide), Normal ou Tout (avec les traces de dépannage), et copie des réglages d'un autre perso (jamais sa progression ni son parcours). /warpath aide donne maintenant une aide courte ; toutes les commandes : /warpath aide plus.",
      en = "Options > Extras: chat messages in three levels, Essential (blocked actions, zone or guide changes), Normal or Everything (with troubleshooting traces), and copying another character's settings (never their progress or route). /warpath help now gives a short help; all commands: /warpath help more." },
    { v = "1.65", fr = "Fenêtre du guide plus claire : une ligne d'action en gros (« Parle à X »), le nom du PNJ en entier avec le lieu en dessous, les autres quêtes à prendre chez lui dans la même case (« Aussi ici ») au lieu d'être répétées dans « La suite », et des pastilles en clair (« Chaîne 1/6 », « 3 bloquée(s) »).",
      en = "Clearer guide window: a big action line (\"Talk to X\"), the full NPC name with the place below it, the other quests to pick up from them in the same box (\"Also here\") instead of being repeated in \"Coming up\", and plain-word chips (\"Chain 1/6\", \"3 locked\")." },
    { v = "1.65", fr = "Aperçu des étapes : les boutons < > sont maintenant en haut, autour du numéro d'étape. Ils ne bougent plus avec la hauteur de l'étape : tu peux cliquer en rafale. Pendant un aperçu, la fenêtre passe en violet avec un bandeau « APERÇU » (clic : revenir à l'étape actuelle).",
      en = "Step preview: the < > buttons are now at the top, around the step number. They no longer move with the step's height, so you can click quickly. During a preview, the window turns purple with a \"PREVIEW\" banner (click: back to the current step)." },
    { v = "1.65", fr = "Options > Fenêtre : taille du texte (sans changer la taille de la fenêtre) et guide plus transparent en combat (coché par défaut ; opaque au survol). Mode équipe : les pastilles ont aussi une forme (coche = faite, losange = dans son journal, cercle vide = à faire).",
      en = "Options > Window: text size (without changing the window size) and fade the guide in combat (on by default; solid on mouse over). Team mode: dots also have a shape (check = done, diamond = in their log, empty circle = to do)." },
    { v = "1.65", fr = "Choix automatique de la zone : une zone commencée n'est plus quittée dès son niveau maximum s'il y reste des quêtes (ex. niveau 11 à l'étape 96/115 de Mulgore, envoyé en Barrens). Elle est quittée quand elle est finie ou 3 niveaux plus haut. La liste des zones ne la dit plus « achevée » ou « trop basse » avant.",
      en = "Automatic zone choice: a zone you started is no longer left at its maximum level while it still has quests (e.g. level 11 at step 96/115 of Mulgore, sent to the Barrens). It is left when finished or 3 levels higher. The zone list no longer calls it \"complete\" or \"too low\" before that." },
    { v = "1.64", fr = "Mulgore : Supervisor Fizsprocket est prise chez Morin Cloudstalker avec The Venture Co. et faite dans la même mine (Fizsprocket est au fond).",
      en = "Mulgore: Supervisor Fizsprocket is picked up from Morin Cloudstalker along with The Venture Co. and done in the same mine (Fizsprocket is at the back)." },
    { v = "1.64", fr = "Quêtes sautées sans raison : quand le guide fait rendre plusieurs quêtes d'un coup et que tu en as rendu une en avance, il ne croit plus que tu as dépassé cette étape. Avant, toutes les quêtes à prendre d'ici là étaient sautées (ex. Mulgore : The Longwalkers rendue tôt à Cairne, A Sacred Burial n'était plus proposée).",
      en = "Quests skipped for no reason: when the guide has you turn in several quests at once and you turned one in early, it no longer thinks you have passed that step. Before, every quest to pick up until then was skipped (e.g. Mulgore: The Longwalkers turned in early to Cairne, A Sacred Burial was no longer offered)." },
    { v = "1.63", fr = "Quêtes de classe et de métier proposées : la fenêtre dit maintenant de quoi parle la chaîne, pourquoi la faire (sort à apprendre, arme, ou seulement de l'XP) les sorts que tu apprends et ses récompenses, avec l'icône et la couleur de chaque objet. Survole un objet ou un sort pour voir ses stats (Maj-clic : lien dans la discussion, Ctrl-clic : cabine d'essayage). Toutes les classes, toutes les races et tous les métiers (spécialisations comprises).",
      en = "Suggested class and profession quests: the window now says what the chain is about, why you'd do it (spell to learn, weapon, or just XP) the spells you learn and its rewards, with each item's icon and color. Hover an item or spell to see its stats (Shift-click: link in chat, Ctrl-click: dressing room). All classes, races and professions (specializations included)." },
    { v = "1.63", fr = "Parcours Bande de guerre : bouton « Prochain donjon » dans Options > Donjons. Il dit dans la discussion quel est le prochain donjon de la zone, à quelle étape il arrive, combien d'étapes il reste avant, combien de ses quêtes tu as déjà et lesquelles il te manque.",
      en = "Warband route: \"Next dungeon\" button in Options > Dungeons. It tells you in chat the zone's next dungeon, at which step it comes, how many steps are left before it, how many of its quests you already have and which ones you're missing." },
    { v = "1.63", fr = "Parcours Bande de guerre : un donjon n'est plus sauté quand tu as encore ses quêtes dans ton journal. Avant, une quête rendue plus loin dans la zone faisait croire au guide que tu l'avais dépassé (Wailing Caverns sauté avec 5 quêtes sur 8 en main).",
      en = "Warband route: a dungeon is no longer skipped while its quests are still in your log. Before, a quest turned in further along the zone made the guide think you had passed it (Wailing Caverns skipped with 5 of 8 quests in your log)." },
    { v = "1.63", fr = "Parcours Bande de guerre : le sud des Barrens n'est plus sauté. Tu y fais Camp Taurajo et Bael Modan (quêtes de Mangletooth et de Gann Stonespire) ; les Crossroads et Razorfen restent au parcours Éclaireur. Tu arrives ainsi à Hillsbrad au niveau 27, comme en Éclaireur, au lieu de 25.",
      en = "Warband route: the southern Barrens are no longer skipped. You do Camp Taurajo and Bael Modan there (Mangletooth and Gann Stonespire quests); the Crossroads and Razorfen stay in the Scout route. You now reach Hillsbrad at level 27, as in Scout, instead of 25." },
    { v = "1.63", fr = "Trajets à pied : quand l'objectif est tout près (moins de 80 m) et plus près que le trajet, la flèche y va tout droit. Avant, à Shadowprey Village, elle te faisait remonter la côte pour redescendre vers Drulzegar, parce que le trajet était prévu pour qui arrive par le haut.",
      en = "Walking routes: when the objective is very close (under 80 yards) and closer than the route, the arrow goes straight to it. Before, in Shadowprey Village, it sent you up the hill and back down to Drulzegar, because the route was meant for someone arriving from the top." },
    { v = "1.63", fr = "Desolace : Kodo Roundup a enfin ses cibles (Aged Kodo et Dying Kodo, icône « utiliser un objet »), comme toutes les quêtes où l'on utilise un objet sur un monstre. Khan Dez'hepah se rend tout de suite à Ghost Walker Post, tout près : tu prends Centaur Bounty avant l'escorte de la caravane et tu ramasses les oreilles des Kolkar en chemin.",
      en = "Desolace: Kodo Roundup finally has its targets (Aged Kodo and Dying Kodo, \"use an item\" icon), like every quest where you use an item on a creature. Khan Dez'hepah is turned in right away at nearby Ghost Walker Post: you pick up Centaur Bounty before the caravan escort and collect Kolkar ears along the way." },
    { v = "1.63", fr = "The Riverglades : la flèche suit enfin les trajets à pied (contourne les falaises et les rivières) au lieu d'aller tout droit. Trajets et passages entre zones recalculés avec la dernière version de Shortest Path Forever.",
      en = "The Riverglades: the arrow now follows walking routes (around cliffs and rivers) instead of going straight. Walking routes and zone passages recomputed with the latest Shortest Path Forever." },
    { v = "1.63", fr = "Nouveau guide Shen'dralas (45-47), la zone de Forever entre Desolace et Feralas : les quêtes neutres des pylônes et du Magister, entre Dustwallow Marsh (2) et Feralas. Les chaînes des centaures Gelkis et Magram (réputation Amical) sont sautées. La flèche connaît les entrées depuis Desolace et Feralas. Zephras Isle : les étapes où il faut parler à un PNJ ne disent plus de le tuer (ex. The Anchors of Zephras).",
      en = "New Shen'dralas guide (45-47), the Forever zone between Desolace and Feralas: the neutral pylon and Magister quests, between Dustwallow Marsh (2) and Feralas. The Gelkis and Magram centaur chains (Friendly reputation) are skipped. The arrow knows the entrances from Desolace and Feralas. Zephras Isle: steps where you talk to an NPC no longer tell you to kill it (e.g. The Anchors of Zephras)." },
    { v = "1.63", fr = "Trajets à pied : après avoir cliqué sur une étape dans la liste, la flèche passe bien au point suivant dès que tu atteins un point du trajet (avant : elle restait sur le point dépassé et pointait vers l'arrière jusqu'au prochain monstre tué ou objet ramassé).",
      en = "Walking routes: after clicking a step in the list, the arrow now moves to the next point as soon as you reach a point of the route (before: it stayed on the point you had passed and pointed backward until the next kill or loot)." },
    { v = "1.62", fr = "Montée de niveau : la touche de peinture derrière le titre est maintenant rouge Horde (avant : couleur de ta classe, assombrie).",
      en = "Level up: the paint stroke behind the title is now Horde red (before: your class color, darkened)." },
    { v = "1.62", fr = "Thunder Bluff : la flèche ne te renvoie plus en haut de l'ascenseur une fois en bas, et ne vise plus l'objectif en ligne droite à travers les montagnes une fois en haut (ex. Thunder Bluff vers Desolace). Trajets à pied : les passages notés pendant un vol ou au bord d'une carte ne servent plus de faux raccourcis à travers le continent (le vol conseillé pouvait disparaître). Mulgore vers Desolace : seulement par le Skywatcher Plateau, au nord, en passant d'abord par le bas de sa montée.",
      en = "Thunder Bluff: the arrow no longer sends you back up the elevator once you are at the bottom, and no longer points straight at the objective through the mountains once at the top (e.g. Thunder Bluff to Desolace). Walking routes: passages noted during a flight or at the edge of a map no longer act as fake shortcuts across the continent (the suggested flight could disappear). Mulgore to Desolace: only through Skywatcher Plateau, to the north, starting at the bottom of its climb." },
    { v = "1.61", fr = "Vols : la flèche ne fait plus l'aller-retour entre le maître de vol et le trajet à pied. Près du maître de vol, le vol conseillé disparaissait parce qu'il était comparé au prochain point du trajet (à quelques mètres) au lieu de l'objectif (ex. Orgrimmar vers Desolace). Même correction en sortant d'une ville.",
      en = "Flights: the arrow no longer bounces between the flight master and the walking path. Near the flight master, the suggested flight vanished because it was compared to the next point of the path (a few yards away) instead of the objective (e.g. Orgrimmar to Desolace). Same fix when leaving a city." },
    { v = "1.61", fr = "Zone automatique : le guide ne te fait plus sauter dans une zone trop haute. Parcours Bande de guerre : après Hillsbrad, il pouvait t'envoyer à Arathi Highlands (38-42) dès le niveau 32 à cause de quêtes de la chaîne Wet Job faites à Hillsbrad. Désormais, une zone n'est choisie automatiquement que si tu es au plus 2 niveaux sous son minimum. Quêtes de donjon en passant : plus de quête devenue grise (ex. Hidden Enemies pour Ragefire Chasm proposée au niveau 32).",
      en = "Automatic zone: the guide no longer jumps you into a zone that is too high. Warband route: after Hillsbrad, it could send you to Arathi Highlands (38-42) at level 32 because of Wet Job chain quests done in Hillsbrad. Now a zone is only picked automatically if you are at most 2 levels below its minimum. Dungeon quests on the way: no more grey quests (e.g. Hidden Enemies for Ragefire Chasm offered at level 32)." },
    { v = "1.60", fr = "Zeppelin Undercity <-> Grom'gol : le guide le connaît enfin. De Tirisfal vers Stranglethorn (ou l'inverse), la flèche montre la bonne tour au lieu de te faire marcher ou passer par Orgrimmar. Skyborne : sur Zephras Isle, la flèche montre le zeppelin de Thunder Bluff pour The Earthen Ring.",
      en = "Undercity <-> Grom'gol zeppelin: the guide finally knows it. From Tirisfal to Stranglethorn (or back), the arrow points to the right tower instead of making you walk or go through Orgrimmar. Skyborne: on Zephras Isle, the arrow points to the Thunder Bluff zeppelin for The Earthen Ring." },
    { v = "1.61", fr = "Parcours Éclaireur : moins de farm, plus de quêtes (environ 3 h de monstres en moins sur le 1-60). Nouvelles quêtes : Boulder Lode Mine et Northwatch (Barrens), Charred Vale et Calling in the Reserves (Stonetalon), The Tear of the Moons (sud des Barrens), Ethel Rethor, Rackmore's Treasure, Hate the Hatefury et Hand of Iruxos (Desolace), Legashi Stronghold (Azshara), Little Pamela et Augustus (Plaguelands), The Jeremiah Blues (Undercity). Eastern Plaguelands : les quêtes de Nathanos (niveau 54) viennent après celles de Darrowshire, plus à l'entrée de la zone (les deux parcours).",
      en = "Scout route: less grinding, more quests (about 3 h fewer mobs over 1-60). New quests: Boulder Lode Mine and Northwatch (Barrens), Charred Vale and Calling in the Reserves (Stonetalon), The Tear of the Moons (southern Barrens), Ethel Rethor, Rackmore's Treasure, Hate the Hatefury and Hand of Iruxos (Desolace), Legashi Stronghold (Azshara), Little Pamela and Augustus (Plaguelands), The Jeremiah Blues (Undercity). Eastern Plaguelands: Nathanos's quests (level 54) now come after the Darrowshire ones, no longer at the zone entrance (both routes)." },
    { v = "1.60", fr = "Parcours Bande de guerre : Stonetalon Mountains revient entre les Barrens et Ashenvale. Sans elle, tu arrivais à Ashenvale vers le niveau 20 au lieu de 23 (et à Hillsbrad vers 25 au lieu de 27), avec des quêtes trop dures. Les deux parcours arrivent maintenant dans chaque zone au même niveau, à 1 près. Le Cozy Sleeping Bag passe par Sun Rock Retreat dans ce guide (plus de détour par Talondeep depuis Zoram'gar).",
      en = "Warband route: Stonetalon Mountains is back between the Barrens and Ashenvale. Without it, you reached Ashenvale around level 20 instead of 23 (and Hillsbrad around 25 instead of 27), with quests that were too hard. Both routes now reach each zone at the same level, give or take 1. The Cozy Sleeping Bag goes through Sun Rock Retreat in that guide (no more Talondeep detour from Zoram'gar)." },
    { v = "1.60", fr = "Quêtes facultatives : une quête plus loin qui demande un niveau que tu n'as pas encore ne fait plus disparaître les étapes facultatives et les notes juste avant elle (ex. Burning Steppes : Dragonkin Menace et A Taste of Flame, sautées si tu arrivais un niveau sous Attunement to the Core).",
      en = "Optional quests: a quest further on that needs a level you don't have yet no longer hides the optional steps and notes just before it (e.g. Burning Steppes: Dragonkin Menace and A Taste of Flame, skipped if you arrived one level below Attunement to the Core)." },
    { v = "1.60", fr = "Quêtes perdues en route : une quête rendue « en passant » (ex. Practical Prey à Sen'jin, Raptor Horns à Ratchet) ou une remise facultative déjà faite ne fait plus sauter le guide loin devant. Avant, les quêtes à prendre entre les deux étaient perdues (ex. Kolkar, Minshina et Zalazane à Durotar). Durotar : Practical Prey se rend maintenant dès le premier passage à Sen'jin.",
      en = "Quests lost along the way: a quest turned in \"on the way\" (e.g. Practical Prey in Sen'jin, Raptor Horns in Ratchet) or an optional turn-in already done no longer makes the guide jump far ahead. Before, the quests to pick up in between were lost (e.g. Kolkar, Minshina and Zalazane in Durotar). Durotar: Practical Prey is now turned in on your first visit to Sen'jin." },
    { v = "1.58", fr = "Données de Questie mises à jour (QuestieDB 1.1.10) : 11 nouvelles quêtes, 318 quêtes et 34 PNJ corrigés (surtout à Mount Hyjal).",
      en = "Questie data updated (QuestieDB 1.1.10): 11 new quests, 318 quests and 34 NPCs corrected (mostly in Mount Hyjal)." },
    { v = "1.58", fr = "Warpath et Highroad installés ensemble : la version de l'autre camp dort maintenant pour de bon. Avant, une partie continuait en cachette (ex. « Victoire ! » écrit deux fois après un joueur tué, et la cinématique de niveau risquait de s'afficher deux fois).",
      en = "Warpath and Highroad installed together: the other faction's version now truly sleeps. Before, part of it kept running in the background (e.g. \"Victory!\" written twice after a player kill, and the level-up cinematic could show twice)." },
    { v = "1.59", fr = "Étapes « Monte au niveau X » : elles s'affichent de nouveau quand tu es sous ce niveau. Avant, le guide les sautait et passait à la suite, et la quête qui demandait ce niveau était repoussée à plus tard.",
      en = "\"Reach level X\" steps: they show again when you are below that level. Before, the guide skipped them and moved on, and the quest needing that level was put off until later." },
    { v = "1.58", fr = "Fin d'une zone choisie à la main : le guide passe à la zone suivante (avant : rien ne se passait après le OK de la dernière étape).",
      en = "End of a zone you picked yourself: the guide moves on to the next zone (before: nothing happened after the last step's OK)." },
    { v = "1.58", fr = "Thousand Needles : à la fin de la zone, un détour par Gadgetzan (Tanaris), juste au sud de la piste, pour prendre son point de vol, utile plus tard.",
      en = "Thousand Needles: at the end of the zone, a detour to Gadgetzan (Tanaris), just south of the racetrack, to grab its flight path for later." },
    { v = "1.58", fr = "Sur un personnage de l'Alliance, Warpath se met en veille (pas de fenêtre, de flèche ni de bouton) et le dit en une ligne. Préparation d'Oghoule's Highroad, la future version Alliance.",
      en = "On an Alliance character, Warpath goes to sleep (no window, arrow or button) and says so in one line. Getting ready for Oghoule's Highroad, the upcoming Alliance version." },
    { v = "1.57", fr = "Quêtes automatiques : quand tu parles à un PNJ, toute quête que le guide actuel te fera prendre est prise tout de suite, même si son tour n'est pas encore venu (avant : seulement les quêtes des prochaines étapes, et il fallait parfois recliquer le PNJ). Les remises se font aussi dès que l'objectif est fini, sans attendre.",
      en = "Auto quests: when you talk to an NPC, any quest the current guide will have you pick up is accepted right away, even if its turn hasn't come yet (before: only quests from the next few steps, and you sometimes had to click the NPC again). Turn-ins also happen as soon as the objective is done, without waiting." },
    { v = "1.57", fr = "Nouveau personnage : l'écran de choix du parcours (Bande de guerre / Éclaireur) attend la fin de la cinématique d'intro. Avant, il s'ouvrait derrière elle et Échap (pour passer la cinématique) le fermait en gardant Éclaireur sans te demander. Tu peux toujours changer avec /warpath parcours.",
      en = "New character: the path choice screen (Warband / Scout) waits for the intro cinematic to end. Before, it opened behind it and Escape (to skip the cinematic) closed it, keeping Scout without asking you. You can still change with /warpath path." },
    { v = "1.57", fr = "Trophées de guerre : la difficulté du combat (facile, serré, de justesse) est de nouveau notée ; ta vie restante n'était jamais lue à la fin du combat. Les anciennes victoires montrent seulement la durée du combat.",
      en = "War Trophies: the fight difficulty (easy, close, barely) is recorded again; your remaining health was never read at the end of the fight. Older victories only show the fight's duration." },
    { v = "1.57", fr = "Rappel du Cozy Sleeping Bag : le bonus « Well-Rested » est maintenant reconnu (avant : le guide disait que ton bonus n'était pas actif alors qu'il l'était).",
      en = "Cozy Sleeping Bag reminder: the \"Well-Rested\" bonus is now recognized (before: the guide said your bonus wasn't active when it was)." },
    { v = "1.57", fr = "Mode équipe : après un /reload en pleine soirée, la soirée continue même si le jeu met quelques secondes à retrouver ton groupe (avant : elle s'arrêtait tout de suite).",
      en = "Team mode: after a /reload during a session, the session goes on even if the game takes a few seconds to find your group again (before: it stopped right away)." },
    { v = "1.57", fr = "Quêtes de donjon en passant : un troll ou un orc en Bande de guerre se voit de nouveau proposer Hidden Enemies (Ragefire Chasm) chez Thrall à Orgrimmar.",
      en = "Dungeon quests on the way: a troll or orc on the Warband path is offered Hidden Enemies (Ragefire Chasm) at Thrall in Orgrimmar again." },
    { v = "1.57", fr = "Démoniste troll : la quête du marcheur du Vide (Creature of the Void, à Orgrimmar) est maintenant proposée ; elle était réservée aux orcs dans les données.",
      en = "Troll warlock: the voidwalker quest (Creature of the Void, in Orgrimmar) is now offered; it was orc-only in the data." },
    { v = "1.57", fr = "Valuable Vantages (Hillsbrad) : la flèche te mène d'un sommet à l'autre, les 3 (dont celui d'Alterac, juste au nord), au lieu d'un seul.",
      en = "Valuable Vantages (Hillsbrad): the arrow takes you from one peak to the next, all 3 (including the one in Alterac, just north), instead of only one." },
    { v = "1.57", fr = "Boutons de ciblage : 2 monstres au plus par objectif, les plus nombreux de la zone de la quête (avant : jusqu'à 11 boutons, avec des rares et des monstres d'une autre zone).",
      en = "Targeting buttons: at most 2 monsters per objective, the most common ones in the quest's zone (before: up to 11 buttons, including rares and monsters from another zone)." },
    { v = "1.57", fr = "Carte du monde : le chemin en perles dorées s'affiche aussi quand la carte ouverte est celle d'une ville (Thunder Bluff…) ou du continent, pas seulement celle de la zone du trajet.",
      en = "World map: the gold-bead path now also shows when the open map is a city (Thunder Bluff…) or the continent, not only the zone the route is in." },
    { v = "1.57", fr = "En vol : la destination et le temps restant s'affichent en gros sous la flèche (le temps écoulé si la durée de ce vol n'est pas encore connue).",
      en = "In flight: the destination and time left now show in large print under the arrow (time elapsed if this flight's duration isn't known yet)." },
    { v = "1.57", fr = "Guides : Durotar, toutes les quêtes du sud de Sen'jin (Kolkar Crag, Zalazane, Echo Isles, matriarche) se prennent d'un coup et se rendent ensemble (plus d'aller-retour) ; Barrens, Conscript of the Horde se prend en partant de Durotar même si tu n'as pas fini son guide ; Hillsbrad, les 30 crânes se ramassent pendant la forge, la mairie et la mine (plus besoin de les farmer d'un coup).",
      en = "Guides: Durotar, all of Sen'jin's southern quests (Kolkar Crag, Zalazane, Echo Isles, matriarch) are picked up in one go and turned in together (no more back-and-forth); Barrens, Conscript of the Horde is picked up on your way out of Durotar even if you didn't finish its guide; Hillsbrad, the 30 skulls are collected during the smithy, town hall and mine (no need to farm them all at once)." },
    { v = "1.56", fr = "Changer de continent : le guide choisit le zeppelin ou le bateau d'après le vrai trajet, avec tes vols connus des deux côtés (avant : deux lignes droites). Ex. Thunder Bluff → Loch Modan : vol vers Orgrimmar puis zeppelin (Grom'gol si tu connais Kargath), au lieu du bateau de Tanaris avec une longue marche depuis Camp Taurajo.",
      en = "Changing continents: the guide picks the zeppelin or the boat from the real trip, with the flights you know on both sides (before: two straight lines). E.g. Thunder Bluff → Loch Modan: flight to Orgrimmar then the zeppelin (Grom'gol if you know Kargath), instead of the Tanaris boat with a long walk from Camp Taurajo." },
    { v = "1.56", fr = "GPS : objectif dans une autre zone (ex. Barrens → Stonetalon) et tu pars d'ailleurs que l'étape d'avant (quête spéciale, détour) : la flèche t'envoie au passage entre les zones (col, pont, entrée de vallée) au lieu d'aller tout droit dans la montagne. Plusieurs zones à traverser : un passage après l'autre. Les pointillés montrent le chemin jusqu'à l'objectif. Si un vol est plus rapide, rien ne change : le guide te propose le vol.",
      en = "GPS: objective in another zone (e.g. Barrens → Stonetalon) and you start somewhere other than the previous step (special quest, detour): the arrow sends you to the crossing between the zones (pass, bridge, valley entrance) instead of straight into the mountains. Several zones to cross: one crossing after the other. The dotted line shows the way to the objective. If a flight is faster, nothing changes: the guide suggests the flight." },
    { v = "1.56", fr = "Objectif sur l'autre continent depuis Thunder Bluff, Orgrimmar ou Undercity : le guide propose de nouveau le zeppelin ou le bateau (et le vol pour y aller) au lieu de seulement t'envoyer à la sortie de la ville. Ex. Thunder Bluff → Westfall : vol vers Orgrimmar, puis zeppelin pour Grom'gol.",
      en = "Objective on the other continent from Thunder Bluff, Orgrimmar or Undercity: the guide suggests the zeppelin or the boat again (and the flight to get there) instead of only sending you to the city exit. E.g. Thunder Bluff → Westfall: flight to Orgrimmar, then the zeppelin to Grom'gol." },
    { v = "1.56", fr = "Flèche : pour aller à Thunder Bluff depuis les Barrens (ou à Orgrimmar depuis les Barrens, à Undercity depuis Silverpine), elle te fait passer par la zone voisine : route de Camp Taurajo, puis l'ascenseur. Avant : elle visait la ville en ligne droite, à travers les montagnes.",
      en = "Arrow: to reach Thunder Bluff from the Barrens (or Orgrimmar from the Barrens, Undercity from Silverpine), it now takes you through the neighboring zone: the Camp Taurajo road, then the elevator. Before: it pointed at the city in a straight line, through the mountains." },
    { v = "1.55", fr = "GPS : trajets à pied recalculés pour tous les guides, plus directs. Les petits crochets et allers-retours inutiles sont enlevés ; seuls restent les points qui contournent vraiment une crête, une falaise ou une rivière.",
      en = "GPS: walking routes recalculated for every guide, more direct. Small useless bends and back-and-forths are removed; only the points that really go around a ridge, a cliff or a river remain." },
    { v = "1.55", fr = "GPS : tu peux couper. Si tu quittes le chemin conseillé et que tu te rapproches de l'objectif plus vite qu'en le suivant, la flèche arrête de te ramener sur le chemin et va tout droit.",
      en = "GPS: you can cut corners. If you leave the suggested path and get closer to the objective faster than by following it, the arrow stops pulling you back to the path and points straight ahead." },
    { v = "1.55", fr = "Mode équipe, pastilles plus grandes et nouvelles couleurs, bien distinctes : vert = déjà faite, or = dans son journal (en cours), gris = à faire (avant : toutes presque rouges, « à faire » presque invisible). Survole le titre de l'étape ou une ligne de « La suite » : le nom de chaque coéquipier et où il en est (déjà faite, dans son journal, à faire). En test, « Quitter » rappelle que les faux coéquipiers restent jusqu'à /warpath equipe test off.",
      en = "Team mode, bigger dots with new, clearly distinct colors: green = already done, gold = in their quest log (in progress), grey = to do (before: all nearly red, \"to do\" almost invisible). Hover the step title or a line of \"Next\": each teammate's name and where they stand (already done, in their quest log, to do). In test mode, \"Leave\" reminds you the fake teammates stay until /warpath team test off." },
    { v = "1.55", fr = "Affichage : une fenêtre du mode équipe ouverte en même temps que les options ne se mélange plus avec elles (fond de l'une, textes de l'autre). La dernière ouverte, ou celle sur laquelle tu cliques, passe entière devant. Le bandeau « EN ÉQUIPE » suit tout de suite le passage à la fenêtre compacte et le retour (avant : jusqu'à 1 s d'attente).",
      en = "Display: a team mode window open at the same time as the options no longer mixes with them (one's background, the other's text). The last one opened, or the one you click, comes fully to the front. The \"TEAM\" banner now follows the switch to the compact window and back right away (before: up to 1 s wait)." },
    { v = "1.55", fr = "Mode équipe, plan de la soirée plus logique : il se construit étape par étape avec les niveaux prévus à chaque moment de la soirée, ne commence jamais par une zone trop haute (au plus 1 niveau au-dessus du plus bas de l'équipe), ne redescend jamais vers une zone qui commence plus bas que la précédente (ni que ta zone actuelle) et compte le trajet (rien sur place, ~10 min dans le même continent, ~20 min d'un continent à l'autre). La zone de départ d'une race absente de l'équipe n'est choisie que si elle rapporte nettement plus. Zephras Isle n'est proposée que s'il y a au moins 2 Skyborne dans l'équipe.",
      en = "Team mode, a more sensible evening plan: it is built step by step with the levels expected at each point of the evening, never starts with a zone that is too high (at most 1 level above the team's lowest), never goes back down to a zone that starts lower than the previous one (or than your current zone) and counts travel (nothing if you stay, ~10 min on the same continent, ~20 min to another continent). The starting zone of a race not in the team is only picked if it is clearly better. Zephras Isle is only offered with at least 2 Skyborne in the team." },
    { v = "1.55", fr = "Vols : le guide connaît maintenant la vraie durée de chaque vol Horde (durées de WoW Classic, vérifiées sur 15 vols de Forever) au lieu de l'estimer en ligne droite. Il choisit mieux entre voler et marcher, et le temps restant s'affiche dès ton premier vol. Chaque vol que tu fais corrige la durée s'il le faut.",
      en = "Flights: the guide now knows the real duration of every Horde flight (WoW Classic times, checked against 15 Forever flights) instead of guessing from a straight line. It picks better between flying and walking, and the time left shows from your very first flight. Every flight you take corrects the duration if needed." },
    { v = "1.54", fr = "Mode équipe à plusieurs : dans un groupe de 3 joueurs ou plus, l'invitation va à tous ceux qui ont Warpath. La soirée réunit tous ceux qui disent oui ; celui qui refuse garde seul son guide, les autres jouent ensemble. Un joueur qui accepte en retard (ou qui arrive dans le groupe) rejoint la soirée en cours. Le plan et les niveaux prévus comptent toute l'équipe ; le bandeau montre la distance du plus loin. Essayer seul : /warpath equipe test 2 (un faux coéquipier propose, l'autre refuse).",
      en = "Team mode with more players: in a group of 3 or more, everyone with Warpath gets the invitation. The evening gathers everyone who says yes; whoever declines keeps their own guide alone, the others play together. A player who accepts late (or joins the group) joins the evening in progress. The plan and expected levels count the whole team; the banner shows the distance of the farthest one. Try it alone: /warpath team test 2 (one fake teammate offers, the other declines)." },
    { v = "1.54", fr = "Mode équipe, corrections : un /reload pendant le choix de l'activité ramène l'écran de choix ; un /reload quand ton coéquipier est parti te remet sur ton guide d'avant la soirée ; un coéquipier en chargement ne met plus fin à la soirée ; un coéquipier qui quitte le groupe puis revient est de nouveau invité ; sans activité commune, les autres ne restent plus à attendre ; un ancien coéquipier qui n'a plus Warpath n'est plus compté (ni pastilles venues de la mémoire) ; l'invitation reste 45 s à l'écran même si elle a attendu la fin d'un combat.",
      en = "Team mode fixes: a /reload while the activity is being picked brings the choice screen back; a /reload after your teammate left puts you back on your guide from before the evening; a teammate on a loading screen no longer ends the evening; a teammate who leaves the group and comes back is invited again; with no shared activity, the others no longer wait forever; a former teammate who no longer has Warpath is not counted (no dots from memory); the invitation stays 45 s on screen even when it waited for combat to end." },
    { v = "1.54", fr = "Mode équipe : le bandeau « EN ÉQUIPE » s'affiche aussi au-dessus de la fenêtre compacte. Les fenêtres du mode équipe (invitation, choix de la soirée, activité suivante) ne s'ouvrent plus en plein combat : elles attendent la fin du combat.",
      en = "Team mode: the \"TEAM\" banner now also shows above the compact window. Team mode windows (invitation, evening choice, next activity) no longer open in the middle of a fight: they wait until combat ends." },
    { v = "1.53", fr = "Mode équipe, première partie : groupé avec des joueurs qui ont aussi Warpath, tu vois où ils en sont. Une pastille par coéquipier sur l'étape et dans « La suite » : or = déjà faite, vert = dans son journal, sombre = à faire. Seuls les membres de ton groupe reçoivent tes quêtes (case dans les options, onglet Extras). /warpath equipe pour le détail ; /warpath equipe test pour essayer seul avec un faux coéquipier.",
      en = "Team mode, part one: grouped with players who also have Warpath, you see where they are. One dot per teammate on the step and in \"Coming up\": gold = already done, green = in their log, dark = to do. Only your group members receive your quests (checkbox in the options, Extras tab). /warpath team for details; /warpath team test to try it alone with a fake teammate." },
    { v = "1.53", fr = "Mode équipe, soirée ensemble : en te groupant avec un joueur qui a Warpath, vous voyez tous les deux « Jouer ensemble / Chacun son guide ». Il faut deux oui (les boutons ne bougent jamais : un clic tardif ne fait pas d'erreur). Celui qui propose choisit l'activité parmi celles qui vous servent le plus à tous les deux : zone, donjon, ou rattrapage s'il y a 3 niveaux d'écart. Ensuite : bandeau « EN ÉQUIPE » avec la distance, consignes sur l'étape (partager la quête, attendre avant de rendre) et la liste des quêtes où aider ton coéquipier. Quitter le groupe ou « Quitter » te ramène à ton guide. Case dans les options (Extras). Planificateur : choisis la durée de la soirée (1, 2 ou 3 h) et l'addon compose un plan de 1 à 3 activités qui rapporte le plus à vous deux, avec le niveau prévu de chacun en fin de soirée ; quand une activité est finie (ou son temps dépassé), il propose la suivante (/warpath equipe suite).",
      en = "Team mode, evening together: when you group with a player who has Warpath, both of you see \"Play together / Own guide\". It takes two yeses (the buttons never move: a late click can't cause a mistake). Whoever offers first picks the activity among those that help both of you most: zone, dungeon, or catch-up with a 3-level gap. Then: a \"TEAM\" banner with the distance, hints on the step (share the quest, wait before turning in) and the list of quests where you can help your teammate. Leaving the group or \"Leave\" takes you back to your guide. Checkbox in the options (Extras). Planner: pick the evening's length (1, 2 or 3 h) and the addon builds a plan of 1 to 3 activities that pays off most for both of you, with each player's expected level at the end; when an activity is done (or over time), it offers the next one (/warpath team next)." },
    { v = "1.53", fr = "Nouveau : une cinématique à chaque niveau. L'interface s'efface, deux bandes noires se referment, ton personnage fait jouer ses muscles et un titre résume ton niveau selon ce qui l'a marqué (« Tueur de loups », « Messager de la Horde », « Pilleur de donjon », « Habitué du cimetière »…), avec la répartition de ton XP, le temps et tes morts. Attend la fin du combat ; un clic la ferme ; version spéciale au niveau 60. Deux cases dans les options (onglet Extras). Aperçu : /warpath apercu niveau. Bilan d'un niveau dans le chat : /warpath niveau [n].",
      en = "New: a cinematic at every level. The interface fades away, two black bars close in, your character flexes and a title sums up your level based on what stood out (\"Wolf Slayer\", \"Messenger of the Horde\", \"Dungeon Raider\", \"Graveyard Regular\"...), with your XP breakdown, time and deaths. Waits for combat to end; a click closes it; special version at level 60. Two checkboxes in the options (Extras tab). Preview: /warpath preview level. A level's summary in chat: /warpath level [n]." },
    { v = "1.53", fr = "Aperçu des étapes (< >) : la flèche, les épingles des cartes et les perles dorées restent sur ton étape actuelle pendant que tu regardes une autre étape ; la fenêtre montre toujours le texte et la distance de l'étape regardée. Une étape que tu cliques (« À suivre » ou chaîne) garde la flèche, comme avant.",
      en = "Step preview (< >): the arrow, map pins and gold beads stay on your current step while you look at another step; the window still shows the text and distance of the step you are looking at. A step you click (\"Coming up\" or chain) still gets the arrow, as before." },
    { v = "1.53", fr = "« Revenir à l'étape actuelle » affiche maintenant le même numéro d'étape que l'en-tête du guide (avant : un autre décompte, qui comptait aussi les étapes des autres classes).",
      en = "\"Back to the current step\" now shows the same step number as the guide header (before: a different count that also included other classes' steps)." },
    { v = "1.53", fr = "Quêtes laissées derrière toi : si tu n'as pas pris une quête que le guide compte te faire faire plus loin, elle t'est reproposée dès que tu repasses près de son PNJ (avant : seulement au camp où tu avais rendu ta dernière quête). Mulgore : Well Stones ramassées au puits de Winterhoof en même temps que le totem, plus d'aller-retour.",
      en = "Quests left behind: if you skipped a quest the guide plans to have you do later, it is offered again as soon as you pass near its NPC (before: only at the camp where you turned in your last quest). Mulgore: Well Stones picked up at the Winterhoof Water Well together with the totem, no more back-and-forth." },
    { v = "1.53", fr = "Remise en passant : quand une quête de ton journal est finie et que tu passes à moins de 40 m de son PNJ, le guide te la fait rendre tout de suite, même au milieu d'une chasse (sauf en combat), au lieu d'attendre son étape « Rendre ». OK pour passer.",
      en = "Turn in on the way: when a quest in your log is complete and you pass within 40 m of its NPC, the guide has you turn it in right away, even in the middle of a hunt (except in combat), instead of waiting for its \"Turn in\" step. OK to skip." },
    { v = "1.53", fr = "Chemin sur les cartes : les perles dorées s'affichent maintenant aussi en allant vers une zone de chasse (étape « Faire »), et disparaissent une fois sur place. Barrens : le point des Raptor Heads est déplacé sur l'oasis, là où sont les raptors.",
      en = "Path on the maps: the gold beads now also show on the way to a hunting area (\"Do\" step), and disappear once you are there. Barrens: the Raptor Heads point moved to the oasis, where the raptors are." },
    { v = "1.52", fr = "Barrens : Root Samples (Mebok Mizzyrix, Ratchet) est réservée aux herboristes ; sa prise devient facultative (OK pour passer si Mebok ne te la propose pas).",
      en = "Barrens: Root Samples (Mebok Mizzyrix, Ratchet) is for herbalists only; picking it up is now optional (click OK to skip if Mebok doesn't offer it)." },
    { v = "1.52", fr = "Moins de farm : en arrivant en Arathi par Tarren Mill, cinq quêtes des montagnes d'Alterac (Prison Break In, Stone Tokens, Helcular's Revenge, Infiltration et Gol'dir) et The Hammer May Fall ; en fin de parcours, la suite de Nathanos Blightcaller en Eastern Plaguelands (niveau 56, de Duskwing à Demetria ; les élites sont retirées si tu joues seul). Mount Hyjal presque au complet : la chaîne des dieux sauvages (avec un aller-retour à Moonglade) jusqu'au Staff of the Mountain et Ve'han au sommet, l'atelier de Kaylaena, Barkskin Burrow et Deadwood Den, et toutes les quêtes du sommet. Le registre des Sawyer se rend à Undercity en passant.",
      en = "Less grinding: on the way into Arathi through Tarren Mill, five Alterac Mountains quests (Prison Break In, Stone Tokens, Helcular's Revenge, Infiltration and Gol'dir) and The Hammer May Fall; at the end of the route, Nathanos Blightcaller's follow-up in the Eastern Plaguelands (level 56, from Duskwing to Demetria; elites are removed if you play solo). Mount Hyjal almost complete: the Wild Gods chain (with a round trip to Moonglade) up to the Staff of the Mountain and Ve'han at the summit, Kaylaena's workshop, Barkskin Burrow and Deadwood Den, and every summit quest. The Sawyer ledger is turned in at Undercity on the way." },
    { v = "1.52", fr = "Deux parcours au choix, présentés par un écran de cartes à l'ouverture (une fois par personnage) : Bande de guerre, où les donjons font partie du trajet avec leurs quêtes (tu quêtes seul le reste du temps), ou Éclaireur, le guide classique. Changer plus tard : bouton « Changer de parcours » dans les options (onglet Itinéraire) ou /warpath parcours. Rien n'est perdu en changeant.",
      en = "Two routes to choose from, shown on a card screen at startup (once per character): Warband, where dungeons are part of the route with their quests (you quest solo the rest of the time), or Scout, the classic guide. Change later: \"Change route\" button in the options (Route tab) or /warpath parcours. Nothing is lost when switching." },
    { v = "1.52", fr = "Fenêtre du guide : ton parcours (Bande de guerre ou Éclaireur) s'affiche au-dessus de la barre de progression (clic pour en changer) ; « Étape x / y » ne compte plus que les étapes de ton parcours ; un détour (entraîneur, quête de donjon en passant, prérequis) prend maintenant le titre de la fenêtre, avec l'étape du guide dessous (« Ensuite : … »). Options > Campagne : en Bande de guerre, les zones que ton parcours saute sont grisées (« Hors parcours »), toujours choisissables.",
      en = "Guide window: your route (Warband or Scout) is shown above the progress bar (click to change it); \"Step x / y\" now only counts the steps of your route; a detour (trainer, dungeon quest on the way, prerequisite) now takes the window title, with the guide step below (\"Then: ...\"). Options > Campaign: with Warband, the zones your route skips are greyed out (\"Off route\"), still selectable." },
    { v = "1.52", fr = "Fenêtre du guide repliable par parties, à la place de l'option « Fenêtre allégée » : un clic sur « LA SUITE » la replie (il reste « +N » pour la rouvrir) ; un clic sur « DÉTAILS » ne garde que le premier paragraphe du texte de l'étape ; « Autour de toi » reste replié par défaut. Maj + clic sur le « - » en haut de la fenêtre replie ou déplie tout d'un coup.",
      en = "The guide window folds by parts, replacing the \"Lighter window\" option: click \"COMING UP\" to fold it (\"+N\" reopens it); click \"DETAILS\" to keep only the first paragraph of the step text; \"Around you\" stays folded by default. Shift + click on the \"-\" at the top of the window folds or unfolds everything at once." },
    { v = "1.52", fr = "Bouton de l'objet de quête habillé comme l'addon (fond sombre, filet doré), de la hauteur de « Cibles de l'objectif » ; il se colle à droite de ce panneau et le suit (sans cibles : sous la fenêtre du guide). Il ne s'affiche plus pendant l'Intendance ni quand la fenêtre du guide est cachée.",
      en = "The quest item button now looks like the addon (dark background, gold border), as tall as \"Objective targets\"; it sticks to the right of that panel and follows it (no targets: under the guide window). It no longer shows during the Quartermaster or when the guide window is hidden." },
    { v = "1.52", fr = "Options allégées : une seule ligne pour la flèche (Warpath ou aucune), une case par carte pour le repère et le chemin, et moins de cases en double (afficher la fenêtre : clic droit sur le bouton de minicarte ; mode compact : le « - » de la fenêtre ; recalculer : automatique, ou /warpath now). La flèche intelligente et les trajets de vol connus sont toujours actifs. La liste des zones cache aussi celles qui commencent plus de 10 niveaux au-dessus du tien (case en bas pour les montrer). Le réglage « Priorité » (XP par heure / moins de trajets) est retiré : mesuré sur tout le 1-60, le premier ne sautait qu'une quête, et le second sautait surtout des quêtes de voyage utiles.",
      en = "Lighter options: one row for the arrow (Warpath or none), one checkbox per map for the marker and path, and fewer duplicate checkboxes (show the window: right-click the minimap button; compact mode: the \"-\" on the window; recalculate: automatic, or /warpath now). The smart arrow and known flight paths are always on. The zone list also hides zones starting more than 10 levels above yours (checkbox at the bottom to show them). The \"Priority\" setting (XP per hour / less travel) is removed: measured over the whole 1-60, the first skipped a single quest and the second mostly skipped useful travel quests." },
    { v = "1.52", fr = "Options rangées autrement : 7 onglets en deux groupes. TON AVENTURE : Parcours (ton parcours en deux cartes cliquables, ton style de jeu, la zone), Donjons, Quêtes à part (quêtes de classe, quêtes spéciales comme le sac de couchage, et quêtes de tes métiers). RÉGLAGES : Guidage (flèche, trajets et vols, cartes, ciblage), Propositions (toutes les cases « me proposer… » au même endroit, et ce que le guide fait pour toi), Fenêtre (fenêtre, messages, langue), Extras. Les métiers ne se cochent plus : le guide lit ceux que ton personnage a appris. Le texte de la case « Rappel d'entraîneur » était remplacé par celui d'une autre case : corrigé.",
      en = "Options reorganized: 7 tabs in two groups. YOUR JOURNEY: Route (your route as two clickable cards, your play style, the zone), Dungeons, Side quests (class quests, special quests like the sleeping bag, and your professions' quests). SETTINGS: Guidance (arrow, routes and flights, maps, targeting), Suggestions (every \"suggest to me\" checkbox in one place, and what the guide does for you), Window (window, messages, language), Extras. Professions are no longer ticked by hand: the guide reads the ones your character has learned. The \"Trainer reminder\" checkbox showed another checkbox's text: fixed." },
    { v = "1.52", fr = "Étape « Donjon » repensée : le nom du donjon en titre avec ses niveaux, la durée et l'XP estimées dessous, une ligne par quête du donjon (en main, à prendre ou dedans) et un bouton « Fiche du donjon ». Les informations moins urgentes (quêtes en attente de niveau, notes du lieu, quêtes en chemin) sont rangées sous « Autour de toi », replié par défaut (clic pour l'ouvrir). Le mode compact suit les détours et l'étape « Donjon ».",
      en = "Reworked \"Dungeon\" step: the dungeon name as the title with its levels, estimated time and XP below, one line per dungeon quest (in your log, to pick up, or inside) and a \"Dungeon sheet\" button. Less urgent information (quests waiting for a level, notes about the place, quests on the way) is tucked under \"Around you\", collapsed by default (click to open). Compact mode follows detours and the \"Dungeon\" step." },
    { v = "1.52", fr = "Chemin sur les cartes : des perles dorées montrent le chemin jusqu'au point visé par la flèche, sur la minicarte (elles s'estompent au bord quand l'objectif est loin) et sur la carte du monde. Elles suivent le trajet à pied quand il contourne un obstacle, sinon elles vont en ligne droite. Cachées une fois sur place dans une zone de chasse. Deux cases dans les options, section Cartes.",
      en = "Path on the maps: gold beads show the way to the point the arrow is aiming at, on the minimap (they fade at the edge when the objective is far) and on the world map. They follow the walking route when it goes around an obstacle, otherwise they go in a straight line. Hidden once you are in a hunting area. Two checkboxes in the options, Maps section." },
    { v = "1.52", fr = "Style de jeu « Donjon » ou « Les deux » : le guide te propose maintenant le donjon à l'avance, dès qu'il voit que les quêtes qui restent dans ta zone ne suffiront pas pour la prochaine étape « Niveau » (il te dit combien d'XP il manquera). Plus besoin d'attendre la fin de la zone pour savoir qu'il faudra farmer. Une seule question par étape.",
      en = "\"Dungeon\" or \"Both\" play style: the guide now suggests the dungeon ahead of time, as soon as it sees the quests left in your zone won't be enough for the next \"Level\" step (it tells you how much XP you'll be short). No more waiting for the end of the zone to find out you'll have to grind. Only one question per step." },
    { v = "1.52", fr = "Cozy Sleeping Bag (+3 % sur toute l'XP) : la chaîne est dans le guide, dès le sud de Camp Taurajo (vers 19), puis Westfall, Stonetalon, Loch Modan et Arathi, chaque morceau placé là où ton trajet passe. Ensuite, le guide te rappelle de te coucher 1 min dans le sac quand le bonus (2 h) est absent ou presque fini ; case « Rappel du sac de couchage » dans Comportement. Nouveau : les quêtes spéciales (Options > Classe) : la chaîne du sac y est, avec « Y aller » pour la faire tout de suite en détour (le guide te ramène ensuite à ta zone) ; en Éclaireur, le guide te la propose quand tu es dans une capitale à zeppelins.",
      en = "Cozy Sleeping Bag (+3% to all XP): the chain is in the guide, starting south of Camp Taurajo (around 19), then Westfall, Stonetalon, Loch Modan and Arathi, each part placed where your route goes. Afterwards, the guide reminds you to lie in the bag for 1 min when the bonus (2 h) is missing or almost over; \"Sleeping bag reminder\" box under Behavior. New: special quests (Options > Class): the bag chain is there, with \"Go now\" to do it right away as a detour (the guide then takes you back to your zone); on the Scout route, the guide suggests it when you are in a zeppelin city." },
    { v = "1.52", fr = "Guides de donjon rangés par passage : tout ce qui se fait en une visite d'abord ; les quêtes qui demandent de ressortir puis de revenir (collier d'Uldaman, princesse et Angerforge à Blackrock Depths, Kirtonos à Scholomance…) sont regroupées en « 2e passage » ou « 3e passage », facultatifs. Ajout des quêtes qui se rendent dans le donjon (restes du paladin et Platinum Discs à Uldaman, Commander Gor'shak et Dark Iron Legacy à Blackrock Depths, etc.).",
      en = "Dungeon guides organised by run: everything doable in one visit first; quests that need you to leave and come back (Uldaman necklace, the princess and Angerforge in Blackrock Depths, Kirtonos in Scholomance...) are grouped as optional \"Run 2\" or \"Run 3\". Added the quests turned in inside the dungeon (paladin remains and Platinum Discs in Uldaman, Commander Gor'shak and Dark Iron Legacy in Blackrock Depths, etc.)." },
    { v = "1.51", fr = "Guides 44-58 revus pour l'XP à l'heure. Quêtes élites ajoutées pour les groupes (cachées avec le style « Élites : jamais ») : Bring Me His Head et Death to the Executioner (Riverglades), Ley of the Land (Azshara), Ursius of the Shardtooth et Brumeran of the Chillwind (Winterspring). Moins de farm d'objets rares : Bristle Hills Bandits et A Taste of the Sea (Riverglades) et les messages aux Wildhammer (Hinterlands) deviennent facultatifs ; Gahz'ridian (Tanaris) est retirée.",
      en = "Level 44-58 guides reviewed for XP per hour. Elite quests added for groups (hidden with the \"Elites: never\" play style): Bring Me His Head and Death to the Executioner (Riverglades), Ley of the Land (Azshara), Ursius of the Shardtooth and Brumeran of the Chillwind (Winterspring). Less rare-item farming: Bristle Hills Bandits and A Taste of the Sea (Riverglades) and the Wildhammer messages (Hinterlands) become optional; Gahz'ridian (Tanaris) is removed." },
    { v = "1.51", fr = "Quêtes de donjon en passant : quand tu passes près d'un PNJ qui donne une quête de donjon, ou une quête de sa chaîne (à n'importe quelle étape), le guide te la fait prendre, ou rendre si elle est finie. À Orgrimmar, Thunder Bluff et Undercity, toute la ville compte (la plus proche d'abord). OK pour ne plus la proposer ; case « Quêtes de donjon en passant » dans Comportement.",
      en = "Dungeon quests on the way: when you pass near an NPC who gives a dungeon quest, or any quest of its chain (at any step), the guide has you pick it up, or turn it in if it is complete. In Orgrimmar, Thunder Bluff and Undercity, the whole city counts (closest first). OK to stop suggesting it; \"Dungeon quests on the way\" checkbox in Behavior." },
    { v = "1.51", fr = "Fil d'Ariane retiré : l'addon ne propose plus de garder un chemin après un détour. La flèche contourne déjà les obstacles grâce aux chemins calculés à l'avance (1.50).",
      en = "Breadcrumb trail removed: the addon no longer offers to keep a path after a detour. The arrow already goes around obstacles thanks to the paths computed ahead of time (1.50)." },
    { v = "1.50", fr = "Flèche plus futée : elle contourne maintenant les montagnes, falaises et grottes sur les trajets du guide, grâce à des chemins calculés à l'avance avec les cartes de marche de Shortest Path Forever (Cillian Berragan). Rien à installer, aucun calcul en jeu.",
      en = "Smarter arrow: it now goes around mountains, cliffs and caves on the guide's routes, using paths computed ahead of time from Shortest Path Forever's walking maps (Cillian Berragan). Nothing to install, no calculation in game." },
    { v = "1.50", fr = "Temps actif (/warpath temps) : le guide en cours s'affiche avec son titre, et non plus avec son code interne.",
      en = "Active time (/warpath time): the current guide now shows its title instead of its internal code." },
    { v = "1.50", fr = "Le message « action bloquée par le jeu » suit maintenant la langue choisie (il restait toujours en français).",
      en = "The \"action blocked by the game\" message now follows the chosen language (it always stayed in French)." },
    { v = "1.49", fr = "Guide plus malin : il ne t'interrompt plus en pleine chasse pour aller voir ton entraîneur (il attend ta prochaine quête au camp) et ne te ramène plus de loin vers lui ; il ne saute plus les quêtes d'un camp quand il te fait d'abord rendre une autre quête du même camp ; une quête devenue disponible à ton nouveau niveau ne te fait plus revenir en arrière (proposée quand tu repasses près du PNJ, sauf si elle ouvre une suite) ; la flèche va d'abord au chef quand une étape demande de le tuer (ex. Chief Sharptusk Thornmantle). Fenêtre de ciblage et bouton d'objet : plus d'action bloquée si un combat commence pendant que tu les déplaces.",
      en = "Smarter guide: it no longer interrupts your hunting to send you to your trainer (it waits for your next quest at camp) and no longer drags you back to them from far away; it no longer skips a camp's quests when it has you turn in another quest of the same camp first; a quest your new level just unlocked no longer drags you back (offered when you pass by the NPC again, unless it opens a follow-up); the arrow goes to the boss first when a step asks you to kill one (e.g. Chief Sharptusk Thornmantle). Targeting window and item button: no more blocked action if combat starts while you are moving them." },
    { v = "1.48", fr = "Bouton d'objet de quête déplaçable : Maj + glisser pour le placer où tu veux (hors combat), Maj + clic droit pour le recoller à côté du guide. Avec Maj, un clic n'utilise pas l'objet.",
      en = "Movable quest item button: Shift + drag to put it where you like (out of combat), Shift + right-click to dock it back next to the guide. With Shift, a click does not use the item." },
    { v = "1.48", fr = "Saccades toutes les 3-4 secondes corrigées (trouvées grâce à /warpath perf chez un joueur) : avec beaucoup de points de vol connus, le conseil de pierre de foyer refaisait des milliers de calculs de trajet toutes les 3 secondes. Les trajets sont maintenant calculés bien plus vite, et ce conseil n'est revu qu'après 30 m de marche (au plus toutes les 10 s).",
      en = "Stutter every 3-4 seconds fixed (found with /warpath perf on a player's PC): with many known flight points, the hearthstone advice redid thousands of route calculations every 3 seconds. Routes are now computed much faster, and this advice is only rechecked after walking 30 m (at most every 10 s)." },
    { v = "1.47", fr = "Saccades corrigées (vraie cause trouvée avec /warpath perf) : la flèche demandait ta position plusieurs fois par image et chaque demande créait des objets jetables, environ 900 Ko par seconde ; le jeu devait les nettoyer régulièrement, d'où une petite saccade toutes les 2 secondes environ sur certains PC. La position est maintenant calculée une fois par image, sans objets inutiles.",
      en = "Stutter fixed (real cause found with /warpath perf): the arrow asked for your position several times per frame and each request created throwaway objects, about 900 KB per second; the game had to clean them up regularly, hence a small hitch about every 2 seconds on some PCs. Your position is now computed once per frame, without needless objects." },
    { v = "1.47", fr = "Options > Classe plus claire : les quêtes de classe qui portent le même nom disent maintenant où elles mènent (ex. « Path of Defense › Forged Steel » et « Path of Defense › Heirloom Weapon »). Une fois une version faite, les autres restent dans la liste (« autre version ») mais ne te sont plus proposées d'office : fini le zeppelin pour Tirisfal après Forged Steel. Les vraies variantes d'une même quête (Call of Fire, Creature of the Void, Orbe d'Orahil) n'ont plus qu'une ligne.",
      en = "Clearer Options > Class: class quests with the same name now say where they lead (e.g. \"Path of Defense › Forged Steel\" and \"Path of Defense › Heirloom Weapon\"). Once one version is done, the others stay in the list (\"other version\") but are no longer offered on their own: no more zeppelin to Tirisfal after Forged Steel. True variants of one quest (Call of Fire, Creature of the Void, Orb of Orahil) now have a single line." },
    { v = "1.47", fr = "Saccades : nouvelle commande /warpath perf. Elle mesure pendant 60 s ce que fait l'addon (temps de chaque partie, saccades, repère du jeu, mémoire) et garde le résultat dans ta sauvegarde : envoie-le à l'auteur si le jeu saccade avec Warpath.",
      en = "Stutter: new /warpath perf command. It measures for 60 s what the addon does (time of each part, hitches, game waypoint, memory) and keeps the result in your save: send it to the author if the game stutters with Warpath." },
    { v = "1.47", fr = "Quêtes de classe intégrées au guide : la fenêtre qui propose une quête de classe a un nouveau bouton « Intégrer au guide ». Au lieu de quitter ton guide pour un détour, les étapes de la chaîne apparaissent dans ton guide de zone, près des bons PNJ (étiquette CLASSE). Les étapes situées ailleurs apparaissent dans le guide de leur zone. Pour l'enlever : rouvre la quête dans Options > Classe, « Retirer du guide ».",
      en = "Class quests in your guide: the window that suggests a class quest has a new \"Add to guide\" button. Instead of leaving your guide for a detour, the chain's steps show up in your zone guide, next to the right NPCs (CLASS tag). Steps elsewhere show up in their own zone's guide. To remove it: reopen the quest in Options > Class, \"Remove from guide\"." },
    { v = "1.47",fr = "Vol automatique de retour, en option : Options > Itinéraire, « Prendre le vol conseillé automatiquement » (décochée par défaut). À l'ouverture de la carte des vols, le vol conseillé part tout seul ; garde Maj enfoncée pour choisir toi-même. Sur la carte des vols, le carré vert laisse place à un losange doré Warpath qui pulse, avec l'étiquette « Vol conseillé ». Flèche : quand tu changes sa taille (Ctrl + molette ou options), elle grandit autour de son centre au lieu de se décaler.",
      en = "Automatic flight is back, as an option: Options > Route, \"Take the suggested flight automatically\" (off by default). When you open the flight map, the suggested flight takes off by itself; hold Shift to choose yourself. On the flight map, the green square makes way for a pulsing gold Warpath diamond, labeled \"Suggested flight\". Arrow: when you change its size (Ctrl + mouse wheel or options), it grows around its center instead of shifting." },
    { v = "1.46", fr = "Options plus simples à trouver : un nouvel onglet Apparence regroupe la fenêtre, la flèche et les cartes (affichage, taille, position), avec la même ligne de réglage de taille pour la fenêtre et la flèche. La flèche s'affiche en aperçu pendant que tu la règles. Itinéraire garde les trajets, les vols et le ciblage ; Automatisation devient Comportement, avec les messages et les extras. Sur la flèche : Ctrl + molette pour sa taille, clic droit pour un petit menu. Nouvel engrenage dans l'en-tête du guide et /warpath fleche : ouvrent l'onglet Apparence.",
      en = "Options easier to find: a new Appearance tab groups the window, the arrow and the maps (display, size, position), with the same size control for the window and the arrow. The arrow shows as a preview while you adjust it. Route keeps routes, flights and targeting; Automation becomes Behavior, with messages and extras. On the arrow: Ctrl + mouse wheel for its size, right-click for a small menu. New gear in the guide header and /warpath arrow: open the Appearance tab." },
    { v = "1.46", fr = "Objectif plus visible sur les cartes : un losange doré qui pulse le montre sur la carte du monde (le point jaune du jeu reste), et l'icône de la minicarte est plus grosse et pulse aussi. Pour le couper : Options > Apparence, « Repère animé sur les cartes ».",
      en = "Objective easier to see on the maps: a pulsing gold diamond shows it on the world map (the game's yellow dot stays), and the minimap icon is bigger and pulses too. To turn it off: Options > Appearance, \"Animated marker on the maps\"." },
    { v = "1.46", fr = "Moins de saccades en marchant : quand la flèche suit un objet, un chemin ou l'entrée d'une grotte, elle se déplace sans reconstruire toute la fenêtre du guide. Avant, l'image pouvait sauter toutes les 2 secondes environ.",
      en = "Less stutter while walking: when the arrow follows an item, a path or a cave entrance, it moves without rebuilding the whole guide window. Before, the picture could hitch about every 2 seconds." },
    { v = "1.46", fr = "Fiche de donjon : clique un donjon dans Options > Donjons, ou « Voir les quêtes » quand l'addon te propose un donjon. Elle montre ses quêtes pour toi (à prendre, en cours, plus tard, faites), l'XP totale et le niveau que tu atteindras, avec une flèche vers chaque PNJ. « Prendre les quêtes » lance le guide du donjon. Les compteurs « ! 3 » (à prendre maintenant) et « +2 » en rouge (pas encore ton niveau) s'affichent dans la liste et dans la question. Aussi : /warpath donjon fiche. En anglais, les noms des donjons et des raccourcis clavier sont maintenant aussi en anglais (Dire Maul: East, Stratholme: Undead side…).",
      en = "Dungeon sheet: click a dungeon in Options > Dungeons, or \"See quests\" when the addon suggests a dungeon. It shows its quests for you (to pick up, in progress, later, done), the total XP and the level you will reach, with an arrow to each NPC. \"Pick up quests\" starts the dungeon guide. The \"! 3\" (pick up now) and red \"+2\" (not your level yet) counters show in the list and in the question. Also: /warpath dungeon sheet. In English, dungeon names and key binding names are now in English too (Dire Maul: East, Stratholme: Undead side…)." },
    { v = "1.46", fr = "Quêtes de classe et chaînes : le guide ne te propose plus une quête de la chaîne avant son tour quand tu passes près du PNJ qui la donne (paladin : The Debt ou Old Fire-Eye proposées trop tôt au Sepulcher). L'étape « Faire » liste maintenant les objets à rapporter, et A Moon-Kissed Blade dit dans quels donjons les trouver (Deadmines, Blackfathom Deeps, Shadowfang Keep).",
      en = "Class quests and chains: the guide no longer offers a quest of the chain before its turn when you pass the NPC who gives it (paladin: The Debt or Old Fire-Eye offered too early at the Sepulcher). The \"Do\" step now lists the items to bring back, and A Moon-Kissed Blade tells you which dungeons have them (Deadmines, Blackfathom Deeps, Shadowfang Keep)." },
    { v = "1.46", fr = "Fenêtre du guide : elle grandit maintenant vers le bas quand son contenu change, au lieu de déborder vers le haut sur la minicarte. Hillsbrad : l'étape du sang de lion rappelle de tuer aussi les ours croisés (Elixir of Suffering).",
      en = "Guide window: it now grows downward when its content changes, instead of spilling upward over the minimap. Hillsbrad: the mountain lion blood step reminds you to kill the bears you meet too (Elixir of Suffering)." },
    { v = "1.46", fr = "Avec la flèche Warpath, le repère du jeu n'est plus « suivi » : ça devrait faire disparaître les actions bloquées (SetPassThroughButtons) en combat pendant les escortes et les combats. Le point jaune reste sur la carte et la minicarte.",
      en = "With the Warpath arrow, the game's waypoint is no longer \"tracked\": this should stop the blocked actions (SetPassThroughButtons) in combat during escorts and fights. The yellow dot stays on the map and minimap." },
    { v = "1.45", fr = "Vols : plus de vol automatique, le carré vert sur la carte des vols montre la destination conseillée. Ce conseil est recalculé après la lecture de la carte (avant, Ratchet pouvait t'envoyer à Brackenwall au lieu de Camp Taurajo pour RFK) et pendant que tu marches. Un vol déjà conseillé reste tant qu'il fait gagner du temps : le guide ne change plus d'avis en chemin.",
      en = "Flights: no more automatic flights; the green square on the flight map shows the suggested destination. This advice is now recalculated after the flight map is read (before, Ratchet could send you to Brackenwall instead of Camp Taurajo for RFK) and while you walk. A flight already suggested stays as long as it saves time: the guide no longer changes its mind on the way." },
    { v = "1.45", fr = "Ashenvale : l'escorte de Vorsha the Lasher passe avant les nagas (faite après, elle échoue), et pour Troll Charm le guide t'envoie directement dans la grotte Thistlefur Hold, où tout se fait d'un coup avant l'escorte de Ruul. Si la quête de l'étape échoue (escorte ratée), le guide te dit de l'abandonner et de la reprendre. Pour revenir à une étape passée : /warpath unskip. En combat, le repère du jeu sur la carte attend la fin du combat pour changer : fini les messages rouges « action bloquée (SetPassThroughButtons) ».",
      en = "Ashenvale: the Vorsha the Lasher escort now comes before the naga (done after, it fails), and for Troll Charm the guide sends you straight into the Thistlefur Hold cave, where it's all done in one go before Ruul's escort. If the step's quest fails (failed escort), the guide tells you to abandon it and pick it up again. To go back to a skipped step: /warpath unskip. In combat, the game's map marker waits until the fight ends to move: no more red \"action blocked (SetPassThroughButtons)\" messages." },
    { v = "1.45", fr = "Options, onglet Campagne : une seule liste de zones sur deux colonnes, qui tient sur une page. Les zones finies et trop basses sont masquées (une case en bas les fait revenir). La colonne « Zone suivante » est retirée : à la fin d'une zone, le guide te propose toujours la suivante.",
      en = "Options, Campaign tab: a single list of zones in two columns that fits on one page. Completed and too-low zones are hidden (a box at the bottom brings them back). The \"Next zone\" column is gone: at the end of a zone, the guide still offers you the next one." },
    { v = "1.45", fr = "Options : un fin contour doré, qui pulse doucement, entoure ce qui est à ton niveau : les zones (Campagne), les donjons où il te reste des quêtes, et les quêtes de classe et de métier que tu peux commencer maintenant.",
      en = "Options: a thin, softly pulsing gold frame surrounds what is at your level: zones (Campaign), dungeons where you still have quests, and the class and profession quests you can start right now." },
    { v = "1.45", fr = "Donjons : si tu meurs dans le donjon, la flèche te ramène à son entrée, et une résurrection auprès de l'ange ne ferme plus le journal du donjon. Chemins gardés : la flèche ne te fait plus refaire un chemin à l'envers quand l'objectif est ailleurs. Thunder Bluff : quand un vol est plus rapide (vers Ratchet par exemple), la flèche ne t'envoie plus à l'ascenseur. Les quêtes « d'appel » (comme Trouble in the Deeps chez Tsunaman) sont sautées si tu as déjà la quête vers laquelle elles t'envoient : le PNJ ne te les propose plus. L'étape d'entrée dit maintenant « Aller à Blackfathom Deeps » au lieu de « Aller ». PvP : une même victoire ne met plus deux X sur la carte. Ashenvale : l'étape du Warsong Outrider explique qu'il faut lui parler pour recevoir sa quête.",
      en = "Dungeons: if you die in the dungeon, the arrow leads you back to its entrance, and resurrecting at the spirit healer no longer closes the dungeon log. Saved paths: the arrow no longer makes you walk a path backwards when the objective is elsewhere. Thunder Bluff: when a flight is faster (to Ratchet for example), the arrow no longer sends you to the elevator. \"Breadcrumb\" quests (like Trouble in the Deeps from Tsunaman) are skipped if you already have the quest they lead to: the NPC no longer offers them. The entrance step now says \"Go to Blackfathom Deeps\" instead of just \"Go\". PvP: a single kill no longer puts two X on the map. Ashenvale: the Warsong Outrider step explains that you talk to him to get his quest." },
    { v = "1.45", fr = "Données de Questie mises à jour (QuestieDB 1.1.4) : niveaux requis plus bas pour quelques quêtes (Durotar, Silverpine, Thousand Needles), Valuable Vantages (Hillsbrad) avec ses 3 points à visiter. Zephras Isle : la chaîne Skyborne reste complète.",
      en = "Questie data updated (QuestieDB 1.1.4): lower required levels for a few quests (Durotar, Silverpine, Thousand Needles), Valuable Vantages (Hillsbrad) with its 3 points to visit. Zephras Isle: the Skyborne chain stays complete." },
    { v = "1.44", fr = "Badlands : niveau 49 conseillé (au lieu de 50) ; Hierophant Theodora Mulvadania est indiquée « 30 m au sud de l'auberge ». Données Questie à jour partout : Palah Thunderhoof (Mulgore) au bon endroit, quelques objets de quête au sol mieux placés, et 3 quêtes de plus dans la liste des quêtes proposées que le guide ne prend pas.",
      en = "Badlands: level 49 recommended (instead of 50); Hierophant Theodora Mulvadania is marked \"30 m south of the inn\". Questie data up to date everywhere: Palah Thunderhoof (Mulgore) in the right place, a few ground quest objects better placed, and 3 more quests in the list of nearby quests the guide skips." },
    { v = "1.43", fr = "Fenêtre du guide : la petite flèche du bloc destination tourne maintenant vers l'endroit où aller, comme la grande flèche (même si la grande est coupée dans les options). Son intérieur rougit doucement quand tu vas dans la bonne direction.",
      en = "Guide window: the small arrow in the destination block now turns toward where you need to go, like the big arrow (even if the big one is turned off in the options). Its inside softly turns red when you're heading the right way." },
    { v = "1.43", fr = "Fenêtre des quêtes de classe, de métier et des chaînes plus claire : un titre qui dit de quoi il s'agit (« Quêtes de classe »), le même nom que dans les options, la durée, l'XP et les monstres sur des lignes séparées, et des chances d'obtenir les objets faciles à lire (« environ 1 fois sur 3 »).",
      en = "Clearer window for class quests, profession quests and quest chains: a title that says what it is (\"Class quests\"), the same name as in the options, time, XP and mobs on separate lines, and easy-to-read item chances (\"about 1 in 3\")." },
    { v = "1.43", fr = "Nouvelle visite guidée : en quelques pages, elle te montre chaque partie de la fenêtre du guide, puis la flèche. Elle t'est proposée à la bienvenue, et tu peux la revoir quand tu veux avec /warpath tuto ou dans les options (Affichage). L'aide « ? » rappelle aussi où trouver les options. Et la première fois que la flèche, la fenêtre de ciblage ou le bouton de pierre de foyer apparaissent, une petite bulle t'explique à quoi ils servent.",
      en = "New guided tour: in a few pages, it shows you each part of the guide window, then the arrow. It is offered at the welcome, and you can replay it any time with /warpath tuto or in the options (Display). The \"?\" help also reminds you where to find the options. And the first time the arrow, the targeting window or the hearthstone button appears, a small bubble explains what it does." },
    { v = "1.43", fr = "Burning Steppes & Blasted Lands (50-54) revu : chaîne de Kalaran Windblade dans Searing Gorge (Set Them Ablaze! et la suite), A Taste of Flame et The Rise of the Machines ajoutées, pour environ 40 000 XP de quêtes de plus. Le trajet vers Stonard se fait maintenant à cheval (tu n'avais pas ce point de vol), les quantités des 5 quêtes des Bloodmages sont indiquées et Kum'isha's Endeavors ne te bloque plus. Blackrock Depths : ajout de Disharmony of Flame (Overmaster Pyron), nécessaire pour Disharmony of Fire et The Last Element.",
      en = "Burning Steppes & Blasted Lands (50-54) reworked: Kalaran Windblade's chain in Searing Gorge (Set Them Ablaze! and the rest), A Taste of Flame and The Rise of the Machines added, for about 40,000 more quest XP. The trip to Stonard is now a ride (you didn't have that flight path), the Bloodmages' 5 quests show their amounts, and Kum'isha's Endeavors no longer blocks you. Blackrock Depths: added Disharmony of Flame (Overmaster Pyron), needed for Disharmony of Fire and The Last Element." },
    { v = "1.43", fr = "Données de Questie mises à jour (QuestieDB 1.1.3) : positions de PNJ, XP et prérequis des quêtes. Vorsha the Lasher : la flèche et le ciblage montrent maintenant Vorsha. Mont Hyjal : Stemming the Demon Tide retirée du guide (réservée à l'Alliance).",
      en = "Questie data updated (QuestieDB 1.1.3): NPC positions, quest XP and prerequisites. Vorsha the Lasher: the arrow and targeting now show Vorsha. Mount Hyjal: Stemming the Demon Tide removed from the guide (Alliance only)." },
    { v = "1.43", fr = "Vols : l'addon ne te fait plus marcher longtemps en croyant qu'un vol est impossible. Un point de vol découvert est maintenant relié tout de suite à tes autres points du continent, et une ancienne carte des vols ne bloque plus un vol vers un point appris depuis.",
      en = "Flights: the addon no longer makes you walk a long way thinking a flight is impossible. A newly discovered flight point is now linked right away to your other points on the continent, and an old flight map no longer blocks a flight to a point learned since." },
    { v = "1.43", fr = "Grand détour : la proposition de garder le chemin attend que tu fermes la carte du monde avant de s'effacer. Seul le « x » compte comme un non ; une proposition ratée revient à la séance suivante. Pierre de foyer : le bouton du conseil suit maintenant la fenêtre quand tu la déplaces (hors combat).",
      en = "Big detour: the offer to keep the path now waits until you close the world map before fading. Only the \"x\" counts as a no; a missed offer comes back next session. Hearthstone: the advice button now follows the window when you move it (out of combat)." },
    { v = "1.42", fr = "Leveling 45-55 : 11 quêtes de plus dans les zones déjà visitées (Feralas, Tanaris, Hinterlands, Azshara, Un'Goro, Felwood, Eastern Plaguelands, Winterspring), pour beaucoup moins de farm entre 45 et 50. Aussi : fenêtre de ciblage plus réactive, vol auto annulé si tu fermes la carte, aide de /warpath complète. La Chronique et le « Quoi de neuf » arrivent en fondu (avec un reflet doré pour la Chronique) en haut au centre de l'écran : ils ne cachent plus la minicarte. Boutons « x », « - » et « + » bien centrés dans leur case. Nouveau, fil d'Ariane : quand tu arrives à un objectif après un grand détour (grotte, tunnel, montagne), un message propose de garder ce chemin ; un clic, et la flèche le suivra ensuite, à l'aller comme au retour, pour toutes les quêtes qui mènent là (/warpath chemin pour la liste ou l'effacer). Quêtes de classe (options) : chaque chaîne porte le nom de sa première quête et ses niveaux (ex. Diplomatic Incident, niveaux 18-26, pour le paladin réprouvé) et elle est proposée dès qu'elle devient disponible, et non plus à sa dernière quête ; ajout de The Tarnished (paladin, niveau 9). Donjons : l'onglet Donjons des options affiche un niveau idéal à côté des niveaux min-max (toutes les quêtes prenables, XP complète) ; et après « Quitter le donjon », le guide ne reste plus bloqué sur une quête à prendre ou à rendre à l'intérieur.",
      en = "Levelling 45-55: 11 more quests in zones you already visit (Feralas, Tanaris, Hinterlands, Azshara, Un'Goro, Felwood, Eastern Plaguelands, Winterspring), for much less grinding between 45 and 50. Also: snappier targeting window, auto-flight cancelled if you close the map, complete /warpath help. The Chronicle and \"What's new\" fade in (with a golden shine for the Chronicle) at the top centre of the screen: they no longer cover the minimap. The \"x\", \"-\" and \"+\" buttons are properly centred in their box. New, breadcrumb trail: when you reach an objective after a big detour (cave, tunnel, mountain), a message offers to keep that path; one click and the arrow will follow it from then on, both ways, for every quest that leads there (/warpath path to list or clear them). Class quests (options): each chain shows its first quest's name and its levels (e.g. Diplomatic Incident, levels 18-26, for Forsaken paladins) and is offered as soon as it becomes available, not at the end; added The Tarnished (paladin, level 9). Dungeons: the Dungeons tab of the options shows an ideal level next to the min-max levels (all quests available, full XP); and after \"Leave the dungeon\", the guide no longer gets stuck on a quest to pick up or turn in inside." },
    { v = "1.41", fr = "Intendance : en capitale, choisis tes arrêts (entraîneur de classe, maître d'armes, tes métiers et les autres, banque, aubergiste, hôtel des ventes, maître de vol). L'addon les met dans l'ordre le plus court, la flèche les enchaîne et chaque arrêt se coche quand tu parles au PNJ. Proposée à ta première arrivée dans une capitale (jusqu'au niveau 15), ensuite avec le bouton « Intendance » dans l'en-tête de la fenêtre ou /warpath intendance. Le mode compact marche aussi en donjon (les quêtes du donjon et leur progression). Donjons : le journal se ferme tout seul quand tu es loin de l'entrée (avant, il pouvait rester affiché partout après une sortie en groupe). Prises groupées : la fenêtre dit quelles quêtes manquent, et OK ne saute que celles-là. Corrigé : messages « action bloquée par le jeu » (SetHeight, SetShown, Hide) en combat, causés par le bouton de la pierre de foyer. Le conseil de pierre de foyer se met à jour quand tu te déplaces (il pouvait proposer de rentrer à l'auberge où tu étais déjà). Aussi : une victoire JcJ ne compte plus en double ; le vol automatique marche avec escale ; fenêtres compacte et normale au même endroit ; journal de donjon : une ligne par objectif au clic ; Thunder Bluff : la flèche passe par l'entrée des Pools of Vision et par le haut de l'ascenseur ; /warpath passage ville et /warpath passage grotte ; plus de question pour le maître d'armes (l'Intendance s'en charge) ; titres propres à chaque question ; Trouble at the Docks retirée du guide de Wailing Caverns. Fenêtre allégée : la chaîne et les quêtes bloquées deviennent deux pastilles (détail au survol), « À suivre » montre 2 étapes (+ pour déplier), le lieu tient sur 2 lignes (coordonnées au survol), la hauteur suit le contenu ; le mode compact a son en-tête (nom de la quête, clic = journal) et sa poignée de taille. Réglage « Messages du chat » (tous, importants, aucun). Bouton « ? » : les raccourcis. Les nouveautés s'annoncent dans un bandeau. Icônes de l'addon partout (pierre de foyer, auberge, marchand, cases cochées, bouton du bas). Textes plus lisibles (11 px minimum). Plus de pied : niveau et XP/h au survol de la barre de progression. Toutes les fenêtres ont le même en-tête (options, ciblage, questions, signalement, Intendance), avec « ? » et poignée de taille là où c'est utile ; options réorganisées en sections.",
      en = "Quartermaster: in a capital city, pick your stops (class trainer, weapon master, your professions and the others, bank, innkeeper, auction house, flight master). The addon puts them in the shortest order, the arrow chains them and each stop is ticked when you talk to the NPC. Offered on your first arrival in a capital (up to level 15), then with the \"Quartermaster\" button in the window header or /warpath quartermaster. Compact mode now also works in dungeons (the dungeon quests and their progress). Dungeons: the dungeon log closes by itself once you are far from the entrance (it could stay up everywhere after leaving in a group). Grouped pick-ups: the window says which quests are missing, and OK skips only those. Fixed: \"action blocked by the game\" messages (SetHeight, SetShown, Hide) in combat, caused by the Hearthstone button. The Hearthstone tip updates as you move (it could suggest going back to the inn you were already at). Also: a PvP kill is no longer counted twice; auto-fly works with stopovers; compact and full windows share the same spot; dungeon log: one line per objective when expanded; Thunder Bluff: the arrow goes through the Pools of Vision entrance and the top of the elevator; /warpath passage city and /warpath passage cave; no more weapon master question (the Quartermaster handles it); each question has its own title; Trouble at the Docks removed from the Wailing Caverns guide. Lighter window: the chain and locked quests become two small chips (details on hover), \"Coming up\" shows 2 steps (+ to expand), the place fits on 2 lines (coordinates on hover), the height follows the content; compact mode has its own header (quest name, click = quest log) and resize grip. \"Chat messages\" setting (all, important, none). \"?\" button: the shortcuts. What's new shows up as a banner. Addon icons everywhere (Hearthstone, inn, vendor, checked boxes, bottom button). More readable text (11 px minimum). No more footer: level and XP/h on hover over the progress bar. Every window shares the same header (options, targeting, questions, bug report, Quartermaster), with \"?\" and a resize grip where useful; options reorganized into sections." },
    { v = "1.40", fr = "Mode compact : le « - » en haut à droite de la fenêtre (ou /warpath compact, ou un raccourci clavier) ne garde que les objectifs de l'étape avec leur compteur, ou une seule ligne pour prendre ou rendre une quête. Le « + » ramène la fenêtre complète. La fenêtre complète s'agrandit ou se réduit avec la poignée en bas à droite.",
      en = "Compact mode: the \"-\" at the top right of the window (or /warpath compact, or a key binding) keeps only the step's objectives with their counters, or a single line to pick up or turn in a quest. The \"+\" brings back the full window. The full window grows or shrinks with the grip at the bottom right." },
    { v = "1.39", fr = "Vols : l'addon ne croit plus connaître des points de vol jamais découverts (trajets faux, ex. Sun Rock) et apprend un vol dès que tu le découvres. Le bouton du maître d'armes et les repères d'entraîneurs dirigent maintenant la flèche (puis retour au guide une fois sur place). Orgrimmar, Thunder Bluff et Undercity : la flèche passe par la porte au lieu d'aller à vol d'oiseau.",
      en = "Flights: the addon no longer thinks it knows flight points you never discovered (wrong routes, e.g. Sun Rock) and learns a flight as soon as you discover it. The weapon master button and trainer pins now steer the arrow (then back to the guide once there). Orgrimmar, Thunder Bluff and Undercity: the arrow goes through the gate instead of as the crow flies." },
    { v = "1.38", fr = "Western Plaguelands : All Along the Watchtowers ajoutée (prise à The Bulwark, les 4 tours à marquer pendant le passage à Andorhal).",
      en = "Western Plaguelands: All Along the Watchtowers added (picked up at The Bulwark, the 4 towers marked during the Andorhal visit)." },
    { v = "1.37", fr = "Zephras Isle : la fin de l'histoire est maintenant dans le guide (Desperate Times jusqu'à What Comes Next), sans quoi The Earthen Ring restait bloquée. Style de jeu : une quête qui débloque une quête d'un guide suivant n'est plus jamais sautée.",
      en = "Zephras Isle: the end of the story is now in the guide (Desperate Times through What Comes Next); without it The Earthen Ring stayed locked. Play style: a quest that unlocks a quest in a later guide is never skipped." },
    { v = "1.36", fr = "Étapes « Monte au niveau » : la flèche et le bloc destination indiquent un coin de farm près de toi, avec des monstres de ton niveau (Manque d'XP : Farmer ou Les deux). « Les deux » propose aussi le donjon de ton niveau.",
      en = "\"Reach level\" steps: the arrow and destination block show a farm spot near you with mobs of your level (Missing XP: Grind or Both). \"Both\" also suggests the dungeon for your level." },
    { v = "1.35", fr = "Cibles de l'objectif : le taux de drop est toujours aligné au bord droit de la fenêtre.",
      en = "Objective targets: the drop rate is always aligned to the right edge of the window." },
    { v = "1.34", fr = "Cibles de l'objectif : poignée en bas à droite pour changer la largeur de la fenêtre (hors combat). La largeur est gardée.",
      en = "Objective targets: grip at the bottom right to change the window width (out of combat). The width is kept." },
    { v = "1.33", fr = "Un seul XP/h : le rythme actif, dans le pied de la fenêtre, avec le temps avant le niveau suivant (détail au survol). La ligne de rythme du haut est retirée. Le badge indique le niveau de la QUÊTE, coloré selon la difficulté.",
      en = "A single XP/h: the active pace, in the window footer, with the time to the next level (details on hover). The pace line at the top is removed. The badge shows the QUEST level, colored by difficulty." },
    { v = "1.32", fr = "Données de Questie mises à jour (QuestieDB 1.1.2) : positions de PNJ et de monstres, XP des quêtes, nouvelles quêtes 53-60, itinéraire de Zephras Isle recalculé (toujours réservé aux Skyborne).",
      en = "Questie data updated (QuestieDB 1.1.2): NPC and mob positions, quest XP, new 53-60 quests, Zephras Isle route recalculated (still Skyborne only)." },
    { v = "1.31", fr = "Nouvelle commande /warpath passage : place-toi à l'entrée d'un tunnel, d'une rampe ou d'un pont et tape-la ; la flèche passera par là pour l'étape affichée tant que tu es du mauvais côté (efface pour retirer, liste pour voir les tiens). Drygulch Ravine : la flèche repasse aussi par le tunnel pour rendre Securing the Lines.",
      en = "New /warpath passage command: stand at a tunnel, ramp or bridge entrance and type it; the arrow will go through there for the shown step while you're on the wrong side (clear to remove, list to see yours). Drygulch Ravine: the arrow also goes back through the tunnel to turn in Securing the Lines." },
    { v = "1.30", fr = "Flèche de camp en camp (10 quêtes, ex. Encroachment) : elle revient vers le camp qui reste à faire. Rendre une quête : si le même PNJ en donne d'autres, la fenêtre affiche « Puis reparle-lui pour prendre ». Conseil de pierre de foyer : clic sur l'icône pour l'utiliser.",
      en = "Camp-to-camp arrow (10 quests, e.g. Encroachment): it comes back toward the camp still to do. Turning in a quest: if the same NPC gives others, the window shows \"Then talk to them again to pick up\". Hearthstone tip: click the icon to use it." },
    { v = "1.29", fr = "Securing the Lines : la flèche passe d'abord par l'entrée du tunnel de Drygulch Ravine, puis vise le ravin une fois traversé.",
      en = "Securing the Lines: the arrow first goes to the Drygulch Ravine tunnel entrance, then to the ravine once you're through." },
    { v = "1.28", fr = "/warpath diag simplifié : dedans ou dehors, étape de grotte, entrée connue (et par qui), sortie mémorisée, ce que vise la flèche, position et spécialisation. Les détails techniques sont dans /warpath diag plus.",
      en = "Simpler /warpath diag: indoors or outdoors, cave step, known entrance (and who learned it), remembered exit, what the arrow points to, position and specialization. Technical details are in /warpath diag plus." },
    { v = "1.27", fr = "Carte du monde : erreur au chargement corrigée (« Tous les métiers » restait vide et « Entraîneurs de métier » changeait de taille au premier clic).",
      en = "World map: load error fixed (\"All professions\" stayed empty and \"Profession trainers\" changed size on the first click)." },
    { v = "1.26", fr = "Boutons de la carte regroupés dans une seule barre : même taille pour tous (plus petits sur la carte réduite), cases bien affichées. Opacité d'origine : guide 90 %, options 95 %, ciblage 85 %.",
      en = "Map buttons grouped in a single bar: same size for all (smaller on the reduced map), boxes shown properly. Original opacity: guide 90%, options 95%, targeting 85%." },
    { v = "1.25", fr = "Fond des fenêtres (guide, options, ciblage) à 95 % d'opacité.",
      en = "Window backgrounds (guide, options, targeting) at 95% opacity." },
    { v = "1.24", fr = "Cases cochées bien visibles (losange rouge plein). Boutons de la carte du monde plus petits quand la carte est réduite.",
      en = "Checked boxes clearly visible (solid red diamond). World map buttons smaller when the map is not maximized." },
    { v = "1.23", fr = "Clic droit sur < ou > : revient exactement à l'étape actuelle (il avançait ou reculait aussi d'une étape).",
      en = "Right-click on < or >: goes back exactly to the current step (it also moved one step forward or back)." },
    { v = "1.22", fr = "Icônes de l'addon aussi dans la fenêtre de ciblage (donneur, à qui rendre, monstre), dans les listes « Rends ici » / « Prends ici », dans la légende des options et dans le conseil « journal plein ».",
      en = "Addon icons also in the targeting window (giver, turn in to, mob), in the \"Turn in here\" / \"Pick up here\" lists, in the options legend and in the \"quest log full\" tip." },
    { v = "1.21", fr = "Icônes de « La suite » et flèche de destination remises à l'endroit.",
      en = "\"Coming up\" icons and destination arrow shown the right way up." },
    { v = "1.20", fr = "Icônes de l'addon dans « La suite » (flèche retour pour rendre, point d'exclamation doré pour prendre, épées pour faire) et flèche de destination redessinée, à la place des icônes du jeu.",
      en = "Addon icons in \"Coming up\" (return arrow to turn in, gold exclamation mark to accept, swords to do) and a redrawn destination arrow, instead of the game's icons." },
    { v = "1.19", fr = "Fenêtre aux proportions de la maquette : largeur 300, hauteur fixe (elle ne grandit que si le contenu dépasse), boutons et pied ancrés en bas, pied toujours visible. Objectifs en lignes avec le compteur aligné à droite. Boutons transparents à contour doré, niveau en crème.",
      en = "Window with the mockup's proportions: 300 wide, fixed height (it only grows if the content needs it), buttons and footer pinned to the bottom, footer always visible. Objectives as rows with the counter aligned right. Transparent gold-outlined buttons, cream level number." },
    { v = "1.18", fr = "Fenêtre : texte un peu plus petit en gardant les espacements, plus d'espace avant les boutons, fond plus opaque (le décor ne teinte plus la fenêtre) et couleurs alignées sur la maquette.",
      en = "Window: slightly smaller text with the same spacing, more room above the buttons, more opaque background (the scenery no longer tints the window) and colors matched to the mockup." },
    { v = "1.17", fr = "Fenêtre plus grande et plus aérée (texte plus gros, plus d'espace). Prendre / Rendre : le PNJ est dans le bloc destination. Astuces dans l'infobulle du titre. Cases oui/non en losange à contour doré (le losange plein reste pour les choix uniques), partout : options, carte, objectifs. Quêtes de métier en double retirées de l'onglet Métiers.",
      en = "Bigger, airier window (larger text, more spacing). Accept / Turn in: the NPC is in the destination block. Tips in the title tooltip. Yes/no boxes are now gold-outlined diamonds (the solid diamond stays for single choices), everywhere: options, map, objectives. Duplicate profession quests removed from the Professions tab." },
    { v = "1.16", fr = "Nouveau look : en-tête avec la zone et une barre de progression, badge du niveau de la quête, bloc destination (lieu, précision, distance), objectifs en cases à cocher, liste « La suite » avec icônes et distances (les étapes passées sont regroupées). Options et boutons de la carte (Trophées de guerre, entraîneurs) aux mêmes couleurs.",
      en = "New look: header with the zone and a progress bar, quest level badge, destination block (place, details, distance), objectives as checkboxes, \"Coming up\" list with icons and distances (passed steps are grouped). Options and map buttons (War Trophies, trainers) in the same colors." },
    { v = "1.15", fr = "Fenêtre du guide plus lisible : les indications sont présentées en listes (Ensuite, Rends ici, Prends ici, En chemin, Plus tard…). Clic sur le titre de la quête : elle s'ouvre dans le journal des quêtes.",
      en = "Easier-to-read guide window: hints are shown as lists (Next, Turn in here, Pick up here, On the way, Later...). Click the quest title to open it in the quest log." },
    { v = "1.14", fr = "Étapes « Faire » : la fenêtre affiche les objectifs de la quête en direct, groupés par action (Tue, Ramasse, Utilise…), avec un crochet vert quand c'est fini. Le texte complet de l'étape est dans l'infobulle du titre.",
      en = "\"Do\" steps: the window shows the quest objectives live, grouped by action (Kill, Collect, Use...), with a green check when done. The full step text is in the title tooltip." },
    { v = "1.13", fr = "Cibles de l'objectif : sur un jeu dans une autre langue que l'anglais, les noms des monstres sont appris en les voyant (clic pour cibler et grisé corrects). Flèche réaffichée au changement d'étape. Le rappel de sorts n'est plus effacé par un entraîneur de métier. Bouton d'objet de quête affiché même si le jeu ne donne pas le sort de l'objet. Deux nouvelles cases : « Aller au PNJ le plus proche » et « Flèche intelligente » (onglet Automatismes).",
      en = "Objective targets: on a non-English game, mob names are learned when you see them (target click and greying work). Arrow shown again when the step changes. The spell reminder is no longer cleared by a profession trainer. Quest item button shown even if the game doesn't give the item's spell. Two new options: \"Go to the closest NPC\" and \"Smart arrow\" (Automation tab)." },
    { v = "1.12", fr = "Flèche : cachée dès que tu es dans la zone de chasse (revient au-delà de 250 m), vers ton corps quand tu es mort, et l'entrée d'une grotte sert à toutes ses étapes. Cibles : chaque objectif a sa place (8 lignes) et les monstres pas en vue sont grisés. Une remise faisable à côté de toi passe en premier, même loin dans le guide. Bouton d'objet de quête jamais hors de l'écran. Onglet Donjons plus compact.",
      en = "Arrow: hidden as soon as you are in the hunting area (back beyond 250 m), points to your corpse when dead, and a cave entrance serves all its steps. Targets: each objective gets a slot (8 rows) and mobs not in view are greyed out. A turn-in you can do right next to you comes first, even far ahead in the guide. Quest item button never off-screen. More compact Dungeons tab." },
    { v = "1.11", fr = "Spécialisation : sur Forever, les 3 arbres de talents sont lus séparément (par colonne) pour trouver celui où tu as mis le plus de points.",
      en = "Specialization: on Forever, the 3 talent trees are read separately (by column) to find the one where you spent the most points." },
    { v = "1.10", fr = "Spécialisation : essai par les talents modernes (C_SpecializationInfo et arbres de traits). /warpath diag détaille ce qu'ils renvoient.",
      en = "Specialization: also tried through modern talents (C_SpecializationInfo and trait trees). /warpath diag details what they return." },
    { v = "1.09", fr = "Spécialisation : lecture des arbres de talents au format récent. /warpath diag liste les fonctions de talents fournies par le jeu.",
      en = "Specialization: talent trees are also read in the newer format. /warpath diag lists the talent functions the game provides." },
    { v = "1.08", fr = "En allant vers un PNJ, le guide te rappelle de ramasser en chemin les objets de quête qui traînent le long du trajet (ex. Cactus Apples). La flèche vers les objets au sol est réservée à ceux qui sont toujours au même endroit.",
      en = "On the way to an NPC, the guide reminds you to pick up quest objects lying along the route (e.g. Cactus Apples). The arrow to ground objects is kept for objects that are always in the same place." },
    { v = "1.07", fr = "À chaque niveau pair, si ton entraîneur de classe est à moins de 250 m, le guide ajoute une étape pour aller apprendre tes nouveaux sorts (OK pour la passer).",
      en = "At each even level, if your class trainer is within 250 m, the guide adds a step to go learn your new spells (OK to skip it)." },
    { v = "1.06", fr = "Le taux de drop n'est plus répété dans la fenêtre du guide : il est affiché à côté des monstres dans « Cibles de l'objectif » (sauf si tu as masqué cette fenêtre).",
      en = "The drop rate is no longer repeated in the guide window: it is shown next to the mobs in \"Objective targets\" (unless you hid that window)." },
    { v = "1.05", fr = "Grottes : l'entrée est apprise dès que tu entres dans une grotte du guide, même si tu n'es pas encore à cette étape.",
      en = "Caves: the entrance is learned as soon as you enter a cave from the guide, even if you are not at that step yet." },
    { v = "1.04", fr = "En regardant d'autres étapes, une ligne « Revenir à l'étape actuelle » te ramène à ton étape (aussi : clic droit sur < ou >, ou un raccourci clavier). Le temps par monstre est mesuré selon ta spécialisation. Nouvelle commande /warpath diag pour vérifier ce que le jeu fournit à l'addon.",
      en = "While looking at other steps, a \"Back to the current step\" line brings you back (also: right-click < or >, or a key binding). Time per mob is measured per specialization. New /warpath diag command to check what the game gives the addon." },
    { v = "1.03", fr = "Les PNJ des villages sont situés par rapport à l'auberge (« 140 m à l'est de l'auberge »). Les entrées de grottes apprises par les autres joueurs sont intégrées. La Chronique ne note plus un niveau ou un argent faux à la déconnexion.",
      en = "Village NPCs are located relative to the inn (\"140 m east of the inn\"). Cave entrances learned by other players are included. The Chronicle no longer records a wrong level or gold at logout." },
    { v = "1.02", fr = "Moins d'allers-retours : le guide va au PNJ le plus proche et te fait prendre ou rendre les quêtes en passant. Cibles de l'objectif avec icônes et taux de drop, cibles finies retirées. Flèche vers les objets au sol et l'entrée des grottes. Entraîneurs de classe et maîtres d'armes sur la carte, métiers demandés dès le début. Fenêtre pour décrire un problème.",
      en = "Fewer back-and-forth trips: the guide goes to the closest NPC and has you pick up or turn in quests on the way. Objective targets with icons and drop rates, finished targets removed. Arrow to ground objects and cave entrances. Class trainers and weapon masters on the map, professions asked from the start. A window to describe a problem." },
    { v = "1.01", fr = "Donjons : le journal se ferme tout seul quand tu sors (vivant, quêtes faites ou groupe dissous), « Revenir au journal » si tu l'as quitté par erreur, et proposition de basculer si tu entres dans un autre donjon. La Chronique compte le donjon dès l'entrée et ignore les morts en champ de bataille.",
      en = "Dungeons: the log closes by itself when you leave (alive, quests done or group disbanded), \"Back to the log\" if you left it by mistake, and an offer to switch if you enter another dungeon. The Chronicle counts the dungeon on entry and ignores battleground deaths." },
    { v = "1.00", fr = "Version 1.0 ! Le journal du donjon ne s'ouvre que dans le bon donjon, le changement de zone est reproposé une fois 3 niveaux plus tard, et cette fenêtre résume les nouveautés au lieu de toutes les lister.",
      en = "Version 1.0! The dungeon log only opens in the right dungeon, the zone change is offered again once 3 levels later, and this window sums up the updates instead of listing them all." },
    { v = "0.99", fr = "Petites corrections : à l'entrée d'un donjon, la liste « Ensuite » montre les remises au lieu des objectifs du donjon ; le comptage des drops reconnaît le nom des objets dans la langue du jeu.",
      en = "Small fixes: at a dungeon entrance, the \"Next\" list shows the turn-ins instead of the dungeon objectives; drop counting recognizes item names in the game's language." },
    { v = "0.98", fr = "Chaque donjon a maintenant son propre texte d'ambiance à l'entrée : son histoire, pourquoi la Horde t'y envoie, et ton nom de héros.",
      en = "Each dungeon now has its own flavor text at the entrance: its story, why the Horde sends you there, and your hero's name." },
    { v = "0.96", fr = "Donjons : l'entrée ne se coche plus toute seule quand une quête du donjon a été passée. Après « Sortie du donjon », le guide t'envoie seulement rendre les quêtes complétées ; revenir dans l'instance rouvre le journal.",
      en = "Dungeons: the entrance no longer checks itself when a dungeon quest was skipped. After \"Leave the dungeon\", the guide only sends you to turn in completed quests; going back into the instance reopens the log." },
    { v = "0.95", fr = "Donjons : l'étape d'entrée reste affichée (avec le message de rassemblement) jusqu'à ce que tu entres vraiment dans l'instance. Le journal du donjon apparaît seulement une fois à l'intérieur.",
      en = "Dungeons: the entrance step stays on screen (with the rally message) until you actually enter the instance. The dungeon quest log only shows up once inside." },
    { v = "0.94", fr = "En regardant les étapes avec < >, l'en-tête indique maintenant (faite), (passée) ou (à faire) au lieu de (aperçu).",
      en = "When browsing steps with < >, the header now shows (done), (skipped) or (to do) instead of (preview)." },
    { v = "0.93", fr = "Mode donjon : une fois tes quêtes en main, le guide te dit de rassembler ton groupe. À l'entrée, la fenêtre devient le journal du donjon (progression de chaque quête, détails au clic) ; « Sortie du donjon » te ramène aux remises. Une étape passée par erreur se rétablit d'un clic (bouton RÉTABLIR ou clic sur l'en-tête). « Cibles de l'étape » devient « Cibles de l'objectif ».",
      en = "Dungeon mode: once your quests are in hand, the guide tells you to gather your group. At the entrance, the window becomes the dungeon quest log (progress for each quest, details on click); \"Leave the dungeon\" takes you back to turn-ins. A step skipped by mistake is restored in one click (RESTORE button or click on the header). \"Step targets\" becomes \"Objective targets\"." },
    { v = "0.92", fr = "Donjons : les objectifs à faire dans la zone du donjon (même avant le portail) rappellent maintenant de les faire avec ton groupe, car les monstres y sont souvent élites.",
      en = "Dungeons: objectives in the dungeon area (even before the portal) now remind you to do them with your group, since the mobs there are often elite." },
    { v = "0.91", fr = "La Chronique de guerre s'affiche maintenant par-dessus les options au lieu de se mélanger avec elles.",
      en = "The War Chronicle now shows on top of the options instead of blending into them." },
    { v = "0.90", fr = "Taux de drop corrigé : les objets obtenus n'étaient jamais comptés sur Forever (seulement les monstres fouillés), ce qui faisait baisser le pourcentage. Ils sont maintenant comptés par la progression de la quête. Les anciennes mesures faussées ont été effacées.",
      en = "Drop rates fixed: items obtained were never counted on Forever (only looted mobs), which kept lowering the percentage. They are now counted through quest progress. The old skewed measurements were cleared." },
    { v = "0.89", fr = "Nouveau : la Chronique de guerre. À la connexion, une bannière résume ta dernière séance (temps actif, XP, quêtes, donjons, trophées) avec une note de S à D et des mentions. Elle ne revient pas au /reload. Bouton dans les options (onglet Automatisation) ou /warpath chronique.",
      en = "New: the War Chronicle. At login, a banner sums up your last session (active time, XP, quests, dungeons, trophies) with a grade from S to D and honors. It does not come back on /reload. Button in the options (Automation tab) or /warpath chronicle." },
    { v = "0.88", fr = "Les étapes « Va à » (entrée d'un donjon, point de passage) se valident toutes seules quand tu arrives sur place : plus besoin de cliquer OK.",
      en = "\"Go to\" steps (dungeon entrance, waypoint) now complete on their own when you arrive: no need to click OK anymore." },
    { v = "0.87", fr = "Ramassage des quêtes de donjon : Blackrock Depths, Razorfen Downs et The Excavation ont maintenant un vrai trajet le plus court (une quête prise dans le donjon bloquait le calcul). Les très longues listes de quêtes ont aussi un ordre optimisé.",
      en = "Dungeon quest pickup: Blackrock Depths, Razorfen Downs and The Excavation now get a real shortest route (a quest picked up inside the dungeon blocked the calculation). Very long quest lists also get an optimized order." },
    { v = "0.86", fr = "Ramassage des quêtes de donjon : une quête bloquée par un prérequis encore dans ton journal (ex. Altered Beings avant Hamuul Runetotem) est maintenant intégrée au trajet le plus court, au lieu d'être repoussée à la fin.",
      en = "Dungeon quest pickup: a quest blocked by a prerequisite still in your log (e.g. Altered Beings before Hamuul Runetotem) is now part of the shortest route instead of being pushed to the end." },
    { v = "0.85", fr = "La fenêtre du guide affiche maintenant le taux de drop des objets que tu cherches. Il part de la base Questie, puis s'ajuste avec les monstres que tu fouilles (et ceux de ton groupe ou ta guilde).",
      en = "The guide window now shows the drop rate of the items you are looking for. It starts from the Questie base, then adjusts with the mobs you loot (and those of your party or guild)." },
    { v = "0.84", fr = "Zones de chasse et de ramassage : la flèche se cache quand tu y es (moins de 50 m) et revient si tu t'éloignes.",
      en = "Hunting and gathering areas: the arrow hides once you are there (under 50 m) and comes back if you wander off." },
    { v = "0.83", fr = "Quand tu atteins le niveau de fin d'une zone, le guide te propose de passer à la suivante. Il liste les quêtes à finir avant de partir et celles qui continuent dans la prochaine zone.",
      en = "When you reach a zone's end level, the guide offers to move on to the next one. It lists the quests worth finishing before leaving and those that continue in the next zone." },
    { v = "0.82", fr = "Plus de quêtes qui restent coincées dans ton journal : la livraison pour Apothecary Zamah se rend maintenant en préparant Wailing Caverns, et cinq quêtes que le guide ne faisait jamais terminer ont été retirées. « TROP BAS » apparaît dès que le guide passe à la zone suivante.",
      en = "No more quests stuck in your log: the delivery for Apothecary Zamah is now turned in while preparing Wailing Caverns, and five quests the guide never had you finish were removed. \"TOO LOW\" shows as soon as the guide moves on to the next zone." },
    { v = "0.81", fr = "Trophées de guerre : les champs de bataille et arènes ne comptent plus (seulement le PvP en monde ouvert), et la liste garde les 300 plus récents. Les messages d'erreur suivent la langue choisie.",
      en = "War Trophies: battlegrounds and arenas no longer count (open-world PvP only), and the list keeps the 300 most recent. Error messages now follow the chosen language." },
    { v = "0.80", fr = "Les zones trop basses pour ton niveau, mais jamais faites, affichent maintenant « TROP BAS » au lieu de « ACHEVÉ ». « ACHEVÉ » apparaît seulement si tu as vraiment rendu les quêtes de la zone.",
      en = "Zones too low for your level that you never did now show \"TOO LOW\" instead of \"COMPLETE\". \"COMPLETE\" only shows when you actually turned in the zone's quests." },
    { v = "0.79", fr = "« Sentier de la guerre » devient « Trophées de guerre ». Les boutons de la carte suivent maintenant la langue choisie dans les options.",
                  en = "\"Warpath kills\" is now \"War Trophies\". The map buttons now follow the language chosen in the options." },
    { v = "0.78", fr = "Le dossier de l'addon est rangé en sous-dossiers (Core, Data, Features, Locale, Media, UI). Rien ne change en jeu.",
                  en = "The addon folder is now organized in subfolders (Core, Data, Features, Locale, Media, UI). Nothing changes in game." },
    { v = "0.77", fr = "Bouton « Signaler un problème » en bas à gauche des options (même chose que /warpath bug, avec une note facultative).",
                  en = "\"Report a problem\" button at the bottom left of the options (same as /warpath bug, with an optional note)." },
    { v = "0.76", fr = "Les noms des métiers suivent la langue de ton jeu. Les entraîneurs de tes métiers sont sur la carte du monde (bouton « Entraîneurs de métier », clic = point de passage). Conseil corrigé : un seul suivi de récolte sur la minicarte à la fois.",
                  en = "Profession names follow your game's language. Your professions' trainers are on the world map (\"Profession trainers\" button, click = waypoint). Tip fixed: only one gathering tracking on the minimap at a time." },
    { v = "0.75", fr = "La première fois que tu te reposes dans un camp ou une ville (niveau 5+), l'addon te demande quels métiers tu comptes prendre et ouvre l'onglet Métiers.",
                  en = "The first time you rest in a camp or a city (level 5+), the addon asks which professions you plan to take and opens the Professions tab." },
    { v = "0.74", fr = "Métiers : un nouvel onglet dans les options pour cocher tes métiers (détectés automatiquement). Leurs quêtes te sont proposées quand tu passes dans leur zone, et la liste complète est dans l'onglet.",
                  en = "Professions: a new options tab to check your professions (detected automatically). Their quests are offered when you pass through their zone, and the full list is in the tab." },
    { v = "0.73", fr = "Ailes de donjon vérifiées : The Darkstone Tablet et Tinkee Steamboil passent dans Upper Blackrock Spire ; les quêtes réservées aux forgerons sont retirées des guides de donjon.",
                  en = "Dungeon wings checked: The Darkstone Tablet and Tinkee Steamboil move to Upper Blackrock Spire; blacksmith-only quests are removed from the dungeon guides." },
    { v = "0.72", fr = "Donjons : la proposition dit combien de quêtes tu peux prendre maintenant et à quel niveau tu pourras toutes les prendre (« Plus tard » te la repropose à ce niveau). Scarlet Monastery, Maraudon, Dire Maul, Blackrock Spire et Stratholme sont séparés par aile, avec leurs propres niveaux et quêtes.",
                  en = "Dungeons: the offer tells you how many quests you can take now and at which level you can take them all (\"Later\" asks again at that level). Scarlet Monastery, Maraudon, Dire Maul, Blackrock Spire and Stratholme are split by wing, with their own levels and quests." },
    { v = "0.71", fr = "Audit des guides 35-60 : paliers de niveau quand une quête exige un niveau précis (plus d'étape bloquée), deux ordres de quêtes corrigés (Riverglades, Western Plaguelands), Un'Goro en deux boucles, sept quêtes ajoutées.",
                  en = "Audit of the 35-60 guides: level gates when a quest needs a specific level (no more stuck step), two quest orders fixed (Riverglades, Western Plaguelands), Un'Goro in two loops, seven quests added." },
    { v = "0.70", fr = "Paladins réprouvés : la quête de monture du niveau 40 (A Paladin's Steed) est proposée.",
                  en = "Forsaken paladins: the level-40 mount quest (A Paladin's Steed) is now offered." },
    { v = "0.69", fr = "Ta progression ne se décale plus quand le guide est mis à jour. Nouvelles options : Sentier de la guerre, capture d'écran, XP/h actif au bas de la fenêtre. Cette fenêtre « Quoi de neuf ».",
                  en = "Your progress no longer shifts when the guide is updated. New options: Warpath kills, screenshot, active XP/h at the bottom of the window. This \"What's new\" window." },
    { v = "0.68", fr = "Fenêtres de question, bulles d'info, boutons de ciblage et messages du chat aux couleurs de l'addon.",
                  en = "Question windows, tooltips, target buttons and chat messages in the addon's colours." },
    { v = "0.66", fr = "Sentier de la guerre : X rouges sur la carte là où tu as tué l'Alliance (/warpath pvp).",
                  en = "Warpath kills: red X on the map where you killed the Alliance (/warpath pvp)." },
    { v = "0.65", fr = "Temps de jeu actif et XP/h, sans l'AFK ni les métiers (/warpath temps).",
                  en = "Active play time and XP/h, without AFK or professions (/warpath time)." },
    { v = "0.62", fr = "Avertissements PvP au début des zones contestées.", en = "PvP warnings at the start of contested zones." },
    { v = "0.61", fr = "Nouveau guide : le mont Hyjal (55-60).", en = "New guide: Mount Hyjal (55-60)." },
}
local function vnum(v) local a, b = tostring(v or "0"):match("^(%d+)%.(%d+)"); return (tonumber(a) or 0) * 1000 + (tonumber(b) or 0) end

function ShowNews(all)
    local seen = vnum(WarpathDropDB and WarpathDropDB._seenVer or "0")
    local lines, n, more = {}, 0, 0
    local cap = all and 6 or 3
    for _, e in ipairs(NEWS) do
        if all or vnum(e.v) > seen then
            if n < cap then
                n = n + 1
                lines[#lines + 1] = "|cffd6b866" .. e.v .. "|r  " .. ((Core.Lang and Core.Lang() == "en") and e.en or e.fr)
            else more = more + 1 end
        end
    end
    if WarpathDropDB then WarpathDropDB._seenVer = Core.VERSION end
    if n == 0 then return false end
    if more > 0 and not all then lines[#lines + 1] = "|cff8c7f62" .. Core.T("newsMore", more) .. "|r" end
    StaticPopupDialogs["WARPATH_NEWS"] = { text = "%s", button1 = Core.T("newsOk"), timeout = 0, whileDead = true, hideOnEscape = true }
    -- v1.41 (audit) : apres une mise a jour, un bandeau discret (10 s) plutot qu'une fenetre ; clic = le detail.
    -- /warpath news ouvre toujours la fenetre complete.
    if not all and Skin.Toast then
        local txt = Core.T("newsHead", Core.VERSION) .. "\n\n" .. table.concat(lines, "\n\n")
        Skin.Toast(Core.T("popNews"), Core.T("newsToast", Core.VERSION), function() Skin.Popup("WARPATH_NEWS", txt) end)
        return true
    end
    Skin.Popup("WARPATH_NEWS", Core.T("newsHead", Core.VERSION) .. "\n\n" .. table.concat(lines, "\n\n"))
    return true
end

function ShowWelcome()
    if State.DB and State.DB.welcomed then
        if WarpathDropDB and WarpathDropDB._seenVer == nil then WarpathDropDB._seenVer = "0.68" end -- deja installe avant le Quoi de neuf
        if WarpathDropDB and vnum(WarpathDropDB._seenVer) < vnum(Core.VERSION) then ShowNews(false) end
        return
    end
    if not State.DB or State.DB.welcomed or not StaticPopup_Show then return end
    -- v1.43 : bienvenue en 2 temps. 1) visite ou non ; 2) options / c'est parti (texte complet sans visite,
    -- version courte apres la visite). Le choix du 1er temps suffit a ne plus redemander la bienvenue.
    local function welcomed()
        State.DB.welcomed = true
        if WarpathDropDB then WarpathDropDB._seenVer = Core.VERSION end
    end
    local function last(key)
        return {
            text = key, button1 = Core.T("welcomeOpts"), button2 = Core.T("welcomeGo"),
            OnAccept = function() SlashCmdList.WARPATH("options") end,
            timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        }
    end
    StaticPopupDialogs["WARPATH_WELCOME"] = last(Core.T("welcome", Skin.WarpathName()))
    StaticPopupDialogs["WARPATH_WELCOME_DONE"] = last(Core.T("tutoDone"))
    StaticPopupDialogs["WARPATH_WELCOME_ASK"] = {
        text = Core.T("welcomeAsk", Skin.WarpathName()), button1 = Core.T("welcomeTour"), button2 = Core.T("welcomeNoTour"),
        OnAccept = function()
            welcomed()
            Tutorial.ShowTutorial(true, function() Skin.Popup("WARPATH_WELCOME_DONE") end)
        end,
        OnCancel = function(_, _, reason)
            welcomed(); State.DB.tutoSeen = true
            if reason == "clicked" then Skin.Popup("WARPATH_WELCOME") end   -- Echap = on ferme tout
        end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    ns.Trace("popup WARPATH_WELCOME_ASK"); Skin.Popup("WARPATH_WELCOME_ASK")
end

-- Fenetre de signalement : decris ce qui s'est passe, puis Envoyer (= /warpath bug <texte>)
do
    local win
    function BugWindow()
        if not win then
            win = CreateFrame("Frame", "WarpathBugWindow", UIParent)
            win:SetSize(380, 250); win:SetPoint("CENTER", 0, 60)
            win:SetFrameStrata("FULLSCREEN_DIALOG"); win:EnableMouse(true); win:SetClampedToScreen(true)
            win:SetMovable(true); win:RegisterForDrag("LeftButton")
            win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
            local bg = Skin.Tex(win, Skin.COL.bg, 0.97, "BACKGROUND"); bg:SetAllPoints()
            for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
                local t = Skin.Tex(win, Skin.COL.line)
                if side == "TOP" or side == "BOTTOM" then t:SetHeight(1); t:SetPoint(side .. "LEFT"); t:SetPoint(side .. "RIGHT")
                else t:SetWidth(1); t:SetPoint("TOP" .. side); t:SetPoint("BOTTOM" .. side) end
            end
            -- v1.41 (uniformisation) : en-tete standard (34 px, losange rouge, titre a gauche, « x »)
            win:SetHeight(264)
            local hbg = Skin.Tex(win, Skin.COL.panel or Skin.COL.bg, 1, "BORDER"); hbg:SetHeight(34); hbg:SetPoint("TOPLEFT", 1, -1); hbg:SetPoint("TOPRIGHT", -1, -1)
            local hln = Skin.Tex(win, Skin.COL.line, 1, "ARTWORK"); hln:SetHeight(1); hln:SetPoint("TOPLEFT", 0, -34); hln:SetPoint("TOPRIGHT", 0, -34)
            local gem = Skin.Diamond(win, 8, Skin.COL.red); gem:SetPoint("LEFT", win, "TOPLEFT", 14, -17)
            win.head = Skin.FS(win, 12, Skin.COL.white, Skin.FONT, "LEFT"); win.head:SetPoint("LEFT", win, "TOPLEFT", 30, -17)
            local x = Skin.HeadButton(win, "x"); x:SetPoint("RIGHT", win, "TOPRIGHT", -6, -17)
            x:SetScript("OnClick", function() win:Hide() end)
            win.sub = Skin.FS(win, 11, Skin.COL.soft, Skin.FONT, "LEFT"); win.sub:SetPoint("TOPLEFT", 16, -46); win.sub:SetWidth(348)
            local box = CreateFrame("EditBox", nil, win)
            box:SetPoint("TOPLEFT", 16, -84); box:SetPoint("BOTTOMRIGHT", -16, 46)
            box:SetMultiLine(true); box:SetAutoFocus(true); box:SetMaxLetters(600)
            if box.SetFontObject then box:SetFontObject(ChatFontNormal) end
            if box.SetFont then pcall(box.SetFont, box, Skin.FONT, 12, "") end
            if box.SetTextInsets then box:SetTextInsets(6, 6, 6, 6) end
            local bbg = Skin.Tex(box, Skin.COL.faint, 0.35, "BACKGROUND"); bbg:SetAllPoints()
            box:SetScript("OnEscapePressed", function() win:Hide() end)
            win.box = box
            win.send = Skin.FlatButton(win, 110, 22, function()
                local t = (win.box:GetText() or ""):gsub("[\r\n]+", " "):gsub("^%s+", ""):gsub("%s+$", "")
                SlashCmdList.WARPATH("bug " .. (t ~= "" and t or "-"))
                win:Hide()
            end)
            win.send:SetPoint("BOTTOMRIGHT", -16, 14)
            win.cancel = Skin.FlatButton(win, 90, 22, function() win:Hide() end)
            win.cancel:SetPoint("RIGHT", win.send, "LEFT", -8, 0)
            if UISpecialFrames then table.insert(UISpecialFrames, "WarpathBugWindow") end
        end
        win.head:SetText(Skin.Caps(Core.T("bugTitle")))
        win.sub:SetText(Core.T("bugExplain"))
        win.send:SetLabel(Skin.Caps(Core.T("bugSend"))); win.cancel:SetLabel(Skin.Caps(Core.T("chClose")))
        win.box:SetText("")
        win:Show(); if win.Raise then win:Raise() end
        if win.box.SetFocus then win.box:SetFocus() end
    end
end

-- v1.50 : ce que ce fichier offre aux autres (ns.Mod.Commands)
do
    local M = ns.Mod.Commands
    M.BugWindow = BugWindow
    M.ShowWelcome = ShowWelcome
end
