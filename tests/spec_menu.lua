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

T.test("enquanto um mundo daqui liga, o FPS cede o processador, e volta quando a espera acaba", function()
    local Espera = require("screens/redux/launchingserverpopup")
    H.estado.target_fps = 0
    local net = getmetatable(TheNet).__index
    local status, erro = net.GetChildProcessStatus, net.GetChildProcessError
    net.GetChildProcessStatus, net.GetChildProcessError = function() return 1 end, function() return false end
    local pronto, falhou = false, false
    local function abrir() TheFrontEnd:PushScreen(Espera({}, function() pronto = true end, function() falhou = true end)) ENGINE.advance(.2) end
    abrir()
    T.eq(H.estado.target_fps, 30, "esperando")
    net.GetChildProcessStatus = function() return 3 end
    ENGINE.advance(.2)
    T.ok(pronto, "o mundo ligou")
    T.eq(H.estado.target_fps, 0, "voltou ao ligar")
    net.GetChildProcessStatus = function() return 1 end
    abrir()
    net.GetChildProcessError = function() return true end
    ENGINE.advance(.2)
    T.ok(falhou and H.estado.target_fps == 0, "voltou no erro")
    net.GetChildProcessError = function() return false end
    abrir()
    TheFrontEnd:GetActiveScreen():OnCancel()
    T.eq(H.estado.target_fps, 0, "voltou ao cancelar")
    H.motor("nada")
    abrir() -- sem o motor não há o que fazer
    TheFrontEnd:GetActiveScreen():OnCancel()
    H.motor("inteiro")
    net.GetChildProcessStatus, net.GetChildProcessError = status, erro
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
    for arquivo in pairs(require("client_turbo/ritmo").listas) do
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

T.test("resposta mais rápida: o comando vale no mesmo quadro, e a animação começa onde há movimento", function()
    local R, atual, quadro, ouve, corpo, andou, eventos = require("client_turbo/resposta"), "run_pre", 0, nil, nil, 0, 0
    local pc = { handler = {}, locomotor = {}, IsEnabled = function() return true end, IsBusy = function(self) return self.ocupado end, DoDirectWalking = function(_, dt) T.eq(dt, 0) andou = andou + 1 end }
    local p = { sg = { currentstate = {}, HandleEvents = function() eventos = eventos + 1 end }, components = { playercontroller = pc }, HasTag = function() return false end,
        ListenForEvent = function(_, e, f) T.eq(e, "newstate") ouve = f end, StartWallUpdatingComponent = function(_, c) corpo = c end, StopWallUpdatingComponent = function() error("parou") end,
        AnimState = { IsCurrentAnimation = function(_, n) return n == atual end, GetCurrentAnimationFrame = function() return quadro end, SetFrame = function(_, q) quadro = q end, SetTime = function(_, t) quadro = t / FRAMES end } }
    D.mudar_resposta(100)
    R.entrar(p)
    -- as animações
    local mestre = TheWorld.ismastersim
    local function comecar(anim, estado, de) atual, quadro = anim, de or 0 ouve(p, { statename = estado }) return quadro end
    TheWorld.ismastersim = false
    T.eq(comecar("run_pre", "run_start"), 2) T.eq(comecar("chop_pre", "chop_start"), 3) T.eq(comecar("idle_loop", "idle"), 0)
    T.eq(comecar("run_pre", "run_start", 1), 1, "já tinha começado")
    local perguntar = p.AnimState.GetCurrentAnimationFrame
    p.AnimState.GetCurrentAnimationFrame = function() return nil end -- o motor, sem animação na tela: ao reviver
    T.eq(comecar("run_pre", "idle"), 0, "ao reviver")
    p.AnimState.GetCurrentAnimationFrame = perguntar
    TheWorld.ismastersim = true -- este PC é o servidor: só o que não muda o jogo
    T.eq(comecar("pickup", "doshortaction"), 2) T.eq(comecar("atk_pre", "attack"), 2)
    for _, x in ipairs({ { "chop_pre", "chop_start" }, { "pickaxe_pre", "mine_start" }, { "eat_pre", "eat" }, { "atk_pre", "gnaw" } }) do T.eq(comecar(x[1], x[2]), 0, x[2]) end
    TheWorld.ismastersim = mestre
    -- as teclas
    local valor, ver = {}, TheInput.GetAnalogControlValue
    TheInput.GetAnalogControlValue = function(_, c) return valor[c] or 0 end
    local function q() corpo:OnWallUpdate(.01) return andou .. " " .. eventos end
    T.eq(q(), "0 0") T.eq(q(), "0 0")
    valor[CONTROL_MOVE_LEFT] = 1 T.eq(q(), "1 1", "apertou") T.eq(q(), "1 1", "segurando: é com o jogo")
    valor[CONTROL_MOVE_UP] = 1 T.eq(q(), "2 2", "virou")
    valor = {} T.eq(q(), "3 3", "soltou")
    pc.ocupado = true valor[CONTROL_MOVE_UP] = 1 T.eq(q(), "3 3", "no meio de uma ação")
    pc.ocupado = false T.eq(q(), "4 4", "a ação soltou") T.eq(q(), "4 4")
    D.mudar_resposta(0)
    -- a opção: na página Tela, embaixo do giro, de Desligado, que é como começa, a 100%
    H.menu.abrir()
    H.passar()
    local function tem() for _, l in ipairs(H.tela().linhas) do if l.nome ~= nil and l.nome:GetString():find("Resposta mais", 1, true) then return true end end end
    T.ok(not tem(), "repetida em Meu PC")
    H.aba(3)
    local giro = H.linha("Resposta mais rápida").giro
    local nomes = {}
    for _, o in ipairs(giro.options) do nomes[#nomes + 1] = o.text end
    T.eq(table.concat(nomes, " "), "Desligado 10% 20% 30% 40% 50% 60% 70% 80% 90% 100%")
    T.eq(giro:GetSelectedData(), 0, "não começa como o jogo")
    for _ = 1, 10 do giro:Next() end
    H.linha("Resposta mais rápida"):SetFocus()
    shot("30-tela-resposta")
    for _ = 1, 5 do giro:Prev() end
    T.eq(H.guardado("client_turbo").resposta, 50)
    -- 50%: metade dos quadros parados, e metade da espera do próximo ciclo (17 ms)
    TheWorld.ismastersim = false
    T.eq(comecar("run_pre", "run_start"), 1) T.eq(comecar("chop_pre", "chop_start"), 1.5)
    local certo = p.AnimState.SetTime
    p.AnimState.SetTime = function() error("qualquer coisa") end
    comecar("run_pre", "run_start") -- um erro nosso não pode subir para o jogo
    p.AnimState.SetTime = certo
    local dito = table.remove(T.log) -- este erro é de propósito: a conferência do fim só procura os outros
    T.ok(dito:find("ERRO na resposta", 1, true) and dito:find("qualquer coisa", 1, true), "não escreveu no registro: " .. tostring(dito))
    T.eq(comecar("run_pre", "run_start"), 0, "depois de um erro, fica como no jogo")
    TheWorld.ismastersim = mestre
    valor = {} T.eq(q(), "4 4", "soltou, 10 ms") T.eq(q(), "5 5", "20 ms") T.eq(q(), "5 5")
    pc.ocupado = true valor[CONTROL_MOVE_UP] = 1 for _ = 1, 9 do q() end
    pc.ocupado = false T.eq(q(), "5 5", "a espera conta de quando a ação solta") T.eq(q(), "6 6")
    for _ = 1, 5 do giro:Prev() end
    T.eq(H.guardado("client_turbo").resposta, 0)
    valor = {} T.eq(q(), "6 6", "desligada") T.eq(comecar("run_pre", "run_start"), 0)
    for _ = 1, 10 do giro:Next() end
    T.eq(H.guardado("client_turbo").resposta, 100)
    H.tela():Fechar()
    TheInput.GetAnalogControlValue = ver
end)

T.test("a neve do menu cai na mesma velocidade em qualquer FPS", function()
    local TEMPLATES = require("widgets/templates")
    local function nevar(fps, qual)
        H.motor(qual or "inteiro")
        local n = TEMPLATES.Snowfall(-700, 1, 5, 20) -- nasce um por quadro, a 60
        require("client_turbo/ritmo").neve(n)
        n:OnUpdate(1 / 60 + .0001)
        local f = next(n.children)
        T.ok(f ~= nil, "não nevou")
        f.speed, f.rotspeed = 1.5, .8
        local y, vivo = f:GetPosition().y, 0
        for _ = 1, fps do f:OnUpdate(1 / fps) end -- um segundo
        for _ = 1, fps do n:OnUpdate(1 / fps) end
        for _ in pairs(n.children) do vivo = vivo + 1 end
        local r = { y - f:GetPosition().y, f.rot, vivo }
        T.eq(f.speed .. " " .. f.rotspeed, "1.5 0.8", "mudou o floco")
        n:Kill()
        return r
    end
    for _, fps in ipairs({ 30, 60, 120, 240 }) do
        local r = nevar(fps)
        T.ok(math.abs(r[1] - 90) < .01, fps .. ": caiu " .. r[1])
        T.ok(math.abs(r[2] - 48) < .01, fps .. ": girou " .. r[2])
        T.ok(math.abs(r[3] - 61) <= 2, fps .. ": nasceram " .. r[3])
    end
    T.ok(nevar(240, "metade")[1] > 300, "mexeu onde não devia")
    H.motor("inteiro")
end)

T.test("nenhum erro escondido", H.sem_erros)
