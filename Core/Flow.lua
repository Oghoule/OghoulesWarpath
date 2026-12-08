-- Oghoule's Warpath : moteur (Flow.lua) - voir Core.lua
local ADDON, ns = ...
-- v1.50 : etat partage du guide (Core.lua, ns.State)
local State = ns.State
local Comfort = ns.Mod.Comfort -- v1.50 : module
local Events = ns.Mod.Events -- v1.50 : module
local Flow = ns.Mod.Flow -- v1.50 : module
local Core = ns.Mod.Core -- v1.50 : module
local DungeonSheet = ns.Mod.DungeonSheet -- v1.50 : module
local Chronicle = ns.Mod.Chronicle -- v1.50 : module
local Skin = ns.Mod.Skin -- v1.50 : module
-- v1.50 : module ns.Mod.Flow (publie en fin de fichier pour les autres fichiers)
local DgEntrance, DungeonLogActive, DungeonLogList
local Advance, AllDone, AutoPick, BackToNow, ClassQuestList, DungeonDone, DungeonIdeal, DungeonLeft
local DungeonName, DungeonOpen, DungeonReqText, GuideStatus, Ignore, InDgInstance, ListDungeons
local OnInstanceChange, OpenStepQuest, Peek, Restorable, Restore, ScheduleAdvance, StartDungeon, StopDungeon
local Unweave, Weave
local Near = ns.Mod.Near -- v1.50 : module
local Est = ns.Mod.Est -- v1.50 : module
local Route = ns.Mod.Route -- v1.50 : module
-- v1.50 : noms propres a ce fichier (sortis de DECL, Core.lua)
local CheckDungeonsFn, DG_LEFT_DIST, DungeonKeyForInstance, HasEvidence, StartChain, WovenCleanup, WovenReport
local chainAskQ, chainAskSelf, chainRetry

------------------------------------------------------------------
-- Guides
------------------------------------------------------------------
Flow.SetGuide = nil
Flow.AskChain, StartChain = nil, nil

