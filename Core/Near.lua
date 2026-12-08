-- Oghoule's Warpath : moteur (Near.lua) - moins d'allers-retours
-- 1) Groupe de prises/remises consecutives : on va d'abord au PNJ le plus proche.
-- 2) En passant : un PNJ a moins de 25 m dont une etape proche a besoin passe en premier.
-- 3) Explications : quetes a prendre plus tard / jamais prises pres de toi, quetes en attente d'un niveau.
local ADDON, ns = ...
-- v1.50 : etat partage du guide (Core.lua, ns.State)
local State = ns.State
local Near = ns.Mod.Near -- v1.50 : module
local Style = ns.Mod.Style -- v1.50 : module
local Core = ns.Mod.Core -- v1.50 : module
local Quartermaster = ns.Mod.Quartermaster -- v1.50 : module
local Profs = ns.Mod.Profs -- v1.50 : module
local Skin = ns.Mod.Skin -- v1.50 : module
local Flow = ns.Mod.Flow -- v1.50 : module
-- v1.50 : module ns.Mod.Near (publie en fin de fichier pour les autres fichiers)
local AcceptGroup, CaveDiag, ClearErrand, DeathTip, FollowUpAccepts, ForgetCave, HubNotes, LevelWaitLines
local ListBlock, LiveObjectives, PassageCmd, SetErrand, TrainDetour, TurninGroup, DungeonPickup
local Est = ns.Mod.Est -- v1.50 : module
local Route = ns.Mod.Route -- v1.50 : module
local Legs = ns.Mod.Legs -- v1.50 : module
-- v1.50 : noms propres a ce fichier (sortis de DECL, Core.lua)
local Actionable, CityCaveFor, CityGatePoint, DungeonDoorPoint, ErrandPoint, FarmSpot, InlineIcon
local MobZonePoint, PassageKey, StepPointKey

-- titre en couleur + une ligne par element, en retrait avec un losange
-- icone de l'addon en ligne, teintee (r, g, b de 0 a 255)
function InlineIcon(name, size, rgb)
    rgb = rgb or Skin.THEME.iconGold   -- couleur du camp (Skin.lua, THEMES)
    return string.format("|TInterface\\AddOns\\%s\\Media\\%s:%d:%d:0:0:32:32:0:32:0:32:%d:%d:%d|t", ADDON, name, size, size, rgb[1], rgb[2], rgb[3])
end
function ListBlock(title, items, col, icon)
    local out = { "|cff" .. (col or "cdbb8e") .. title .. "|r" }
    for _, it in ipairs(items) do
        out[#out + 1] = "   " .. (icon or ("|TInterface\\AddOns\\" .. ADDON .. "\\Media\\Gem:8|t")) .. " |cffe9dfc8" .. it .. "|r"
    end
    return table.concat(out, "\n")
end
State.baseCurrent = nil   -- etape courante dans l'ordre du guide (avant le choix par proximite)
Near.nearKind = nil      -- "near" (le plus proche du groupe) ou "pass" (en passant), pour l'affichage
local PASS_R, LOOK, CLUSTER, HUB_R = 25, 15, 12, 80
local lastPick

-- etape "prendre" ou "rendre" faisable tout de suite
function Actionable(j)
    local s = State.steps and State.steps[j]
    if not s or State.doneCache[j] or not Core.Applies(s) or not s.m then return false end
    if s.t == "turnin" then
        local any = false
        for _, id in ipairs(Core.Ids(s)) do
            if Core.logById[id] == true then any = true
            elseif not Core.Rendue(id) then return false end
        end
        return any
    elseif s.t == "accept" then
        if (s.req or 0) > (UnitLevel("player") or 1) then return false end
        for _, p in ipairs(s.preg or {}) do if not Core.Rendue(p) then return false end end
        if s.pre then
            local ok = false
            for _, p in ipairs(s.pre) do if Core.Rendue(p) then ok = true end end
            if not ok then return false end
        end
        for _, id in ipairs(Core.Ids(s)) do
            if Core.logById[id] ~= nil or Core.Rendue(id) or State.DB.ignored[id] then return false end
        end
        return true
    end
    return false
end

local function distTo(me, s)
    if not (s and s.m and s.x) then return nil end
    local g = Route.WP(s.m, s.x, s.y)
    if not g or g[3] ~= me[3] then return nil end
    return Route.Dist(me[1], me[2], g[1], g[2])
end

-- renvoie l'etape a faire en premier (ou nil = garder l'ordre du guide)
function Near.NearPick(cur)
    Near.nearKind = nil
    if not (State.steps and cur and State.steps[cur]) or Core.IS_DUNGEON[State.DB.guide] or State.DB.near == false then return nil end
    local me = Route.PlayerWP(); if not me then return nil end
    local s0 = State.steps[cur]
    local best, bd, kind
    if s0.t == "accept" or s0.t == "turnin" then
        local j = cur
        while j <= #State.steps and j <= cur + CLUSTER do
            local s = State.steps[j]
            if Core.Applies(s) and not State.doneCache[j] then
                if s.t ~= "accept" and s.t ~= "turnin" then break end
                -- seulement dans le meme camp que l'etape du guide (pas de saut d'un camp a l'autre)
                local same = j == cur
                if not same and s0.m and s.m then
                    local a, b = Route.WP(s0.m, s0.x, s0.y), Route.WP(s.m, s.x, s.y)
                    same = a and b and a[3] == b[3] and Route.Dist(a[1], a[2], b[1], b[2]) < HUB_R
                end
                if same and (j == cur or Actionable(j)) then
                    local dj = distTo(me, s)
                    if dj and (not bd or dj < bd) then best, bd, kind = j, dj, "near" end
                end
            end
            j = j + 1
        end
        -- on ne change pas d'avis pour quelques metres
        if lastPick and lastPick ~= best and State.steps[lastPick] and not State.doneCache[lastPick] and (lastPick == cur or Actionable(lastPick)) then
            local dl = distTo(me, State.steps[lastPick])
            if dl and bd and dl < bd + 15 then best, bd = lastPick, dl end
        end
    end
    local j, k, barrier = cur + 1, 0, false
    while j <= #State.steps do
        local s = State.steps[j]
        if Core.Applies(s) and not State.doneCache[j] then
            k = k + 1
            if s.t == "go" or s.t == "level" then barrier = true end
            -- au-dela de 15 etapes (ou d'un changement de zone), seules les remises comptent : rendre plus tot ne coute rien
            if (barrier or k > LOOK) and s.t ~= "turnin" then s = nil end
        end
        if s and Core.Applies(s) and not State.doneCache[j] then
            local esc = s.t == "accept" and ((s.text or "") .. (s.en or "")):lower():find("escort", 1, true)
            if (s.t == "accept" or s.t == "turnin") and not esc and Actionable(j) then
                local dj = distTo(me, s)
                if dj and dj < PASS_R and (not bd or dj < bd) then best, bd, kind = j, dj, "pass" end
            end
        end
        j = j + 1
    end
    lastPick = best
    -- v1.60 : remise proposee « en passant », loin devant dans le guide : elle ne deplacera pas l'ancre (FindAnchor),
    -- sinon toutes les prises d'entre deux etaient perdues (Practical Prey a Sen'jin, Raptor Horns a Ratchet)
    if best and kind == "pass" and State.steps[best].t == "turnin" and not State.computingOther then
        State.DB.early = State.DB.early or {}
        for _, id in ipairs(Core.Ids(State.steps[best])) do State.DB.early[id] = true end
    end
    if best and best ~= cur then Near.nearKind = kind; return best end
    return nil
end

