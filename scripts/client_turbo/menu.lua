-- O menu e o ícone deste mod. A tela é a mesma do dst-server-turbo (painel/, copiada de lá), com as páginas Meu PC, Mundo, Tela e
-- Mods. Com o mod do servidor também ligado aparece um menu só, o dele, com a nossa página dentro (ver entrar).
-- As escolhas que os dois têm em comum (gráficos, medidor, ícone) ficam no mesmo arquivo, client_save/painel_servidor.
local json = require("json")
local T, L = require("client_turbo/painel/textos"), require("client_turbo/textos")
local graficos, reconectar = require("client_turbo/painel/graficos"), require("client_turbo/painel/reconectar")
local P = require("client_turbo/peso")

local GUARDADO = "painel_servidor"
local PADRAO = { medidor = 1, tamanho = 2 }
local ESPERA = 20 -- segundos para o menu do servidor aparecer; ele depende da resposta de lá, e o dono pode tê-lo desligado

local C = { eh_do_cliente = true, textos = T, graficos = graficos, reconectar = reconectar, titulo = L.titulo, dica_icone = L.dica_icone, comando = L.comando, nota_graficos = L.nota_graficos,
    atlas = "images/client_turbo.xml", opcoes = {}, srv = nil, m = nil, icone = nil, tela = nil, fps = nil }

local guardado = {} -- o arquivo inteiro: o que é só do mod do servidor volta para lá como estava
for nome, valor in pairs(PADRAO) do C.opcoes[nome] = valor end
C.opcoes.graficos = graficos.opcoes

local function ler()
    TheSim:GetPersistentString(GUARDADO, function(ok, texto)
        local certo, t = pcall(json.decode, ok and texto or "")
        if not certo or type(t) ~= "table" then return end
        guardado = t
        for nome, valor in pairs(PADRAO) do
            if type(t[nome]) == type(valor) then C.opcoes[nome] = t[nome] end
        end
        C.opcoes.medidor, C.opcoes.tamanho = math.clamp(C.opcoes.medidor, 0, 2), math.clamp(C.opcoes.tamanho, 1, 3)
        if type(t.x) == "number" and type(t.y) == "number" then C.opcoes.x, C.opcoes.y = t.x, t.y end
        graficos.ler(t.graficos)
    end)
end

function C.guardar()
    for nome, valor in pairs(C.opcoes) do guardado[nome] = valor end
    TheSim:SetPersistentString(GUARDADO, json.encode(guardado), false)
end

function C.mudar(nome, valor)
    if C.opcoes[nome] == valor then return end
    C.opcoes[nome] = valor
    C.guardar()
    C.redesenhar()
end

function C.mudar_grafico(nome, valor)
    graficos.mudar(nome, valor)
    C.guardar()
end

function C.escolher_preset(nome)
    graficos.escolher_preset(nome)
    C.guardar()
end

function C.redesenhar()
    if C.icone ~= nil and C.icone.inst:IsValid() then C.icone:Atualizar() end
end

-- O mod do servidor, se este servidor o tem. novo = o menu dele já aceita a nossa página.
local function do_servidor(nascendo)
    local s = package.loaded["painel_servidor/cliente"]
    if type(s) ~= "table" or TheWorld == nil and not nascendo then return nil end
    return s, type(s.abas) == "function"
end

function C.meu_pc() return require("client_turbo/meu_pc") end

function C.abas()
    if do_servidor() ~= nil and not C.sem_menu_la then return { "meu_pc" } end -- um mod do servidor antigo: o resto está no menu dele
    return { "meu_pc", "mundo", "tela", "mods" }
end

function C.nivel() return TheWorld ~= nil and P.nivel() or 1 end

function C.ping()
    local ping = TheWorld ~= nil and TheNet:GetAveragePing() or nil
    return type(ping) == "number" and ping >= 0 and string.format("%d ms", ping) or "-"
end

function C.abrir()
    if C.tela ~= nil or TheWorld ~= nil and (ThePlayer == nil or ThePlayer.HUD == nil) then return end
    local s, novo = do_servidor()
    if novo and s.icone ~= nil then return s.abrir() end
    C.tela = require("client_turbo/painel/tela")(C)
    TheFrontEnd:PushScreen(C.tela)
end

function C.fechou()
    C.tela = nil
    C.redesenhar()
end

------------------------------------------------------------------
-- dentro do mundo
------------------------------------------------------------------

function C.preparar(mundo)
    if do_servidor(true) == nil then graficos.preparar(mundo) end
end

local function mostrar(controles)
    C.icone = controles.bottomright_root:AddChild(require("client_turbo/painel/icone")(C))
    if do_servidor() == nil or C.sem_menu_la then graficos.entrar(controles) end
    C.redesenhar()
end

-- O HUD acabou de ser criado: entrou no mundo, trocou de personagem, ou passou para as cavernas.
function C.entrar(controles)
    C.controles, C.icone, C.sem_menu_la = controles, nil, false
    P.entrou()
    -- um pedaço de interface vazio, só para ver passar cada quadro
    local quadros, antes = controles:AddChild(require("widgets/widget")("client_turbo_quadros")), nil
    quadros.OnUpdate = function()
        local agora = os.clock()
        if antes ~= nil then P.quadro(agora - antes) end
        antes = agora
    end
    quadros:StartUpdating()
    local s, novo = do_servidor()
    if s == nil or not novo then return mostrar(controles) end
    local restam = ESPERA
    local tarefa
    tarefa = controles.inst:DoPeriodicTask(1, function()
        restam = restam - 1
        if s.icone ~= nil or C.controles ~= controles then
            tarefa:Cancel()
        elseif restam <= 0 then
            tarefa:Cancel()
            C.sem_menu_la = true
            mostrar(controles)
        end
    end)
end

------------------------------------------------------------------
-- no menu principal
------------------------------------------------------------------

function C.no_menu(tela)
    local botao = tela.fixed_root:AddChild(require("widgets/imagebutton")(C.atlas, "leve.tex"))
    botao:SetNormalScale(.4)
    botao:SetFocusScale(.45)
    -- depois do último dos botões de baixo, que mudam de quantidade conforme a conta
    local fila = tela.submenu
    local p, n = fila ~= nil and fila:GetPosition() or Vector3(-550, -275, 0), fila ~= nil and fila.items ~= nil and #fila.items or 0
    botao:SetPosition(p.x + 60 * n, p.y)
    botao:SetTooltip(L.titulo)
    botao:SetOnClick(function() C.abrir() end)
    C.botao = botao
end

ler()
reconectar.ligar()

return require("client_turbo/painel/proteger")("menu", C)
