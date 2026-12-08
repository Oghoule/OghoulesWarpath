-- Oghoule's Warpath : donnees fixes (ordre des zones, donjons, transports, points de vol)
local ADDON, ns = ...
local D = {}
ns.Data = D

D.CHAIN = {
    Tauren = { "mulgore", "barrens", "stonetalon", "ashenvale", "sbarrens", "hillsbrad", "needles", "desolace", "alterac", "dustwallow", "stv1", "swamp", "arathi", "badlands", "riverglades", "stv2", "dustwallow2", "shendralas", "feralas", "tanaris", "hinterlands", "searing", "azshara", "tanaris2", "ungoro", "felwood", "steppes", "wpl", "epl", "winterspring", "hyjal", "silithus" },
    Orc = { "durotar", "barrens", "stonetalon", "ashenvale", "sbarrens", "hillsbrad", "needles", "desolace", "alterac", "dustwallow", "stv1", "swamp", "arathi", "badlands", "riverglades", "stv2", "dustwallow2", "shendralas", "feralas", "tanaris", "hinterlands", "searing", "azshara", "tanaris2", "ungoro", "felwood", "steppes", "wpl", "epl", "winterspring", "hyjal", "silithus" },
    Troll = { "durotar", "barrens", "stonetalon", "ashenvale", "sbarrens", "hillsbrad", "needles", "desolace", "alterac", "dustwallow", "stv1", "swamp", "arathi", "badlands", "riverglades", "stv2", "dustwallow2", "shendralas", "feralas", "tanaris", "hinterlands", "searing", "azshara", "tanaris2", "ungoro", "felwood", "steppes", "wpl", "epl", "winterspring", "hyjal", "silithus" },
    Scourge = { "tirisfal", "silverpine", "barrens", "stonetalon", "ashenvale", "sbarrens", "hillsbrad", "needles", "desolace", "alterac", "dustwallow", "stv1", "swamp", "arathi", "badlands", "riverglades", "stv2", "dustwallow2", "shendralas", "feralas", "tanaris", "hinterlands", "searing", "azshara", "tanaris2", "ungoro", "felwood", "steppes", "wpl", "epl", "winterspring", "hyjal", "silithus" },
}
D.CHAIN.Undead = D.CHAIN.Scourge
-- Skyborne cote Horde (nouvelle race de Forever) : Zephras Isle, puis le meme parcours que les autres
D.CHAIN.Skyborne = { "zephras", "barrens", "stonetalon", "ashenvale", "sbarrens", "hillsbrad", "needles", "desolace", "alterac", "dustwallow", "stv1", "swamp", "arathi", "badlands", "riverglades", "stv2", "dustwallow2", "shendralas", "feralas", "tanaris", "hinterlands", "searing", "azshara", "tanaris2", "ungoro", "felwood", "steppes", "wpl", "epl", "winterspring", "hyjal", "silithus" }
-- v1.52 : zones sautees par le parcours Bande de guerre (donjons imbriques), cle de guide -> true.
-- A remplir avec le contenu du parcours (etude_donjons.md, outils) ; verifier qu'aucune quete d'une autre
-- zone n'en depend (prerequis) avant d'en ajouter une.
D.WARBAND_SKIP = {
    -- stonetalon : rendue a la Bande de guerre le 2026-12-02 (sans elle, Ashenvale a 20 au lieu de 23 : meme niveau
    -- que l'Eclaireur a 1 pres, decision de l'auteur ; +0,7 h sur le 1-60 au modele audit/time.lua)
    -- sbarrens : essai 2026-12-04, la Bande de guerre en fait un morceau (Camp Taurajo et Bael Modan, routes_2035.py)
}
-- v1.52 : duree d'un premier passage efficace (min, premier -> dernier monstre), pour l'estimation de l'etape
-- « Donjon » (meme table que le simulateur audit/time.lua : BFD chronometre sur Forever, les autres d'apres les forums)
D.DUNGEON_RUN = { rfc = 30, wc = 70, rol = 45, sfk = 50, bfd = 50, rfk = 55, sm_gy = 25, sm_lib = 35, dalaran = 50,
    rfd = 60, sm_arm = 40, sm_cath = 45, uld = 75, mara_out = 60, mara_in = 50, zf = 65, st = 75, brd = 180, lbrs = 80,
    scholo = 100, strat_live = 80, strat_ud = 80 }
-- Notes ecrites a la main pour l'etape « Faire » des chaines de quetes (guide « chain ») : { fr, en }
D.CHAINNOTES = {
    -- A Moon-Kissed Blade (paladin, Diplomatic Incident) : lieux confirmes par l'auteur le 2026-11-24
    [95036] = { "Trois donjons : Whitestone Oak Lumber dans Deadmines (Westfall), la gemme Kor dans Blackfathom Deeps (cote ouest d'Ashenvale) et Enchanted Silver Ingot dans Shadowfang Keep (Silverpine).",
                "Three dungeons: Whitestone Oak Lumber in the Deadmines (Westfall), the Kor gem in Blackfathom Deeps (west coast of Ashenvale) and the Enchanted Silver Ingot in Shadowfang Keep (Silverpine)." },
}
D.MAXLVL = { hyjal = 60, zephras = 12, mulgore = 11, durotar = 12, tirisfal = 11, silverpine = 16, barrens = 21,
             stonetalon = 25, ashenvale = 27, sbarrens = 28, hillsbrad = 30, needles = 33, desolace = 36,
             alterac = 37, dustwallow = 39, stv1 = 41, arathi = 42, shendralas = 47, riverglades = 44, badlands = 43, swamp = 42, stv2 = 46, dustwallow2 = 47, tanaris = 47, feralas = 48, hinterlands = 50, stv3 = 49, searing = 48, tanaris2 = 50, azshara = 50, ungoro = 53, felwood = 51, steppes = 54, winterspring = 58, wpl = 56, epl = 58, winterspring2 = 60, silithus = 60 }

-- Donjons proposes (niveaux conseilles). name = francais, en = anglais si different (sinon « : » colle, DungeonName)
D.DUNGEONS = {
    { key = "rfc", name = "Ragefire Chasm", min = 13, max = 18 },
    { key = "rol", name = "Ruins of Lordaeron", min = 19, max = 25 },
    { key = "wc", name = "Wailing Caverns", min = 17, max = 24 },
    { key = "sfk", name = "Shadowfang Keep", min = 20, max = 27 },
    { key = "bfd", name = "Blackfathom Deeps", min = 23, max = 30 },
    { key = "rfk", name = "Razorfen Kraul", min = 25, max = 30 },
    { key = "excav", name = "Excavation Site", min = 26, max = 33 },
    { key = "gnomer", name = "Gnomeregan", min = 26, max = 34 },
    { key = "dalaran", name = "City of Dalaran", min = 30, max = 37 },
    { key = "sm_gy", name = "Scarlet Monastery : Graveyard", min = 28, max = 34 },
    { key = "sm_lib", name = "Scarlet Monastery : Library", min = 31, max = 37 },
    { key = "sm_arm", name = "Scarlet Monastery : Armory", min = 34, max = 40 },
    { key = "sm_cath", name = "Scarlet Monastery : Cathedral", min = 36, max = 42 },
    { key = "rfd", name = "Razorfen Downs", min = 35, max = 42 },
    { key = "uld", name = "Uldaman", min = 37, max = 45 },
    { key = "zf", name = "Zul'Farrak", min = 43, max = 50 },
    { key = "mara_out", name = "Maraudon : ailes orange et violette", en = "Maraudon: Orange and Purple Wings", min = 41, max = 48 },
    { key = "mara_in", name = "Maraudon : intérieur", en = "Maraudon: Inner", min = 45, max = 52 },
    { key = "st", name = "Sunken Temple", min = 47, max = 55 },
    { key = "brd", name = "Blackrock Depths", min = 52, max = 60 },
    { key = "dm_e", name = "Dire Maul : est", en = "Dire Maul: East", min = 54, max = 58 },
    { key = "lbrs", name = "Lower Blackrock Spire", min = 55, max = 60 },
    { key = "dm_w", name = "Dire Maul : ouest", en = "Dire Maul: West", min = 56, max = 60 },
    { key = "ubrs", name = "Upper Blackrock Spire (groupe de 10)", en = "Upper Blackrock Spire (10-player group)", min = 58, max = 60 },
    { key = "scholo", name = "Scholomance", min = 57, max = 60 },
    { key = "strat_live", name = "Stratholme : côté écarlate", en = "Stratholme: Scarlet side", min = 57, max = 60 },
    { key = "strat_ud", name = "Stratholme : côté mort-vivant", en = "Stratholme: Undead side", min = 58, max = 60 },
}
D.IS_DUNGEON = {}
for _, d in ipairs(D.DUNGEONS) do D.IS_DUNGEON[d.key] = d end

D.MINLVL = { hyjal = 55, zephras = 1, mulgore = 1, durotar = 1, tirisfal = 1, silverpine = 11, barrens = 12,
             stonetalon = 20, ashenvale = 23, sbarrens = 25, hillsbrad = 26, needles = 29, desolace = 32,
             alterac = 32, dustwallow = 35, stv1 = 37, arathi = 38, shendralas = 45, riverglades = 39, badlands = 39, swamp = 36, stv2 = 40, dustwallow2 = 42, tanaris = 43, feralas = 42, hinterlands = 46, stv3 = 45, searing = 46, tanaris2 = 48, azshara = 47, ungoro = 48, felwood = 48, steppes = 50, winterspring = 55, wpl = 52, epl = 54, winterspring2 = 57, silithus = 57 }
D.MAIN_ORDER = { "zephras", "mulgore", "durotar", "tirisfal", "silverpine", "barrens",
                 "stonetalon", "ashenvale", "sbarrens", "hillsbrad", "needles", "desolace",
                 "alterac", "dustwallow", "stv1", "swamp", "arathi", "badlands", "riverglades", "stv2", "dustwallow2", "shendralas", "feralas", "tanaris", "hinterlands", "searing", "azshara", "tanaris2", "ungoro", "felwood", "steppes", "wpl", "epl", "winterspring", "hyjal", "silithus" }

D.KALIMDOR, D.EK = 1414, 1415
-- Zones ajoutees par Forever : leur numero de carte est retrouve en jeu par leur nom (Core.lua, ResolveNewMaps).
D.NEWMAPS = {
    [-16591] = { "The Riverglades", "Riverglades" },
    [-16651] = { "Shen'dralas", "Shen'Dralas", "Valley of Bones" },
    [-16593] = { "Zephras Isle" },
    [-616] = { "Mount Hyjal", "Mont Hyjal", "Hyjal" },
}
D.CONT_FALLBACK = {}
for _, m in ipairs({ 1411, 1412, 1413, 1454, 1456, 1450, 1440, 1442, 1441, 1443, 1444, 1445, 1446, 1447, 1448,
                     1449, 1451, 1452, 1438, 1439, 1457 }) do D.CONT_FALLBACK[m] = D.KALIMDOR end
for _, m in ipairs({ 1416, 1417, 1418, 1419, 1420, 1421, 1422, 1423, 1424, 1425, 1426, 1427, 1428, 1429, 1430,
                     1431, 1432, 1433, 1434, 1435, 1436, 1437, 1453, 1455, 1458 }) do D.CONT_FALLBACK[m] = D.EK end

-- Positions des maitres de zeppelin et des shipmasters (Grimble, Grizzlowe) : base Questie de Forever.
D.TRANSPORTS = {
    { id = "zep_org_uc", kind = "zep", from = { 1411, 50.8, 13.5 }, to = { 1420, 60.7, 58.9 }, dest = "Undercity", where = "towerOrg" },
    { id = "zep_uc_org", kind = "zep", from = { 1420, 60.7, 58.9 }, to = { 1411, 50.8, 13.5 }, dest = "Orgrimmar", where = "towerUC" },
    { id = "zep_org_gg", kind = "zep", from = { 1411, 50.7, 12.9 }, to = { 1434, 31.4, 29.9 }, dest = "Grom'gol", where = "towerOrg" },
    { id = "zep_gg_org", kind = "zep", from = { 1434, 31.4, 29.9 }, to = { 1411, 50.7, 12.9 }, dest = "Orgrimmar", where = "towerGG" },
    -- 2026-12-02 : Undercity <-> Grom'gol (meme continent : Route.lua › sameContTransport, comme le tram de Highroad).
    -- Quais : Shortest Path Forever (Data/Routes.lua, trajet 301, quais 11 et 12), convertis avec Data/Zones.lua.
    { id = "zep_uc_gg", kind = "zep", from = { 1420, 61.9, 58.9 }, to = { 1434, 31.5, 29.1 }, dest = "Grom'gol", where = "towerUC" },
    { id = "zep_gg_uc", kind = "zep", from = { 1434, 31.5, 29.1 }, to = { 1420, 61.9, 58.9 }, dest = "Undercity", where = "towerGG" },
    -- 2026-12-02 : Zephras Isle <-> Thunder Bluff (Forever, Skyborne ; SPF trajet 11457, quais 22 et 23 ; cadre de
    -- l'ile : SPF Data/Taxi.lua › Landmasses). Sans carte de Zephras trouvee en jeu : retire (Est.ResolveNewMaps).
    { id = "zep_zeph_tb", kind = "zep", from = { -16593, 57.8, 81.0 }, to = { 1412, 34.3, 26.1 }, dest = "Thunder Bluff", where = "towerZephras" },
    { id = "zep_tb_zeph", kind = "zep", from = { 1412, 34.3, 26.1 }, to = { -16593, 57.8, 81.0 }, dest = "Zephras Isle", where = "towerMulgore" },
    { id = "boat_rat_bb", kind = "boat", from = { 1413, 63.5, 38.6 }, to = { 1434, 26.1, 73.3 }, dest = "Booty Bay", where = "dockRatchet" },
    { id = "boat_bb_rat", kind = "boat", from = { 1434, 26.1, 73.3 }, to = { 1413, 63.5, 38.6 }, dest = "Ratchet", where = "dockBB" },
    -- bateau de Forever Tanaris <-> Riverglades (positions des quais approximatives)
    { id = "boat_tan_rg", kind = "boat", from = { 1446, 67.5, 23.0 }, to = { -16591, 78.0, 52.5 }, dest = "Powderfuse Port", where = "dockSteamwheedle" },
    { id = "boat_rg_tan", kind = "boat", from = { -16591, 78.0, 52.5 }, to = { 1446, 67.5, 23.0 }, dest = "Steamwheedle Port", where = "dockPowderfuse" },
}

-- Points de vol Horde (positions des maitres de vol : base Questie de Forever).
-- key = morceau du nom affiche sur la carte de vol du jeu, pour reconnaitre les trajets appris.
-- v1.58 : iles sans passage a pied (Route.lua, SpotZone) : { key, m, x, y, r } = centre et rayon en % de la carte ;
-- reliees au reste seulement par leur bateau (D.TRANSPORTS). Aucune pour la Horde (Highroad : Feathermoon).
D.ISLANDS = {}

-- Passages a pied entre zones (estimations ; l'addon apprend les vrais passages quand tu les traverses).
-- m,x,y : position sur une des deux cartes ; z : les deux zones reliees ; cost : surcout (ascenseur, etc.)
D.GATES = {
    -- ascenseurs de Thunder Bluff ; inner = le haut de l'ascenseur, vise quand tu sors de la ville (releve en jeu le 2026-11-18)
    { m = 1412, x = 36.8, y = 36.5, z = { 1456, 1412 }, cost = 40, inner = { 1456, 31.9, 62.5 } },
    { m = 1413, x = 38.6, y = 58.8, z = { 1412, 1413 } },              -- route Mulgore -> Barrens (Camp Taurajo)
    { m = 1411, x = 34.4, y = 42.4, z = { 1413, 1411 } },              -- pont de la Southfury
    { m = 1411, x = 45.6, y = 11.5, z = { 1411, 1454 } },              -- porte d'Orgrimmar
    { m = 1413, x = 35.2, y = 27.8, z = { 1413, 1442 } },              -- Barrens -> Stonetalon (Windshear)
    { m = 1442, x = 77.5, y = 96.0, z = { 1413, 1442 } },              -- Barrens -> Malaka'Jin
    { m = 1413, x = 48.5, y = 4.8, z = { 1413, 1440 } },               -- Mor'shan -> Ashenvale
    { m = 1441, x = 31.9, y = 21.8, z = { 1413, 1441 }, cost = 60 },   -- Grande Ascension
    { m = 1442, x = 78.6, y = 42.6, z = { 1442, 1440 } },              -- Talondeep Path
    { m = 1443, x = 54.5, y = 5.0, z = { 1442, 1443 } },               -- Stonetalon -> Desolace
    { m = 1420, x = 61.9, y = 65.0, z = { 1420, 1458 }, cost = 40 },   -- entree d'Undercity
    { m = 1421, x = 67.5, y = 6.0, z = { 1420, 1421 } },               -- Tirisfal -> Silverpine
    { m = 1424, x = 14.0, y = 46.5, z = { 1421, 1424 } },              -- Silverpine -> Hillsbrad
}

-- v1.58 (preparation de la version Alliance) : ce qui depend du camp, sorti du moteur.
D.FACTION = "Horde"                 -- UnitFactionGroup du camp guide (Skyborne : Flow.MyChain ; autre camp : veille, Events.lua)
D.FACTION_NAME = { fr = "la Horde", en = "the Horde" }   -- message de veille
D.SKY_BIT = 2 ^ 33                  -- bit de race des Skyborne de ce camp dans Questie (Alliance : 2 ^ 32)
-- villes fermees : on y entre par la porte (Near.CityGatePoint), pas de porte entre zones (Legs.lua)
D.WALLED = { [1454] = true, [1456] = true, [1458] = true }                       -- Orgrimmar, Thunder Bluff, Undercity
-- v1.62 : point a atteindre avant une porte entre zones (Legs.GatePoint), du cote de sa carte : bas d'une montee...
-- Cle = "zone a-zone b" (plus petit numero d'abord). Releve en jeu par l'auteur.
D.GATE_VIA = {
    ["1412-1443"] = { { 1412, 40.1, 17.6 } },   -- Mulgore -> Desolace : bas de la montee du Skywatcher Plateau
}
D.QM_CITIES = { [1454] = "Orgrimmar", [1456] = "Thunder Bluff", [1458] = "Undercity" } -- capitales de l'Intendance
D.ZEP_CAPITALS = { [1454] = true, [1458] = true }   -- quetes speciales : capitales d'ou partent les zeppelins

-- Grottes dans les villes (v1.41) : PNJ a l'interieur ; la fleche vise l'entree tant que tu es dehors.
-- npcs = noms exacts (Intendance) ; at = positions des PNJ (etapes du guide). Entree relevee en jeu (2026-11-18).
-- /warpath passage grotte remplace l'entree par ta position (WarpathDropDB._cityCave).
D.CITYCAVES = {
    { m = 1456, x = 28.7, y = 25.8, name = "Pools of Vision",
      npcs = { "Apothecary Zamah", "Archmage Shymm", "Ursyn Ghull", "Thurston Xane", "Alodan the Hopeful",
               "Miles Welsh", "Malakai Cross", "Father Cobb" },
      at = { { 22.8, 20.9 }, { 22.8, 14.5 }, { 25.7, 14.2 }, { 25.2, 21.0 }, { 25.4, 14.7 }, { 25.3, 15.3 },
             { 24.6, 22.6 }, { 25.6, 20.7 } } },
}

D.FLIGHTS = {
    { key = "Sepulcher", name = "The Sepulcher", m = 1421, x = 45.6, y = 42.6 },
    { key = "Undercity", name = "Undercity", m = 1458, x = 63.2, y = 48.6 },
    { key = "Tarren Mill", name = "Tarren Mill", m = 1424, x = 60.1, y = 18.6 },
    { key = "Hammerfall", name = "Hammerfall", m = 1417, x = 73.0, y = 32.7 },
    { key = "Kargath", name = "Kargath", m = 1418, x = 4.0, y = 44.8 },
    { key = "Thorium Point", name = "Thorium Point", m = 1427, x = 34.8, y = 30.9 },
    { key = "Grom'gol", name = "Grom'gol", m = 1434, x = 32.5, y = 29.4 },
    { key = "Booty Bay", name = "Booty Bay", m = 1434, x = 26.9, y = 77.1 },
    { key = "Revantusk", name = "Revantusk Village", m = 1425, x = 81.7, y = 81.8 },
    { key = "Stonard", name = "Stonard", m = 1435, x = 46.1, y = 54.8 },
    { key = "Light's Hope", name = "Light's Hope Chapel", m = 1423, x = 70.5, y = 47.5 },
    { key = "Flame Crest", name = "Flame Crest", m = 1428, x = 65.7, y = 24.2 },
    { key = "Orgrimmar", name = "Orgrimmar", m = 1454, x = 45.1, y = 63.9 },
    { key = "Thunder Bluff", name = "Thunder Bluff", m = 1456, x = 47.0, y = 49.8 },
    { key = "Crossroads", name = "The Crossroads", m = 1413, x = 51.5, y = 30.3 },
    { key = "Ratchet", name = "Ratchet", m = 1413, x = 63.1, y = 37.2 },
    { key = "Taurajo", name = "Camp Taurajo", m = 1413, x = 44.5, y = 59.1 },
    { key = "Sun Rock", name = "Sun Rock Retreat", m = 1442, x = 45.1, y = 59.8 },
    { key = "Freewind", name = "Freewind Post", m = 1441, x = 45.1, y = 49.1 },
    { key = "Shadowprey", name = "Shadowprey Village", m = 1443, x = 21.6, y = 74.1 },
    { key = "Gadgetzan", name = "Gadgetzan", m = 1446, x = 51.6, y = 25.4 },
    { key = "Mojache", name = "Camp Mojache", m = 1444, x = 75.5, y = 44.4 },
    { key = "Valormok", name = "Valormok", m = 1447, x = 22.0, y = 49.6 },
    { key = "Marshal", name = "Marshal's Refuge", m = 1449, x = 45.2, y = 5.8 },
    { key = "Everlook", name = "Everlook", m = 1452, x = 60.5, y = 36.3 },
    { key = "Brackenwall", name = "Brackenwall Village", m = 1445, x = 35.6, y = 31.9 },
    { key = "Bloodvenom", name = "Bloodvenom Post", m = 1448, x = 34.4, y = 54.0 },
    { key = "Zoram", name = "Zoram'gar Outpost", m = 1440, x = 12.2, y = 33.8 },
    { key = "Splintertree", name = "Splintertree Post", m = 1440, x = 73.2, y = 61.6 },
    { key = "Moonglade", name = "Moonglade", m = 1450, x = 32.1, y = 66.6 },
    { key = "Cenarion Hold", name = "Cenarion Hold", m = 1451, x = 48.7, y = 36.7 },
    { key = "Rog'mar", name = "Rog'mar", m = -16591, x = 58.1, y = 42.6 },
}

-- v1.55 : duree de base des vols, en secondes (depart > arrivee, cles de D.FLIGHTS), pour choisir entre
-- voler et marcher (Route.FlyTime). Source : base de l'addon InFlight Classic (TotalPackage), WoW Classic,
-- relevee le 2026-11-28 ; comparee aux 15 vols mesures par l'auteur sur Forever : 13 a 1 s pres, pire ecart 8 s.
-- Ta propre mesure (WarpathDropDB._flyT) remplace la valeur de cette table. Rog'mar (Forever) : pas de duree.
D.FLY_TIME = {
    ["Bloodvenom"] = { ["Brackenwall"] = 404, ["Cenarion Hold"] = 623, ["Crossroads"] = 241, ["Everlook"] = 190, ["Gadgetzan"] = 518, ["Marshal"] = 625, ["Mojache"] = 493, ["Moonglade"] = 166, ["Orgrimmar"] = 259, ["Ratchet"] = 292, ["Shadowprey"] = 533, ["Splintertree"] = 333, ["Sun Rock"] = 390, ["Taurajo"] = 331, ["Thunder Bluff"] = 423, ["Valormok"] = 241, ["Zoram"] = 471 },
    ["Booty Bay"] = { ["Flame Crest"] = 464, ["Grom'gol"] = 102, ["Hammerfall"] = 668, ["Kargath"] = 406, ["Light's Hope"] = 896, ["Revantusk"] = 757, ["Sepulcher"] = 882, ["Stonard"] = 267, ["Tarren Mill"] = 783, ["Thorium Point"] = 462, ["Undercity"] = 903 },
    ["Brackenwall"] = { ["Bloodvenom"] = 415, ["Cenarion Hold"] = 430, ["Crossroads"] = 162, ["Everlook"] = 445, ["Freewind"] = 309, ["Gadgetzan"] = 222, ["Marshal"] = 329, ["Mojache"] = 414, ["Orgrimmar"] = 217, ["Ratchet"] = 214, ["Shadowprey"] = 383, ["Splintertree"] = 306, ["Sun Rock"] = 311, ["Taurajo"] = 252, ["Thunder Bluff"] = 224, ["Valormok"] = 316 },
    ["Cenarion Hold"] = { ["Brackenwall"] = 425, ["Crossroads"] = 394, ["Freewind"] = 236, ["Gadgetzan"] = 241, ["Marshal"] = 97, ["Mojache"] = 129, ["Moonglade"] = 768, ["Orgrimmar"] = 535, ["Ratchet"] = 445, ["Shadowprey"] = 330, ["Taurajo"] = 373, ["Thunder Bluff"] = 389, ["Valormok"] = 562 },
    ["Crossroads"] = { ["Bloodvenom"] = 253, ["Brackenwall"] = 162, ["Cenarion Hold"] = 382, ["Everlook"] = 297, ["Freewind"] = 184, ["Gadgetzan"] = 303, ["Marshal"] = 384, ["Mojache"] = 252, ["Orgrimmar"] = 142, ["Ratchet"] = 52, ["Shadowprey"] = 292, ["Splintertree"] = 162, ["Sun Rock"] = 150, ["Taurajo"] = 90, ["Thunder Bluff"] = 182, ["Valormok"] = 168, ["Zoram"] = 231 },
    ["Everlook"] = { ["Bloodvenom"] = 195, ["Brackenwall"] = 470, ["Cenarion Hold"] = 688, ["Crossroads"] = 307, ["Gadgetzan"] = 584, ["Marshal"] = 691, ["Mojache"] = 558, ["Moonglade"] = 134, ["Orgrimmar"] = 304, ["Ratchet"] = 357, ["Shadowprey"] = 550, ["Splintertree"] = 228, ["Sun Rock"] = 456, ["Taurajo"] = 397, ["Thunder Bluff"] = 392, ["Valormok"] = 135, ["Zoram"] = 388 },
    ["Flame Crest"] = { ["Booty Bay"] = 472, ["Grom'gol"] = 401, ["Hammerfall"] = 361, ["Kargath"] = 99, ["Light's Hope"] = 589, ["Revantusk"] = 451, ["Sepulcher"] = 576, ["Stonard"] = 213, ["Tarren Mill"] = 477, ["Thorium Point"] = 72, ["Undercity"] = 597 },
    ["Freewind"] = { ["Brackenwall"] = 315, ["Cenarion Hold"] = 252, ["Crossroads"] = 194, ["Gadgetzan"] = 93, ["Marshal"] = 200, ["Mojache"] = 124, ["Orgrimmar"] = 335, ["Ratchet"] = 245, ["Shadowprey"] = 323, ["Splintertree"] = 356, ["Sun Rock"] = 343, ["Taurajo"] = 137, ["Thunder Bluff"] = 225, ["Valormok"] = 362, ["Zoram"] = 424 },
    ["Gadgetzan"] = { ["Bloodvenom"] = 532, ["Brackenwall"] = 222, ["Cenarion Hold"] = 233, ["Crossroads"] = 301, ["Everlook"] = 577, ["Freewind"] = 87, ["Marshal"] = 108, ["Mojache"] = 200, ["Moonglade"] = 653, ["Orgrimmar"] = 350, ["Ratchet"] = 331, ["Shadowprey"] = 400, ["Splintertree"] = 439, ["Sun Rock"] = 429, ["Taurajo"] = 223, ["Thunder Bluff"] = 304, ["Valormok"] = 448, ["Zoram"] = 510 },
    ["Grom'gol"] = { ["Booty Bay"] = 81, ["Flame Crest"] = 402, ["Hammerfall"] = 588, ["Kargath"] = 327, ["Light's Hope"] = 816, ["Revantusk"] = 677, ["Sepulcher"] = 802, ["Stonard"] = 205, ["Tarren Mill"] = 704, ["Thorium Point"] = 382, ["Undercity"] = 823 },
    ["Hammerfall"] = { ["Booty Bay"] = 651, ["Flame Crest"] = 344, ["Grom'gol"] = 571, ["Kargath"] = 259, ["Light's Hope"] = 229, ["Revantusk"] = 91, ["Sepulcher"] = 215, ["Stonard"] = 539, ["Tarren Mill"] = 117, ["Thorium Point"] = 314, ["Undercity"] = 259 },
    ["Kargath"] = { ["Booty Bay"] = 417, ["Flame Crest"] = 87, ["Grom'gol"] = 313, ["Hammerfall"] = 263, ["Light's Hope"] = 491, ["Revantusk"] = 352, ["Sepulcher"] = 477, ["Stonard"] = 280, ["Tarren Mill"] = 379, ["Thorium Point"] = 56, ["Undercity"] = 497 },
    ["Light's Hope"] = { ["Booty Bay"] = 884, ["Flame Crest"] = 578, ["Grom'gol"] = 804, ["Hammerfall"] = 234, ["Kargath"] = 492, ["Revantusk"] = 141, ["Sepulcher"] = 294, ["Stonard"] = 773, ["Tarren Mill"] = 301, ["Thorium Point"] = 547, ["Undercity"] = 262 },
    ["Marshal"] = { ["Bloodvenom"] = 645, ["Brackenwall"] = 333, ["Cenarion Hold"] = 100, ["Crossroads"] = 392, ["Everlook"] = 689, ["Freewind"] = 200, ["Gadgetzan"] = 113, ["Mojache"] = 224, ["Moonglade"] = 766, ["Orgrimmar"] = 462, ["Ratchet"] = 443, ["Shadowprey"] = 424, ["Splintertree"] = 551, ["Sun Rock"] = 542, ["Taurajo"] = 336, ["Thunder Bluff"] = 416, ["Valormok"] = 559 },
    ["Mojache"] = { ["Bloodvenom"] = 517, ["Brackenwall"] = 421, ["Cenarion Hold"] = 130, ["Crossroads"] = 263, ["Freewind"] = 107, ["Gadgetzan"] = 201, ["Marshal"] = 222, ["Orgrimmar"] = 406, ["Ratchet"] = 315, ["Shadowprey"] = 201, ["Splintertree"] = 426, ["Sun Rock"] = 400, ["Taurajo"] = 244, ["Thunder Bluff"] = 259, ["Valormok"] = 432, ["Zoram"] = 494 },
    ["Moonglade"] = { ["Bloodvenom"] = 157, ["Brackenwall"] = 515, ["Cenarion Hold"] = 734, ["Crossroads"] = 353, ["Everlook"] = 142, ["Freewind"] = 537, ["Gadgetzan"] = 629, ["Marshal"] = 736, ["Mojache"] = 604, ["Orgrimmar"] = 370, ["Ratchet"] = 404, ["Shadowprey"] = 645, ["Splintertree"] = 369, ["Sun Rock"] = 502, ["Taurajo"] = 443, ["Thunder Bluff"] = 532, ["Valormok"] = 275, ["Zoram"] = 528 },
    ["Orgrimmar"] = { ["Bloodvenom"] = 252, ["Brackenwall"] = 229, ["Cenarion Hold"] = 492, ["Crossroads"] = 110, ["Everlook"] = 319, ["Freewind"] = 294, ["Gadgetzan"] = 417, ["Marshal"] = 494, ["Mojache"] = 361, ["Moonglade"] = 361, ["Ratchet"] = 161, ["Shadowprey"] = 385, ["Splintertree"] = 89, ["Sun Rock"] = 260, ["Taurajo"] = 200, ["Thunder Bluff"] = 224, ["Valormok"] = 99, ["Zoram"] = 250 },
    ["Ratchet"] = { ["Brackenwall"] = 231, ["Cenarion Hold"] = 450, ["Crossroads"] = 69, ["Everlook"] = 366, ["Freewind"] = 252, ["Gadgetzan"] = 345, ["Marshal"] = 452, ["Mojache"] = 320, ["Orgrimmar"] = 210, ["Shadowprey"] = 360, ["Splintertree"] = 231, ["Sun Rock"] = 218, ["Taurajo"] = 158, ["Thunder Bluff"] = 250, ["Valormok"] = 236, ["Zoram"] = 299 },
    ["Revantusk"] = { ["Booty Bay"] = 743, ["Flame Crest"] = 437, ["Grom'gol"] = 663, ["Hammerfall"] = 93, ["Kargath"] = 351, ["Light's Hope"] = 139, ["Sepulcher"] = 257, ["Stonard"] = 631, ["Tarren Mill"] = 159, ["Thorium Point"] = 407, ["Undercity"] = 284 },
    ["Sepulcher"] = { ["Booty Bay"] = 863, ["Flame Crest"] = 556, ["Grom'gol"] = 782, ["Hammerfall"] = 212, ["Kargath"] = 471, ["Light's Hope"] = 299, ["Revantusk"] = 289, ["Stonard"] = 751, ["Tarren Mill"] = 95, ["Thorium Point"] = 526, ["Undercity"] = 112 },
    ["Shadowprey"] = { ["Bloodvenom"] = 590, ["Brackenwall"] = 416, ["Cenarion Hold"] = 326, ["Crossroads"] = 337, ["Everlook"] = 576, ["Freewind"] = 382, ["Gadgetzan"] = 395, ["Marshal"] = 417, ["Mojache"] = 196, ["Moonglade"] = 709, ["Orgrimmar"] = 385, ["Ratchet"] = 388, ["Splintertree"] = 474, ["Sun Rock"] = 199, ["Taurajo"] = 265, ["Thunder Bluff"] = 178, ["Valormok"] = 447, ["Zoram"] = 566 },
    ["Splintertree"] = { ["Bloodvenom"] = 327, ["Brackenwall"] = 323, ["Cenarion Hold"] = 541, ["Crossroads"] = 160, ["Everlook"] = 224, ["Freewind"] = 345, ["Gadgetzan"] = 436, ["Marshal"] = 544, ["Mojache"] = 412, ["Moonglade"] = 356, ["Orgrimmar"] = 96, ["Ratchet"] = 212, ["Shadowprey"] = 453, ["Sun Rock"] = 310, ["Taurajo"] = 250, ["Thunder Bluff"] = 321, ["Valormok"] = 96, ["Zoram"] = 166 },
    ["Stonard"] = { ["Booty Bay"] = 260, ["Flame Crest"] = 197, ["Grom'gol"] = 189, ["Hammerfall"] = 547, ["Kargath"] = 285, ["Light's Hope"] = 774, ["Revantusk"] = 636, ["Sepulcher"] = 761, ["Tarren Mill"] = 663, ["Thorium Point"] = 267, ["Undercity"] = 782 },
    ["Sun Rock"] = { ["Bloodvenom"] = 403, ["Brackenwall"] = 312, ["Cenarion Hold"] = 469, ["Crossroads"] = 150, ["Everlook"] = 447, ["Freewind"] = 333, ["Gadgetzan"] = 426, ["Mojache"] = 339, ["Orgrimmar"] = 290, ["Ratchet"] = 200, ["Shadowprey"] = 143, ["Splintertree"] = 311, ["Taurajo"] = 240, ["Thunder Bluff"] = 175, ["Valormok"] = 318, ["Zoram"] = 380 },
    ["Tarren Mill"] = { ["Booty Bay"] = 768, ["Flame Crest"] = 462, ["Grom'gol"] = 688, ["Hammerfall"] = 118, ["Kargath"] = 376, ["Light's Hope"] = 329, ["Revantusk"] = 195, ["Sepulcher"] = 99, ["Stonard"] = 656, ["Thorium Point"] = 431, ["Undercity"] = 139 },
    ["Taurajo"] = { ["Brackenwall"] = 242, ["Cenarion Hold"] = 378, ["Crossroads"] = 79, ["Freewind"] = 125, ["Gadgetzan"] = 218, ["Marshal"] = 325, ["Mojache"] = 248, ["Orgrimmar"] = 221, ["Ratchet"] = 130, ["Shadowprey"] = 273, ["Splintertree"] = 242, ["Sun Rock"] = 229, ["Thunder Bluff"] = 114 },
    ["Thorium Point"] = { ["Booty Bay"] = 462, ["Flame Crest"] = 77, ["Grom'gol"] = 382, ["Hammerfall"] = 331, ["Kargath"] = 70, ["Light's Hope"] = 559, ["Revantusk"] = 420, ["Sepulcher"] = 545, ["Stonard"] = 350, ["Tarren Mill"] = 447, ["Undercity"] = 566 },
    ["Thunder Bluff"] = { ["Bloodvenom"] = 411, ["Brackenwall"] = 239, ["Cenarion Hold"] = 381, ["Crossroads"] = 159, ["Everlook"] = 398, ["Freewind"] = 204, ["Gadgetzan"] = 290, ["Marshal"] = 397, ["Mojache"] = 252, ["Moonglade"] = 532, ["Orgrimmar"] = 207, ["Ratchet"] = 210, ["Shadowprey"] = 159, ["Splintertree"] = 296, ["Sun Rock"] = 182, ["Taurajo"] = 87, ["Valormok"] = 269, ["Zoram"] = 389 },
    ["Undercity"] = { ["Booty Bay"] = 880, ["Flame Crest"] = 573, ["Grom'gol"] = 800, ["Hammerfall"] = 301, ["Kargath"] = 488, ["Light's Hope"] = 261, ["Revantusk"] = 284, ["Sepulcher"] = 106, ["Stonard"] = 768, ["Tarren Mill"] = 141, ["Thorium Point"] = 543 },
    ["Valormok"] = { ["Bloodvenom"] = 232, ["Brackenwall"] = 335, ["Cenarion Hold"] = 553, ["Crossroads"] = 172, ["Everlook"] = 131, ["Freewind"] = 357, ["Marshal"] = 556, ["Mojache"] = 423, ["Moonglade"] = 264, ["Orgrimmar"] = 121, ["Ratchet"] = 223, ["Shadowprey"] = 416, ["Splintertree"] = 94, ["Sun Rock"] = 322, ["Taurajo"] = 263, ["Thunder Bluff"] = 257, ["Zoram"] = 253 },
    ["Zoram"] = { ["Bloodvenom"] = 481, ["Brackenwall"] = 391, ["Crossroads"] = 228, ["Everlook"] = 384, ["Freewind"] = 412, ["Gadgetzan"] = 504, ["Marshal"] = 611, ["Orgrimmar"] = 256, ["Ratchet"] = 279, ["Splintertree"] = 167, ["Sun Rock"] = 378, ["Taurajo"] = 318, ["Thunder Bluff"] = 410, ["Valormok"] = 256 },
}
