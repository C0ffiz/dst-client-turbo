local H = assert(loadstring(HOST.read("../mods/dst-client-turbo/tests/apoio.lua"), "apoio.lua"))()
local D, P = H.T.desempenho, H.T.peso

T.test("o ícone está no menu principal e abre o menu", function()
    T.ok(H.menu.botao ~= nil and H.menu.botao.shown, "sem ícone")
    shot("cliente-menu")
    H.menu.botao.onclick()
    H.passar()
    T.eq(H.tela().name, "PainelServidor")
    T.eq(table.concat(H.abas(), ","), "Meu PC,Mundo,Tela,Mods")
end)

T.test("sem o motor: o que é dele fica de fora, com o guia", function()
    T.ok(H.mostra(H.tela(), "Inativo"), "não diz que falta")
    T.eq(H.linha("Limite de FPS").giro.enabled, false)
    local b = H.tela().linhas[#H.tela().linhas]
    b.onclick()
    H.passar()
    T.ok(H.mostra(H.tela(), "sem garantia"), "sem o aviso")
    H.tela().buttons[1].cb()
    T.ok(H.site:find("github.com/C0ffiz/dst%-client%-turbo"), "guia errado: " .. tostring(H.site))
    shot("cliente-sem-motor")
end)

T.test("com só a metade dos scripts, diz por causa de quê", function()
    H.motor("metade")
    H.aba(2) H.aba(1)
    T.ok(H.mostra(H.tela(), "Só os scripts") and H.mostra(H.tela(), "dinput8.dll"), "não explica")
    T.eq(H.linha("Animação suave").giro.enabled, false)
end)

T.test("com o motor: FPS e animação mudam, e a escolha fica no PC", function()
    H.motor("inteiro")
    H.aba(2) H.aba(1)
    local l = H.linha("Limite de FPS")
    T.eq(l.giro.enabled ~= false, true)
    l.giro:Next()
    T.eq(H.pedidos[#H.pedidos], -1)
    T.ok(H.mostra(l, "Do monitor (144)"), table.concat(H.textos(l), "|"))
    H.linha("Animação suave").giro:Next()
    T.eq(H.pedidos[#H.pedidos], "on")
    local g = H.guardado("client_turbo")
    T.eq(g.fps, -1)
    T.eq(g.suave, "on")
    H.estado.target_fps, H.estado.tween_mode = 60, "auto" -- o jogo reabriu
    D.aplicar()
    T.eq(H.estado.target_fps, -1)
    T.eq(H.estado.tween_mode, "on")
end)

T.test("quem ligou o motor por fora manda mais", function()
    H.estado.fps_env_locked = true
    H.aba(2) H.aba(1)
    T.eq(H.linha("Limite de FPS").giro.enabled, false)
    H.estado.fps_env_locked = false
end)

T.test("envios nos mundos: a opção do próprio jogo", function()
    H.aba(2) H.aba(1)
    T.ok(H.mostra(H.linha("Envios nos meus mundos"), "15"), "devia começar em 15")
    H.linha("Envios nos meus mundos").giro:Next()
    H.linha("Envios nos meus mundos").giro:Next()
    T.eq(H.opcoes["network.tick_rate"], "60")
end)

T.test("gráficos no menu principal: guarda, no mesmo arquivo do mod do servidor, sem perder o que é dele", function()
    TheSim:SetPersistentString("painel_servidor", '{"medidor":2,"avisar":true,"juntar":false,"viu_guia":true}', false)
    package.loaded["client_turbo/menu"] = nil
    local novo = require("client_turbo/menu")
    T.eq(novo.opcoes.medidor, 2)
    novo.escolher_preset("minimo")
    local g = H.guardado("painel_servidor")
    T.eq(g.graficos.neve, 0)
    T.eq(g.avisar, true)
    T.eq(g.juntar, false)
    T.eq(g.viu_guia, true)
end)

T.test("todas as páginas abrem no menu principal", function()
    for i = 1, 4 do
        H.aba(i)
        H.passar(.2)
        H.cabe(H.tela(), "aba " .. i)
        shot("cliente-fe-" .. i)
    end
    H.tela():Fechar()
    H.passar()
    T.ok(H.menu.tela == nil, "não fechou")
end)

T.test("no mundo: um ícone, e o que pesa só é medido com a página aberta", function()
    H.no_mundo()
    T.ok(H.menu.icone ~= nil, "sem ícone")
    -- um mod qualquer trabalhando
    local f = assert(loadstring("return function() local t = os.clock() + .002 while os.clock() < t do end end", "../mods/dst-workshop-weaver/modmain.lua"))()
    local tarefa = scheduler:ExecutePeriodic(.1, f)
    H.passar(.5)
    T.eq(rawget(scheduler, "OnTick"), nil)
    H.menu.abrir()
    H.passar(.1)
    T.ok(rawget(scheduler, "OnTick") ~= nil, "não está medindo")
    T.ok(H.mostra(H.tela(), "Medindo"), "devia dizer que está medindo")
    local fim = os.clock() + 2.1
    while os.clock() < fim do H.passar(.1) end
    H.passar(1.1)
    T.ok(H.mostra(H.tela(), "Weaver"), "não achou quem pesa: " .. table.concat(H.textos(H.tela()), " | "))
    T.eq(tarefa.fn, f)
    shot("cliente-mundo")
    H.tela():Fechar()
    H.passar()
    T.eq(rawget(scheduler, "OnTick"), nil)
    T.eq(tarefa.fn, f)
    tarefa:Cancel()
end)

T.test("um mod que embrulha os outros não leva a culpa deles", function()
    local dentro = assert(loadstring("return function() local t = os.clock() + .002 while os.clock() < t do end end", "../mods/dst-workshop-weaver/x.lua"))()
    local fora = assert(loadstring("local fn = ... return function(...) return fn(...) end", "../mods/outro/y.lua"))(dentro)
    local tarefa = scheduler:ExecutePeriodic(.1, fora)
    P.medir(true)
    local fim = os.clock() + 2.1
    while os.clock() < fim do H.passar(.1) end
    local l = P.lista()
    P.medir(false)
    tarefa:Cancel()
    T.ok(#l >= 1 and l[1].nome:find("Weaver"), "quem levou: " .. tostring(l[1] and l[1].nome))
end)

T.test("travadas: contadas e guardadas só neste PC", function()
    P.travadas = {}
    P.entrou()
    P.quadro(3)
    T.eq(#P.travadas, 0) -- ainda acomodando
    P.entrou(0)
    P.quadro(.02) P.quadro(.4) P.quadro(.2)
    local n, pior = P.recentes(10)
    T.eq(n, 2)
    T.eq(pior, .4)
    T.eq(P.nivel(), 3)
    H.passar(21)
    T.eq(#H.guardado("client_turbo_travadas"), 2)
    H.menu.abrir()
    H.passar()
    T.ok(H.mostra(H.tela(), "2 em 1 min, até 0,4 s"), table.concat(H.textos(H.tela()), " | "))
    H.tela():Fechar()
end)

T.test("o direcional do controle percorre a página", function()
    H.menu.abrir()
    H.passar()
    local t = H.tela()
    T.ok(t.default_focus ~= nil and #t.linhas >= 6, "linhas " .. #t.linhas)
    t:Fechar()
end)

T.test("as listas andam na mesma velocidade em qualquer FPS", function()
    local function rolar(arquivo, fps, ate) -- segundos até 90% do caminho, e onde parou
        local nada = function() end
        local l = { current_scroll_pos = 0, target_scroll_pos = ate, start_pos = 0, end_pos = 40, scroll_pos_end = 40, RefreshView = nada, RefreshVirtualScrollButtonHints = nada }
        local tempo, chegou, antes = 0, nil, 0
        for _ = 1, fps * 2 do
            require(arquivo).OnUpdate(l, 1 / fps)
            tempo = tempo + 1 / fps
            T.ok(l.current_scroll_pos >= antes and l.current_scroll_pos <= ate, "voltou ou passou do ponto")
            antes = l.current_scroll_pos
            if chegou == nil and l.current_scroll_pos >= ate * .9 then chegou = tempo end
        end
        return chegou, l.current_scroll_pos
    end
    for arquivo in pairs(require("client_turbo/rolagem").listas) do
        H.motor("inteiro")
        local certo = rolar(arquivo, 60, 8)
        for _, fps in ipairs({ 20, 30, 75, 120, 144, 240 }) do
            local t, fim = rolar(arquivo, fps, 8)
            T.ok(math.abs(t - certo) <= 1 / fps + 1 / 60, ("%s a %d FPS: %.3f s, a 60: %.3f"):format(arquivo, fps, t, certo))
            T.ok(math.abs(fim - 8) < .05, "não chegou ao fim: " .. fim)
        end
        H.motor("metade") -- outro programa cuida do FPS: acima de 60 não mexemos
        T.ok(rolar(arquivo, 240, 8) < certo / 2, arquivo .. " mexeu onde não devia")
    end
    H.motor("inteiro")
end)

T.test("nenhum erro escondido", H.sem_erros)
