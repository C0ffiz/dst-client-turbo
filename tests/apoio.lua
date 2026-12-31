-- Menu, mundo, HUD e motor de mentira para os testes das telas. LIGAR = os mods ligados nesta bancada.
local H = { mouse = { x = 640, y = 300 }, opcoes = {} }
local AQUI = "dst-client-turbo"

function H.textos(raiz, out)
    out = out or {}
    if raiz.shown == false then return out end
    if raiz.GetString ~= nil and raiz:GetString() ~= "" then out[#out + 1] = raiz:GetString() end
    for _, c in pairs(raiz.children or {}) do H.textos(c, out) end
    return out
end
function H.mostra(raiz, trecho)
    for _, t in ipairs(H.textos(raiz)) do if t:find(trecho, 1, true) then return true end end
    return false
end

-- as funções que um mod pôs numa classe do jogo, da mais nova para a mais velha
function H.ganchos(pacote, mod)
    local ctor, r = require(pacote)._ctor, {}
    while ctor ~= nil do
        local up = {}
        for i = 1, 10 do
            local nome, v = debug.getupvalue(ctor, i)
            if nome ~= nil then up[nome] = v end
        end
        if up.postfn == nil then break end
        if debug.getinfo(up.postfn, "S").source:find(mod, 1, true) then r[#r + 1] = up.postfn end
        ctor = up.constructor
    end
    return r
end

DynamicShadow = DynamicShadow ~= nil and DynamicShadow.SetSize ~= nil and DynamicShadow or { SetSize = function() end, Enable = function() end }
ENGINE.is_client = true
boot_game({ enabled = LIGAR or { [AQUI] = true } })
for _, n in ipairs({ "Bloom", "Distort", "ZoomBlur", "Lunacy" }) do PostProcessorEffects[n] = n end
json = require("json")
require("widgets/widget").GetWorldScale = function() error("O JOGO FECHARIA: o programa não tem GetWorldScale") end
open_menu()
local sim, net = getmetatable(TheSim).__index, getmetatable(TheNet).__index
sim.GetPosition = function() return H.mouse.x, H.mouse.y end
sim.GetSetting = function(_, s, k) return H.opcoes[s .. "." .. k] end
sim.SetSetting = function(_, s, k, v) H.opcoes[s .. "." .. k] = v end
net.GetAveragePing = function() return 38 end
net.SendModRPCToServer = function() end
VisitURL = function(url) H.site = url end
require("widgets/mapcontrols").RefreshTooltips = function() end

H.T = rawget(_G, "CLIENT_TURBO")
H.menu = H.T.menu

-- motor: "nada", "metade" ou "inteiro"
function H.motor(como)
    H.pedidos = {}
    if como == "nada" then rawset(_G, "starvejit", nil) return end
    local s = { fps_installed = como == "inteiro", fps_env_locked = false, target_fps = 60, monitor_hz = 144, tween_installed = como == "inteiro", tween_env_locked = false, tween_yielded = false, tween_mode = "auto" }
    H.estado = s
    rawset(_G, "starvejit", { version = "StarveJIT 1.3.0", conflict_dlls = como == "metade" and "dinput8.dll, version.dll" or "",
        client_fps_status = function() return s end,
        set_target_fps = function(v) H.pedidos[#H.pedidos + 1] = v s.target_fps = v return true, v end,
        set_anim_tween = function(v) H.pedidos[#H.pedidos + 1] = v s.tween_mode = v return true, v end })
end

local function ent(prefab, tags)
    local inst = CreateEntity(prefab)
    inst.entity:AddTransform()
    inst.prefab = prefab
    for _, t in ipairs(tags or {}) do inst:AddTag(t) end
    return inst
end

function H.no_mundo()
    local Screen, Widget = require("widgets/screen"), require("widgets/widget")
    TheWorld = ent("world")
    TheWorld.state = TheWorld.state or { cycles = 11, phase = "day" }
    ThePlayer = ent("wilson", { "player" })
    ThePlayer.userid = "KU_teste"
    H.hud = Screen("HUD")
    TheFrontEnd:PushScreen(H.hud)
    ThePlayer.HUD = H.hud
    local c = H.hud:AddChild(Widget("Controls"))
    H.hud.controls, c.owner = c, ThePlayer
    local canto = c:AddChild(Widget("bottomright"))
    canto:SetHAnchor(ANCHOR_RIGHT)
    canto:SetVAnchor(ANCHOR_BOTTOM)
    c.bottomright_root = canto:AddChild(Widget("br_scale_root"))
    H.controles = c
    for _, mod in ipairs({ "otimizador-servidor", AQUI }) do
        for _, f in ipairs(H.ganchos("widgets/controls", mod)) do f(c) end
    end
    H.passar(.2)
end

function H.passar(t) ENGINE.advance(t or .1) end
function H.tela() return TheFrontEnd:GetActiveScreen() end
function H.aba(i) H.tela().abas.menu.items[i].onclick() end
function H.abas() local r = {} for _, b in ipairs(H.tela().abas.menu.items) do r[#r + 1] = b:GetText() end return r end
function H.linha(nome)
    for _, l in ipairs(H.tela().linhas) do if l.nome ~= nil and l.nome:GetString():find(nome, 1, true) then return l end end
    error("sem a linha " .. nome .. "; há: " .. table.concat(H.textos(H.tela()), " | "), 2)
end
function H.guardado(nome)
    local r
    TheSim:GetPersistentString(nome, function(ok, s) r = ok and s or nil end)
    return r ~= nil and r ~= "" and json.decode(r) or nil
end
function H.sem_erros()
    for _, l in ipairs(T.log) do
        if l:find("[Painel] ERRO", 1, true) or l:find("[Turbo] ERRO", 1, true) then error(l, 2) end
    end
end

-- Nenhum texto pode passar do espaço dele.
function H.cabe(raiz, onde)
    if raiz.shown == false then return end
    local r = ENGINE.rec_of(raiz)
    if r ~= nil and r.kind == "text" and r.rw ~= nil and r.text ~= "" then
        local w = 0
        for l in (r.text .. "\n"):gmatch("([^\n]*)\n") do w = math.max(w, HOST.text_width(tostring(r.font), r.tsize, l)) end
        if r.wrap then T.ok(math.ceil(w / r.rw) * r.tsize <= r.rh + 2, onde .. ": não cabe em " .. r.rh .. ": " .. r.text)
        else T.ok(w <= r.rw + 1, onde .. ": passa " .. math.floor(w - r.rw) .. ": " .. r.text) end
    end
    for _, c in pairs(raiz.children or {}) do H.cabe(c, onde) end
end

return H
