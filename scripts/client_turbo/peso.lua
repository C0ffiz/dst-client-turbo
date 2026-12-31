-- Quanto tempo cada mod toma dos scripts, e as travadas.
-- Só enquanto alguém está olhando (P.medir) as tarefas, os componentes e os pedaços de interface que vêm de mods passam por um
-- cronômetro; ao fechar, tudo volta a ser o que era. O que é do próprio jogo não é tocado, e o que os mods fazem em resposta a
-- eventos fica de fora da conta.
local json = require("json")

local GUARDADO = "client_turbo_travadas"
local TRAVA, QUANTAS = .15, 60 -- segundos num quadro só; quantas lembrar
local P = { travadas = {} }

local clock, getinfo, getupvalue = os.clock, debug.getinfo, debug.getupvalue
local medindo, soma, desde = false, {}, 0

-- De que mod é a função; false = do jogo. Alguns mods embrulham as dos outros: vale a de dentro.
local donos = setmetatable({}, { __mode = "k" })
local function dono(fn)
    local mod = donos[fn]
    if mod ~= nil then return mod end
    local dentro = fn
    for _ = 1, 3 do
        local achou = false
        for i = 1, 8 do
            local nome, v = getupvalue(dentro, i)
            if nome == nil then break end
            if nome == "fn" and type(v) == "function" then dentro, achou = v, true break end
        end
        if not achou then break end
    end
    local info = getinfo(dentro, "S")
    mod = info ~= nil and type(info.source) == "string" and info.source:match("mods[/\\]([^/\\]+)[/\\]") or false
    donos[fn] = mod
    return mod
end

local function somar(mod, t0, ...)
    soma[mod] = (soma[mod] or 0) + clock() - t0
    return ...
end

local function cronometrar(fn, mod)
    return function(...) return somar(mod, clock(), fn(...)) end
end

-- As classes de componentes e de interface que estão trabalhando agora.
local trocadas = {} -- [classe] = { a dela, a nossa }
local function trocar(objeto)
    local classe = type(objeto) == "table" and getmetatable(objeto) or nil
    if type(classe) ~= "table" or trocadas[classe] ~= nil then return end
    local fn = rawget(classe, "OnUpdate")
    local mod = type(fn) == "function" and dono(fn)
    if not mod then
        trocadas[classe] = false
        return
    end
    local nossa = cronometrar(fn, mod)
    trocadas[classe] = { fn, nossa }
    rawset(classe, "OnUpdate", nossa)
end

local function procurar()
    for _, lista in ipairs({ rawget(_G, "UpdatingEnts") or {}, rawget(_G, "StaticUpdatingEnts") or {} }) do
        for _, inst in pairs(lista) do
            for componente in pairs(inst.updatecomponents or {}) do trocar(componente) end
        end
    end
    for w in pairs(TheFrontEnd.updating_widgets or {}) do trocar(w) end
end

local function devolver()
    for classe, f in pairs(trocadas) do
        if f and rawget(classe, "OnUpdate") == f[2] then rawset(classe, "OnUpdate", f[1]) end
    end
    trocadas = {}
end

-- As tarefas: a função de cada uma é trocada só durante o ciclo em que ela roda.
local agendas = {}
local function vigiar_agenda(agenda)
    local antes = agenda.OnTick
    agendas[agenda] = rawget(agenda, "OnTick") or false
    agenda.OnTick = function(self, ciclo, ...)
        local postas = {}
        for tarefa in pairs(self.attime ~= nil and self.attime[ciclo] or {}) do
            local fn = tarefa.fn
            local mod = type(fn) == "function" and dono(fn)
            if mod then
                local nossa = cronometrar(fn, mod)
                postas[tarefa] = { fn, nossa }
                tarefa.fn = nossa
            end
        end
        antes(self, ciclo, ...)
        for tarefa, f in pairs(postas) do
            if tarefa.fn == f[2] then tarefa.fn = f[1] end
        end
    end
end

function P.medir(sim)
    if sim == medindo then return end
    medindo, soma, desde = sim, {}, clock()
    if sim then
        for _, agenda in ipairs({ scheduler, staticScheduler }) do vigiar_agenda(agenda) end
        procurar()
        P.tarefa = staticScheduler:ExecutePeriodic(1, procurar) -- o que começar a trabalhar depois
    else
        P.tarefa:Cancel()
        for agenda, dela in pairs(agendas) do agenda.OnTick = dela or nil end -- sem uma própria, volta a da classe
        agendas = {}
        devolver()
    end
end

function P.ligar()
    TheSim:GetPersistentString(GUARDADO, function(ok, texto)
        local certo, t = pcall(json.decode, ok and texto or "")
        if certo and type(t) == "table" then P.travadas = t end
    end)
end

-- { { nome, ms por segundo }, ... }, do mais pesado para o mais leve; e o total. nil = ainda não deu tempo
function P.lista()
    local tempo = clock() - desde
    if not medindo or tempo < 2 then return nil end
    local r, total = {}, 0
    for mod, t in pairs(soma) do
        local info = KnownModIndex:GetModInfo(mod)
        local nome = info ~= nil and info.name or mod
        r[#r + 1] = { nome = (tostring(nome):gsub("[%c]+", " ")), ms = t * 1000 / tempo }
        total = total + t * 1000 / tempo
    end
    table.sort(r, function(a, b) return a.ms > b.ms end)
    -- a cada 10 segundos a conta recomeça pela metade: vale o que pesa agora, sem o número pular
    if tempo > 10 then
        for mod, s in pairs(soma) do soma[mod] = s / 2 end
        desde = desde + tempo / 2
    end
    return r, total
end

------------------------------------------------------------------
-- travadas: um quadro que demorou demais, já dentro do mundo. Ficam só neste PC.
------------------------------------------------------------------

local ACOMODAR = 10 -- segundos depois de entrar em que o jogo ainda está carregando coisas: não contam
local desde_que, pior_agora = nil, 0

function P.quadro(dt)
    if TheWorld == nil or desde_que == nil or os.time() < desde_que then return end
    pior_agora = math.max(pior_agora * .995, dt)
    if dt < TRAVA then return end
    table.insert(P.travadas, 1, { t = os.time(), s = math.floor(dt * 100 + .5) / 100, onde = TheWorld:HasTag("cave") and "cavernas" or "superficie", mundo = TheWorld.state.cycles + 1 })
    for i = #P.travadas, QUANTAS + 1, -1 do P.travadas[i] = nil end
    if P.gravar == nil then
        P.gravar = staticScheduler:ExecuteInTime(20, function()
            P.gravar = nil
            TheSim:SetPersistentString(GUARDADO, json.encode(P.travadas), false)
        end)
    end
end

function P.entrou(espera) desde_que, pior_agora = os.time() + (espera or ACOMODAR), 0 end

-- quantas nos últimos minutos, a pior delas em segundos, e quantos minutos são
function P.recentes(minutos)
    local agora, n, pior = os.time(), 0, 0
    local inicio = math.max(agora - minutos * 60, desde_que or agora)
    for _, x in ipairs(P.travadas) do
        if type(x.t) == "number" and x.t >= inicio and type(x.s) == "number" then n, pior = n + 1, math.max(pior, x.s) end
    end
    return n, pior, math.max(1, math.ceil((agora - inicio) / 60))
end

-- 1 liso, 2 com engasgos, 3 travando; pelo pior quadro de agora há pouco
function P.nivel() return pior_agora >= .15 and 3 or pior_agora >= .07 and 2 or 1 end

return P
