-- A janela do jogo continua respondendo enquanto ele carrega.
-- O Windows escreve "Não está respondendo" quando uma janela passa 5 s sem dar sinal, e o jogo só dá sinal quando volta ao laço
-- dele. Num carregamento ele faz tudo de uma vez: 8 a 10 s parado de um mundo para outro, e 24 a 30 vindo do menu.
-- Aqui o mesmo trabalho, na mesma ordem, roda numa corrotina que mede o tempo e, passado um limite, devolve o controle por um quadro. O limite se
-- ajusta ao PC: medimos quanto custa um quadro nele, e cada pedaço dura 20 vezes isso, para não gastar mais de 5% com quadros. Num
-- PC rápido a tela fica mais viva; num lento, os pedaços param em um quarto de segundo. Desenhar um quadro no meio (TheSim:RenderOneFrame) não serve: medido, a janela segue sem resposta.
-- O que vem antes do primeiro mod (fechar os scripts antigos e ler os novos: 3 a 4 s) está fora do alcance de um mod.
--
-- Cuidados:
-- * Nada do que o jogo faria depois de carregar pode rodar antes: os GamePostInit dos mods e a marca de que os mods não quebraram o
--   carregamento esperam na fila.
-- * Só há pausa na leitura dos arquivos (LoadAssets). Do momento em que o mundo começa a ser montado em diante, nenhuma.
-- * O Lua do jogo não deixa pausar quando há, no meio do caminho, uma função do programa (pcall, a leitura de um arquivo). Antes de
--   cada pausa olhamos o caminho; se houver uma, segue sem pausar.
-- * O agendador do jogo não serve para isto: LoadAssets desenha um quadro no meio, que chama o agendador de novo.
local F = { ligado = function() return true end, aviso = function() end, PAUSA = .1, MENOR = .05, MAIOR = .25 }

local relogio = os.clock
local linha, volta, dentro    -- a corrotina; quando ela voltou a rodar; se estamos dentro dela
local saiu                    -- quando ela parou, para medir o quadro
local fila = {}               -- o que espera o fim do carregamento
local usado = false

local function respirar()
    if linha == nil or POPULATING or coroutine.running() ~= linha or relogio() - volta < F.PAUSA then return end
    local i = 2
    while true do
        local f = debug.getinfo(i, "S")
        if f == nil then break end
        if f.what == "C" then return end
        i = i + 1
    end
    coroutine.yield()
end

-- a tela de carregamento acesa também nos quadros do meio. KeepAlive sem argumento: sem olhar se a tela está escurecida
local function acesa(w) w:KeepAlive() end
local function tela(sim)
    local g = global_loading_widget
    if g == nil then return end
    if sim then
        g.OnUpdate = acesa
        g:SetEnabled(true)
    elseif rawget(g, "OnUpdate") == acesa then -- o Workshop Weaver também a acende, para passar pelo menu: não apagamos a dele
        g.OnUpdate = nil
    end
end

local function andar()
    dentro, volta = true, relogio()
    if saiu ~= nil then F.PAUSA = math.min(F.MAIOR, math.max(F.MENOR, 20 * (volta - saiu))) end
    local certo, erro = coroutine.resume(linha)
    dentro, saiu = false, relogio()
    if coroutine.status(linha) ~= "dead" then return end
    local l = linha
    linha = nil
    tela(false)
    if not certo then error(debug.traceback(l, tostring(erro)), 0) end -- como sempre: a tela de erro do jogo
end

