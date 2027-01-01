-- Mod de cliente: roda desde o menu, em qualquer servidor, e só mexe no jogo de quem instalou.
--   scripts/client_turbo/guia.lua        o que já se sabe sobre onde estão os arquivos (sem nada do jogo; testado fora dele)
--   scripts/client_turbo/arquivos.lua    liga o guia às procuras do jogo
--   scripts/client_turbo/fatias.lua      a janela continua respondendo enquanto o jogo carrega
--   scripts/client_turbo/cronometro.lua  quanto demora cada parte de um carregamento
--   scripts/client_turbo/desempenho.lua  FPS, animação e atualizações por segundo; peso.lua: o que cada mod pesa, e as travadas
--   scripts/client_turbo/resposta.lua    o personagem começa a se mexer logo que se aperta a tecla
--   scripts/client_turbo/ritmo.lua       o que o jogo anda por quadro fica na mesma velocidade em qualquer FPS
--   scripts/client_turbo/menu.lua        o ícone e o menu; meu_pc.lua: a página "Meu PC"
--   scripts/client_turbo/painel/         a tela e os gráficos, copiados do dst-server-turbo por ferramentas/copiar.py
-- Um erro nosso vira uma linha no registro; o jogo segue do jeito normal.
local G = GLOBAL
if G.TheNet:IsDedicated() or G.rawget(G, "CLIENT_TURBO") ~= nil then return end

Assets = { Asset("ATLAS", "images/client_turbo.xml"), Asset("IMAGE", "images/client_turbo.tex") }

local function escrever(s) print("[Turbo] " .. s) end
local function seguro(f, ...)
    local ok, r = G.pcall(f, ...)
    if not ok then escrever("ERRO " .. G.tostring(r)) return nil end
    return r
end

local arquivos, cronometro = G.require("client_turbo/arquivos"), G.require("client_turbo/cronometro")
local desempenho, peso, menu = G.require("client_turbo/desempenho"), G.require("client_turbo/peso"), G.require("client_turbo/menu")
local ligado = desempenho.opcoes.carregar
-- pagina é o que o dst-server-turbo põe no menu dele
G.rawset(G, "CLIENT_TURBO", { versao = modinfo.version, arquivos = arquivos, cronometro = cronometro, desempenho = desempenho, peso = peso, menu = menu, pagina = menu.meu_pc() })
cronometro.versao, cronometro.ligado = modinfo.version, ligado
seguro(cronometro.comecar)
seguro(peso.ligar)
local ritmo = G.require("client_turbo/ritmo")
seguro(ritmo.ligar, desempenho.motor)

------------------------------------------------------------------
-- carregamento
------------------------------------------------------------------

-- Os marcos. O primeiro prefab, com os arquivos comuns, vem logo depois do último mod; o segundo é dos eventos; do terceiro em
-- diante são os do mundo ou do menu.
local fatias = G.require("client_turbo/fatias")
fatias.ligado = function() return ligado end
seguro(fatias.preparar)
local ler = G.LoadPrefabFile
G.LoadPrefabFile = function(...) fatias.respirar() return ler(...) end

local carregar, vez, nosso = G.LoadPrefabFile, 0, nil
nosso = function(...)
    vez = vez + 1
    if vez == 1 then
        seguro(cronometro.marcar, "mods")
        if ligado then
            local motivo = seguro(arquivos.comecar)
            if motivo ~= nil then escrever("carregamento normal: " .. G.tostring(motivo)) end
        end
        seguro(cronometro.marcar, "guia")
    elseif vez == 3 then
        if G.LoadPrefabFile == nosso then G.LoadPrefabFile = carregar end
        seguro(cronometro.marcar, "comuns")
    end
    return carregar(...)
end
G.LoadPrefabFile = nosso

local registrar = G.ModManager.RegisterPrefabs
G.ModManager.RegisterPrefabs = function(...)
    local r = registrar(...)
    seguro(cronometro.marcar, "prefabs")
    return r
end

AddGamePostInit(function()
    seguro(cronometro.marcar, G.Settings.reset_action == G.RESET_ACTION.JOIN_SERVER and "comuns" or "texturas")
    if ligado and arquivos.ligado then
        seguro(arquivos.terminar)
        escrever(seguro(arquivos.resumo) or "?")
    end
    seguro(desempenho.aplicar)
    local tarefa
    tarefa = G.staticScheduler:ExecutePeriodic(.1, function()
        local tela = G.TheFrontEnd ~= nil and G.TheFrontEnd:GetActiveScreen() or nil
        local nome = tela ~= nil and tela.name or nil
        if (G.ThePlayer ~= nil and G.ThePlayer.HUD ~= nil) or nome == "LobbyScreen" or nome == "MultiplayerMainScreen" then
            tarefa:Cancel()
            local s = seguro(cronometro.chegar)
            if s ~= nil then escrever(s) end
        end
    end)
end)

------------------------------------------------------------------
-- menu
------------------------------------------------------------------

AddComponentPostInit("colourcube", function(_, mundo) seguro(menu.preparar, mundo) end) -- o mundo está nascendo
local resposta = G.require("client_turbo/resposta")
resposta.quanto = function() return desempenho.opcoes.resposta end
AddClassPostConstruct("widgets/controls", function(controles)
    seguro(menu.entrar, controles)
    seguro(resposta.entrar, controles.owner)
end)
-- o personagem não fica preso pegando o que já sumiu, em qualquer servidor que junte itens
AddStategraphPostInit("wilson_client", function(sg) seguro(G.require("client_turbo/painel/soltar"), sg) end)
local versao = G.require("client_turbo/versao")
AddClassPostConstruct("screens/redux/multiplayermainscreen", function(tela)
    seguro(menu.no_menu, tela)
    seguro(ritmo.neve, tela.snowfall)
    seguro(ritmo.neve, tela.banner_snowfall)
    G.staticScheduler:ExecuteInTime(5, function() seguro(versao, modname) end)
end)
AddClassPostConstruct("screens/redux/launchingserverpopup", function(tela) -- "Lançando servidor": sai ao ligar, ao dar erro e ao cancelar
    seguro(desempenho.calma, true)
    local fim = tela.OnDestroy
    tela.OnDestroy = function(...)
        seguro(desempenho.calma, false)
        return fim(...)
    end
end)
AddUserCommand("turbo", {
    prettyname = function() return menu.titulo end,
    desc = function() return menu.comando end,
    permission = G.COMMAND_PERMISSION.USER,
    slash = true,
    usermenu = false,
    servermenu = false,
    params = {},
    vote = false,
    localfn = function() seguro(menu.abrir) end,
})