-- appele en marchant (toutes les 2 s) : change l'etape affichee si un PNJ plus proche devient pertinent
local lastTick = 0
local lastPointKey = ""
function Near.NearTick()
    local t = GetTime and GetTime() or 0
    if t - lastTick < 2 then return end
    lastTick = t
    -- v1.62 (retour de l'auteur) : etape choisie en cliquant (focus) : le point vise (trajet a pied, grotte...)
    -- suit quand meme ta position ; avant, il ne bougeait plus qu'au prochain evenement (fleche vers l'arriere)
    if not State.steps or State.peek or not State.baseCurrent or State.computingOther then return end
    if Flow.DungeonLogActive() then return end
    local shown = State.focus or State.current
    pcall(Near.CaveTrack)
    -- v1.49 : prise laissee derriere toi (StepDone) : on refait le calcul quand tu arrives pres de son PNJ
    -- ou que tu t'en eloignes (seulement les quelques prises du camp de l'ancre ou en attente de niveau)
    if not State.focus then
        for i, was in pairs(Core.heldNear) do
            local s = State.steps[i]
            if s and Core.NearNpc(s, was) ~= was then pcall(Flow.Advance); return end
        end
    end
    local sp
    local ok, pk = pcall(function()
        sp = Near.StepPoint(State.steps[shown])
        local cur = State.steps[shown]
        local dp = DungeonPickup(cur)
        local td = TrainDetour(cur)
        -- v1.51 : point de passage vers le PNJ de l'entraineur / de la quete en passant (porte, grotte...)
        local det = td or dp
        local vp = det and Near.StepPoint({ t = "accept", id = dp and dp.id or nil, m = det.m, x = det.x, y = det.y })
        return (sp and (sp.kind .. sp.m .. ":" .. sp.x .. ":" .. sp.y) or "") .. (dp and ("P" .. dp.id) or "")
            .. (vp and ("V" .. vp.kind .. vp.m .. ":" .. vp.x .. ":" .. vp.y) or "") .. (td and "T" or "")
    end)
    if ok and pk ~= lastPointKey then
        -- v1.51 : quete de donjon en passant apparue ou partie : tout reconstruire (autre etape affichee)
        local pickChanged = (pk:match("P%d+") or "") ~= (lastPointKey:match("P%d+") or "")
        lastPointKey = pk
        -- v1.46 : seul le point a bouge (meme etape, meme genre) : la fleche se deplace sans tout reconstruire
        local okL, light = false, false
        if pk:sub(-1) ~= "T" and not pickChanged and not pk:find("P%d") and Skin.RetargetLight then okL, light = pcall(Skin.RetargetLight, sp) end
        if not (okL and light) then State.lastWP = nil; Skin.Refresh(true) end
        return
    end
    if State.focus then return end -- etape choisie par toi : on ne la change pas pour un PNJ plus proche
    local j = Near.NearPick(State.baseCurrent) or State.baseCurrent
    if j ~= State.current and State.steps[j] then
        State.current = j; State.DB.step[State.DB.guide] = State.current
        State.lastWP = nil; Skin.Refresh(true)
    end
end