-- O que um nome puxa, do mais fundo para o mais raso; o do mundo puxa uns 3.100. Os mundos puxam uns aos outros em círculo, e
-- carregar um deles antes da hora traria todo o resto de uma vez: quem está num círculo, ou leva a um, fica para o fim.
local function abrir(nome, estado, saida, fim)
    if Prefabs[nome] == nil or estado[nome] == "pronto" then return true end
    if estado[nome] ~= nil then return false end
    estado[nome] = "aberto"
    local inteiro = true
    for _, puxado in ipairs(Prefabs[nome].deps or {}) do
        if not abrir(puxado, estado, saida, fim) then inteiro = false end
    end
    estado[nome] = inteiro and "pronto" or "circulo"
    local onde = inteiro and saida or fim
    onde[#onde + 1] = nome
    return inteiro
end

-- Uma lista grande vai aos poucos, nome por nome. Um nome que puxa muitos outros vai depois deles. Cada um desses é puxado por um
-- nome provisório nosso, e no fim só os provisórios são soltos. Nunca soltar os nomes do jogo: entre eles estão as letras e as
-- imagens gerais, que ele carrega uma vez só, na abertura; soltos aqui, o menu ficava sem textos nem botões na volta.
local function fatiar(sim, carregar, soltar, nomes)
    if #nomes > 1 then
        for _, nome in ipairs(nomes) do
            carregar(sim, { nome })
            respirar()
        end
        return
    end
    local lista, fim = {}, {}
    abrir(nomes[1], {}, lista, fim)
    for _, nome in ipairs(fim) do lista[#lista + 1] = nome end
    lista[#lista] = nil -- o último é ele mesmo
    if #lista < 50 then return carregar(sim, nomes) end
    for i, nome in ipairs(lista) do
        local p = "client_turbo_" .. i
        sim:RegisterPrefab(p, {}, { nome })
        carregar(sim, { p })
        lista[i] = p
        respirar()
    end
    carregar(sim, nomes)
    soltar(sim, lista)
    sim:UnregisterPrefabs(lista)
    respirar()
end

-- f roda na corrotina, a partir do próximo quadro
local function rodar(f)
    tela(true)
    linha = coroutine.create(f)
end

function F.preparar()
    -- A abertura do jogo fica como é: nela o jogo confere os arquivos em segundo plano, e um quadro no meio o faz terminar tudo na
    -- hora. Medido: 37 s em vez de 23, e com uma parada maior.
    if TheNet:IsDedicated() or RUN_GLOBAL_INIT then return end
    local continuar = UpdateGamePurchasedState -- com tudo lido do disco, o jogo passa por aqui e segue para o menu ou o mundo
    UpdateGamePurchasedState = function(depois, ...)
        if usado or type(depois) ~= "function" or not F.ligado() or Settings.reset_action == RESET_ACTION.JOIN_SERVER then return continuar(depois, ...) end
        usado = true
        rodar(function()
            continuar(depois)
            for _, f in ipairs(fila) do f() end
            fila = {}
        end)
    end

    local mods, indice = getmetatable(ModManager).__index, getmetatable(KnownModIndex).__index
    local prontos, marcar = mods.SetPostEnv, indice.EndStartupSequence
    ModManager.SetPostEnv = function(...)
        if linha == nil or dentro then return prontos(...) end
        local a, n = { ... }, select("#", ...)
        fila[#fila + 1] = function() prontos(unpack(a, 1, n)) end
    end
    KnownModIndex.EndStartupSequence = function(...)
        if linha == nil or dentro then return marcar(...) end
        local a, n = { ... }, select("#", ...)
        fila[#fila + 1] = function() marcar(unpack(a, 1, n)) end
    end

    -- Um mundo novo é carregado depois, quando fica pronto e salvo.
    local gerado = ShardIndex.OnGenerateNewWorld
    ShardIndex.OnGenerateNewWorld = function(self, dados, resumo, sessao, depois, ...)
        return gerado(self, dados, resumo, sessao, function(...)
            if linha ~= nil or type(depois) ~= "function" or not F.ligado() then return depois(...) end
            local a, n = { ... }, select("#", ...)
            rodar(function() depois(unpack(a, 1, n)) end)
        end, ...)
    end

    -- O mundo é lido do disco por uma função do programa, que chama a continuação. Na corrotina, pegamos o que ela leu e continuamos
    -- fora dela, senão não haveria pausa nenhuma.
    for _, nome in ipairs({ "GetSaveDataFile", "GetSaveData" }) do
        local do_jogo = ShardIndex[nome]
        ShardIndex[nome] = function(self, ...)
            local a, n = { ... }, select("#", ...)
            local depois = a[n]
            if linha == nil or coroutine.running() ~= linha or type(depois) ~= "function" then return do_jogo(self, ...) end
            local lido, na_hora = nil, true
            a[n] = function(...)
                if na_hora then lido = { n = select("#", ...), ... } else depois(...) end
            end
            do_jogo(self, unpack(a, 1, n))
            na_hora = false
            if lido ~= nil then return depois(unpack(lido, 1, lido.n)) end
        end
    end

    local sim = getmetatable(TheSim).__index
    local carregar, soltar = sim.LoadPrefabs, sim.UnloadPrefabs
    sim.LoadPrefabs = function(self, nomes, ...)
        if linha == nil or POPULATING or coroutine.running() ~= linha or type(nomes) ~= "table" then return carregar(self, nomes, ...) end
        return fatiar(self, carregar, soltar, nomes)
    end
    local quadro = WallUpdate
    WallUpdate = function(...)
        if linha ~= nil and not dentro then andar() end
        return quadro(...)
    end
end

-- Chamada antes de cada arquivo de prefab.
F.respirar = respirar

return F