local wbChain = {}   -- v1.52 : enchainement du parcours Bande de guerre, par race (en cache)
function Flow.MyChain()
    local c = Core.CHAIN[State.myRace]
    if not c and UnitFactionGroup and UnitFactionGroup("player") == (Core.D.FACTION or "Horde") then c = Core.CHAIN.Skyborne end
    -- v1.52 : parcours Bande de guerre : memes zones, sans celles de D.WARBAND_SKIP
    local skip = Core.D.WARBAND_SKIP
    if c and Core.Parcours() == "warband" and skip and next(skip) then
        local w = wbChain[c]
        if not w then
            w = {}
            for _, k in ipairs(c) do if not skip[k] then w[#w + 1] = k end end
            wbChain[c] = w
        end
        return w
    end
    return c
end

function Advance()
    if not State.DB or not State.steps then return end
    Core.Compute()
    pcall(WovenCleanup)
    pcall(ns.Drops.Refresh, Core.logById, Est.EST)
    Skin.Refresh()
    pcall(Comfort.SuggestDungeonForLevel)
    if State.current > #State.steps then
        if State.DB.guide == "chain" then
            local back = State.DB.chainBack
            State.DB.chainBack, State.DB.chainQ, State.DB.chainSelf, State.DB.chainSpecial = nil, nil, nil, nil
            Core.Guides.chain = nil
            Core.say(Core.T("chainBackMsg"), true)
            if back and Core.Guides[back] then Flow.SetGuide(back, true) end
            return
        end
        if Core.IS_DUNGEON[State.DB.guide] then
            local back = State.DB.main
            State.DB.main = nil
            if back and Core.Guides[back] then
                Core.say(Core.T("dDone", Core.Title(State.G)), true)
                Flow.SetGuide(back, true)
            end
            return
        end
        -- zone choisie pour la suite dans les options
        local nxt = State.DB.nextGuide
        if nxt and Core.Guides[nxt] and nxt ~= State.DB.guide then
            State.DB.nextGuide = nil
            State.DB.manual = true
            Core.say(Core.T("nextChosen", Core.Title(State.G), Core.Title(Core.Guides[nxt])), true)
            Flow.SetGuide(nxt, true)
            return
        end
        -- v1.58 (seance d'Oh, 2026-12-01) : une zone choisie a la main passe aussi a la suite une fois finie
        -- (avant : rien ne se passait apres le OK de la derniere etape). On revient au choix automatique.
        local c = Flow.MyChain()
        if c then
            for k = 1, #c - 1 do
                if c[k] == State.DB.guide and Core.Guides[c[k + 1]] then
                    State.DB.manual = nil
                    Core.say(Core.T("chainNext", Core.Title(State.G), Core.Title(Core.Guides[c[k + 1]])), true)
                    Flow.SetGuide(c[k + 1], true)
                    return
                end
            end
            if State.DB.manual then
                -- zone hors de ta chaine : la meilleure zone pour toi
                local nk = AutoPick()
                if nk and nk ~= State.DB.guide and Core.Guides[nk] then
                    State.DB.manual = nil
                    Core.say(Core.T("chainNext", Core.Title(State.G), Core.Title(Core.Guides[nk])), true)
                    Flow.SetGuide(nk, true)
                    return
                end
            end
        end
    end
end

function ScheduleAdvance()
    if State.pending then return end
    State.pending = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.25, function()
            State.pending = false
            local ok, err = pcall(Advance)
            if not ok and not Events.errShown then Events.errShown = true; Core.say(Core.T("errInternal", tostring(err)), "error") end
        end)
    else
        State.pending = false
        Advance()
    end
end

-- v1.52 : etapes « Donjon » (parcours Bande de guerre) : leur point (m, x, y) = l'entree du donjon, recopiee une
-- fois depuis l'etape « go » de son guide de donjon (la fleche y mene comme pour une etape « Aller »).
local dsFilled = false
local function FillDungeonSteps()
    if dsFilled then return end
    dsFilled = true
    for _, g in pairs(Core.Guides or {}) do
        for _, s in ipairs(g.steps or {}) do
            if s.t == "dungeon" and s.dg and not s.m then
                local dg = Core.Guides[s.dg]
                for _, t in ipairs(dg and dg.steps or {}) do
                    if t.t == "go" and t.m then s.m, s.x, s.y, s.zone = t.m, t.x, t.y, t.zone; break end
                end
            end
        end
    end
end

Flow.SetGuide = function(key, quiet)
    if not Core.Guides[key] then return false end
    FillDungeonSteps()
    State.DB.guide = key
    State.G = Core.Guides[key]
    State.steps = State.G.steps
    -- v1.47 : chaines de classe integrees au guide (copie du guide, Data/Guides.lua n'est jamais modifie)
    local ok, woven, outside = pcall(Flow.WeaveSteps, State.G, key)
    if ok then
        if woven then State.steps = woven end
        if outside then pcall(WovenReport, outside) end
    end
    State.peek, State.lastWP, State.focus = nil, nil, nil
    Core.AnalyzeChains()
    if not quiet then Core.say(Core.T("guideSet", Core.Title(State.G)), true) end
    Advance()
    Skin.Refresh(true)
    return true
end

-- Choix automatique : le guide le plus avance de ta chaine selon ton niveau
-- OU selon les quetes deja rendues (utile apres une session sans l'addon).
function HasEvidence(key)
    local count = 0
    for _, s in ipairs(Core.Guides[key].steps) do
        -- v1.60 (seance d'Oh, 2026-12-02) : Applies (classe, race ET parcours). Avant, les remises Eclaireur du debut
        -- d'Arathi (Wet Job, Eagle's Fist, This Must Be The Place, faites a Hillsbrad en Bande de guerre) comptaient :
        -- Arathi passait pour commencee au niveau 32.
        if s.t == "turnin" and Core.Applies(s) then
            for _, id in ipairs(Core.Ids(s)) do
                if Core.Rendue(id) then count = count + 1; break end
            end
        end
    end
    return count >= 3
end

function AllDone(key)
    -- evalue un autre guide sans toucher a l'etat du guide en cours
    local saveG, saveS, saveK, saveCur = State.G, State.steps, State.DB.guide, State.current
    local saveDone, savePend, saveStep = State.doneCache, State.pendingAccept, State.DB.step[key]
    State.doneCache, State.pendingAccept = {}, {}
    State.G, State.steps, State.DB.guide = Core.Guides[key], Core.Guides[key].steps, key
    State.computingOther = true
    local ok = pcall(Core.Compute)
    State.computingOther = false
    local fini = ok and State.current > #State.steps
    State.G, State.steps, State.DB.guide, State.current = saveG, saveS, saveK, saveCur
    State.doneCache, State.pendingAccept, State.DB.step[key] = saveDone, savePend, saveStep
    return fini
end

-- Etat d'un guide pour la liste des zones : "done" (tu as fait la zone : au moins la moitie de ses quetes rendues),
-- "low" (zone trop basse pour toi : ses quetes ne valent plus la peine), ou nil (a faire)
function GuideStatus(key)
    local g = Core.Guides[key]; if not g then return nil end
    local total, done, seen = 0, 0, {}
    for _, s in ipairs(g.steps or {}) do
        if s.t == "turnin" and Core.Applies(s) then
            for _, id in ipairs(Core.Ids(s)) do
                if not seen[id] and Est.QAvailable(id) then
                    seen[id] = true; total = total + 1
                    if Core.Rendue(id) then done = done + 1 end
                end
            end
        end
    end
    -- v1.65 : "done" seulement si la zone est vraiment finie (avant : des la moitie des quetes rendues, Mulgore
    -- affichee ACHEVE a l'etape 96/115). Guide en cours : son etape ; autre guide : tout rendu, ou calcul complet.
    if total > 0 and done * 2 >= total then
        if done >= total then return "done" end
        if key == State.DB.guide and State.steps then
            if State.current > #State.steps then return "done" end
        elseif AllDone(key) then
            return "done"
        end
    end
    local lvl = UnitLevel("player") or 1
    -- meme regle que AutoPick : une zone commencee n'est « trop basse » que 3 niveaux au-dessus de son maximum
    local maxL = Core.MAXLVL[key] or 99
    if not Core.IS_DUNGEON[key] and lvl >= maxL and (lvl >= maxL + 3 or not HasEvidence(key)) then return "low" end
    return nil
end

function AutoPick()
    local c = Flow.MyChain()
    if not c then return nil end
    local lvl = UnitLevel("player")
    -- v1.60 (demande de l'auteur, 2026-12-02) : jamais plus de 2 niveaux sous le minimum d'une zone. Ni les quetes
    -- rendues, ni une zone jugee finie (toutes ses prises encore trop hautes) n'y font sauter plus tot.
    local function tooHigh(key) return lvl < (Core.MINLVL[key] or 1) - 2 end
    local best = 1
    for k, key in ipairs(c) do
        if Core.Guides[key] then
            -- v1.65 (seance de Pinotte, 2026-12-06) : une zone commencee n'est plus quittee au niveau maximum s'il y
            -- reste des quetes (les quetes grises sont deja sautees par le guide) ; seulement 3 niveaux plus haut.
            -- Avant : niveau 11 a l'etape 96/115 de Mulgore, envoye en Barrens.
            local maxL = Core.MAXLVL[key] or 99
            if lvl >= maxL and k < #c and (lvl >= maxL + 3 or not HasEvidence(key) or AllDone(key)) then
                best = math.max(best, k + 1)
            end
            if not tooHigh(key) and HasEvidence(key) then best = math.max(best, k) end
        end
    end
    while best < #c and not tooHigh(c[best + 1]) and AllDone(c[best]) do best = best + 1 end
    return c[best]
end

------------------------------------------------------------------
-- Donjons : proposition et mini-guide temporaire
------------------------------------------------------------------
-- Est-ce bien le donjon suivi ? (numero d'instance connu, ou nom). En cas de doute on accepte :
-- le bouton OK de l'etape d'entree permet toujours de passer au journal a la main.
local INSTANCE_IDS = { rfc = 389, wc = 43, sfk = 33, bfd = 48, rfk = 47, gnomer = 90, sm_gy = 189, sm_lib = 189, sm_arm = 189,
    sm_cath = 189, rfd = 129, uld = 70, zf = 209, mara_out = 349, mara_in = 349, st = 109, brd = 230, dm_e = 429, dm_w = 429,
    lbrs = 229, ubrs = 229, scholo = 289, strat_live = 329, strat_ud = 329 }
function Flow.DungeonInstanceMatches(key)
    if not (GetInstanceInfo and key) then return true end
    local name, _, _, _, _, _, _, id = GetInstanceInfo()
    local want = INSTANCE_IDS[key]
    if want and id == want then return true end
    local dn
    for _, d in ipairs(Core.DUNGEONS) do if d.key == key then dn = d.name end end
    dn = dn and dn:gsub("%s*:.*$", ""):gsub("%s*%b()", "")
    if type(name) == "string" and dn and (name:lower():find(dn:lower(), 1, true) or dn:lower():find(name:lower(), 1, true)) then return true end
    -- refus seulement si c'est clairement un AUTRE donjon connu (numero different d'un donjon de la liste)
    if type(id) == "number" and id ~= want then
        for k, v in pairs(INSTANCE_IDS) do if v == id and v ~= want then return false end end
    end
    return true
end

-- dans l'instance du donjon suivi ?
function InDgInstance()
    if not (State.DB and Core.IS_DUNGEON[State.DB.guide] and IsInInstance) then return false end
    local inI, kind = IsInInstance()
    return (inI and kind == "party" and Flow.DungeonInstanceMatches(State.DB.guide)) and true or false
end
-- donjon connu correspondant a l'instance (le premier avec des quetes a faire, sinon le premier)
function DungeonKeyForInstance()
    if not GetInstanceInfo then return nil end
    local _, _, _, _, _, _, _, id = GetInstanceInfo()
    local first
    for _, d in ipairs(Core.DUNGEONS) do
        if INSTANCE_IDS[d.key] == id and Core.Guides[d.key] then
            first = first or d.key
            if (DungeonLeft(d.key)) > 0 then return d.key end
        end
    end
    return first
end
-- v1.52 : prochaine etape « Donjon » (parcours Bande de guerre) pas encore faite dont le donjon est l'instance
-- ou tu entres (l'etape en cours, ou une plus loin : prises pas toutes faites avant d'entrer)
local function DsAhead()
    if not (State.steps and State.current) then return nil end
    for j = State.current, math.min(#State.steps, State.current + 60) do
        local s = State.steps[j]
        if s.t == "dungeon" and Core.Applies(s) and not State.doneCache[j] and Flow.DungeonInstanceMatches(s.dg) then return s end
    end
end
local dsWasIn = nil
-- sortie d'une etape « Donjon » : faite si tu es vivant et que ses quetes sont finies (ou seul) ; sinon
-- CheckDsLeft la finit quand tu es loin de l'entree (meme regle que le mode donjon)
local function DsLeft(k)
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return false end
    local dq = Core.DungeonStepQuests(k)
    local allDone = true
    for _, q in ipairs(dq) do
        if Core.logById[q] ~= nil and Core.logById[q] ~= true then allDone = false end
    end
    local solo = (GetNumGroupMembers and GetNumGroupMembers() or 0) <= 1
    if allDone or solo then
        State.DB.dsDone = State.DB.dsDone or {}; State.DB.dsDone[k] = true
        Core.say(Core.T("dgAutoOut"), true)
        return true
    end
    return false
end

-- entree / sortie d'instance (appele par Events.lua)
local wasIn, askedInst = false, nil
function OnInstanceChange()
    if not State.DB or not IsInInstance then return end
    local inI, kind = IsInInstance()
    local party = inI and kind == "party"
    if party and not Core.IS_DUNGEON[State.DB.guide] then
        local ds = DsAhead()
        if ds then
            State.DB.dsIn = State.DB.dsIn or {}; State.DB.dsIn[ds.dg] = true
            if State.DB.dsDone then State.DB.dsDone[ds.dg] = nil end   -- de retour apres une sortie : le journal revient
            dsWasIn = ds.dg
            if Chronicle.ChronDungeon then pcall(Chronicle.ChronDungeon, ds.dg) end
            State.focus = nil
            Advance(); Skin.Refresh(true)
            return
        end
    end
    if not party and dsWasIn then
        local k = dsWasIn
        dsWasIn = nil
        if DsLeft(k) then Advance(); Skin.Refresh(true) end
    end
    if party and Core.IS_DUNGEON[State.DB.guide] and Flow.DungeonInstanceMatches(State.DB.guide) then
        State.DB.dgIn = State.DB.dgIn or {}
        if not wasIn and State.DB.dgOut and State.DB.dgOut[State.DB.guide] and State.DB.dgIn[State.DB.guide] then
            -- de retour dans le donjon apres l'avoir quitte : le journal revient
            State.DB.dgOut[State.DB.guide] = nil
        end
        State.DB.dgIn[State.DB.guide] = true
        if Chronicle.ChronDungeon then pcall(Chronicle.ChronDungeon, State.DB.guide) end
        State.focus = nil; wasIn = true
        return
    end
    if party then
        -- autre donjon que celui suivi (ou aucun) : on propose d'y basculer, une fois par entree
        local id = 0
        if GetInstanceInfo then id = select(8, GetInstanceInfo()) or 0 end
        local key = DungeonKeyForInstance()
        if key and key ~= State.DB.guide and askedInst ~= id and (DungeonLeft(key)) > 0 then
            askedInst = id
            StaticPopupDialogs["WARPATH_DGSWITCH"] = {
                text = "%s", button1 = Core.T("dgSwitchYes"), button2 = Core.T("dgSwitchNo"), timeout = 0, whileDead = true, hideOnEscape = true,
                OnAccept = function()
                    StartDungeon(key)
                    State.DB.dgIn = State.DB.dgIn or {}; State.DB.dgIn[key] = true
                    if Chronicle.ChronDungeon then pcall(Chronicle.ChronDungeon, key) end
                    wasIn = true; Advance(); Skin.Refresh(true)
                end,
            }
            Skin.Popup("WARPATH_DGSWITCH", Core.T("dgSwitch", Core.Title(Core.Guides[key])))
        end
        return
    end
    askedInst = nil
    -- sortie de l'instance suivie : le journal se ferme si tu es vivant et que tes quetes sont faites
    -- (ou que le groupe est dissous). Une mort (course en fantome) ne compte pas.
    if wasIn and Core.IS_DUNGEON[State.DB.guide] and State.DB.dgIn and State.DB.dgIn[State.DB.guide] then
        wasIn = false
        if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then wasIn = true; return end
        local allDone = true
        for _, r in ipairs(DungeonLogList() or {}) do if not r.later and not r.done then allDone = false end end
        local solo = (GetNumGroupMembers and GetNumGroupMembers() or 0) <= 1
        if allDone or solo then
            State.DB.dgOut = State.DB.dgOut or {}; State.DB.dgOut[State.DB.guide] = true
            Core.say(Core.T("dgAutoOut"), true)
        end
    end
    wasIn = false
    pcall(Flow.CheckDungeonLeft)
end

-- v1.41 : sortie du donjon jamais notee (sortie en groupe avec une quete pas finie, ou deconnexion dans
-- l'instance) : des que tu es dehors, vivant, a plus de 300 m de l'entree, le journal se ferme et le guide
-- passe aux remises. Seulement si tu es deja entre : le ramassage des quetes (partout) n'est pas touche.
-- Si tu y retournes, le journal revient tout seul (OnInstanceChange).
DG_LEFT_DIST = 300
-- v1.45 : resurrection a l'ange (vivant, au cimetiere a > 300 m de l'entree) : ce n'est pas une sortie.
-- Apres une mort, on attend 30 min ou ton retour dans le donjon avant de fermer le journal tout seul.
local DG_DEATH_GRACE = 1800
local dgDeathAt = nil
-- v1.52 : meme regle pour une etape « Donjon » (parcours Bande de guerre) entree mais pas finie a la sortie
local function CheckDsLeft()
    local s = State.steps[State.current]
    if not (s and s.t == "dungeon" and State.DB.dsIn and State.DB.dsIn[s.dg]) then return end
    if State.DB.dsDone and State.DB.dsDone[s.dg] then return end
    if IsInInstance and IsInInstance() then dgDeathAt = nil; return end
    local now = GetTime and GetTime() or 0
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then dgDeathAt = now; return end
    if dgDeathAt and now - dgDeathAt < DG_DEATH_GRACE then return end
    dgDeathAt = nil
    if not (s.m and s.x) then return end
    local me, w = Route.PlayerWP(), Route.WP(s.m, s.x, s.y)
    if not me then return end
    if w and me[3] == w[3] and Route.Dist(me[1], me[2], w[1], w[2]) <= DG_LEFT_DIST then return end
    State.DB.dsDone = State.DB.dsDone or {}; State.DB.dsDone[s.dg] = true
    Core.say(Core.T("dgAutoOut"), true)
    State.lastWP = nil
    pcall(Advance); Skin.Refresh(true)
end
function Flow.CheckDungeonLeft()
    if State.DB and State.steps and State.current and not Core.IS_DUNGEON[State.DB.guide] then pcall(CheckDsLeft); return end
    if not (State.DB and State.steps and Core.IS_DUNGEON[State.DB.guide]) then return end
    if not (State.DB.dgIn and State.DB.dgIn[State.DB.guide]) or (State.DB.dgOut and State.DB.dgOut[State.DB.guide]) then return end
    if IsInInstance and IsInInstance() then dgDeathAt = nil; return end
    local now = GetTime and GetTime() or 0
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then dgDeathAt = now; return end
    if dgDeathAt and now - dgDeathAt < DG_DEATH_GRACE then return end
    dgDeathAt = nil
    local s
    for j = 1, #State.steps do if State.steps[j].t == "go" then s = State.steps[j]; break end end   -- etape d'entree du donjon
    if not (s and s.m and s.x) then return end
    local me, w = Route.PlayerWP(), Route.WP(s.m, s.x, s.y)
    if not me then return end
    if w and me[3] == w[3] and Route.Dist(me[1], me[2], w[1], w[2]) <= DG_LEFT_DIST then return end
    State.DB.dgOut = State.DB.dgOut or {}; State.DB.dgOut[State.DB.guide] = true
    Core.say(Core.T("dgAutoOut"), true)
    State.lastWP = nil
    pcall(Advance); Skin.Refresh(true)
end

function StartDungeon(key)
    if not Core.Guides[key] then return end
    if not Core.IS_DUNGEON[State.DB.guide] then State.DB.main = State.DB.guide end
    State.DB.dAnswer[key] = "yes"
    State.DB.dgOut = State.DB.dgOut or {}; State.DB.dgOut[key] = nil
    State.DB.dgIn = State.DB.dgIn or {}; State.DB.dgIn[key] = nil
    Flow.SetGuide(key)
    Core.say(Core.T("dStart"), true)
end

function StopDungeon()
    if not Core.IS_DUNGEON[State.DB.guide] then Core.say(Core.T("dNone")); return end
    local back = State.DB.main
    State.DB.main = nil
    if back and Core.Guides[back] then Flow.SetGuide(back) end
end

State.asking = nil
CheckDungeonsFn = nil
if StaticPopupDialogs then
    StaticPopupDialogs["WARPATH_DUNGEON"] = {
        text = "%s",
        button1 = "Oui",
        button2 = "Non",
        button3 = "Plus tard",
        OnShow = function(self)
            local b1 = self.button1 or _G[self:GetName() .. "Button1"]
            local b2 = self.button2 or _G[self:GetName() .. "Button2"]
            local b3 = self.button3 or _G[self:GetName() .. "Button3"]
            if b1 then b1:SetText(Core.T("yes")) end
            if b2 then b2:SetText(Core.T("no")) end
            if b3 then b3:SetText(Core.T("later")) end
            local b4 = self.button4
            if b4 then b4:SetText(Core.T("dsBtn")) end
        end,
        button4 = "Voir les quêtes",
        OnButton4 = function() if State.asking and DungeonSheet.DungeonSheetOpen then DungeonSheet.DungeonSheetOpen(State.asking.key) end end,
        OnAccept = function() if State.asking then StartDungeon(State.asking.key) end end,
        OnCancel = function(_, _, reason)
            if not State.asking then return end
            if reason == "clicked" then State.DB.dAnswer[State.asking.key] = "no"
            else State.DB.dAnswer[State.asking.key] = "later"; State.DB.dLater[State.asking.key] = math.max(UnitLevel("player") or 1, (select(3, Flow.DungeonReq(State.asking.key)) or 0) - 1) end
        end,
        OnAlt = function()
            if State.asking then State.DB.dAnswer[State.asking.key] = "later"; State.DB.dLater[State.asking.key] = math.max(UnitLevel("player") or 1, (select(3, Flow.DungeonReq(State.asking.key)) or 0) - 1) end
        end,
        OnHide = function()
            -- v1.46 : la question se ferme (Oui, Non, Plus tard, Echap) : sa fiche de donjon aussi
            if State.asking and DungeonSheet.DungeonSheetHide then pcall(DungeonSheet.DungeonSheetHide, State.asking.key) end
            State.asking = nil
            -- propose le donjon suivant (s'il y en a un a ton niveau)
            if C_Timer and C_Timer.After then C_Timer.After(0.5, CheckDungeonsFn) end
        end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
end


-- Proposer la chaine qui debloque une quete
chainAskQ = nil
Flow.AskChain = function(q, withSelf, kind)
    local order, bad = Est.ChainFor(q, withSelf)
    local e = Est.EST[q]
    if not order or not e or #order == 0 then Core.say(Core.T("chainNone", (e and e.n) or tostring(q))); return end
    local names = {}
    for _, id in ipairs(order) do names[#names + 1] = Est.EST[id].n end
    local est = Est.Estimate(order, true)
    -- v1.43 : fenetre lisible (titre, sous-titre, chiffres arrondis avec libelles, objets, etapes en gris)
    -- Quete de classe : meme nom que dans Options > Classe (la 1re quete de la chaine), la finale en sous-titre
    local label = e.n
    if withSelf and kind ~= "prof" then
        for _, c in ipairs(ClassQuestList()) do if c.q == q then label = c.label or c.name; break end end
    end
    local function round(n) n = n or 0; if n >= 1000 then n = math.floor(n / 100 + 0.5) * 100 end; return Est.FormatNum(n) end
    local G, S, F = "|cffcdbb8e", "|cffb5aa98", "|cff8c7f62"   -- or, doux, discret (HEX de Skin.lua)
    local lines = {}
    local function add(s) lines[#lines + 1] = s end
    add(G .. Core.Upper(withSelf and label or Core.T("chainUnlock", e.n)) .. "|r")
    if not withSelf then add(S .. Core.T("chainSubBefore", #order) .. "|r")
    elseif label ~= e.n then add(S .. Core.T("chainSubEnds", #order, e.n) .. "|r")
    else add(S .. Core.T("chainSubN", #order) .. "|r") end
    -- v1.62 : quete de classe ou de metier : resume, pourquoi la faire, sorts, recompenses
    -- (ns.ClassQuestInfo / ns.ProfQuestInfo, ecrits a la main dans les outils)
    local infoT = withSelf and ((kind == "prof") and ns.ProfQuestInfo or ns.ClassQuestInfo)
    local info = infoT and infoT[q]
    local missing = false
    if info then
        local en = Core.Lang() == "en"
        local function pick(p) return p and (en and p[2] or p[1]) end
        add(""); add(pick(info.s))
        if info.w then add(""); add(G .. Core.T("chainWhy") .. "|r  " .. pick(info.w)) end
        -- sorts appris : lien du jeu (infobulle au survol)
        if info.sp and #info.sp > 0 then
            local list = {}
            for _, id in ipairs(info.sp) do
                local name, icon, link
                if C_Spell and C_Spell.GetSpellInfo then
                    local ok, si = pcall(C_Spell.GetSpellInfo, id)
                    if ok and si then name, icon = si.name, si.iconID end
                end
                if C_Spell and C_Spell.GetSpellLink then
                    local ok, lk = pcall(C_Spell.GetSpellLink, id); if ok then link = lk end
                end
                if name then
                    link = link or ("|cff71d5ff|Hspell:" .. id .. "|h[" .. name .. "]|h|r")
                    list[#list + 1] = (icon and ("|T" .. icon .. ":14:14:0:0|t ") or "") .. link
                end
            end
            if #list > 0 then add(""); add(G .. Core.T("chainSpells") .. "|r  " .. table.concat(list, ", ")) end
        end
        if info.r and #info.r > 0 then
            local function item(id)
                local name, link, quality, icon
                if C_Item and C_Item.GetItemInfo then
                    local ok, n, lk, qu, _, _, _, _, _, _, ic = pcall(C_Item.GetItemInfo, id)
                    if ok then name, link, quality, icon = n, lk, qu, ic end
                end
                if not icon and C_Item and C_Item.GetItemIconByID then
                    local ok, ic = pcall(C_Item.GetItemIconByID, id); if ok then icon = ic end
                end
                if not name then
                    missing = true
                    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
                    name = "…"
                end
                local ic = icon and ("|T" .. icon .. ":14:14:0:0|t ") or ""
                -- v1.62 : le vrai lien du jeu (couleur de qualite, [nom]) : infobulle des stats au survol (Skin.Popup)
                if link then return ic .. link end
                local col = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
                local hex = col and col.hex or "|cffffffff"
                return ic .. hex .. name .. "|r"
            end
            add(""); add(G .. Core.T("chainRewards") .. "|r")
            for _, r in ipairs(info.r) do
                if type(r) == "table" then
                    local alts = {}
                    for _, id in ipairs(r) do alts[#alts + 1] = item(id) end
                    add(" • " .. S .. Core.T("chainChoice") .. "|r " .. table.concat(alts, S .. " " .. Core.T("chainOr") .. " |r"))
                else
                    add(" • " .. item(r))
                end
            end
        end
    end
    add("")
    add(G .. Core.T("chainTime") .. "|r  ~" .. math.max(1, math.floor(est.secs / 60 + 0.5)) .. " min")
    add(G .. Core.T("chainXP") .. "|r  ~" .. round(est.xp) .. "  " .. S .. Core.T("chainPerHour", round(est.perHour)) .. "|r")
    if est.kills > 0 then
        add(G .. Core.T("chainMobs") .. "|r  " .. (est.dropKills > 0 and Core.T("chainKillsDrop", est.kills, est.dropKills) or Core.T("chainKills", est.kills)))
    end
    if #est.drops > 0 then
        add(""); add(G .. Core.T("chainItems") .. "|r")
        for _, dr in ipairs(est.drops) do
            local r = dr.rate or 0
            local how
            if dr.how == "unique" then how = Core.T("dropSure")
            elseif r >= 0.6 or r <= 0 then how = Core.T("dropOften")
            else how = Core.T("dropOneIn", math.floor(1 / r + 0.5)) end
            add(" • " .. dr.name .. " " .. S .. "— " .. how .. "|r")
        end
    end
    -- les etapes (souvent le meme nom repete) seulement sans resume
    if not info then add(""); add(F .. Core.T("chainSteps") .. " " .. table.concat(names, " › ") .. "|r") end
    local txt = table.concat(lines, "\n")
    -- un objet pas encore charge par le jeu : on remet la fenetre a jour une fois, si elle est encore la
    if missing and not chainRetry and C_Timer and C_Timer.After then
        chainRetry = true
        C_Timer.After(0.7, function()
            if chainAskQ == q and Skin.PopupShowing and Skin.PopupShowing("WARPATH_CHAIN") then Flow.AskChain(q, withSelf, kind) end
            chainRetry = nil
        end)
    end
    chainAskQ, chainAskSelf = q, withSelf
    StaticPopupDialogs["WARPATH_CHAIN"] = StaticPopupDialogs["WARPATH_CHAIN"] or {
        text = "%s", button1 = "OK", button2 = "Non", timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function() StartChain(chainAskQ, chainAskSelf) end,
    }
    local d = StaticPopupDialogs["WARPATH_CHAIN"]
    d.button1, d.button2 = Core.T("chainGo"), Core.T("chainNo")
    -- v1.47 : 3e bouton pour une quete de classe : l'integrer au guide de zone (ou l'en retirer)
    if withSelf and kind ~= "prof" then
        d.button3 = Core.T((State.DB.woven and State.DB.woven[q]) and "wovenBtnOff" or "wovenBtn")
    else
        d.button3 = nil
    end
    d.OnAlt = function()
        if not chainAskQ then return end
        if State.DB.woven and State.DB.woven[chainAskQ] then Unweave(chainAskQ) else Weave(chainAskQ) end
    end
    -- titre de la fenetre selon le type : quetes de classe, metiers ou chaine ordinaire
    d.headKey = (kind == "prof" and "popProfQuest") or (withSelf and "popClass") or "popChain"
    ns.Trace("popup WARPATH_CHAIN"); Skin.Popup("WARPATH_CHAIN", txt)
end

StartChain = function(q, withSelf)
    local g = Est.BuildChainGuide(q, withSelf)
    if not g then Core.say(Core.T("chainNone", (Est.EST[q] and Est.EST[q].n) or tostring(q))); return end
    if State.DB.guide ~= "chain" then State.DB.chainBack = State.DB.guide end
    State.DB.chainQ, State.DB.chainSelf, State.DB.chainSpecial = q, withSelf or nil, nil
    Core.Guides.chain = g
    Core.say(Core.T(withSelf and "classStartMsg" or "chainStartMsg", Est.EST[q].n, #g.steps), true)
    Flow.SetGuide("chain", true)
end

-- v1.47 : INTEGRER une chaine de classe au guide de zone (au lieu du detour « chain »).
-- Les etapes de la chaine qui tombent sur une carte du guide sont glissees juste apres l'etape du guide
-- la plus proche (meme carte), sans jamais revenir avant l'etape precedente de la chaine (l'ordre
-- Prendre > Faire > Rendre reste vrai) ni avant l'ancre du guide (ce que tu as deja fait).
-- Les autres attendent le guide de leur zone (le guide est retisse a chaque SetGuide). Etapes marquees
-- woven = quete visee : elles ne servent jamais d'ancre et ne sont pas sautees par l'ancre (Core.lua).
local function wovenDist(a, b)
    local dx, dy = (a.x or 0) - (b.x or 0), (a.y or 0) - (b.y or 0)
    return math.sqrt(dx * dx + dy * dy)
end

function Flow.WeaveSteps(g, key)
    local base = g and g.steps
    if not (State.DB and State.DB.woven and next(State.DB.woven) and base) or key == "chain" or Core.IS_DUNGEON[key] then return nil end
    -- ancre du guide sans les ajouts (borne basse : on n'insere rien dans ce que tu as deja fait)
    local saved = State.steps
    State.steps = base
    local okA, floor = pcall(Core.FindAnchor)
    State.steps = saved
    floor = okA and floor or 0
    local have, maps = {}, {}
    for _, s in ipairs(base) do
        if Core.Applies(s) then
            if s.m then maps[s.m] = true end
            if s.t == "accept" or s.t == "do" or s.t == "turnin" then
                for _, id in ipairs(Core.Ids(s)) do have[s.t .. ":" .. id] = true end
            end
        end
    end
    local after, outside, any = {}, {}, false
    for q in pairs(State.DB.woven) do
        local list = Est.ChainSteps(q, true)
        local pos = floor
        for _, cs in ipairs(list or {}) do
            if not have[cs.t .. ":" .. cs.id] then
                if cs.m and maps[cs.m] then
                    -- etape du guide la plus proche (meme carte) a partir de pos ; a distance presque egale
                    -- (meme camp), la premiere : on ne repousse pas la quete a un passage plus tardif
                    local best
                    for j = math.max(pos, 1), #base do
                        local b = base[j]
                        if b.m == cs.m and b.x and Core.Applies(b) then
                            local d = wovenDist(b, cs)
                            if not best or d < best then best = d end
                        end
                    end
                    local at = pos
                    if best then
                        for j = math.max(pos, 1), #base do
                            local b = base[j]
                            if b.m == cs.m and b.x and Core.Applies(b) and wovenDist(b, cs) <= best + 2 then at = j; break end
                        end
                    end
                    local row = {}
                    for k, v in pairs(cs) do row[k] = v end
                    row.woven = q
                    row.zone = base[at] and base[at].zone or nil
                    after[at] = after[at] or {}
                    table.insert(after[at], row)
                    pos = at
                    any = true
                elseif not Core.Rendue(cs.id) then
                    outside[q] = outside[q] or { n = 0, maps = {} }
                    local o = outside[q]
                    o.n = o.n + 1
                    if cs.m then o.maps[cs.m] = true end
                end
            end
        end
    end
    if not any then return nil, outside end
    local out = {}
    for _, r in ipairs(after[0] or {}) do out[#out + 1] = r end
    for j, s in ipairs(base) do
        out[#out + 1] = s
        for _, r in ipairs(after[j] or {}) do out[#out + 1] = r end
    end
    return out, outside
end

-- Message : etapes d'une chaine integree qui se passent hors de ce guide
function WovenReport(outside)
    for q, o in pairs(outside or {}) do
        if o.n > 0 and Est.EST[q] then
            local names = {}
            for m in pairs(o.maps) do
                local nm = Est.MAPNAME[m]
                if not nm and C_Map and C_Map.GetMapInfo then
                    local okI, info = pcall(C_Map.GetMapInfo, m)
                    nm = okI and info and info.name or nil
                end
                if nm then names[#names + 1] = nm end
            end
            Core.say(Core.T("wovenOutside", Est.EST[q].n, o.n, #names > 0 and table.concat(names, ", ") or "?"))
        end
    end
end

function Weave(q)
    if not (q and Est.EST[q]) then return end
    if not Est.ChainSteps(q, true) then Core.say(Core.T("chainNone", Est.EST[q].n)); return end
    State.DB.woven = State.DB.woven or {}
    State.DB.woven[q] = true
    Core.say(Core.T("wovenStart", Est.EST[q].n))
    local inLog = 0
    for _ in pairs(Core.logById or {}) do inLog = inLog + 1 end
    if inLog >= 35 then Core.say(Core.T("wovenLogFull", inLog), true) end
    -- depuis le detour « chain » : on revient au guide de zone, avec la chaine dedans
    local key = State.DB.guide
    if key == "chain" then
        key = State.DB.chainBack
        State.DB.chainBack, State.DB.chainQ, State.DB.chainSelf, State.DB.chainSpecial = nil, nil, nil, nil
        Core.Guides.chain = nil
    end
    if key and Core.Guides[key] then Flow.SetGuide(key, true) end
end

function Unweave(q)
    if not (State.DB and State.DB.woven) then return end
    if q then State.DB.woven[q] = nil else wipe(State.DB.woven) end
    if q then Core.say(Core.T("wovenStop", Est.EST[q] and Est.EST[q].n or tostring(q))) else Core.say(Core.T("wovenStopAll")) end
    if State.DB.guide and Core.Guides[State.DB.guide] then Flow.SetGuide(State.DB.guide, true) end
end

-- Chaine integree terminee (quete visee rendue) : on la retire, le guide se nettoie au prochain chargement
function WovenCleanup()
    if not (State.DB and State.DB.woven) then return end
    for q in pairs(State.DB.woven) do
        if Core.Rendue(q) then
            State.DB.woven[q] = nil
            Core.say(Core.T("wovenDone", Est.EST[q] and Est.EST[q].n or tostring(q)))
        end
    end
end

-- v1.46 : nom du donjon dans la langue de l'addon (« en » de Data.lua, sinon « Scarlet Monastery: Graveyard »)
function DungeonName(d)
    if type(d) == "string" then d = Core.IS_DUNGEON[d] end
    if not d then return "?" end
    if Core.Lang and Core.Lang() == "en" then return d.en or (d.name:gsub(" : ", ": ")) end
    return d.name
end

-- Quetes de donjon restantes pour toi : seules les quetes deja rendues comptent comme faites (une quete dans ton journal reste a faire)
function DungeonLeft(key)
    local g = Core.Guides[key]; if not g then return 0, 0 end
    local seen, left, total = {}, 0, 0
    for _, s in ipairs(g.steps or {}) do
        if s.t == "turnin" or s.t == "accept" then
            for _, id in ipairs(Core.Ids(s)) do
                if id and not seen[id] and Est.QAvailable(id) then
                    seen[id] = true; total = total + 1
                    if not Core.Rendue(id) then left = left + 1 end
                end
            end
        end
    end
    return left, total
end

-- Donjon deja fait : toutes ses quetes rendues, ou au moins les trois quarts
function DungeonDone(key)
    local left, total = DungeonLeft(key)
    return total > 0 and (left == 0 or left / total <= 0.25)
end

-- Quetes du donjon que tu peux prendre maintenant, et le niveau ou tu pourras toutes les prendre
function Flow.DungeonReq(key)
    local g = Core.Guides[key]; if not g then return 0, 0, 0 end
    local lvl = UnitLevel("player") or 1
    local seen, n, now, need, total = {}, 0, 0, 0, 0
    local function open(s)
        for _, p in ipairs(s.preg or {}) do if not Core.Rendue(p) and Core.logById[p] == nil then return false end end
        if s.pre then
            for _, p in ipairs(s.pre) do if Core.Rendue(p) or Core.logById[p] ~= nil then return true end end
            return false
        end
        return true
    end
    for _, s in ipairs(g.steps or {}) do
        if s.t == "accept" then
            total = total + 1
            for _, id in ipairs(Core.Ids(s)) do
                -- seulement les quetes que tu peux vraiment prendre (prerequis faits ou en cours)
                if id and not seen[id] and Est.QAvailable(id) and not Core.Rendue(id) and (Core.logById[id] ~= nil or open(s)) then
                    seen[id] = true; n = n + 1
                    if (s.req or 0) <= lvl then now = now + 1 elseif s.req > need then need = s.req end
                end
            end
        end
    end
    return n, now, need, total
end

-- un donjon dont aucune quete n'est accessible (chaines pas commencees) n'est pas propose ; une aile sans quete l'est
function DungeonOpen(key)
    local n, _, _, total = Flow.DungeonReq(key)
    return n > 0 or total == 0
end

function DungeonReqText(key)
    local n, now, need = Flow.DungeonReq(key)
    if n == 0 then return "" end
    if need > 0 then return Core.T(n == 1 and "dReqWait1" or "dReqWait", now, n, need) end
    return Core.T(n == 1 and "dReqAll1" or "dReqAll", n)
end

-- v1.58 : prochain donjon du parcours Bande de guerre dans le guide de la zone, apres l'etape « from » :
-- j (index de l'etape « Donjon »), cle, nombre d'etapes a faire avant, quetes du 1er passage en main / restantes,
-- et leur liste { id, have, outside }. nil si aucun donjon a venir (fait ou saute) dans cette zone.
function Flow.NextDungeon(from)
    local steps = State.steps
    if not steps or Core.Parcours() ~= "warband" then return nil end
    local before = 0
    for j = (from or 1) + 1, #steps do
        local s = steps[j]
        if Core.Applies(s) and not State.doneCache[j] then
            if s.t == "dungeon" and s.dg then
                local dq, dqo = Core.DungeonStepQuests(s.dg)
                local outside, list, have = {}, {}, 0
                for _, q in ipairs(dqo or {}) do outside[q] = true end
                -- une quete vue avant l'entree (prise ou remise dehors, ex. Apothecary Zamah) n'est pas « prise dedans »
                local g = Core.Guides[s.dg]
                for _, gs in ipairs(g and g.steps or {}) do
                    if gs.t == "go" then break end
                    if gs.id then for _, q in ipairs(Core.Ids(gs)) do outside[q] = true end end
                end
                for _, q in ipairs(dq or {}) do
                    if not Core.Rendue(q) and not State.DB.ignored[q] then
                        local inLog = Core.logById[q] ~= nil
                        if inLog then have = have + 1 end
                        list[#list + 1] = { id = q, have = inLog, outside = outside[q] }
                    end
                end
                return j, s.dg, before, have, #list, list
            end
            before = before + 1
        end
    end
    return nil
end

-- v1.62 : bouton « Prochain donjon » (Options > Donjons) : le dit dans la discussion. Numero d'etape compte
-- comme « Etape x / y » de la fenetre (seulement les etapes pour toi).
function Flow.SayNextDungeon()
    if Core.Parcours() ~= "warband" then Core.say(Core.T("nextDgScout"), true); return end
    if not State.steps or Core.IS_DUNGEON[State.DB.guide] then Core.say(Core.T("nextDgNone"), true); return end
    local j, key, before, have, total, list = Flow.NextDungeon(State.current)
    if not j then Core.say(Core.T("nextDgNone"), true); return end
    local pos = 0
    for k = 1, j do if Core.Applies(State.steps[k]) then pos = pos + 1 end end
    Core.say(Core.T("nextDgSay", DungeonName(key), pos, before), true)
    if total == 0 then return end
    local take, inside = {}, {}
    for _, q in ipairs(list) do
        if not q.have then
            local nm = (Core.QuestTitle and Core.QuestTitle(q.id)) or (Est.EST[q.id] and Est.EST[q.id].n) or tostring(q.id)
            if q.outside then take[#take + 1] = nm else inside[#inside + 1] = nm end
        end
    end
    Core.say("   " .. Core.T("nextDgHave", have, total), true)
    if #take > 0 then Core.say("   " .. Core.T("nextDgTake", table.concat(take, ", ")), true) end
    if #inside > 0 then Core.say("   " .. Core.T("nextDgInside", table.concat(inside, ", ")), true) end
end

-- v1.42 : niveau ideal d'un donjon, tire du guide (quetes non optionnelles) : le plus haut entre le niveau
-- requis le plus eleve (toutes les quetes prenables) et le niveau median des quetes - 3 (XP complete sans
-- donjon trop dur), borne a la plage min-max. nil si le guide n'a aucune quete principale.
local idealCache = {}
function DungeonIdeal(key)
    if idealCache[key] ~= nil then return idealCache[key] or nil end
    local g, d = Core.Guides[key], nil
    for _, x in ipairs(Core.DUNGEONS) do if x.key == key then d = x end end
    local res = false
    if g and d then
        local reqMax, lvls = 0, {}
        for _, s in ipairs(g.steps or {}) do
            if s.t == "accept" and not s.optional and s.req then
                if s.req > reqMax then reqMax = s.req end
                if s.lvl then lvls[#lvls + 1] = s.lvl end
            end
        end
        if #lvls > 0 then
            table.sort(lvls)
            local v = math.max(reqMax, lvls[math.floor(#lvls / 2) + 1] - 3)
            res = math.min(d.max, math.max(d.min, v))
        end
    end
    idealCache[key] = res
    return res or nil
end

function Flow.CheckDungeons()
    if not State.DB or State.DB.noDungeonAsk or Core.IS_DUNGEON[State.DB.guide] or not StaticPopup_Show or State.asking then return end
    local lvl = UnitLevel("player")
    -- les donjons "de chez toi" d'abord (ex. Shadowfang Keep pour un Undead)
    local HOME = { Scourge = "sfk", Undead = "sfk", Orc = "rfc", Troll = "rfc", Tauren = "wc" }
    local order = {}
    for _, d in ipairs(Core.DUNGEONS) do
        if d.key == HOME[State.myRace] then table.insert(order, 1, d) else order[#order + 1] = d end
    end
    for _, d in ipairs(order) do
        local ans = State.DB.dAnswer[d.key]
        local later = ans == "later" and (State.DB.dLater[d.key] or 0) < lvl
        if Core.Guides[d.key] and lvl >= d.min and lvl <= d.max and (ans == nil or later) and not DungeonDone(d.key) and DungeonOpen(d.key) then
            State.asking = d
            ns.Trace("popup WARPATH_DUNGEON"); Skin.Popup("WARPATH_DUNGEON", Core.T("dAsk", lvl, DungeonName(d), d.min, d.max) .. ((DungeonSheet.DungeonAskLine and DungeonSheet.DungeonAskLine(d.key)) or DungeonReqText(d.key)))
            return
        end
    end
end

CheckDungeonsFn = Flow.CheckDungeons

-- Quetes de classe importantes (ClassQuests.lua) : la variante de ta race, si elle n'est pas deja faite
function ClassQuestList()
    local out, byName = {}, {}
    -- v1.47 : entre variantes d'une meme ligne, celle qui commence sur ton continent d'abord
    local myCont
    if C_Map and C_Map.GetBestMapForUnit then
        local okm, m = pcall(C_Map.GetBestMapForUnit, "player")
        if okm and m then local okc, c = pcall(Route.Continent, m); myCont = okc and c or nil end
    end
    for _, r in ipairs((ns.ClassQuests or {})[State.myClass] or {}) do
        local pick, done, doneId, here = nil, false, nil, nil
        for _, id in ipairs(r[3]) do
            if Est.EST[id] and Est.QAvailable(id) then
                if Core.Rendue(id) then done = true; doneId = doneId or id
                else
                    pick = pick or id
                    if myCont and not here then
                        local order = Est.ChainFor(id, true)
                        local first = order and order[1] and Est.EST[order[1]]
                        local okc, c = pcall(Route.Continent, first and first.s and first.s[1])
                        if okc and c == myCont then here = id end
                    end
                end
            end
        end
        pick = here or pick
        if pick or done then
            local c = { lvl = r[1], lvl2 = r[4] or r[1], name = r[2], label = r[2], q = pick, done = done, endId = doneId or pick }
            out[#out + 1] = c
            byName[r[2]] = byName[r[2]] or {}
            table.insert(byName[r[2]], c)
        end
    end
    -- v1.47 : meme nom sur plusieurs lignes = quetes differentes (Path of Defense : Forged Steel dans les Barrens,
    -- Heirloom Weapon a Tirisfal) : on nomme la fin de chaque chaine, et une fois une version faite, les autres
    -- (alt) restent dans la liste mais ne sont plus proposees d'office. name reste la cle de DB.cqAsked.
    for nm, list in pairs(byName) do
        if #list > 1 then
            local anyDone = false
            for _, c in ipairs(list) do if c.done then anyDone = true end end
            for _, c in ipairs(list) do
                local e = c.endId and Est.EST[c.endId]
                if e and e.n ~= nm then c.label = nm .. " › " .. e.n end
                c.alt = anyDone and not c.done or nil
            end
        end
    end
    return out
end

-- Propose une quete de classe quand tu atteins son niveau (une seule fois par quete)
function Flow.CheckClassQuests()
    if not State.DB or State.DB.noClassAsk or State.DB.guide == "chain" or Core.IS_DUNGEON[State.DB.guide] or State.asking or not StaticPopup_Show then return end
    if Skin.PopupVisible() or (StaticPopup_Visible and (StaticPopup_Visible("WARPATH_CHAIN") or StaticPopup_Visible("WARPATH_DUNGEON"))) then return end
    State.DB.cqAsked = State.DB.cqAsked or {}
    local lvl = UnitLevel("player") or 1
    for _, c in ipairs(ClassQuestList()) do
        if c.q and not c.done and not c.alt and lvl >= c.lvl and lvl <= c.lvl + 8 and not State.DB.cqAsked[c.name] and Core.logById[c.q] == nil then
            local order = Est.ChainFor(c.q, true)
            if order and #order > 0 then
                State.DB.cqAsked[c.name] = true
                Flow.AskChain(c.q, true)
                return
            end
        end
    end
end

function ListDungeons()
    local lvl = UnitLevel("player")
    local LBL = { yes = Core.T("ansYes"), no = Core.T("ansNo"), later = Core.T("ansLater") }
    for _, d in ipairs(Core.DUNGEONS) do
        local ok = lvl >= d.min and lvl <= d.max
        Core.say(string.format("  %s%s - %s (%d-%d)%s%s|r", ok and "|cff9cc7a8" or "|cff8c7f62", d.key, DungeonName(d), d.min, d.max,
            ok and Core.T("yourLevel") or "", State.DB.dAnswer[d.key] and (" [" .. LBL[State.DB.dAnswer[d.key]] .. "]") or "")
            .. (function() local l, t = DungeonLeft(d.key); return t > 0 and Core.T("dQuests", t - l, t) or "" end)()
            .. (function() local n, now, need = Flow.DungeonReq(d.key); return (ok and need > 0) and Core.T("dReqList", need) or "" end)())
    end
    Core.say(Core.T("dHelp"))
end

------------------------------------------------------------------
-- Actions
------------------------------------------------------------------
-- etape passee (ou validee a la main) qu'on peut remettre a faire
function Restorable(i)
    local s = State.steps and State.steps[i]
    if not s then return false end
    if s.t == "go" and Core.IS_DUNGEON[State.DB.guide] then return false end
    if State.DB.seen[Core.SeenKey(i)] and s.t ~= "level" then return true end
    for _, id in ipairs(Core.Ids(s)) do if State.DB.ignored[id] then return true end end
    return false
end
function Restore(i)
    local s = State.steps[i]
    State.DB.seen[Core.SeenKey(i)] = nil
    for _, id in ipairs(Core.Ids(s)) do State.DB.ignored[id] = nil end
    Core.say(Core.T("restored", Core.QName(s) or Core.StepText(s):sub(1, 40)))
    if Route.optCache then Route.optCache.key = nil end
    State.peek = nil; State.focus = nil
    Advance()
    -- l'etape retablie s'affiche tout de suite (meme si un autre PNJ est un peu plus proche)
    if not State.doneCache[i] and i ~= State.current then State.focus = i end
    Skin.Refresh(true)
end

function Ignore()
    if not State.steps then return end
    -- mode donjon : le bouton sert a sortir du donjon (on passe aux remises de quetes)
    if not State.peek and not State.focus and DungeonLogActive() then
        local ds = Flow.DsActive and Flow.DsActive()   -- (defini plus bas dans ce fichier)
        if ds then   -- v1.52 : etape « Donjon » : OK = tu as fini le donjon
            State.DB.dsDone = State.DB.dsDone or {}; State.DB.dsDone[ds.dg] = true
            Advance(); Skin.Refresh(true)
            return
        end
        State.DB.dgOut = State.DB.dgOut or {}; State.DB.dgOut[State.DB.guide] = true
        Advance(); Skin.Refresh(true)
        return
    end
    -- etape "apprends tes sorts" : OK = on la passe pour ce niveau
    if not State.peek and not State.focus and Near.TrainDetour and Near.TrainDetour(State.steps[State.current]) then
        State.DB.trainSkip = State.DB.trainDue
        State.lastWP = nil; Skin.Refresh(true)
        return
    end
    -- v1.51 : quete de donjon en passant : OK = on ne la propose plus
    local dp = not State.peek and not State.focus and Near.DungeonPickup and Near.DungeonPickup(State.steps[State.current])
    if dp then
        if dp.tn then State.turnSkip = State.turnSkip or {}; State.turnSkip[dp.id] = true -- v1.53 : remise en passant
        else State.DB.dgPickSkip = State.DB.dgPickSkip or {}; State.DB.dgPickSkip[dp.id] = true end
        State.lastWP = nil; Skin.Refresh(true)
        return
    end
    -- journal quitte par erreur, toujours dans l'instance : on le fait revenir
    if not State.peek and not State.focus and State.DB.dgOut and State.DB.dgOut[State.DB.guide] and InDgInstance() then
        State.DB.dgOut[State.DB.guide] = nil
        Advance(); Skin.Refresh(true)
        return
    end
    local i = State.peek or State.focus or State.current
    local s = State.steps[i]
    if not s then return end
    if Restorable(i) then Restore(i); return end
    if s.t == "go" and Core.IS_DUNGEON[State.DB.guide] then
        State.DB.dgIn = State.DB.dgIn or {}; State.DB.dgIn[State.DB.guide] = true
        State.peek = nil; State.focus = nil; Advance(); Skin.Refresh(true)
        return
    end
    State.focus = nil
    if s.id then
        local names = {}
        -- v1.41 : prise groupee dont une partie est deja dans ton journal : OK n'ignore que les quetes pas prises
        -- (avant, il ignorait tout, et les etapes Faire/Rendre des quetes prises disparaissaient aussi)
        local ids = Core.Ids(s)
        if s.t == "accept" and #ids > 1 then
            local missing = {}
            for _, id in ipairs(ids) do
                if Core.logById[id] == nil and not Core.Rendue(id) and not State.DB.ignored[id] then missing[#missing + 1] = id end
            end
            if #missing > 0 and #missing < #ids then ids = missing end
        end
        for _, id in ipairs(ids) do
            State.DB.ignored[id] = true
            names[#names + 1] = tostring(id)
        end
        Core.say(Core.T("ignored", Core.QName(s) or "?", table.concat(names, ", ")))
    else
        State.DB.seen[Core.SeenKey(i)] = true
    end
    State.peek = nil
    Advance()
    Skin.Refresh(true)
end

function Peek(dir)
    if not State.steps then return end
    local n = #State.steps
    local i = State.peek or State.focus or State.current
    State.focus = nil
    repeat i = i + dir until i < 1 or i > n or Core.Applies(State.steps[i])
    if i < 1 then i = (State.peek or State.current) end
    if i > n then i = math.min(State.peek or State.current, n) end
    State.peek = (i ~= State.current) and i or nil
    Skin.Refresh(true)
    if not State.peek then State.lastWP = nil; Skin.Refresh(true) end
end

------------------------------------------------------------------
-- Niveau de fin de zone atteint : on propose de passer a la suivante (une fois par zone),
-- en listant les quetes encore dans le journal : celles qui continuent dans la prochaine zone
-- (le guide les reprendra) et celles a finir ici avant de partir.
------------------------------------------------------------------
function Flow.CheckZoneLevel()
    if not State.DB or not State.steps or not State.G then return end
    local key = State.DB.guide
    if not key or key == "chain" or Core.IS_DUNGEON[key] or State.current > #State.steps then return end
    local lvl = UnitLevel("player") or 1
    if lvl < (Core.MAXLVL[key] or 99) then return end
    State.DB.zoneAsked = State.DB.zoneAsked or {}
    local asked = State.DB.zoneAsked[key]
    if asked and (asked == true or lvl < asked + 3) then return end   -- reposee une fois, 3 niveaux plus tard
    local c, nxt = Flow.MyChain(), nil
    if State.DB.nextGuide and Core.Guides[State.DB.nextGuide] and State.DB.nextGuide ~= key then nxt = State.DB.nextGuide end
    if not nxt and c then for k = 1, #c - 1 do if c[k] == key then nxt = c[k + 1] end end end
    if not (nxt and Core.Guides[nxt]) then return end
    State.DB.zoneAsked[key] = asked and true or lvl
    -- quetes du guide encore dans le journal
    local inNext = {}
    for _, s in ipairs(Core.Guides[nxt].steps or {}) do
        if s.t == "do" or s.t == "turnin" then for _, id in ipairs(Core.Ids(s)) do inNext[id] = true end end
    end
    local carry, finish, seen = {}, {}, {}
    for _, s in ipairs(State.steps) do
        if (s.t == "accept" or s.t == "do" or s.t == "turnin") and Core.Applies(s) then
            for _, id in ipairs(Core.Ids(s)) do
                if not seen[id] and Core.logById[id] ~= nil and not Core.Rendue(id) then
                    seen[id] = true
                    local name = Core.QuestTitle(id) or s.quest or tostring(id)
                    if inNext[id] then carry[#carry + 1] = name
                    elseif not Core.IsGrey(s) then finish[#finish + 1] = name end
                end
            end
        end
    end
    local function list(t) local o = {}; for i = 1, math.min(#t, 6) do o[i] = "- " .. t[i] end; if #t > 6 then o[#o + 1] = "- ..." end; return table.concat(o, "\n") end
    local txt = Core.T("zoneUp", lvl, Core.Title(State.G), Core.Title(Core.Guides[nxt]))
    if #finish > 0 then txt = txt .. "\n\n" .. Core.T("zoneUpFinish") .. "\n" .. list(finish) end
    if #carry > 0 then txt = txt .. "\n\n" .. Core.T("zoneUpCarry", Core.Title(Core.Guides[nxt])) .. "\n" .. list(carry) end
    StaticPopupDialogs["WARPATH_ZONEUP"] = {
        text = "%s", button1 = Core.T("zoneUpGo"), button2 = Core.T("zoneUpStay"), timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function()
            if State.DB.guide ~= key then return end
            if State.DB.nextGuide == nxt then State.DB.nextGuide = nil end
            State.DB.manual = nil
            Core.say(Core.T("zoneUpGoMsg", Core.Title(Core.Guides[nxt])), true)
            Flow.SetGuide(nxt, true)
        end,
        OnCancel = function() if State.DB.guide == key then State.DB.nextGuide = nxt end; Core.say(Core.T("zoneUpStayMsg", Core.Title(Core.Guides[nxt]))) end,
    }
    Skin.Popup("WARPATH_ZONEUP", txt)
end

-- retour a l'etape actuelle (apres avoir regarde d'autres etapes)
function BackToNow()
    State.peek = nil; State.focus = nil; State.lastWP = nil
    if Route.optCache then Route.optCache.key = nil end
    Advance(); Skin.Refresh(true)
end

-- clic sur le titre de la quete : l'ouvre dans le journal des quetes du jeu
function OpenStepQuest()
    local s = State.steps and State.steps[State.peek or State.focus or State.current]
    if not s then return end
    for _, q in ipairs(Core.Ids(s)) do
        if Core.logById[q] ~= nil then
            if QuestMapFrame_OpenToQuestDetails then pcall(QuestMapFrame_OpenToQuestDetails, q); return end
            if C_QuestLog and C_QuestLog.SetSelectedQuest then pcall(C_QuestLog.SetSelectedQuest, q) end
            if ToggleQuestLog then pcall(ToggleQuestLog) elseif OpenQuestLog then pcall(OpenQuestLog) end
            return
        end
    end
end

-- v1.50 : mode donjon, quetes du journal du donjon (venu de UI/Skin.lua : c'est de la logique de guide ;
-- l'affichage reste dans Skin, DungeonLogRender). Entree du donjon = l'etape "go" du guide.
function DgEntrance()
    if not State.steps then return nil end
    for j = 1, #State.steps do if State.steps[j].t == "go" then return j end end
end
-- v1.52 : etape « Donjon » (parcours Bande de guerre) en cours et tu es dans son instance
local function DsActive()
    local s = State.steps and State.current and State.steps[State.current]
    if not (s and s.t == "dungeon" and State.DB.dsIn and State.DB.dsIn[s.dg]) then return nil end
    if State.DB.dsDone and State.DB.dsDone[s.dg] then return nil end
    if not (IsInInstance and IsInInstance()) then return nil end
    return s
end
Flow.DsActive = DsActive
function DungeonLogActive()
    if State.DB and State.steps and not Core.IS_DUNGEON[State.DB.guide] then return DsActive() ~= nil end
    if not (State.DB and State.steps and Core.IS_DUNGEON[State.DB.guide]) then return false end
    if State.DB.dgOut and State.DB.dgOut[State.DB.guide] then return false end
    local ent = DgEntrance()
    if not ent or not State.doneCache[ent] or State.current <= ent then return false end
    local s = State.steps[State.current]
    return s ~= nil and s.t ~= "turnin"
end
local function QProg(q)
    if Core.logById[q] == true then return Core.CHECK end
    local have, need = 0, 0
    if C_QuestLog and C_QuestLog.GetQuestObjectives then
        local ok, objs = pcall(C_QuestLog.GetQuestObjectives, q)
        if ok and type(objs) == "table" then
            for _, o in ipairs(objs) do have = have + (o.numFulfilled or 0); need = need + (o.numRequired or 0) end
        end
    end
    if need > 0 then return "|cffd6b866" .. have .. "/" .. need .. "|r" end
    return "|cffd6b866…|r"
end
function DungeonLogList()
    local out, seen = {}, {}
    local list, ent, stop = State.steps, DgEntrance(), nil
    -- v1.52 : etape « Donjon » : le journal lit le 1er passage du guide du donjon (sans basculer de guide)
    local ds = DsActive()
    if ds then
        local g = Core.Guides[ds.dg]; list = g and g.steps or {}; ent = nil
        for j, t in ipairs(list) do if t.t == "go" then ent = j; break end end
        for j = (ent or #list) + 1, #list do if list[j].t == "note" and list[j].optional then stop = j - 1; break end end
    end
    if not ent then return out end
    for j = ent + 1, stop or #list do
        local s = list[j]
        if Core.Applies(s) and (s.t == "do" or s.t == "accept" or s.t == "turnin") then
            for _, q in ipairs(Core.Ids(s)) do
                if not seen[q] and not Core.Rendue(q) and not (State.DB.ignored and State.DB.ignored[q]) then
                    if Core.logById[q] ~= nil then
                        seen[q] = true
                        out[#out + 1] = { q = q, name = Core.QuestTitle(q) or (Est.EST[q] and Est.EST[q].n) or s.quest or ("#" .. q), prog = QProg(q), done = Core.logById[q] == true }
                    elseif s.t == "accept" then
                        seen[q] = true
                        out[#out + 1] = { q = q, name = Core.QuestTitle(q) or (Est.EST[q] and Est.EST[q].n) or s.quest or ("#" .. q), prog = "", later = true, acc = s }
                    end
                end
            end
        end
    end
    return out
end

-- v1.50 : ce que ce fichier offre aux autres (ns.Mod.Flow)
do
    local M = ns.Mod.Flow
    M.DgEntrance = DgEntrance
    M.DungeonLogActive = DungeonLogActive
    M.DungeonLogList = DungeonLogList
    M.Advance = Advance
    M.AllDone = AllDone
    M.AutoPick = AutoPick
    M.BackToNow = BackToNow
    M.ClassQuestList = ClassQuestList
    M.DungeonDone = DungeonDone
    M.DungeonIdeal = DungeonIdeal
    M.DungeonLeft = DungeonLeft
    M.DungeonName = DungeonName
    M.DungeonOpen = DungeonOpen
    M.DungeonReqText = DungeonReqText
    M.GuideStatus = GuideStatus
    M.Ignore = Ignore
    M.InDgInstance = InDgInstance
    M.ListDungeons = ListDungeons
    M.OnInstanceChange = OnInstanceChange
    M.OpenStepQuest = OpenStepQuest
    M.Peek = Peek
    M.Restorable = Restorable
    M.Restore = Restore
    M.ScheduleAdvance = ScheduleAdvance
    M.StartDungeon = StartDungeon
    M.StopDungeon = StopDungeon
    M.Unweave = Unweave
    M.Weave = Weave
end
