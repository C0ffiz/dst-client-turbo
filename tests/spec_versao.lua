-- A versão nova: a consulta do jogo não traz os nossos mods, então cada um pergunta à Steam por si mesmo.
local H = assert(loadstring(HOST.read("../mods/dst-client-turbo/tests/apoio.lua"), "apoio.lua"))()
local CLIENTE, perguntar = "dst-client-turbo", require("client_turbo/versao")

T.test("cliente: pergunta no menu, e só a cópia da Oficina", function()
    ENGINE.advance(8)
    T.eq(#ENGINE.updated, 0, "uma cópia local não tem o que perguntar")
    IsWorkshopMod = function(nome) return nome == CLIENTE end
    open_menu()
    ENGINE.advance(4)
    T.eq(#ENGINE.updated, 0, "espera o menu assentar")
    ENGINE.advance(3)
    T.eq(table.concat(ENGINE.updated, " "), CLIENTE)
    local mundo = TheWorld
    TheWorld = {}
    T.eq(perguntar(CLIENTE), false, "com o mundo aberto os arquivos estão em uso")
    TheWorld = mundo
end)

T.test("cliente: depois de perguntar, o menu do mod não lê mais nenhum arquivo", function()
    local ler, lidos = require, {}
    require = function(nome) if package.loaded[nome] == nil and nome:find("client_turbo", 1, true) then lidos[#lidos + 1] = nome end return ler(nome) end
    H.menu.abrir()
    for i = 1, #H.abas() do H.aba(i) H.passar() end
    H.tela():Fechar()
    require = ler
    T.eq(table.concat(lidos, " "), "", "misturaria duas versões")
    H.sem_erros()
end)

T.test("servidor: quem hospeda pergunta ao voltar ao menu, e em nenhuma outra troca", function()
    local texto = HOST.read("../mods/otimizador-servidor/modmain.lua")
    local trecho = assert(loadstring(assert(texto:match("\nif not G%.TheNet:IsDedicated%(%) then\n    local hospeda.*$"), "o trecho mudou de lugar")))
    local function rodar(caso)
        local pedidos, saidas, comecou = {}, 0, nil
        local G = { TheNet = { IsDedicated = function() return caso.dedicado end, GetIsHosting = function() return caso.hospeda end, GetIsServer = function() return false end },
            TheWorld = {}, IsWorkshopMod = function() return not caso.copia_local end, TheSim = { UpdateWorkshopMod = function(_, n) pedidos[#pedidos + 1] = n end }, pcall = pcall,
            StartNextInstance = function() saidas = saidas + 1 end }
        setfenv(trecho, { G = G, modname = "workshop-3866275545", AddSimPostInit = function(f) comecou = f end })()
        if comecou ~= nil then comecou() end
        G.StartNextInstance({ reset_action = 1 }) -- superfície e cavernas, ou recarregar o mundo
        T.eq(#pedidos, 0, "perguntou com o mundo aberto")
        G.StartNextInstance()
        T.eq(saidas, 2, "a saída do jogo tem de acontecer sempre")
        return table.concat(pedidos, " ")
    end
    T.eq(rodar({ hospeda = true }), "workshop-3866275545")
    T.eq(rodar({ hospeda = false }), "", "quem só entrou no servidor de outro")
    T.eq(rodar({ hospeda = true, copia_local = true }), "")
    T.eq(rodar({ dedicado = true, hospeda = true }), "", "o dedicado busca ao abrir")
end)