-- quetes d'une etape "faire" pas encore prises faute de niveau : on le dit
function LevelWaitLines(s)
    local out = {}
    if not (s and s.t == "do") then return out end
    local lvl = UnitLevel("player") or 1
    for _, q in ipairs(Core.Ids(s)) do
        if Core.logById[q] == nil and not Core.Rendue(q) and not State.DB.ignored[q] then
            for _, a in ipairs(State.steps) do
                if a.t == "accept" and (a.req or 0) > lvl and Core.Applies(a) then
                    local has = false
                    for _, id in ipairs(Core.Ids(a)) do if id == q then has = true end end
                    if has then out[#out + 1] = Core.T("lvlWaitItem", Core.QuestTitle(q) or a.quest or ("#" .. q), a.req); break end
                end
            end
        end
    end
    return out
end

-- pres d'un camp : quetes que le guide prendra plus tard, ou ne prend pas (pas rentables)
function HubNotes(i)
    local s = State.steps and State.steps[i]
    if not s or (s.t ~= "accept" and s.t ~= "turnin") or Core.IS_DUNGEON[State.DB.guide] then return nil end
    local me = Route.PlayerWP(); if not me then return nil end
    local here = distTo(me, s)
    if not here or here > 40 then return nil end
    local later, skip, seen = {}, {}, {}
    for j = i + 1, #State.steps do
        local a = State.steps[j]
        if a.t == "accept" and Core.Applies(a) and not State.doneCache[j] and j ~= State.current
            and not (Actionable(j) and j <= (State.baseCurrent or i) + LOOK) then
            local d = distTo(me, a)
            if d and d < 30 then
                for _, q in ipairs(Core.Ids(a)) do
                    if not seen[q] and Core.logById[q] == nil and not Core.Rendue(q) then
                        seen[q] = true
                        if #later < 3 then later[#later + 1] = (Core.QuestTitle(q) or a.quest or ("#" .. q)) .. " (" .. Core.T("stepN", j) .. ")" end
                    end
                end
            end
        end
    end
    local pm = me[4]
    local lvl = UnitLevel("player") or 1
    for _, e in ipairs((ns.Skipped and ns.Skipped[pm]) or {}) do
        local q, x, y, rc, req, nm = e[1], e[2], e[3], e[4], e[5], e[6]
        if #skip < 3 and Core.logById[q] == nil and not Core.Rendue(q) and req <= lvl
            and (rc == 0 or not Est.RACEBIT[State.myRace] or Est.HasBit(rc, Est.RACEBIT[State.myRace])) then
            local d = distTo(me, { m = pm, x = x, y = y })
            if d and d < 30 then skip[#skip + 1] = Core.QuestTitle(q) or nm end
        end
    end
    local lines = {}
    if #later > 0 then lines[#lines + 1] = ListBlock(Core.T("hubLater"), later, "8c7f62") end
    if #skip > 0 then lines[#lines + 1] = ListBlock(Core.T("hubSkip"), skip, "8c7f62") end
    return #lines > 0 and table.concat(lines, "\n") or nil
end

-- "faire" : la prochaine etape est ailleurs -> on l'annonce pour avancer en tuant
function Near.ThenLine(i)
    local s = State.steps and State.steps[i]
    if not s or s.t ~= "do" then return nil end
    local j = Core.NextApplicable(i)
    while j <= #State.steps and State.doneCache[j] do j = Core.NextApplicable(j) end
    local nx = State.steps[j]
    if not (nx and nx.m and nx.x and s.m and s.x) then return nil end
    local a, b = Route.WP(s.m, s.x, s.y), Route.WP(nx.m, nx.x, nx.y)
    if not (a and b) or a[3] ~= b[3] or Route.Dist(a[1], a[2], b[1], b[2]) < 100 then return nil end
    local what = (Core.QName(nx) and Core.QName(nx) ~= "") and Core.QName(nx) or Core.StepText(nx):sub(1, 50)
    return ListBlock(Core.T("thenHdr", (Core.T(nx.t) or ""):lower()), { what .. (nx.zone and (" · " .. nx.zone) or "") })
end

-- plusieurs remises faisables au meme endroit : on les annonce ensemble
function TurninGroup(i)
    local s = State.steps and State.steps[i]
    if not s or s.t ~= "turnin" or not (s.m and s.x) then return nil end
    local a = Route.WP(s.m, s.x, s.y); if not a then return nil end
    local names, seen = {}, {}
    for j = math.max(1, (State.baseCurrent or i) - 0), math.min(#State.steps, i + LOOK) do
        local t = State.steps[j]
        if t.t == "turnin" and (j == i or Actionable(j)) and t.m and t.x then
            local b = Route.WP(t.m, t.x, t.y)
            if b and b[3] == a[3] and Route.Dist(a[1], a[2], b[1], b[2]) < 30 then
                for _, q in ipairs(Core.Ids(t)) do
                    if not seen[q] and (Core.logById[q] == true or j == i) then
                        seen[q] = true; names[#names + 1] = Core.QuestTitle(q) or t.quest or ("#" .. q)
                    end
                end
            end
        end
    end
    if #names < 2 then return nil end
    return ListBlock(Core.T("turninHere"), names, "9cc7a8", InlineIcon("IcoTurnin", 12, { 156, 199, 168 }))
end

------------------------------------------------------------------
-- Point vise par la fleche a la place de la zone de l'etape :
--  - grotte : l'entree d'abord (apprise la premiere fois que tu y entres), puis l'objectif ; a la sortie, l'entree
--  - objets au sol : l'objet le plus proche pas encore visite, puis le suivant (objets deja en sac exclus)
------------------------------------------------------------------
local visited = {}
local function now() return GetTime and GetTime() or 0 end
local function itemCount(it)
    local n = (C_Item and C_Item.GetItemCount) and C_Item.GetItemCount(it) or 0
    return n or 0
end
local CAVE_PAT = { "caverne", "grotte", " mine", "coven", " cave", "tunnel" }
function Near.IsCaveStep(s)
    if not (s and s.t == "do" and s.m and s.x) then return false end
    local t = ((s.text or "") .. " " .. (s.en or "")):lower()
    for _, p in ipairs(CAVE_PAT) do if t:find(p, 1, true) then return true end end
    return false
end
local function caves() WarpathDropDB._caves = WarpathDropDB._caves or {}; return WarpathDropDB._caves end
-- toutes les entrees connues (les tiennes + celles des autres joueurs), sauf celles que tu as effacees ("x")
local function entrances()
    local own, out = (WarpathDropDB and WarpathDropDB._caves) or {}, {}
    for k, v in pairs(own) do if type(v) == "table" then out[#out + 1] = { k = k, m = v[1], x = v[2], y = v[3] } end end
    for k, v in pairs(ns.BakedCaves or {}) do
        if own[k] == nil and type(v) == "table" then out[#out + 1] = { k = k, m = v[1], x = v[2], y = v[3] } end
    end
    return out
end
-- entree la plus proche d'un point (objectif de la grotte, ou toi), a moins de r metres
local function nearestEntrance(m, x, y, r)
    local g = Route.WP(m, x, y); if not g then return nil end
    local best, bd
    for _, e in ipairs(entrances()) do
        local w = Route.WP(e.m, e.x, e.y)
        if w and w[3] == g[3] then
            local d = Route.Dist(g[1], g[2], w[1], w[2])
            if d < r and (not bd or d < bd) then best, bd = e, d end
        end
    end
    return best
end
local lastOut, caveOut   -- derniere position dehors ; entree de la grotte ou tu es
function Near.CaveTrack()
    if not (State.DB and State.steps and WarpathDropDB) then return end
    local indoors = IsIndoors and IsIndoors() or false
    local pm, px, py = Route.PlayerPos()
    if not (pm and px) then return end
    if not indoors then
        lastOut = { pm, px, py }
        caveOut = nil
        return
    end
    -- on vient d'entrer pres d'une grotte du guide (n'importe quelle etape, meme en avance) :
    -- l'endroit ou tu etais dehors est son entree
    if lastOut then
        local me = Route.WP(lastOut[1], lastOut[2], lastOut[3])
        local near = false
        if me then
            for _, t in ipairs(State.steps) do
                if Near.IsCaveStep(t) and Core.Applies(t) then
                    local g = Route.WP(t.m, t.x, t.y)
                    if g and g[3] == me[3] and Route.Dist(me[1], me[2], g[1], g[2]) < 150 then near = true; break end
                end
            end
        end
        if near then
            local known = nearestEntrance(lastOut[1], lastOut[2], lastOut[3], 30)
            if known then caveOut = known
            else
                local x, y = math.floor(lastOut[2] * 10) / 10, math.floor(lastOut[3] * 10) / 10
                local k = "e:" .. lastOut[1] .. ":" .. x .. ":" .. y
                caves()[k] = { lastOut[1], x, y }
                caveOut = { k = k, m = lastOut[1], x = x, y = y }
            end
        end
    end
    lastOut = nil
end
local function objPoint(s, me)
    if not (s and s.t == "do" and ns.ObjSpawns) then return nil end
    local best, bd
    for _, q in ipairs(Core.Ids(s)) do
        local e = Est.EST[q]
        if e and Core.logById[q] == false then
            for _, d in ipairs(e.d or {}) do
                local sp = ns.ObjSpawns[d[1]]
                if sp and #sp <= 7 and #d < 7 and itemCount(d[1]) < (d[2] or 1) then
                    local m = sp[1]
                    for k = 2, #sp - 1, 2 do
                        local g = Route.WP(m, sp[k], sp[k + 1])
                        if g and g[3] == me[3] then
                            local key = m .. ":" .. sp[k] .. ":" .. sp[k + 1]
                            local dd = Route.Dist(me[1], me[2], g[1], g[2])
                            if dd < 8 then visited[key] = now() end
                            if not (visited[key] and now() - visited[key] < 300) and (not bd or dd < bd) then
                                best, bd = { m = m, x = sp[k], y = sp[k + 1], name = d[6], kind = "obj" }, dd
                            end
                        end
                    end
                end
            end
        end
    end
    if best and bd < 400 then return best end
end
-- points de passage : les tiens (/warpath passage, gardes pour tous tes personnages), sinon ceux du guide
-- cle : numero de quete pour une etape "faire", "rendre:quete" / "prendre:quete" sinon
function PassageKey(s, q)
    if s.t == "do" then return q end
    return (s.t == "turnin" and "rendre:" or "prendre:") .. q
end
function Near.PassageFor(s, q)
    local k = PassageKey(s, q)
    local own = WarpathDropDB and WarpathDropDB._pass and WarpathDropDB._pass[k]
    if own == "x" then return nil end
    local v = (type(own) == "table" and own) or (ns.Passages and ns.Passages[k])
    -- v1.41 : un passage loin de l'objectif (autre continent, ou a plus de 800 m) a ete enregistre par erreur
    -- (ex. l'ascenseur de Thunder Bluff sur Goblin Invaders, dans Stonetalon) : on l'ignore
    if v and s and s.m and s.x then
        local a, b = Route.WP(v[1], v[2], v[3]), Route.WP(s.m, s.x, s.y)
        if a and b and (a[3] ~= b[3] or Route.Dist(a[1], a[2], b[1], b[2]) > 800) then return nil end
    end
    return v
end

-- Grottes des villes (Data.lua : D.CITYCAVES) : entree, eventuellement remplacee par la tienne (/warpath passage grotte)
local function caveEntrance(c)
    local own = WarpathDropDB and WarpathDropDB._cityCave and WarpathDropDB._cityCave[c.m]
    if type(own) == "table" then return own[1], own[2] end
    return c.x, c.y
end
-- la grotte qui contient ce PNJ (par son nom) ou ce point (a moins de 1,5 % de la carte d'un PNJ connu)
function CityCaveFor(m, x, y, npc)
    for _, c in ipairs(Core.D.CITYCAVES or {}) do
        if c.m == m then
            for _, n in ipairs(c.npcs or {}) do if npc and n == npc then return c end end
            if x and y then
                for _, p in ipairs(c.at or {}) do
                    if math.abs(p[1] - x) <= 1.5 and math.abs(p[2] - y) <= 1.5 then return c end
                end
            end
        end
    end
end
-- dehors et loin de l'entree : la fleche vise l'entree de la grotte ; dedans (ou sur le seuil) : le PNJ
function Near.CityCavePoint(m, x, y, npc, me)
    local c = CityCaveFor(m, x, y, npc)
    if not c or (IsIndoors and IsIndoors()) then return nil end
    local ex, ey = caveEntrance(c)
    local w = Route.WP(c.m, ex, ey)
    if not (w and me and w[3] == me[3]) or Route.Dist(me[1], me[2], w[1], w[2]) <= 8 then return nil end
    return { m = c.m, x = ex, y = ey, name = c.name, kind = "citycave" }
end
-- /warpath passage : ta position devient le point de passage de l'etape affichee ; "efface" le retire
function PassageCmd(arg)
    local s = State.steps and State.steps[State.focus or State.current]
    local q = s and Core.Ids(s)[1]
    if not (s and q and s.m and s.x and (s.t == "do" or s.t == "turnin" or s.t == "accept")) then Core.say(Core.T("passNoStep")); return end
    WarpathDropDB._pass = WarpathDropDB._pass or {}
    local k = PassageKey(s, q)
    local name = Core.QName(s) or ("#" .. q)
    arg = (arg or ""):lower()
    -- v1.41 : passages de ville, pas lies a une quete
    if arg == "ville" or arg == "city" or arg == "grotte" or arg == "cave" then
        local pm, px, py = Route.PlayerPos()
        local city = pm and Route.ZoneOf(pm)
        if not (city and px and (city == 1454 or city == 1456 or city == 1458)) then Core.say(Core.T("passNotCity")); return end
        local x, y = math.floor(px * 10 + 0.5) / 10, math.floor(py * 10 + 0.5) / 10
        if arg == "ville" or arg == "city" then
            WarpathDropDB._cityExit = WarpathDropDB._cityExit or {}
            WarpathDropDB._cityExit[city] = { pm, x, y }
            Core.say(Core.T("passCitySaved", Est.MAPNAME[city] or tostring(city), x, y))
        else
            WarpathDropDB._cityCave = WarpathDropDB._cityCave or {}
            WarpathDropDB._cityCave[city] = { x, y }
            Core.say(Core.T("passCaveSaved", Est.MAPNAME[city] or tostring(city), x, y))
        end
        State.lastWP = nil; Skin.Refresh(true)
        return
    end
    if arg == "efface" or arg == "clear" or arg == "x" then
        WarpathDropDB._pass[k] = "x"; Core.say(Core.T("passCleared", name))
    elseif arg == "liste" or arg == "list" then
        local n = 0
        for key, v in pairs(WarpathDropDB._pass) do
            if type(v) == "table" then n = n + 1; Core.say(string.format("  %s : %s %.1f, %.1f", tostring(key), Est.MAPNAME[v[1]] or tostring(v[1]), v[2], v[3])) end
        end
        if n == 0 then Core.say(Core.T("passNone")) end
        return
    else
        local pm, px, py = Route.PlayerPos()
        if not (pm and px) then Core.say(Core.T("passNoPos")); return end
        local x, y = math.floor(px * 10 + 0.5) / 10, math.floor(py * 10 + 0.5) / 10
        WarpathDropDB._pass[k] = { pm, x, y }
        Core.say(Core.T("passSaved", name, Est.MAPNAME[pm] or tostring(pm), x, y))
        Core.say(Core.T("passHint"))   -- rappel : ce point sert a CETTE quete ; pour une ville, /warpath passage ville ou grotte
    end
    State.lastWP = nil; Skin.Refresh(true)
end

-- Camps separes (Data/MobZones.lua) : la fleche va au camp dont les objectifs ne sont pas finis.
-- On reste sur un camp jusqu'a ce que ses objectifs soient faits, et on ne change pas en combat.
-- Si l'etat d'un objectif est inconnu, on ne fait rien (point habituel de l'etape).
local zoneSticky, zoneLast = {}, {}
local function zoneObjDone(q, ref, objs)
    if ref[1] == "d" then return itemCount(ref[2]) >= (ref[3] or 1) end
    local loc = WarpathDropDB and WarpathDropDB._npcLoc and WarpathDropDB._npcLoc[(GetLocale and GetLocale()) or "enUS"] or {}
    local nm = loc[ref[2]] or (ns.NpcNames or {})[ref[2]]
    if nm then
        for _, o in ipairs(objs) do
            if type(o.text) == "string" and o.text:find(nm, 1, true) then return o.finished and true or false end
        end
    end
    -- repli : les objectifs du jeu suivent l'ordre des donnees (monstres a tuer d'abord)
    local e = Est.EST[q]
    if e and e.k and #objs == #e.k + #(e.d or {}) then
        for i, k in ipairs(e.k) do if k[1] == ref[2] and objs[i] then return objs[i].finished and true or false end end
    end
    return nil
end
local function zoneLabel(q, z)
    local loc = WarpathDropDB and WarpathDropDB._npcLoc and WarpathDropDB._npcLoc[(GetLocale and GetLocale()) or "enUS"] or {}
    local names = {}
    for r = 4, #z do
        local ref = z[r]
        local nm
        if ref[1] == "k" then nm = loc[ref[2]] or (ns.NpcNames or {})[ref[2]]
        else for _, d in ipairs((Est.EST[q] or {}).d or {}) do if d[1] == ref[2] then nm = d[6] end end end
        if nm and #names < 2 then names[#names + 1] = nm end
    end
    return table.concat(names, " · ")
end
function MobZonePoint(s, me)
    if not (s and s.t == "do" and ns.MobZones and C_QuestLog and C_QuestLog.GetQuestObjectives) or Core.IS_DUNGEON[State.DB.guide] then return nil end
    local list, total = {}, 0
    for _, q in ipairs(Core.Ids(s)) do
        local zs = ns.MobZones[q]
        if zs and Core.logById[q] == false then
            local ok, objs = pcall(C_QuestLog.GetQuestObjectives, q)
            if not ok or type(objs) ~= "table" or #objs == 0 then return nil end
            for zi, z in ipairs(zs) do
                total = total + 1
                local todo = false
                for r = 4, #z do
                    local f = zoneObjDone(q, z[r], objs)
                    if f == nil then return nil end
                    if not f then todo = true end
                end
                if todo then list[#list + 1] = { key = q .. ":" .. zi, q = q, z = z, idx = zi, n = #zs } end
            end
        end
    end
    if #list == 0 or total < 2 then return nil end
    local sk = (Core.SeenKey and Core.SeenKey(State.current)) or tostring(State.current)
    local function point(c)
        zoneSticky[sk] = c.key
        local p = { m = c.z[1], x = c.z[2], y = c.z[3], name = zoneLabel(c.q, c.z), kind = "zone", idx = c.idx, n = c.n }
        zoneLast[sk] = p
        return p
    end
    for _, c in ipairs(list) do if c.key == zoneSticky[sk] then return point(c) end end
    -- le camp en cours vient d'etre fini : pas de changement pendant le combat
    if zoneSticky[sk] and UnitAffectingCombat and UnitAffectingCombat("player") and zoneLast[sk] then return zoneLast[sk] end
    -- deja dans un camp : celui-la ; sinon d'abord le camp le plus loin de l'etape suivante (on finit pres d'elle)
    local nx = State.steps[Core.NextApplicable(State.current)]
    local nw = nx and nx.m and nx.x and Route.WP(nx.m, nx.x, nx.y)
    local best, bscore
    for _, c in ipairs(list) do
        local w = Route.WP(c.z[1], c.z[2], c.z[3])
        if w and me and w[3] == me[3] and Route.Dist(me[1], me[2], w[1], w[2]) < 120 then return point(c) end
        local score = (w and nw and w[3] == nw[3]) and Route.Dist(w[1], w[2], nw[1], nw[2]) or 0
        if not bscore or score > bscore then best, bscore = c, score end
    end
    return best and point(best) or nil
end
-- Etape "Monte au niveau X" : coin de farm (Data/FarmSpots.lua) sur ta carte, monstres de ton niveau a +2,
-- le meilleur compromis entre densite, niveau (ideal : le tien +1) et distance. Pas avec "Manque d'XP : Donjon".
function FarmSpot(s, me)
    if not (s and s.t == "level" and ns.FarmSpots) then return nil end
    local st = Style.StyleGet and Style.StyleGet()
    if st and st.xpMode == "dungeon" then return nil end
    local pm = Route.PlayerPos(); local list = pm and ns.FarmSpots[pm]
    if not list then return nil end
    local L = UnitLevel and UnitLevel("player") or 1
    local best, bs
    for _, sp in ipairs(list) do
        if sp[4] >= L and sp[3] <= L + 2 then
            local w = Route.WP(pm, sp[1], sp[2])
            if w and me and w[3] == me[3] then
                local d = Route.Dist(me[1], me[2], w[1], w[2])
                local fit = 1 - 0.25 * math.abs((sp[3] + sp[4]) / 2 - (L + 1))
                local score = sp[5] * math.max(0.1, fit) / (1 + d / 600)
                if not bs or score > bs then
                    local loc = WarpathDropDB and WarpathDropDB._npcLoc and WarpathDropDB._npcLoc[(GetLocale and GetLocale()) or "enUS"] or {}
                    best, bs = { m = pm, x = sp[1], y = sp[2], name = loc[sp[6]] or sp[7], lmin = sp[3], lmax = sp[4], n = sp[5], kind = "farm" }, score
                end
            end
        end
    end
    return best
end
-- Course en ville (v1.39) : maitre d'armes, entraineur... La fleche y va en priorite, puis revient au guide
-- une fois sur place (8 m), a l'ouverture de l'entraineur, ou apres 15 min.
function SetErrand(m, x, y, name)
    if not (State.DB and m and x and y) then return end
    State.DB.errand = { m = m, x = x, y = y, name = name, t = time and time() or 0 }
    State.lastWP = nil
    Skin.Refresh(true)
end
function ClearErrand()
    if not (State.DB and State.DB.errand) then return end
    State.DB.errand = nil
    State.lastWP = nil
    Skin.Refresh(true)
end
function ErrandPoint(me)
    local e = State.DB and State.DB.errand
    if not e then return nil end
    local w = Route.WP(e.m, e.x, e.y)
    if (time and e.t and time() - e.t > 900) or (w and me and w[3] == me[3] and Route.Dist(me[1], me[2], w[1], w[2]) < 8) then
        State.DB.errand = nil
        return nil
    end
    return { m = e.m, x = e.x, y = e.y, name = e.name, kind = "errand" }
end

-- Villes fermees (Orgrimmar, Thunder Bluff, Undercity) : on y entre et on en sort par la porte,
-- pas a vol d'oiseau a travers les murs (v1.39). Les portes sont dans D.GATES (Data.lua).
local WALLED = ns.Data.WALLED or {}  -- Data.lua (v1.58)
local gateFly = { key = nil, t = 0, fly = false }
-- v1.62 : sortie de ville deja passee (haut de l'ascenseur de Thunder Bluff atteint). Le bas de l'ascenseur est
-- encore sur la carte de la ville : sans cette memoire, la fleche renvoyait en haut (boucle), et en haut elle
-- visait l'objectif en ligne droite a travers les montagnes. Oubliee quand tu quittes la carte de la ville.
local cityOut = { city = nil, side = nil }
-- Pas de limite de distance : tout le pied de la mesa est sur la carte de Thunder Bluff (meme nom de zone, et le
-- jeu ne donne pas la hauteur : UnitPosition z = 0, verifie par l'auteur 2026-12-02). Defaut accepte : remonte en
-- ville sans changer de carte, la fleche ne vise plus la sortie pour cette etape.
function CityGatePoint(s, me)
    if not (s and s.m and s.x) then return nil end
    if cityOut.city and Route.ZoneOf(me[4]) ~= cityOut.city then cityOut.city, cityOut.side = nil, nil end
    -- v1.56 : objectif sur un autre continent : la ville se quitte vers le zeppelin / bateau, pas vers l'objectif
    -- (avant : Thunder Bluff -> Westfall = l'ascenseur, sans proposer le vol vers la tour d'Orgrimmar)
    local tr = Route.TransportFor(s)
    if tr then s = { m = tr.from[1], x = tr.from[2], y = tr.from[3] } end
    local zMe, zTo = Route.ZoneOf(me[4]), Route.ZoneOf(s.m)
    if not (zMe and zTo) or zMe == zTo then return nil end
    local city = WALLED[zTo] and zTo or (WALLED[zMe] and zMe) or nil
    if not city then return nil end
    local other = (city == zTo) and zMe or zTo
    -- v1.45 : un vol fait gagner du temps (ex. Thunder Bluff -> Ratchet) : pas de porte, la fleche et le conseil
    -- de vol visent l'objectif. Avant : la porte (l'ascenseur) passait avant, et le vol n'etait jamais propose.
    if State.DB.useFlights ~= false and Route.BestFlight and Route.KnownFlights and not (UnitOnTaxi and UnitOnTaxi("player")) then
        local now = GetTime and GetTime() or 0
        local key = s.m .. ":" .. s.x .. ":" .. s.y .. ":" .. math.floor(me[1] / 30) .. ":" .. math.floor(me[2] / 30)
        if not (gateFly.key == key and now - gateFly.t < 5) then
            local g = Route.WP(s.m, s.x, s.y)
            local ok, fl = pcall(Route.BestFlight, me, g, Route.KnownFlights())
            gateFly.key, gateFly.t, gateFly.fly = key, now, (ok and fl) and true or false
        end
        if gateFly.fly then return nil end
    end
    local best, bd
    for _, g in ipairs(Core.D.GATES or {}) do
        local z1, z2 = g.z[1], g.z[2]
        -- dehors : seulement une porte qui donne sur ta zone ; dedans : n'importe quelle porte de la ville
        if (z1 == city or z2 == city) and (city == zMe or z1 == other or z2 == other) then
            local w = Route.WP(g.m, g.x, g.y)
            if w and w[3] == me[3] then
                local d = Route.Dist(me[1], me[2], w[1], w[2])
                if not bd or d < bd then best, bd = g, d end
            end
        end
    end
    if best and bd > 12 then
        -- dans la ville : on vise la sortie cote ville (haut de l'ascenseur de Thunder Bluff...), la tienne d'abord
        if city == zMe then
            local own = WarpathDropDB and WarpathDropDB._cityExit and WarpathDropDB._cityExit[city]
            local inner = (type(own) == "table" and own) or best.inner
            if inner then
                local w = Route.WP(inner[1], inner[2], inner[3])
                if w and w[3] == me[3] then
                    local di = Route.Dist(me[1], me[2], w[1], w[2])
                    -- v1.62 : sortie atteinte : on s'en souvient jusqu'a ce que tu quittes la carte de la ville
                    if di <= 12 then
                        cityOut.city, cityOut.side = city, (best.z[1] == city) and best.z[2] or best.z[1]
                    end
                    if cityOut.city ~= city then
                        return { m = inner[1], x = inner[2], y = inner[3], name = Est.MAPNAME[city] or "", kind = "gate" }
                    end
                    -- en haut de l'ascenseur : le bas ; en descendant et en bas : plus de porte (la suite = la zone dehors)
                    if di > 12 then return nil end
                end
            end
        end
        return { m = best.m, x = best.x, y = best.y, name = Est.MAPNAME[city] or "", kind = "gate" }
    end
    -- v1.55 : dehors, aucune porte entre ta zone et la ville (ex. Barrens -> Thunder Bluff, Silverpine -> Undercity) :
    -- d'abord le passage vers la zone voisine qui a une porte sur la ville (Mulgore), le plus court au total.
    -- Avant : la fleche visait l'objectif en ligne droite a travers les montagnes.
    if not best and city ~= zMe then
        local gates, hop, ht = Core.D.GATES or {}, nil, nil
        for _, g in ipairs(gates) do
            local mid = (g.z[1] == city and g.z[2]) or (g.z[2] == city and g.z[1]) or nil
            local wg = mid and Route.WP(g.m, g.x, g.y)
            if wg and wg[3] == me[3] then
                for _, h in ipairs(gates) do
                    if (h.z[1] == zMe and h.z[2] == mid) or (h.z[2] == zMe and h.z[1] == mid) then
                        local wh = Route.WP(h.m, h.x, h.y)
                        if wh and wh[3] == me[3] then
                            local t = Route.Dist(me[1], me[2], wh[1], wh[2]) + Route.Dist(wh[1], wh[2], wg[1], wg[2])
                            if not ht or t < ht then hop, ht = h, t end
                        end
                    end
                end
            end
        end
        if hop then
            local w = Route.WP(hop.m, hop.x, hop.y)
            if Route.Dist(me[1], me[2], w[1], w[2]) > 12 then
                return { m = hop.m, x = hop.x, y = hop.y, name = Est.MAPNAME[city] or "", kind = "gate" }
            end
        end
    end
end

-- v1.49 : etape Faire qui regroupe plusieurs quetes, dont un chef (un seul PNJ, dont il faut rapporter un
-- objet unique) : la fleche va d'abord au chef -- tu tues le reste en chemin --, puis au point habituel.
-- Seulement si le chef est pres du point de l'etape (meme camp, < 300 m) et pas elite.
local BOSS_R = 300
local function bossPoint(s, me)
    if not (s and s.t == "do" and s.m and s.x and Est.EST) or Core.IS_DUNGEON[State.DB.guide] then return nil end
    local ids = Core.Ids(s)
    if #ids < 2 then return nil end
    local base = Route.WP(s.m, s.x, s.y)
    if not (base and base[3] == me[3]) then return nil end
    local loc = WarpathDropDB and WarpathDropDB._npcLoc and WarpathDropDB._npcLoc[(GetLocale and GetLocale()) or "enUS"] or {}
    local function npcName(id) return loc[id] or (ns.NpcNames or {})[id] end
    for _, q in ipairs(ids) do
        local e = Est.EST[q]
        local h = e and e.h
        if h and Core.logById[q] == false then
            local w = Route.WP(h[1], h[2], h[3])
            if w and w[3] == me[3] and Route.Dist(w[1], w[2], base[1], base[2]) < BOSS_R then
                local name
                -- objet unique (d[5]) lache par un seul PNJ (ex. la tete d'un chef) ; pas les objets communs
                -- d'un type de monstre (Flatland Cougar Femur...)
                for _, d in ipairs(e.d or {}) do
                    if d[2] == 1 and d[5] == 1 and #d == 7 and d[4] ~= 1 and itemCount(d[1]) < 1 then name = npcName(d[7]) or d[6] end
                end
                if name then return { m = h[1], x = h[2], y = h[3], name = name, kind = "boss" } end
            end
        end
    end
    return nil
end

function Near.StepPoint(s)
    if not (s and State.DB) then return nil end
    local me = Route.PlayerWP(); if not me then return nil end
    local smart = State.DB.smartArrow ~= false
    -- mort (fantome) : la fleche va a ton corps
    if smart and UnitIsGhost and UnitIsGhost("player") and C_DeathInfo and C_DeathInfo.GetCorpseMapPosition then
        local pm = Route.PlayerPos()
        local ok, p = pcall(C_DeathInfo.GetCorpseMapPosition, pm)
        if ok and p then
            local x, y = p.x, p.y
            if (not x) and p.GetXY then x, y = p:GetXY() end
            if x and y then return { m = pm, x = math.floor(x * 1000) / 10, y = math.floor(y * 1000) / 10, name = Core.T("corpse"), kind = "corpse" } end
        end
    end
    -- course en ville demandee par toi (maitre d'armes, entraineur)
    local er = ErrandPoint(me)
    if er then return er end
    -- Intendance : l'arret en cours de la tournee en ville
    local qp = Quartermaster.QMPoint and Quartermaster.QMPoint()
    if qp then
        -- PNJ dans une grotte de la ville (Pools of Vision...) : d'abord l'entree
        local cc = Near.CityCavePoint(qp.m, qp.x, qp.y, qp.name, me)
        if cc then cc.label, cc.idx, cc.n, cc.kind = qp.label, qp.idx, qp.n, "qm"; cc.name = Core.T("caveIn") .. " · " .. cc.name end
        return cc or qp
    end
    if not smart then return nil end
    if s.t == "level" then return FarmSpot(s, me) end
    -- ville fermee : passer par la porte
    local gate = CityGatePoint(s, me)
    if gate then return gate end
    -- etape dont le PNJ est dans une grotte de la ville (ex. Apothecary Zamah, Pools of Vision)
    local cc = s.m and s.x and Near.CityCavePoint(s.m, s.x, s.y, nil, me)
    if cc then return cc end
    -- point de passage (tunnel, rampe, pont...) : l'entree tant que tu es du mauvais cote, puis l'objectif
    if s.m and s.x and (s.t == "do" or s.t == "turnin" or s.t == "accept") then
        for _, q in ipairs(Core.Ids(s)) do
            local v = Near.PassageFor(s, q)
            if v and (s.t ~= "do" or Core.logById[q] == false) then
                local g, w = Route.WP(s.m, s.x, s.y), Route.WP(v[1], v[2], v[3])
                if g and w and g[3] == me[3] and w[3] == me[3] then
                    local dMe, dV = Route.Dist(me[1], me[2], g[1], g[2]), Route.Dist(w[1], w[2], g[1], g[2])
                    if dMe > dV + 15 and Route.Dist(me[1], me[2], w[1], w[2]) > 10 then
                        return { m = v[1], x = v[2], y = v[3], name = Core.T("tunnelIn"), kind = "pass" }
                    end
                end
            end
        end
    end
    local indoors = IsIndoors and IsIndoors() or false
    -- entree de la grotte de l'etape (apprise par toi ou par un autre joueur), a moins de 200 m de l'objectif
    local here = Near.IsCaveStep(s) and nearestEntrance(s.m, s.x, s.y, 200) or nil
    -- sortie d'une grotte alors que l'etape en cours est ailleurs
    if indoors and caveOut and not (here and here.k == caveOut.k) then
        return { m = caveOut.m, x = caveOut.x, y = caveOut.y, name = Core.T("caveExit"), kind = "exit" }
    end
    if here and not indoors then
        local g = Route.WP(here.m, here.x, here.y)
        if g and g[3] == me[3] and Route.Dist(me[1], me[2], g[1], g[2]) > 12 then
            return { m = here.m, x = here.x, y = here.y, name = Core.T("caveIn"), kind = "enter" }
        end
    end
    -- v1.50 : trajet a pied pre-calcule (Legs.lua) : contourne montagnes et falaises par les points qui comptent.
    -- Etape "faire" : seulement en route (loin de la zone), sur place les regles de la zone de chasse decident.
    local lp = Legs.LegPoint(s, me)
    if lp then
        local g = s.t == "do" and Route.WP(s.m, s.x, s.y)
        if not g or Route.Dist(me[1], me[2], g[1], g[2]) > 150 then return lp end
    end
    -- v1.56 : objectif dans une autre zone, loin de tout trajet pre-calcule : la porte entre les zones (col, pont)
    -- v1.62 : sortie de ville passee mais encore sur sa carte (bas de l'ascenseur) : on part de la zone dehors
    local meZ = me
    if cityOut.side and Route.ZoneOf(me[4]) == cityOut.city then meZ = { me[1], me[2], me[3], cityOut.side } end
    local zg = Legs.GatePoint and Legs.GatePoint(s, meZ)
    if zg then return zg end
    return objPoint(s, me) or bossPoint(s, me) or MobZonePoint(s, me) or DungeonDoorPoint(s)
end
-- v1.45 : etape de l'interieur du donjon (sans position) alors que tu es dehors, donjon pas quitte
-- (mort, course en fantome : le corps est dans l'instance, le jeu ne le situe pas) : l'entree du donjon
function DungeonDoorPoint(s)
    if not (State.DB and State.steps and Core.IS_DUNGEON and Core.IS_DUNGEON[State.DB.guide]) or (s and s.m and s.x) then return nil end
    if not (State.DB.dgIn and State.DB.dgIn[State.DB.guide]) or (State.DB.dgOut and State.DB.dgOut[State.DB.guide]) then return nil end
    if IsInInstance and IsInInstance() then return nil end
    for j = 1, #State.steps do
        local g = State.steps[j]
        if g.t == "go" and g.m and g.x then
            local name = Core.Title and Core.Guides and Core.Title(Core.Guides[State.DB.guide]) or ""
            return { m = g.m, x = g.x, y = g.y, name = Core.T("dgBack", name), kind = "dgdoor" }
        end
    end
end
function StepPointKey(s)
    local p = Near.StepPoint(s)
    return p and (p.kind .. p.m .. ":" .. p.x .. ":" .. p.y) or ""
end

-- sous le niveau 10, mourir ne coute rien : pour un long trajet de retour, ca peut etre plus rapide
function DeathTip(i)
    local s = State.steps and State.steps[i]
    if not s or (UnitLevel("player") or 1) >= 10 or s.t ~= "turnin" or not s.m then return nil end
    if State.DB.deathTip == false then return nil end
    local me = Route.PlayerWP(); if not me then return nil end
    local g = Route.WP(s.m, s.x, s.y)
    if not g or g[3] ~= me[3] or Route.Dist(me[1], me[2], g[1], g[2]) < 450 then return nil end
    return Core.T("deathTip")
end

-- etat des grottes pour /warpath diag : dedans ou dehors, etape de grotte, entree connue, cible de la fleche
function CaveDiag()
    local s = State.steps and State.steps[State.current]
    local out = { indoors = IsIndoors and IsIndoors() or false, cave = Near.IsCaveStep(s), exitKnown = caveOut ~= nil }
    if out.cave then
        local e = nearestEntrance(s.m, s.x, s.y, 200)
        if e then
            out.entry = e
            out.own = WarpathDropDB and WarpathDropDB._caves and type(WarpathDropDB._caves[e.k]) == "table" or false
            local me, w = Route.PlayerWP(), Route.WP(e.m, e.x, e.y)
            if me and w and me[3] == w[3] then out.dist = math.floor(Route.Dist(me[1], me[2], w[1], w[2]) + 0.5) end
        end
    end
    local p = s and Near.StepPoint(s)
    out.aim = p and p.kind or "step"
    return out
end

-- entree de grotte mal apprise : on l'oublie, elle sera reapprise a la prochaine entree
function ForgetCave()
    local s = State.steps and State.steps[State.current]
    local cv = WarpathDropDB and WarpathDropDB._caves
    if not cv then return end
    -- "x" : ni ton entree, ni celle des autres joueurs ; reapprise a ta prochaine entree
    if Near.IsCaveStep(s) then
        for _, e in ipairs(entrances()) do
            local g, w = Route.WP(s.m, s.x, s.y), Route.WP(e.m, e.x, e.y)
            if g and w and g[3] == w[3] and Route.Dist(g[1], g[2], w[1], w[2]) < 200 then cv[e.k] = "x" end
        end
    end
    if caveOut then cv[caveOut.k] = "x"; caveOut = nil end
    Core.say(Core.T("caveForgot"))
    State.lastWP = nil; Skin.Refresh(true)
end

-- Nouveaux sorts (niveau pair) et entraineur de classe a moins de 250 m : etape temporaire avant l'etape en cours.
-- Elle s'efface quand tu ouvres la fenetre d'un entraineur (TRAINER_SHOW) ou avec OK (passee pour ce niveau).
local TRAIN_R = 250
local trainLatch
function TrainDetour(s)
    if not (State.DB and State.DB.trainDue and State.myClass and State.DB.trainer ~= false) then return nil end
    if State.DB.trainSkip == State.DB.trainDue or Core.IS_DUNGEON[State.DB.guide] then return nil end
    if IsInInstance then local inI = IsInInstance(); if inI then return nil end end
    -- v1.49 : jamais pendant une chasse (etape Faire, escortes comprises, ou « Monte au niveau ») : plus
    -- d'interruption en plein combat. Le rappel attend la prochaine prise, remise, note ou etape « Aller ».
    if not s or s.t == "do" or s.t == "level" then return nil end
    if not Profs.NearestTrainer then return nil end
    local e, d = Profs.NearestTrainer((ns.ClassTrainers or {})[State.myClass])
    if not (e and d) then return nil end
    -- deja proposee pour ce niveau : un peu plus de marge (pas de va-et-vient a la limite), mais plus de
    -- fleche qui te ramene de loin
    if d > (trainLatch == State.DB.trainDue and TRAIN_R * 1.5 or TRAIN_R) then return nil end
    trainLatch = State.DB.trainDue
    return { id = 0, done = true, train = true, m = e[1], x = e[2], y = e[3], name = e[4] }
end

-- v1.51 : quetes de donjon en passant. Une quete d'un guide de donjon, ou n'importe quelle quete de sa chaine
-- (prerequis, a tous les niveaux de la chaine), dont le PNJ est a moins de 40 m : etape temporaire « prends-la »
-- (ou « rends-la » si elle est finie dans ton journal). Le niveau requis de la quete suffit comme filtre.
-- OK = on ne la propose plus (DB.dgPickSkip). Jamais en donjon, en chasse (Faire / Monte au niveau), ni si la
-- quete est dans le guide en cours (il s'en occupe deja), ni avec un journal presque plein (35 quetes).
-- Grandes villes (Orgrimmar, Thunder Bluff, Undercity), ou se donnent beaucoup de quetes de donjon : toute la
-- ville compte (le PNJ le plus proche d'abord, un a la fois).
local PICK_R, PICK_LOG = 60, 35
local PICK_CITY = { [1454] = true, [1456] = true, [1458] = true }
local pickList        -- { [quete] = titre du donjon } : quetes des guides de donjon + toute leur chaine
local pickLatch
local function buildPickList()
    pickList = {}
    local EST = Est.EST or {}
    local function add(id, dg, depth)
        if depth > 12 or pickList[id] then return end
        local e = EST[id]; if not e then return end
        pickList[id] = dg
        for _, p in ipairs(e.p or {}) do add(p, dg, depth + 1) end
        for _, p in ipairs(e.p1 or {}) do add(p, dg, depth + 1) end
    end
    for key, g in pairs(ns.Guides or {}) do
        if Core.IS_DUNGEON[key] and g.steps then
            local dg = (Core.Lang() == "en" and g.title_en or g.title or key):gsub("^[^:]+:%s*", "")
            for _, s in ipairs(g.steps) do
                if s.id and (s.t == "accept" or s.t == "do" or s.t == "turnin") then
                    for _, id in ipairs(Core.Ids(s)) do add(id, dg, 0) end
                end
            end
        end
    end
end
local function pickReady(id, e, lvl)
    if Core.logById[id] ~= nil or Core.Rendue(id) then return false end
    if (e.r or 0) > lvl or e.it or not e.s or not Est.QAvailable(id) then return false end
    -- v1.60 (Hidden Enemies propose au niveau 32, seance d'Oh 2026-12-02) : plus de quete de donjon devenue grise
    if e.l and Core.IsGrey({ lvl = e.l }) then return false end
    for _, p in ipairs(e.p or {}) do if not Core.Rendue(p) then return false end end
    if e.p1 then
        local ok = false
        for _, p in ipairs(e.p1) do if Core.Rendue(p) then ok = true; break end end
        if not ok then return false end
    end
    return true
end
-- v1.52 : en Bande de guerre, les quetes de donjon que le parcours fait deja prendre (plus loin, dans une autre zone ou
-- dans une etape « Donjon ») ne sont pas proposees « en passant » : elles le seront a leur place. En cache par parcours.
local planned, plannedFor = {}, nil
local function plannedSet()
    local key = Core.Parcours() .. ":" .. tostring(State.myRace)
    if plannedFor == key then return planned end
    planned, plannedFor = {}, key
    if Core.Parcours() ~= "warband" then return planned end
    for _, z in ipairs(Flow.MyChain and Flow.MyChain() or {}) do
        local g = Core.Guides[z]
        for _, st in ipairs(g and g.steps or {}) do
            if Core.Applies(st) then
                if st.id then for _, id in ipairs(Core.Ids(st)) do planned[id] = true end end
                if st.t == "dungeon" and st.dg then for _, id in ipairs(Core.DungeonStepQuests(st.dg)) do planned[id] = true end end
            end
        end
    end
    return planned
end
-- v1.53 : remise en passant (retour de Meauha 2026-11-27, Fungal Spores aux Crossroads) : une quete finie de ton
-- journal dont le PNJ de remise est a moins de 40 m devient une etape temporaire « rends-la », sur n'importe quelle
-- etape (meme une chasse), hors combat. Le guide se recalcule ensuite tout seul. OK = plus proposee jusqu'au /reload.
local TURN_R = 40
local turnLatch
local function TurnNear(s, me)
    if UnitAffectingCombat and UnitAffectingCombat("player") then return nil end
    local cur = {}
    if s and s.t == "turnin" and s.id then for _, id in ipairs(Core.Ids(s)) do cur[id] = true end end
    State.turnSkip = State.turnSkip or {}
    local best, bd
    for id, st in pairs(Core.logById) do
        local e = st == true and not cur[id] and not State.turnSkip[id] and Est.EST[id]
        local p = e and e.e
        local w = p and Route.WP(p[1], p[2], p[3])
        if w and w[3] == me[3] then
            local d = Route.Dist(w[1], w[2], me[1], me[2])
            local r = (turnLatch == id) and TURN_R * 1.5 or TURN_R
            if d <= r and (not bd or d < bd) then
                best, bd = { id = id, done = true, pick = true, turn = true, tn = true, m = p[1], x = p[2], y = p[3],
                             name = Core.QuestTitle(id) or e.n or ("#" .. id) }, d
            end
        end
    end
    turnLatch = best and best.id or nil
    return best
end

function DungeonPickup(s)
    if not (State.DB and State.steps) or Core.IS_DUNGEON[State.DB.guide] then return nil end
    if IsInInstance then local inI = IsInInstance(); if inI then return nil end end
    local me = Route.PlayerWP(); if not me then return nil end
    local tn = TurnNear(s, me)
    if tn then return tn end
    if State.DB.dgPick == false then return nil end
    if not s or s.t == "do" or s.t == "level" then return nil end
    if not pickList then buildPickList() end
    local nLog = 0
    for _ in pairs(Core.logById) do nLog = nLog + 1 end
    -- v1.57 (retour de l'auteur, Hidden Enemies a Orgrimmar en troll) : seulement les etapes qui te concernent ; avant,
    -- une etape reservee a une autre race (RFC des taurens en Bande de guerre) empechait toute proposition
    local here = {}
    for _, t in ipairs(State.steps) do
        if t.id and Core.Applies(t) then for _, id in ipairs(Core.Ids(t)) do here[id] = true end end
    end
    local skip = State.DB.dgPickSkip or {}
    local pl = plannedSet()
    local lvl = UnitLevel("player") or 1
    local zMe = me[4] and Route.ZoneOf and Route.ZoneOf(me[4])
    local city = zMe and PICK_CITY[zMe] and zMe or nil
    local best, bd
    for id, dg in pairs(pickList) do
        local e = Est.EST[id]
        if e and not here[id] and not skip[id] and not pl[id] then
            local p, turn
            if Core.logById[id] == true then p, turn = e.e, true
            elseif nLog < PICK_LOG and pickReady(id, e, lvl) then p = e.s end
            local w = p and Route.WP(p[1], p[2], p[3])
            if w and w[3] == me[3] then
                local d = Route.Dist(w[1], w[2], me[1], me[2])
                local r = (pickLatch == id) and PICK_R * 1.5 or PICK_R
                if city and Route.ZoneOf(p[1]) == city then r = math.huge end
                if d <= r and (not bd or d < bd) then
                    best, bd = { id = id, done = true, pick = true, turn = turn, m = p[1], x = p[2], y = p[3],
                                 name = Core.QuestTitle(id) or e.n or ("#" .. id), dg = dg }, d
                end
            end
        end
    end
    pickLatch = best and best.id or nil
    return best
end

-- En chemin : objets de quete encore a ramasser (semes un peu partout) pres du trajet vers l'etape en cours
function Near.OnTheWay(i)
    local s = State.steps and State.steps[i]
    if not s or s.t == "do" or not (s.m and s.x) or not ns.ObjSpawns then return nil end
    local me = Route.PlayerWP(); if not me then return nil end
    local b = Route.WP(s.m, s.x, s.y)
    if not b or b[3] ~= me[3] then return nil end
    local L2 = (b[1] - me[1]) ^ 2 + (b[2] - me[2]) ^ 2
    if L2 < 60 * 60 then return nil end
    local names, seen = {}, {}
    for q, st in pairs(Core.logById) do
        local e = Est.EST[q]
        if st == false and e then
            for _, d in ipairs(e.d or {}) do
                local sp = ns.ObjSpawns[d[1]]
                if sp and #d < 7 and not seen[d[1]] and itemCount(d[1]) < (d[2] or 1) then
                    for k = 2, #sp - 1, 2 do
                        local g = Route.WP(sp[1], sp[k], sp[k + 1])
                        if g and g[3] == me[3] then
                            local t = math.max(0, math.min(1, ((g[1] - me[1]) * (b[1] - me[1]) + (g[2] - me[2]) * (b[2] - me[2])) / L2))
                            local cx, cy = me[1] + t * (b[1] - me[1]), me[2] + t * (b[2] - me[2])
                            if Route.Dist(g[1], g[2], cx, cy) < 40 then
                                seen[d[1]] = true
                                names[#names + 1] = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(d[1])) or d[6]
                                break
                            end
                        end
                    end
                end
            end
        end
    end
    if #names == 0 then return nil end
    return ListBlock(Core.T("onTheWayHdr"), names, "9cc7a8")
end

-- Etape "faire" : intro de l'etape (avant les « : ») + objectifs du jeu en direct, groupes par action.
-- Renvoie nil si le jeu ne donne pas les objectifs (on garde alors le texte habituel).
local VERB = { monster = "objKill", item = "objLoot", object = "objUse", event = "objDo" }
local function cleanObj(t)
    if type(t) ~= "string" then return "?" end
    t = t:gsub("^%s*%d+%s*/%s*%d+%s*", ""):gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", "")
    t = t:gsub("%s+slain$", ""):gsub("%s+tu[ée]+s?$", "")
    return t
end
function LiveObjectives(s)
    if not (s and s.t == "do" and C_QuestLog and C_QuestLog.GetQuestObjectives) or State.DB.liveObj == false then return nil end
    local txt = Core.StepText(s) or ""
    local lead = txt:match("^(.-)%s*:%s") or txt:match("^(.-)%s*:$")
    local blocks, n = {}, 0
    local rows = {} -- meme contenu, ligne par ligne, pour la fenetre (compteur aligne a droite)
    local ids = {}
    for _, q in ipairs(Core.Ids(s)) do if Core.logById[q] ~= nil then ids[#ids + 1] = q end end
    if #ids == 0 then return nil end
    for _, q in ipairs(ids) do
        local ok, objs = pcall(C_QuestLog.GetQuestObjectives, q)
        if ok and type(objs) == "table" and #objs > 0 then
            local e = Est.EST[q] or {}
            local lines = {}
            if #ids > 1 then
                lines[#lines + 1] = "|cff8c7f62" .. (Core.QuestTitle(q) or e.n or ("#" .. q)) .. "|r"
                rows[#rows + 1] = { k = "quest", text = Core.QuestTitle(q) or e.n or ("#" .. q) }
            end
            local lastVerb
            for _, o in ipairs(objs) do
                local key = VERB[o.type or ""] or "objOther"
                if key == "objKill" and e.u then key = "objUseOn" end
                local verb
                if key == "objUseOn" then
                    local it = e.u[1]
                    local nm = it and ((C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(it)) or "")
                    verb = Core.T(key, nm ~= "" and nm or "?")
                elseif key == "objLoot" then
                    local src = ""
                    for _, d in ipairs(e.d or {}) do
                        if #d >= 7 and type(o.text) == "string" and d[6] and o.text:find(d[6], 1, true) then src = Core.T("objFromMobs") end
                        if #d < 7 and type(o.text) == "string" and d[6] and o.text:find(d[6], 1, true) then src = Core.T("objFromGround") end
                    end
                    verb = Core.T(key) .. src
                else verb = Core.T(key) end
                if verb ~= lastVerb then lines[#lines + 1] = "|cffcdbb8e" .. verb .. "|r"; rows[#rows + 1] = { k = "verb", text = verb }; lastVerb = verb end
                local have, need = o.numFulfilled or 0, o.numRequired or 1
                local name = cleanObj(o.text)
                if o.finished then
                    lines[#lines + 1] = "|TInterface\\AddOns\\" .. ADDON .. "\\Media\\BoxDone:16|t |cff6f6450" .. name .. "  " .. have .. "/" .. need .. "|r"
                else
                    lines[#lines + 1] = "|TInterface\\AddOns\\" .. ADDON .. "\\Media\\Box:16|t |cffe9dfc8" .. name .. "|r  |cffa89a7c" .. have .. "/" .. need .. "|r"
                end
                rows[#rows + 1] = { k = "obj", text = name, count = have .. "/" .. need, done = o.finished and true or false }
                n = n + 1
            end
            blocks[#blocks + 1] = table.concat(lines, "\n")
        end
    end
    if n == 0 then return nil end
    -- le lieu (texte avant « : ») va dans le bloc destination de la fenetre
    return table.concat(blocks, "\n"), lead, rows
end

-- etape "rendre" suivie de quetes a prendre chez le meme PNJ : on le dit tout de suite,
-- pour ne pas fermer la fenetre et repartir (le jeu n'enchaine pas toujours la quete suivante)
function FollowUpAccepts(i)
    local s = State.steps and State.steps[i]
    if not s or s.t ~= "turnin" then return nil end
    local npcs = {}
    for _, q in ipairs(Core.Ids(s)) do for _, n in ipairs((Est.EST[q] or {}).en or {}) do npcs[n] = true end end
    local a = s.m and s.x and Route.WP(s.m, s.x, s.y)
    local names, seen = {}, {}
    local j = Core.NextApplicable(i)
    while j <= #State.steps and #names < 4 do
        local t = State.steps[j]
        if t.t ~= "accept" then break end
        local same = false
        for _, q in ipairs(Core.Ids(t)) do for _, n in ipairs((Est.EST[q] or {}).g or {}) do if npcs[n] then same = true end end end
        if not same and a and t.m and t.x then
            local b = Route.WP(t.m, t.x, t.y)
            same = b and b[3] == a[3] and Route.Dist(a[1], a[2], b[1], b[2]) < 8 or false
        end
        if not same then break end
        for _, q in ipairs(Core.Ids(t)) do
            if not seen[q] and Core.logById[q] == nil and not Core.Rendue(q) then seen[q] = true; names[#names + 1] = Core.QuestTitle(q) or t.quest or ("#" .. q) end
        end
        j = Core.NextApplicable(j)
    end
    if #names == 0 then return nil end
    return ListBlock(Core.T("thenTalk"), names, "d6b866", InlineIcon("IcoAccept", 12, Skin.THEME.iconAccent))
end

-- plusieurs quetes a prendre au meme endroit : on les annonce ensemble
-- v1.65 (audit UI) : seulement les AUTRES quetes (celles de l'etape sont deja en titre), sur une ligne courte
-- pour la case du PNJ ; 2e retour = ces quetes (la liste « A suivre » ne les repete pas)
function AcceptGroup(i)
    local s = State.steps and State.steps[i]
    if not s or s.t ~= "accept" or not (s.m and s.x) then return nil end
    local a = Route.WP(s.m, s.x, s.y); if not a then return nil end
    local names, seen = {}, {}
    for _, q in ipairs(Core.Ids(s)) do seen[q] = true end
    for j = i, math.min(#State.steps, i + LOOK) do
        local t = State.steps[j]
        if t.t == "accept" and (j == i or Actionable(j)) and t.m and t.x and Core.Applies(t) and not State.doneCache[j] then
            local b = Route.WP(t.m, t.x, t.y)
            if b and b[3] == a[3] and Route.Dist(a[1], a[2], b[1], b[2]) < 30 then
                for _, q in ipairs(Core.Ids(t)) do
                    if not seen[q] and Core.logById[q] == nil then seen[q] = true; names[#names + 1] = Core.QuestTitle(q) or t.quest or ("#" .. q) end
                end
            end
        end
    end
    if #names < 1 then return nil end
    for _, q in ipairs(Core.Ids(s)) do seen[q] = nil end
    return Core.T("alsoHere", table.concat(names, ", ")), seen
end

-- v1.50 : ce que ce fichier offre aux autres (ns.Mod.Near)
do
    local M = ns.Mod.Near
    M.AcceptGroup = AcceptGroup
    M.CaveDiag = CaveDiag
    M.ClearErrand = ClearErrand
    M.DeathTip = DeathTip
    M.FollowUpAccepts = FollowUpAccepts
    M.ForgetCave = ForgetCave
    M.HubNotes = HubNotes
    M.LevelWaitLines = LevelWaitLines
    M.ListBlock = ListBlock
    M.LiveObjectives = LiveObjectives
    M.PassageCmd = PassageCmd
    M.SetErrand = SetErrand
    M.TrainDetour = TrainDetour
    M.TurninGroup = TurninGroup
    M.DungeonPickup = DungeonPickup
end
