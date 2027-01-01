-- A página "Meu PC": à esquerda, as escolhas de desempenho; à direita, o que pesa agora e as travadas. A mesma página aparece no
-- menu do dst-server-turbo quando os dois mods estão ligados: tela é a de lá, e só se usam as peças que ela oferece.
local D, P = require("client_turbo/desempenho"), require("client_turbo/peso")
local T, L = require("client_turbo/painel/textos"), require("client_turbo/textos")
local M = {}

local LINHAS = 6 -- mods na lista do que pesa
local MOTOR = "https://github.com/C0ffiz/dst-client-turbo#accelerated-engine"

-- Sem a tela inteira, uma lista curta: nome à esquerda, valor à direita.
local ESQUERDA, DIREITA, LARGO = -232, 240, 460

local function nome_fps(v)
    if v == 60 then return L.fps_jogo end
    if v == -1 then return D.monitor() ~= nil and string.format(L.fps_monitor, D.monitor()) or L.fps_vsync end
    if v == 0 then return L.fps_livre end
    return tostring(v)
end

local function opcoes(valores, nomes)
    local r = {}
    for i, v in ipairs(valores) do r[i] = { text = type(nomes) == "table" and nomes[i] or nomes(v), data = v } end
    return r
end

-- A resposta das animações, na página Tela, embaixo do giro da câmera.
function M.na_tela(_, linha)
    return linha(L.resposta, L.resposta_dica, opcoes(D.RESPOSTA, function(v) return v == 0 and T.desligado or string.format("%d%%", v) end),
        D.opcoes.resposta, function(v) D.mudar_resposta(v) end)
end

function M.montar(tela)
    local X = tela.PECAS
    local c, pagina = tela.c, tela.pagina
    local meu = c.eh_do_cliente == true -- o menu é o nosso, e não o do servidor
    tela.nota = L.nota

    local medida = { w = LARGO, h = 32, giro = 205, giro_h = 30, letra = 22 }
    local n = 0
    local function linha(nome, dica, lista, valor, mudou, pode)
        n = n + 1
        local l = tela:Linha(ESQUERDA, X.TOPO + 12 - (n - 1) * 34, medida, nome, dica, lista, valor, mudou)
        if pode == false then l.giro:Disable() end
        return l
    end
    local function numero(k, texto, w)
        local y = X.TOPO + 6 - (k - 1) * 30
        local nome = X.rotulo(pagina, texto, DIREITA - w / 2, y, LARGO - w, nil, nil, 22)
        local v = X.rotulo(pagina, "", DIREITA + (LARGO - w) / 2, y, w, ANCHOR_RIGHT, UICOLOURS.IVORY, 22)
        return nome, v
    end

    -- o motor
    local motor, outras = D.motor()
    local y = X.TOPO + 12
    X.rotulo(pagina, T.motor, ESQUERDA - LARGO / 2 + 15 + 115, y, 230, nil, nil, 22)
    X.rotulo(pagina, motor == "inteiro" and T.ligado or motor == "metade" and T.so_scripts or T.inativo, ESQUERDA + LARGO / 2 - 95, y, 170, ANCHOR_MIDDLE,
        X.CORES[motor == "inteiro" and 1 or 2], 22)
    n = 1
    local sem = motor == "metade" and string.format(T.nota_scripts, outras) or motor == "nada" and L.precisa_motor or L.fps_fora
    if motor ~= "inteiro" then tela.nota = sem end

    local pode = D.pode_fps()
    linha(L.limite, pode and L.limite_dica or sem, opcoes(D.FPS, nome_fps), D.fps() or 60, function(v) D.mudar_fps(v) end, pode)
    pode = D.pode_suave()
    if motor ~= "nada" then -- sem o motor, o lugar é do botão que ensina a instalar
        linha(L.suave, pode and L.suave_dica or sem, opcoes(D.SUAVE, L.suave_opcoes), D.suave() or "auto", function(v) D.mudar_suave(v) end, pode)
    end
    if not X.na_tela then M.na_tela(tela, linha) end -- um menu do servidor mais antigo, que não tem o lugar dela na página Tela
    linha(L.carregar, L.carregar_dica, X.sim_nao(T.ligado, T.desligado), D.opcoes.carregar, function(v) D.mudar_carregar(v) end)
    linha(L.rede, L.rede_dica, opcoes(D.REDE, tostring), D.rede(), function(v) D.mudar_rede(v) end)
    if meu then -- no menu do servidor, estas duas estão em "Para mim"
        linha(T.medidor, L.medidor_dica, X.lista(T.medidor_opcoes, 0), c.opcoes.medidor, function(v) c.mudar("medidor", v) end)
        linha(T.tamanho, T.tamanho_dica, X.lista(T.tamanho_opcoes, 1), c.opcoes.tamanho, function(v) c.mudar("tamanho", v) end)
    end
    if motor == "nada" and PLATFORM == "WIN32_STEAM" then
        tela:Botao(X.TOPO + 6 - n * 34, T.motor_no_github, L.precisa_motor, function() tela:Ativar(T.motor_texto, MOTOR, T.motor) end, ESQUERDA, 330)
    end

    -- o que pesa
    X.rotulo(pagina, L.pesa, DIREITA, X.TOPO + 12, LARGO, nil, UICOLOURS.GOLD_SELECTED, 25)
    local pesos = {}
    for i = 1, LINHAS do
        local nome, v = numero(i + 1, "", 120)
        pesos[i] = { nome = nome, v = v }
    end
    local _, travadas = numero(LINHAS + 2.2, L.travadas, 260)
    local _, carregou = numero(LINHAS + 3.2, L.ultimo, 120)
    local ultimo = require("client_turbo/cronometro").anterior()
    carregou:SetString(ultimo ~= nil and T.numero(ultimo, 1) .. " s" or "-")

    local no_mundo = TheWorld ~= nil and ThePlayer ~= nil
    local function atualizar()
        local lista = no_mundo and P.lista() or nil
        for i, l in ipairs(pesos) do
            local m = lista ~= nil and lista[i] or nil
            l.nome:ResetRegionSize()
            if m ~= nil then
                l.nome:SetTruncatedString(m.nome, LARGO - 130, nil, true)
                l.v:SetString(string.format(L.por_segundo, T.numero(m.ms, 1)))
                l.v:SetColour(unpack(m.ms >= 40 and X.CORES[3] or m.ms >= 10 and X.CORES[2] or UICOLOURS.IVORY))
            else
                l.nome:SetString(i == 1 and (not no_mundo and L.entre or lista == nil and T.esperando or L.nada_pesa) or "")
                l.v:SetString("")
            end
            l.nome:SetRegionSize(LARGO - 120, 34)
        end
        local quantas, pior, minutos = P.recentes(10)
        travadas:SetString(quantas == 0 and L.nenhuma or string.format(L.travadas_valor, quantas, minutos, T.numero(pior, 1)))
    end
    P.medir(no_mundo)
    atualizar()
    pagina.inst:DoPeriodicTask(1, atualizar)
    pagina.inst:ListenForEvent("onremove", function() P.medir(false) end)
end

return M
