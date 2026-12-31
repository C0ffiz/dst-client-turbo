-- O guia de arquivos: quais nomes que o jogo procura são arquivos do próprio jogo, e quais deles cada mod troca.
--
-- Para usar um arquivo, o jogo pergunta em cada mod ligado se ele tem um com aquele nome, e só depois usa o seu. São mais de
-- dez mil nomes vezes dezenas de mods, e ele começa do zero sempre que passa pelo menu. A resposta só muda se mudar o jogo,
-- a versão do mod ou, num mod sem versão conferida pela Klei, a pasta dele. É isso que o guia guarda.
--
-- Três tipos de pasta:
--   fixa   mod com a lista de arquivos (manifesto) que o jogo faz por versão. A resposta vale enquanto a versão for a mesma.
--   data   pasta de mods sem manifesto. A data de cada subpasta muda quando entra ou sai um arquivo dela.
--   real   sem manifesto e sem data (alguns mods da Oficina). O guia não responde por ela: é perguntada sempre.
--
-- Aqui não há nada do jogo: tudo que vem dele entra pelos argumentos, e os testes rodam fora dele.
local Guia = {}
Guia.FORMATO = 1
local PASTAS = 300 -- mods lembrados; os que ficaram mais tempo sem uso saem
local pairs, ipairs, tonumber, tostring, type = pairs, ipairs, tonumber, tostring, type
local concat, sort = table.concat, table.sort

-- O caminho que o jogo monta para um arquivo dele (util.lua: softresolvefilepath_internal).
function Guia.caminho(nome)
    return (nome:gsub("^/", ""):gsub("\\", "/"))
end

local function subpasta(nome)
    return Guia.caminho(nome):match("^(.*)/[^/]*$") or ""
end

function Guia.serve(nome)
    return type(nome) == "string" and nome ~= "" and not nome:find("[%c]") and not nome:find("..", 1, true)
end

function Guia.novo(jogo)
    return { jogo = tostring(jogo), nomes = {}, indice = {}, pastas = {}, uso = 0, mudou = false }
end

-- pastas[chave] = { ate = quantos nomes já foram conferidos nela, tem = { [n] = true }, uso = n, datas = { [subpasta] = data } }

