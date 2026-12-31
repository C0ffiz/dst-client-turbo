-- As escolhas de desempenho deste PC: o limite de FPS e a animação suave, que são do motor acelerado (StarveJIT, instalado à
-- parte), quantas atualizações por segundo mandam os mundos abertos aqui, e o carregamento. Ficam em client_save/client_turbo.
-- Sem o motor, ou com só a metade dele, o que é dele não aparece como opção: nada aqui mexe no programa do jogo.
local json = require("json")

local GUARDADO = "client_turbo"
local D = { opcoes = { carregar = true, resposta = 0 } } -- fps e suave só existem depois que a pessoa escolhe: até lá vale o que o motor faz

D.FPS = { 60, -1, 75, 90, 120, 144, 165, 240, 0 } -- -1 = o do monitor (VSync); 0 = sem limite
D.SUAVE = { "auto", "on", "off" }
D.REDE = { 15, 30, 60 }
D.RESPOSTA = { 0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100 } -- % da espera do jogo que é cortada; começa como o jogo

TheSim:GetPersistentString(GUARDADO, function(ok, texto)
    local certo, t = pcall(json.decode, ok and texto or "")
    if not certo or type(t) ~= "table" then return end
    if type(t.carregar) == "boolean" then D.opcoes.carregar = t.carregar end
    if table.contains(D.RESPOSTA, t.resposta) then D.opcoes.resposta = t.resposta end
    if table.contains(D.FPS, t.fps) then D.opcoes.fps = t.fps end
    if table.contains(D.SUAVE, t.suave) then D.opcoes.suave = t.suave end
end)

local function guardar()
    TheSim:SetPersistentString(GUARDADO, json.encode(D.opcoes), false)
end

local function motor()
    local m = rawget(_G, "starvejit")
    return type(m) == "table" and m or nil
end

-- "nada", "metade" (só os scripts, porque há outra DLL na pasta do jogo) ou "inteiro"; e quais são as DLLs
function D.motor()
    local m = motor()
    if m == nil then return "nada" end
    local outras = m.conflict_dlls
    if type(outras) == "string" and outras ~= "" then return "metade", outras end
    return "inteiro"
end

local function estado()
    local m = motor()
    if m == nil or type(m.client_fps_status) ~= "function" then return nil end
    local s = m.client_fps_status()
    return type(s) == "table" and s or nil
end

-- O motor deixa mudar agora? Quem o liga por variável de ambiente manda mais do que nós.
function D.pode_fps() local s = estado() return s ~= nil and s.fps_installed == true and s.fps_env_locked ~= true end
function D.pode_suave() local s = estado() return s ~= nil and s.tween_installed == true and s.tween_env_locked ~= true and s.tween_yielded ~= true end

function D.fps() local s = estado() return s ~= nil and s.target_fps or nil end
function D.suave() local s = estado() return s ~= nil and s.tween_mode or nil end
function D.monitor() local s = estado() return s ~= nil and tonumber(s.monitor_hz) or nil end

function D.mudar_fps(v)
    if not D.pode_fps() or motor().set_target_fps(v) ~= true then return false end
    D.opcoes.fps = v
    guardar()
    return true
end

function D.mudar_suave(v)
    if not D.pode_suave() or motor().set_anim_tween(v) ~= true then return false end
    D.opcoes.suave = v
    guardar()
    return true
end

function D.mudar_resposta(v)
    D.opcoes.resposta = v
    guardar()
end

function D.mudar_carregar(v)
    D.opcoes.carregar = v
    guardar()
end

-- Quantas vezes por segundo um mundo aberto neste PC manda novidades aos jogadores. O jogo copia esta opção para o cluster.ini
-- quando abre o mundo; escrever lá não adianta, porque ele refaz o arquivo. Vale a partir da próxima vez que abrir um mundo.
function D.rede()
    local v = tonumber((TheSim:GetSetting("network", "tick_rate")))
    return table.contains(D.REDE, v) and v or 15
end

function D.mudar_rede(v)
    if table.contains(D.REDE, v) then TheSim:SetSetting("network", "tick_rate", tostring(v)) end
end

-- Enquanto os programas de um mundo daqui ligam, só há uma janela de espera para desenhar. Sem limite de FPS, o jogo disputa o
-- processador com eles: num i3 de 2 núcleos, ligaram em 60 s, e em 41 s no jogo sem o motor (31/12/2026). Com 30 quadros, sobra para eles.
local CALMA, antes = 30, nil
function D.calma(sim)
    if sim and antes == nil and D.pode_fps() then
        local v = D.fps()
        if type(v) == "number" and (v <= 0 or v > CALMA) and motor().set_target_fps(CALMA) == true then antes = v end
    elseif not sim and antes ~= nil then
        motor().set_target_fps(antes)
        antes = nil
    end
end

-- As escolhas de antes, a cada recomeço dos scripts.
function D.aplicar()
    if D.opcoes.fps ~= nil and D.pode_fps() and D.fps() ~= D.opcoes.fps then motor().set_target_fps(D.opcoes.fps) end
    if D.opcoes.suave ~= nil and D.pode_suave() and D.suave() ~= D.opcoes.suave then motor().set_anim_tween(D.opcoes.suave) end
end

return D
