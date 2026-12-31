-- Prova do guia fora do jogo: compara, em milhares de mudanças ao acaso, a resposta dele com a procura completa.
-- Uso, na raiz do repositório: lua5.1 tests/guia.lua   (ou luajit)
package.path = "scripts/?.lua;" .. package.path
local Guia = require("client_turbo/guia")
local semente = tonumber((arg or {})[1]) or 1
math.randomseed(semente)
local R = math.random

local function sorteio(l) return l[R(#l)] end
local dirs = { "", "anim/", "anim/dynamic/", "images/", "images/hud/", "scripts/prefabs/", "sound/" }
local function nome() return sorteio(dirs) .. "a" .. R(60) .. (R(9) == 1 and "\\b" or "") .. ".zip" end

local base, mods, relogio = {}, {}, 0
for _ = 1, 150 do base[Guia.caminho(nome())] = true end

local function novo_mod(id)
    local tipo = sorteio({ "fixa", "fixa", "fixa", "data", "data", "real" })
    local m = { id = id, tipo = tipo, versao = 1, arquivos = {}, datas = {} }
    for _ = 1, R(0, 6) do m.arquivos[Guia.caminho(nome())] = true end
    return m
end
local function tocar(m, arquivo) relogio = relogio + 1 m.datas[arquivo:match("^(.*)/[^/]*$") or ""] = ("%x"):format(relogio) end
for i = 1, 12 do mods[i] = novo_mod("m" .. i) for a in pairs(mods[i].arquivos) do tocar(mods[i], a) end end

local perguntas
local function achar_mod(caminho) for _, m in ipairs(mods) do if "../mods/" .. m.id .. "/" == caminho then return m end end end
local function existe(arquivo)
    perguntas = perguntas + 1
    local id, resto = arquivo:match("^%.%./mods/([^/]+)/(.*)$")
    if id == nil then return base[arquivo] end
    return achar_mod("../mods/" .. id .. "/").arquivos[resto] == true
end
local function data(pasta)
    local id, d = pasta:match("^%.%./mods/([^/]+)/?(.*)$")
    return achar_mod("../mods/" .. id .. "/").datas[d]
end
-- a procura do jogo: do último mod para o primeiro, e no fim o arquivo dele
local function procurar(pastas, n)
    local c = Guia.caminho(n)
    for i = #pastas, 1, -1 do if achar_mod(pastas[i].caminho).arquivos[c] then return pastas[i].caminho .. c end end
    return base[c] and c or nil
end

local texto, certos, atalhos, economia = nil, 0, 0, 0
for volta = 1, 3000 do
    -- alguém mexe em alguma coisa entre um carregamento e outro
    local q = R(10)
    local m = sorteio(mods)
    if q <= 3 then -- versão nova da Oficina, com arquivos a mais e a menos
        m.versao = m.versao + 1
        for a in pairs(m.arquivos) do if R(3) == 1 then m.arquivos[a] = nil tocar(m, a) end end
        local a = Guia.caminho(nome()) m.arquivos[a] = true tocar(m, a)
    elseif q == 4 and m.tipo ~= "fixa" then -- mexida na pasta sem mudar a versão
        local a = next(m.arquivos)
        if a and R(2) == 1 then m.arquivos[a] = nil tocar(m, a) else a = Guia.caminho(nome()) m.arquivos[a] = true tocar(m, a) end
    elseif q == 5 and R(40) == 1 then -- o jogo atualizou
        texto = Guia.ler(texto, "outra") and "erro" or nil
        base = {}
        for _ = 1, 150 do base[Guia.caminho(nome())] = true end
    end
    -- mods ligados desta vez, em qualquer ordem
    local pastas = {}
    for _, x in ipairs(mods) do
        if R(4) > 1 then table.insert(pastas, R(#pastas + 1), { caminho = "../mods/" .. x.id .. "/", tipo = x.tipo, manifesto = x.tipo == "fixa" and x.id or nil, chave = x.id .. (x.tipo == "fixa" and "@" .. x.versao or "@pasta") }) end
    end
    local g = Guia.ler(texto, "770015") or Guia.novo("770015")
    perguntas = 0
    local conhecidos, reais, feitas = Guia.conferir(g, pastas, existe, data)
    assert(feitas == perguntas)
    economia = economia + perguntas
    local achados = {}
    for _ = 1, 40 do
        local n = nome()
        local certo = procurar(pastas, n)
        if conhecidos[n] then
            local r = Guia.caminho(n)
            for _, p in ipairs(reais) do if existe(p.caminho .. r) then r = nil break end end
            if r then
                assert(r == certo, ("volta %d: %s devia ser %s"):format(volta, n, tostring(certo)))
                atalhos = atalhos + 1
            end
        end
        if certo == Guia.caminho(n) then achados[#achados + 1] = n end
        certos = certos + 1
    end
    Guia.aprender(g, achados, pastas, data)
    if g.mudou then
        texto = Guia.escrever(g)
        local h = assert(Guia.ler(texto, "770015"), "não leu o que escreveu")
        assert(Guia.escrever(h) == texto, "ler e escrever não batem")
        if volta % 50 == 0 then -- arquivo estragado: ou recomeça vazio, ou é o mesmo
            local corte = R(#texto - 1)
            assert(Guia.ler(texto:sub(1, corte), "770015") == nil, "aceitou um arquivo cortado")
        end
    end
end
assert(Guia.ler(nil, "1") == nil and Guia.ler("", "1") == nil and Guia.ler("lixo\nfim", "1") == nil)
print(("ok: %d procuras, %d pelo guia, nenhuma diferente (semente %d)"):format(certos, atalhos, semente))
