-- Quanto demora cada parte de um carregamento. O jogo recomeça os scripts a cada passo (menu, entrar, mundo): os tempos vão de
-- um para o outro junto com os parâmetros do próprio jogo. Os últimos ficam em client_save/client_turbo_tempos.
local json = require("json")

local GUARDADO, QUANTOS = "client_turbo_tempos", 30
local C = { partes = {} }

-- No Windows, os.clock conta tempo de relógio, com milésimos. Nos outros conta processador: fica o relógio do jogo, de um segundo.
local relogio = PLATFORM == "WIN32_STEAM" and os.clock or function() return TheSim:GetRealTime() / 1000 end
local ultimo = relogio()
local vindo = type(Settings.client_turbo) == "table" and Settings.client_turbo or nil

function C.marcar(parte)
    local agora = relogio()
    C.partes[parte] = (C.partes[parte] or 0) + agora - ultimo
    ultimo = agora
end

local function onde()
    if TheWorld ~= nil then return TheWorld:HasTag("cave") and "cavernas" or "superficie" end
    return "menu"
end

function C.comecar()
    if vindo ~= nil then
        C.partes = vindo.partes
        C.partes.recomecar = (C.partes.recomecar or 0) + ultimo - vindo.agora
    else
        C.partes.recomecar = ultimo -- o jogo acabou de abrir
    end
    local recomecar = SimReset
    SimReset = function(p, ...)
        p = p or {}
        local agora = relogio()
        if C.chegou then
            p.client_turbo = { de = C.chegou, inicio = agora, agora = agora, partes = {} }
        else
            C.marcar("resto")
            p.client_turbo = { de = vindo and vindo.de or "fora", inicio = vindo and vindo.inicio or 0, agora = agora, partes = C.partes }
        end
        return recomecar(p, ...)
    end
end

-- Chegou a um lugar em que dá para jogar ou clicar.
function C.chegar()
    if C.chegou then return end
    C.marcar("resto")
    C.chegou = onde()
    local t = { de = vindo and vindo.de or "fora", para = C.chegou, total = relogio() - (vindo and vindo.inicio or 0), partes = C.partes, versao = C.versao, ligado = C.ligado }
    TheSim:GetPersistentString(GUARDADO, function(ok, s)
        local certo, l = pcall(json.decode, ok and s or "[]")
        if not certo or type(l) ~= "table" then l = {} end
        table.insert(l, 1, t)
        for i = #l, QUANTOS + 1, -1 do l[i] = nil end
        TheSim:SetPersistentString(GUARDADO, json.encode(l), false)
    end)
    C.ultimo = t
    local s = {}
    for _, parte in ipairs({ "recomecar", "mods", "guia", "comuns", "prefabs", "texturas", "resto" }) do
        s[#s + 1] = ("%s %.1f"):format(parte, C.partes[parte] or 0)
    end
    return ("%s > %s: %.1f s (%s)"):format(t.de, t.para, t.total, table.concat(s, ", "))
end

-- quantos segundos levou o último carregamento; nil se ainda não houve nenhum
function C.anterior() return C.ultimo ~= nil and C.ultimo.total or nil end

return C
