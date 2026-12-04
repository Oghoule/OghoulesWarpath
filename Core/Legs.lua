-- Oghoule's Warpath : moteur (Legs.lua) - trajets a pied pre-calcules, voir Core.lua
-- Les chemins sont calcules HORS DU JEU (tools/gps/bake.lua) avec le routeur et les cartes de marche de
-- Shortest Path Forever par Cillian Berragan (GPL-3.0-or-later, github.com/cjber/shortest-path-forever),
-- puis reduits aux quelques points qui comptent (entree de grotte, col, pont, rampe). Rien n'est calcule en jeu.
-- Data/Legs.lua : ns.Legs["carte:x:y" de l'etape] = { { depart, point, point, ... }, ... } (chaque point = {carte, x, y}).
-- La fleche vise le prochain point du trajet le plus proche de toi ; loin de tout trajet (mort, detour), elle
-- revient a l'objectif et aux autres regles (passages, grottes, portes de ville), qui restent prioritaires.
local ADDON, ns = ...
local State = ns.State
local Core = ns.Mod.Core -- v1.50 : module
local Route = ns.Mod.Route -- v1.50 : module
local Est = ns.Mod.Est -- v1.56 : noms des zones (portes entre zones)
-- v1.50 : module ns.Mod.Legs (publie en fin de fichier pour les autres fichiers)
local LegPoint, LegPath

-- v1.52 : dernier trajet donne a la fleche (pour dessiner le chemin sur les cartes, Arrow.lua)
local lastLeg
local ON_LEG = 120   -- yards : au-dela, tu n'es sur aucun trajet prevu
local NEAR_GOAL = 40 -- yards : assez pres de l'objectif, on le vise directement
local PASSED = 20    -- yards : un point de passage atteint compte comme passe
local CUT_OFF = 35   -- yards : a cette distance du trajet, on regarde si tu coupes (raccourci)
local CLOSE_GOAL = 80 -- yards (v1.62) : hors du trajet et l'objectif plus pres que le trajet : tout droit

-- trajets d'une etape, en positions du monde (calcules une fois, gardes)
local worldCache = {}
local function legsFor(s)
    if not (ns.Legs and s and s.m and s.x) then return nil end
    local key = s.m .. ":" .. s.x .. ":" .. s.y
    local w = worldCache[key]
    if w == nil then
        w = false
        local raw = ns.Legs[key]
        local g = raw and Route.WP(s.m, s.x, s.y)
        if g then
            w = {}
            for _, leg in ipairs(raw) do
                local pts, ok = {}, true
                for i, p in ipairs(leg) do
                    local v = Route.WP(p[1], p[2], p[3])
                    if not v or v[3] ~= g[3] then ok = false; break end
                    pts[i] = { v[1], v[2], p[1], p[2], p[3] }
                end
                if ok then
                    pts[#pts + 1] = { g[1], g[2], s.m, s.x, s.y }
                    w[#w + 1] = { pts = pts, c = g[3] }
                end
            end
        end
        worldCache[key] = w
    end
    return w or nil
end

-- distance de (x, y) au segment a-b, et la position sur le segment (0 a 1)
local function segDist(x, y, a, b)
    local vx, vy = b[1] - a[1], b[2] - a[2]
    local L = vx * vx + vy * vy
    local t = L > 0 and math.max(0, math.min(1, ((x - a[1]) * vx + (y - a[2]) * vy) / L)) or 0
    return Route.Dist(x, y, a[1] + t * vx, a[2] + t * vy), t
end

-- le point a viser pour l'etape s, ou nil (pas de trajet, ou tu en es trop loin)
function LegPoint(s, me)
    if not (State.DB and State.DB.legs ~= false and me) then return nil end
    local legs = legsFor(s)
    if not legs then return nil end
    local best
    for _, leg in ipairs(legs) do
        local pts = leg.pts
        if leg.c == me[3] then
            local goal = pts[#pts]
            if Route.Dist(me[1], me[2], goal[1], goal[2]) <= NEAR_GOAL then return nil end
            for i = 1, #pts - 1 do
                local d, t = segDist(me[1], me[2], pts[i], pts[i + 1])
                if d <= ON_LEG and (not best or d < best.d) then best = { d = d, pts = pts, i = i, t = t, c = leg.c } end
            end
        end
    end
    if not best then return nil end
    local pts, k = best.pts, best.i + 1
    -- v1.55 (demande de l'auteur) : tu as quitte le trajet et tu es plus pres de l'objectif que le trajet ne
    -- l'aurait ete, meme sans compter l'ecart : tu as trouve un raccourci, la fleche te laisse couper
    if best.d > CUT_OFF then
        local a, b, t = pts[best.i], pts[k], best.t
        local rest = Route.Dist(a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, b[1], b[2])
        for j = k, #pts - 1 do rest = rest + Route.Dist(pts[j][1], pts[j][2], pts[j + 1][1], pts[j + 1][2]) end
        local goal = pts[#pts]
        local dGoal = Route.Dist(me[1], me[2], goal[1], goal[2])
        if dGoal < rest - best.d then return nil end
        -- v1.62 (rapport d'Oh, Shadowprey) : objectif tout pres, plus pres que le prochain point du trajet et que le
        -- reste du trajet (trajet calcule pour qui arrive d'ailleurs, ex. par le haut de la cote) : tout droit.
        -- Limite a CLOSE_GOAL pour ne pas viser une falaise de loin.
        if dGoal <= CLOSE_GOAL and dGoal < rest and dGoal < Route.Dist(me[1], me[2], b[1], b[2]) then return nil end
    end
    -- point deja atteint : le suivant
    while k < #pts and Route.Dist(me[1], me[2], pts[k][1], pts[k][2]) <= PASSED do k = k + 1 end
    if k >= #pts then return nil end -- plus rien entre toi et l'objectif : la fleche normale suffit
    local p = pts[k]
    lastLeg = { pts = pts, k = k, c = best.c, m = p[3], x = p[4], y = p[5] }
    return { m = p[3], x = p[4], y = p[5], name = Core.T("legVia"), kind = "leg" }
end

-- v1.52 : le reste du trajet (points {monde x, monde y, carte, x, y}, le dernier = objectif) et l'indice du
-- prochain point et le continent, seulement si la fleche vise en ce moment ce trajet (t = Skin.distTarget) ; sinon nil.
function LegPath(t)
    local L = lastLeg
    if not (L and t and t[1] == L.m and t[2] == L.x and t[3] == L.y) then return nil end
    return L.pts, L.k, L.c
end

-- v1.56 (demande de l'auteur) : portes entre zones. Les trajets ci-dessus partent de l'etape precedente du guide :
-- parti d'ailleurs (quete speciale, detour), tu en es loin et la fleche allait tout droit, dans la montagne.
-- Objectif dans une autre zone que toi : la fleche vise la porte (col, pont, entree de vallee) du chemin le plus
-- court, de zone en zone. Portes : Data/ZoneGates.lua (generees par tools/gps/portes.lua avec les cartes de
-- marche de SPF) + celles de Data.lua (D.GATES). Les villes fermees restent a Near.CityGatePoint.
-- Un vol plus rapide : pas de porte, la fleche et le conseil de vol visent l'objectif (comme CityGatePoint).
local GATE_PASSED = 25 -- yards : porte atteinte, on vise la suivante (ou l'objectif)
local WALLED = ns.Data.WALLED or {}  -- villes fermees (Data.lua, v1.58)
local GATE_VIA = ns.Data.GATE_VIA or {}  -- v1.62 : point avant une porte (bas d'une montee), Data.lua
local gateList                      -- { {monde x, monde y, continent, z1 =, z2 =, c = cout, m =, x =, y =}, ... }
local plan = {}                      -- dernier calcul : cout de chaque porte jusqu'a l'objectif, et la porte suivante
local gateFly = { key = nil, t = 0, fly = false }

local function gateNodes()
    if gateList then return gateList end
    local list = {}
    local function add(z1, z2, cost, m, x, y)
        if not (z1 and z2 and m and x and y) or z1 == z2 or WALLED[z1] or WALLED[z2] then return end
        local w = Route.WP(m, x, y)
        if w then list[#list + 1] = { w[1], w[2], w[3], z1 = z1, z2 = z2, c = cost or 0, m = m, x = x, y = y } end
    end
    for _, g in ipairs(ns.ZoneGates or {}) do add(g[1], g[2], 0, g[3], g[4], g[5]) end
    for _, g in ipairs(Core.D and Core.D.GATES or {}) do add(g.z and g.z[1], g.z and g.z[2], g.cost, g.m, g.x, g.y) end
    -- liste vide (cartes pas encore pretes) : on reessaiera
    if #list > 0 then gateList = list end
    return list
end

-- cout de chaque porte jusqu'a l'objectif g (zone gz), de porte en porte (Dijkstra a l'envers), et la porte
-- suivante (0 = l'objectif). Recalcule seulement quand l'objectif change.
local function planFor(gz, g)
    local nodes = gateNodes()
    local key = gz .. ":" .. g[1] .. ":" .. g[2] .. ":" .. #nodes
    if plan.key == key then return plan end
    local D, nxt, done = {}, {}, {}
    for k, n in ipairs(nodes) do
        if n[3] == g[3] and (n.z1 == gz or n.z2 == gz) then D[k] = Route.Dist(n[1], n[2], g[1], g[2]) + n.c; nxt[k] = 0 end
    end
    while true do
        local u, du
        for k, v in pairs(D) do if not done[k] and (not du or v < du) then u, du = k, v end end
        if not u then break end
        done[u] = true
        local a = nodes[u]
        for k, h in ipairs(nodes) do
            if not done[k] and h[3] == g[3] and (h.z1 == a.z1 or h.z1 == a.z2 or h.z2 == a.z1 or h.z2 == a.z2) then
                local c = du + Route.Dist(h[1], h[2], a[1], a[2]) + h.c
                if not D[k] or c < D[k] then D[k] = c; nxt[k] = u end
            end
        end
    end
    plan = { key = key, D = D, nxt = nxt, nodes = nodes }
    return plan
end

-- un vol fait-il gagner du temps vers l'objectif ? (resultat garde 5 s, tant que tu restes a 30 m pres)
local function flightBetter(s, me, g)
    if not (State.DB.useFlights ~= false and Route.BestFlight and Route.KnownFlights) or (UnitOnTaxi and UnitOnTaxi("player")) then return false end
    local now = GetTime and GetTime() or 0
    local key = s.m .. ":" .. s.x .. ":" .. s.y .. ":" .. math.floor(me[1] / 30) .. ":" .. math.floor(me[2] / 30)
    if not (gateFly.key == key and now - gateFly.t < 5) then
        local ok, fl = pcall(Route.BestFlight, me, g, Route.KnownFlights())
        gateFly.key, gateFly.t, gateFly.fly = key, now, (ok and fl) and true or false
    end
    return gateFly.fly
end

-- la porte a viser pour l'etape s, ou nil (meme zone, autre continent, vol plus rapide, pas de porte connue)
local function GatePoint(s, me)
    if not (State.DB and State.DB.legs ~= false and me and s and s.m and s.x and Route.ZoneOf) then return nil end
    local g = Route.WP(s.m, s.x, s.y)
    if not (g and g[3] == me[3]) then return nil end
    local zMe, zTo = Route.ZoneOf(me[4]), Route.ZoneOf(s.m)
    if not (zMe and zTo) or zMe == zTo or WALLED[zMe] or WALLED[zTo] then return nil end
    if flightBetter(s, me, g) then return nil end
    local P = planFor(zTo, g)
    local best, bc
    for k, n in ipairs(P.nodes) do
        if P.D[k] and (n.z1 == zMe or n.z2 == zMe) then
            local c = Route.Dist(me[1], me[2], n[1], n[2]) + P.D[k]
            if not bc or c < bc then best, bc = k, c end
        end
    end
    if not best then return nil end
    -- porte atteinte (tu es dessus, la zone n'a pas encore change) : la suivante
    local guard = 0
    while best ~= 0 and guard < 10 and Route.Dist(me[1], me[2], P.nodes[best][1], P.nodes[best][2]) <= GATE_PASSED do
        best, guard = P.nxt[best], guard + 1
    end
    if not best or best == 0 then return nil end -- plus de porte avant l'objectif : la fleche normale suffit
    -- chemin dessine sur les cartes : les portes, puis l'objectif
    local pts, k = {}, best
    while k and k ~= 0 and #pts < 12 do
        local n = P.nodes[k]
        pts[#pts + 1] = { n[1], n[2], n.m, n.x, n.y }
        k = P.nxt[k]
    end
    pts[#pts + 1] = { g[1], g[2], s.m, s.x, s.y }
    local n = P.nodes[best]
    -- v1.62 : point a atteindre d'abord de ton cote (bas de la montee du Skywatcher Plateau) : vise tant que tu es
    -- plus loin de la porte que lui (15 m de marge) et pas dessus
    local vias = GATE_VIA[math.min(n.z1, n.z2) .. "-" .. math.max(n.z1, n.z2)]
    for _, v in ipairs(vias or {}) do
        local w = Route.ZoneOf(v[1]) == zMe and Route.WP(v[1], v[2], v[3])
        if w and w[3] == me[3] then
            local dGate = Route.Dist(me[1], me[2], n[1], n[2])
            if dGate > Route.Dist(w[1], w[2], n[1], n[2]) + 15 and Route.Dist(me[1], me[2], w[1], w[2]) > GATE_PASSED then
                table.insert(pts, 1, { w[1], w[2], v[1], v[2], v[3] })
                lastLeg = { pts = pts, k = 1, c = me[3], m = v[1], x = v[2], y = v[3] }
                return { m = v[1], x = v[2], y = v[3], name = Core.T("legVia"), kind = "zgate" }
            end
        end
    end
    lastLeg = { pts = pts, k = 1, c = me[3], m = n.m, x = n.x, y = n.y }
    local into = (n.z1 == zMe and n.z2) or (n.z2 == zMe and n.z1) or zTo
    -- nom de la zone dans la langue du jeu (Est.MAPNAME ne connait que quelques zones)
    local name
    if C_Map and C_Map.GetMapInfo then
        local okI, info = pcall(C_Map.GetMapInfo, into)
        if okI and info and info.name and info.name ~= "" then name = info.name end
    end
    name = name or (Est.MAPNAME and Est.MAPNAME[into])
    return { m = n.m, x = n.x, y = n.y, name = name and Core.T("zgateTo", name) or Core.T("legVia"), kind = "zgate" }
end

-- v1.50 : ce que ce fichier offre aux autres (ns.Mod.Legs)
do
    local M = ns.Mod.Legs
    M.LegPoint = LegPoint
    M.LegPath = LegPath
    M.GatePoint = GatePoint
end
