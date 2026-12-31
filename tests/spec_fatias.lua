-- O carregamento em pedaços (client_turbo/fatias.lua), com um relógio e um motor de mentira. No jogo, foi provado com um vigia que
-- clica na janela uma vez por segundo (README).
local H = assert(loadstring(HOST.read("../mods/dst-client-turbo/tests/apoio.lua"), "apoio.lua"))()
local antes, feitos, agora = {}, {}, 100
local function trocar(nome, v) antes[#antes + 1] = { nome, rawget(_G, nome) } rawset(_G, nome, v) end
local function fez(s) feitos[#feitos + 1] = s end
local relogio = os.clock
local carregados, soltos, registrados
local codigo = assert(loadstring(HOST.read("../mods/dst-client-turbo/scripts/client_turbo/fatias.lua"), "fatias.lua"))

local function novo(acao)
    os.clock = function() return agora end
    feitos, carregados, soltos, registrados = {}, {}, {}, {}
    local sim = { __index = {
        LoadPrefabs = function(_, l) agora = agora + .03 * #l for _, n in ipairs(l) do carregados[#carregados + 1] = n end end,
        UnloadPrefabs = function(_, l) for _, n in ipairs(l) do soltos[#soltos + 1] = n end end,
        RegisterPrefab = function(_, n, _, deps) registrados[n] = deps[1] end,
        UnregisterPrefabs = function(_, l) for _, n in ipairs(l) do registrados[n] = nil end end,
    } }
    trocar("TheSim", setmetatable({}, sim))
    trocar("TheNet", { IsDedicated = function() return false end })
    trocar("RUN_GLOBAL_INIT", false)
    trocar("POPULATING", false)
    trocar("Settings", { reset_action = acao })
    trocar("global_loading_widget", { KeepAlive = function() fez("tela") end, SetEnabled = function() end })
    trocar("ModManager", setmetatable({}, { __index = { SetPostEnv = function() fez("mods") end } }))
    trocar("KnownModIndex", setmetatable({}, { __index = { EndStartupSequence = function() fez("marca") end } }))
    trocar("ShardIndex", { GetSaveDataFile = function(_, arquivo, cb) assert(pcall(cb, arquivo)) end, GetSaveData = function() end,
        OnGenerateNewWorld = function(_, _, _, _, cb) cb("mundo novo") end })
    trocar("UpdateGamePurchasedState", function(cb) cb(true) end)
    trocar("WallUpdate", function() fez("quadro") end)
    local F = codigo()
    F.preparar()
    return F
end
local function quadros(n) for i = 1, n or 900 do agora = agora + .005 WallUpdate(.03) end end
local function pausas() local n = 0 for _, f in ipairs(feitos) do if f == "quadro" then n = n + 1 end end return n end
local function onde(o) for i, f in ipairs(feitos) do if f == o then return i end end end

T.test("cada pedaço tem limite de tempo, na mesma ordem, e o resto do jogo espera a vez", function()
    novo(RESET_ACTION.LOAD_FILE)
    local lista = {}
    for i = 1, 100 do lista[i] = "coisa" .. i end
    UpdateGamePurchasedState(function() TheSim:LoadPrefabs(lista) fez("carregou") end)
    ModManager:SetPostEnv() KnownModIndex:EndStartupSequence()
    T.eq(#feitos, 0, "não esperou")
    quadros(1)
    T.ok(#carregados > 0 and #carregados <= 10, "um pedaço grande demais: " .. #carregados)
    T.ok(global_loading_widget.OnUpdate ~= nil, "a tela de carregamento apagaria no meio")
    quadros()
    T.eq(table.concat(carregados, " "), table.concat(lista, " "))
    T.ok(onde("carregou") < onde("mods") and onde("mods") < onde("marca"), "os mods viram o jogo antes de o mundo carregar")
    T.eq(rawget(global_loading_widget, "OnUpdate"), nil, "não devolveu a tela do jogo")
end)

T.test("o mundo: puxa tudo antes, com os círculos por último, e só solta os nomes nossos", function()
    novo(RESET_ACTION.LOAD_FILE)
    local P = { mundo = { deps = { "global", "caverna" } }, caverna = { deps = { "mundo", "morcego" } }, global = { deps = {} }, morcego = { deps = {} } }
    for i = 1, 80 do P["c" .. i] = { deps = {} } table.insert(P.mundo.deps, "c" .. i) end
    trocar("Prefabs", P)
    UpdateGamePurchasedState(function() ShardIndex:GetSaveDataFile("arquivo", function(lido) fez(lido) TheSim:LoadPrefabs({ "mundo" }) fez("carregou") end) end)
    quadros()
    T.ok(onde("arquivo") ~= nil and onde("carregou") ~= nil)
    T.ok(onde("carregou") - onde("arquivo") > 5, "não pausou: a leitura do arquivo é uma função do programa")
    T.eq(carregados[#carregados], "mundo")
    T.eq(#carregados, 84) -- 83 puxados e ele
    for _, n in ipairs(soltos) do T.ok(n:find("^client_turbo_") ~= nil, "soltou " .. n .. ", que é do jogo") end
    T.eq(#soltos, 83) T.eq(next(registrados), nil, "sobrou nome provisório")
end)

T.test("nenhuma pausa com o mundo sendo montado, nem com uma função do programa no caminho", function()
    local F = novo(RESET_ACTION.LOAD_FILE)
    UpdateGamePurchasedState(function()
        agora = agora + 9
        assert(pcall(F.respirar))
        rawset(_G, "POPULATING", true)
        F.respirar()
        rawset(_G, "POPULATING", false)
        fez("direto")
    end)
    quadros(1)
    T.eq(feitos[1], "direto")
end)

T.test("mundo novo: o que vem depois de gerar também vai aos pedaços", function()
    local F = novo(RESET_ACTION.LOAD_SLOT)
    ShardIndex:OnGenerateNewWorld(1, 2, 3, function(o) fez(o) agora = agora + 1 F.respirar() fez("fim") end)
    T.eq(#feitos, 0)
    quadros(2)
    T.eq(table.concat(feitos, " "), "mundo novo quadro fim quadro")
end)

T.test("o tamanho do pedaço se ajusta ao custo de um quadro neste PC", function()
    local F = novo(RESET_ACTION.LOAD_FILE)
    local function medir(quadro)
        for _ = 1, 3 do agora = agora + quadro WallUpdate(.03) end
        return F.PAUSA
    end
    UpdateGamePurchasedState(function() for i = 1, 50 do agora = agora + 1 F.respirar() end end)
    T.eq(medir(.001), F.MENOR, "PC rápido") T.ok(math.abs(medir(.008) - .16) < 1e-6) T.eq(medir(.05), F.MAIOR, "PC lento")
    quadros()
end)

T.test("desligado, ou só conectando, fica como o jogo faz; e um erro aparece como sempre", function()
    local F = novo(RESET_ACTION.JOIN_SERVER)
    UpdateGamePurchasedState(function() fez("na hora") end)
    T.eq(feitos[1], "na hora")
    F = novo(RESET_ACTION.LOAD_FILE)
    F.ligado = function() return false end
    UpdateGamePurchasedState(function() fez("na hora") end)
    T.eq(feitos[1], "na hora")
    novo(RESET_ACTION.LOAD_FILE)
    UpdateGamePurchasedState(function() error("quebrou aqui") end)
    local ok, erro = pcall(WallUpdate, .03)
    T.ok(not ok and tostring(erro):find("quebrou aqui", 1, true) ~= nil, "o erro sumiu")
    for i = #antes, 1, -1 do rawset(_G, antes[i][1], antes[i][2]) end
    os.clock = relogio
end)