function Guia.escrever(g)
    local s = { ("%d\t%s\t%d\t%d"):format(Guia.FORMATO, g.jogo, #g.nomes, g.uso) }
    for i, nome in ipairs(g.nomes) do s[i + 1] = nome end
    local chaves = {}
    for chave in pairs(g.pastas) do chaves[#chaves + 1] = chave end
    sort(chaves, function(a, b)
        local x, y = g.pastas[a].uso, g.pastas[b].uso
        if x ~= y then return x > y end
        return a < b
    end)
    for i = 1, #chaves <= PASTAS and #chaves or PASTAS do
        local p, tem, datas = g.pastas[chaves[i]], {}, {}
        for n in pairs(p.tem) do tem[#tem + 1] = n end
        sort(tem)
        for d, quando in pairs(p.datas or {}) do datas[#datas + 1] = d .. "=" .. quando end
        sort(datas)
        s[#s + 1] = concat({ chaves[i], p.ate, p.uso, concat(tem, ","), p.datas and "data" or "fixa", concat(datas, "|") }, "\t")
    end
    s[#s + 1] = "fim"
    return concat(s, "\n")
end

-- Qualquer coisa estranha devolve nil, e o guia recomeça vazio.
function Guia.ler(texto, jogo)
    if type(texto) ~= "string" or texto:sub(-4) ~= "\nfim" then return nil end
    local g, total, n = nil, 0, 0
    for linha in texto:gmatch("[^\n]+") do
        n = n + 1
        if g == nil then
            local formato, versao, quantos, uso = linha:match("^(%d+)\t([^\t]*)\t(%d+)\t(%d+)$")
            if tonumber(formato) ~= Guia.FORMATO or versao ~= tostring(jogo) then return nil end
            g, total = Guia.novo(jogo), tonumber(quantos)
            g.uso = tonumber(uso)
        elseif n <= total + 1 then
            if not Guia.serve(linha) or g.indice[linha] then return nil end
            g.nomes[n - 1] = linha
            g.indice[linha] = n - 1
        elseif linha ~= "fim" then
            local chave, ate, uso, tem, tipo, datas = linha:match("^([^\t]+)\t(%d+)\t(%d+)\t([%d,]*)\t(%a+)\t([^\t]*)$")
            ate = tonumber(ate)
            if chave == nil or ate > total then return nil end
            local p = { ate = ate, uso = tonumber(uso), tem = {} }
            for i in tem:gmatch("%d+") do p.tem[tonumber(i)] = true end
            if tipo == "data" then
                p.datas = {}
                for d, quando in datas:gmatch("([^|]*)=([^|=]+)") do p.datas[d] = quando end
            end
            g.pastas[chave] = p
        end
    end
    if g == nil or #g.nomes ~= total then return nil end
    return g
end

-- Põe o guia em dia com os mods ligados agora.
--   pastas = { { chave =, caminho = "../mods/x/", manifesto =, tipo = "fixa" | "data" | "real" } }
--   existe(arquivo, manifesto, nome) = o arquivo está lá?        data(pasta) = a data dela, ou nil se não existe
-- Devolve os nomes que nenhuma pasta fixa ou com data troca, as pastas que têm de ser perguntadas e quantas perguntas fez.
function Guia.conferir(g, pastas, existe, data)
    local conhecidos, reais, feitas, nomes = {}, {}, 0, g.nomes
    for _, nome in ipairs(nomes) do conhecidos[nome] = true end
    g.uso = g.uso + 1
    local subpastas -- [subpasta] = nomes dela, só se alguém precisar
    for _, pasta in ipairs(pastas) do
        if pasta.tipo == "real" then
            reais[#reais + 1] = pasta
        else
            local p = g.pastas[pasta.chave]
            if p == nil or (p.datas ~= nil) ~= (pasta.tipo == "data") then
                p = { ate = 0, tem = {}, uso = 0, datas = pasta.tipo == "data" and {} or nil }
                g.pastas[pasta.chave] = p
            end
            p.uso = g.uso
            local function perguntar(i)
                feitas = feitas + 1
                p.tem[i] = existe(pasta.caminho .. Guia.caminho(nomes[i]), pasta.manifesto, nomes[i]) and true or nil
            end
            if pasta.tipo == "fixa" then
                if p.ate < #nomes then
                    for i = p.ate + 1, #nomes do perguntar(i) end
                    g.mudou = true
                end
            else
                if subpastas == nil then
                    subpastas = {}
                    for i, nome in ipairs(nomes) do
                        local d = subpasta(nome)
                        local l = subpastas[d]
                        if l == nil then l = {} subpastas[d] = l end
                        l[#l + 1] = i
                    end
                end
                for d, lista in pairs(subpastas) do
                    local quando = data(d == "" and pasta.caminho:gsub("/$", "") or pasta.caminho .. d) or "-"
                    local antes = p.datas[d]
                    if quando == "-" then
                        if antes ~= "-" then for _, i in ipairs(lista) do p.tem[i] = nil end end
                    else
                        for _, i in ipairs(lista) do if quando ~= antes or i > p.ate then perguntar(i) end end
                    end
                    if quando ~= antes then
                        p.datas[d] = quando
                        g.mudou = true
                    end
                end
                if p.ate < #nomes then g.mudou = true end
            end
            p.ate = #nomes
            for i in pairs(p.tem) do conhecidos[nomes[i]] = nil end
        end
    end
    return conhecidos, reais, feitas
end

-- Guarda nomes que o jogo procurou em todas as pastas de agora e achou só na dele. Quantos eram novos?
-- As pastas de agora ficam em dia sem perguntar nada: a procura do jogo já perguntou. Só as subpastas novas pedem a data.
function Guia.aprender(g, lista, pastas, data)
    local novos, antes = 0, #g.nomes
    for _, nome in ipairs(lista) do
        if Guia.serve(nome) and g.indice[nome] == nil then
            g.nomes[#g.nomes + 1] = nome
            g.indice[nome] = #g.nomes
            novos = novos + 1
        end
    end
    if novos == 0 then return 0 end
    for _, pasta in ipairs(pastas) do
        local p = pasta.tipo ~= "real" and g.pastas[pasta.chave] or nil
        if p ~= nil and p.ate == antes then
            if p.datas ~= nil then
                for i = antes + 1, #g.nomes do
                    local d = subpasta(g.nomes[i])
                    if p.datas[d] == nil then p.datas[d] = data(d == "" and pasta.caminho:gsub("/$", "") or pasta.caminho .. d) or "-" end
                end
            end
            p.ate = #g.nomes
        end
    end
    g.mudou = true
    return novos
end

return Guia
