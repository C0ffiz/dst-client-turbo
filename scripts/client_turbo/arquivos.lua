-- Liga o guia ao jogo: responde às procuras de arquivos e de scripts que ele já conhece, e aprende com as que o jogo fizer.
-- O que o guia não sabe segue o caminho normal do jogo.
local Guia = require("client_turbo/guia")

local GUARDADO = "client_turbo_arquivos"
local HERDADA = 500 -- lista do jogo maior que isto antes dos prefabs: veio do mundo anterior (superfície e cavernas)

local A = { ligado = false, atalhos = 0, atalhos_scripts = 0, perguntas = 0, novos = 0 }

local TheSim, package, debug = TheSim, package, debug
local existe, abrir_script
local g, conhecidos, reais, pastas, lista, cedo, herdada, caminhos, quantas
local scripts = {} -- os que o jogo procurou em todos os mods e achou no dele

local function pasta_data(p) return TheSim:GetFileModificationTime(p) end

-- A lista de arquivos achados do próprio jogo (util.lua). Sem ela não há o que fazer.
local function achar_lista()
    for i = 1, 5 do
        local nome, v = debug.getupvalue(GetMemoizedFilePaths, i)
        if nome == "memoizedFilePaths" and type(v) == "table" then return v end
    end
end

-- As pastas em que o jogo procura agora, menos a dele. Devolve nil se a dele não for a última.
local function achar_pastas()
    local versoes, l = {}, {}
    for _, mod in ipairs(ModManager.mods or {}) do versoes[mod.modname] = tostring(mod.modinfo and mod.modinfo.version) end
    for i, entrada in ipairs(package.assetpath) do
        if i == 1 then
            if entrada.path ~= "" then return nil end
        else
            local caminho = (entrada.path:gsub("\\", "/"))
            local nome = caminho:match("^" .. MODS_ROOT:gsub("%p", "%%%0") .. "([^/]+)/$")
            local p = { caminho = caminho, manifesto = entrada.manifest, tipo = "real", nome = nome }
            if nome ~= nil and versoes[nome] ~= nil and not nome:find("[%c|]") then
                if entrada.manifest ~= nil then
                    p.tipo, p.chave = "fixa", entrada.manifest .. "@" .. versoes[nome]:gsub("%c", " ")
                elseif pasta_data((caminho:gsub("/$", ""))) ~= nil then
                    p.tipo, p.chave = "data", nome .. "@pasta"
                end
            end
            l[#l + 1] = p
        end
    end
    return l
end

-- Os scripts são procurados em package.path. O atalho só vale enquanto ele tiver exatamente as mesmas pastas.
local function conferir_caminhos()
    local tem, falta = {}, 0
    for _, p in ipairs(pastas) do tem[p.caminho .. "scripts/?.lua"] = true falta = falta + 1 end
    local do_jogo = {}
    for c in package.path:gmatch("[^;]+") do
        c = c:gsub("\\", "/")
        if tem[c] then
            tem[c], falta = nil, falta - 1
            if #do_jogo > 0 then return nil end -- um mod depois do jogo: ordem que não conhecemos
        else
            do_jogo[#do_jogo + 1] = c
        end
    end
    if falta ~= 0 or do_jogo[1] ~= "scripts/?.lua" then return nil end
    return package.path
end

local function em_pasta_real(nome)
    if reais[1] == nil then return false end
    local arquivo = Guia.caminho(nome)
    for i = #reais, 1, -1 do
        if existe(reais[i].caminho .. arquivo, reais[i].manifesto, nome) then return true end
    end
    return false
end

-- nil = não sei, procure do jeito normal
local function responder(nome, procurar, primeiro)
    if primeiro or not conhecidos[nome] or #package.assetpath ~= quantas or em_pasta_real(nome) then return nil end -- na tela de criar mundo, o jogo põe mais uma pasta
    A.atalhos = A.atalhos + 1
    return Guia.caminho(nome)
end

-- Se outro mod trocou a função, é ela que vale: não entramos na frente.
local function e_do_jogo(f, arquivo)
    return type(f) == "function" and debug.getinfo(f, "S").source:sub(-#arquivo) == arquivo
end

local function trocar_procuras()
    local achar, achar_leve, achar_sem_guardar = resolvefilepath, resolvefilepath_soft, softresolvefilepath
    if e_do_jogo(achar, "scripts/util.lua") then
        resolvefilepath = function(nome, procurar, primeiro)
            local r = lista[nome] or responder(nome, procurar, primeiro)
            if r then lista[nome] = r return r end
            return achar(nome, procurar, primeiro)
        end
    end
    if e_do_jogo(achar_leve, "scripts/util.lua") then
        resolvefilepath_soft = function(nome, procurar, primeiro)
            local r = lista[nome] or responder(nome, procurar, primeiro)
            if r then lista[nome] = r return r end
            return achar_leve(nome, procurar, primeiro)
        end
    end
    if e_do_jogo(achar_sem_guardar, "scripts/util.lua") then
        softresolvefilepath = function(nome, procurar, primeiro)
            return lista[nome] or responder(nome, procurar, primeiro) or achar_sem_guardar(nome, procurar, primeiro)
        end
    end

    -- main.lua põe a procura de scripts dele em package.loaders[2] e em loadfile
    local procurar_script, procurar_arquivo = package.loaders[2], loadfile
    local function atalho(modulo)
        if caminhos == nil or package.path ~= caminhos then return nil end
        local nome = "scripts/" .. modulo:gsub("[%.\\]", "/") .. ".lua"
        if not conhecidos[nome] or em_pasta_real(nome) then return nil end
        local r = abrir_script(nome, nil, nome)
        if r then
            RequiredFilesForReload[nome] = TheSim:GetFileModificationTime(nome)
            A.atalhos_scripts = A.atalhos_scripts + 1
        end
        return r
    end
    -- O programa dá ao script o nome do arquivo de onde ele saiu. Se é o do jogo, nenhum mod tinha um.
    local function aprender(modulo, r)
        if type(r) ~= "function" or caminhos == nil or package.path ~= caminhos then return r end
        local nome = "scripts/" .. modulo:gsub("[%.\\]", "/") .. ".lua"
        local origem = debug.getinfo(r, "S").source
        if origem == nome or origem == "@" .. nome then scripts[nome] = true end
        return r
    end
    if not e_do_jogo(procurar_script, "scripts/main.lua") or not e_do_jogo(procurar_arquivo, "scripts/main.lua") then return end
    package.loaders[2] = function(modulo, ...) return atalho(modulo) or aprender(modulo, procurar_script(modulo, ...)) end
    loadfile = function(arquivo, ...)
        if type(arquivo) ~= "string" then return procurar_arquivo(arquivo, ...) end
        local modulo = arquivo:gsub(".lua", ""):gsub("scripts/", "") -- como em main.lua
        return atalho(modulo) or aprender(modulo, procurar_arquivo(arquivo, ...))
    end
end

-- Com todos os mods já carregados, antes do primeiro prefab.
function A.comecar()
    existe, abrir_script = kleifileexists, kleiloadlua
    lista = achar_lista()
    pastas = lista ~= nil and type(package.assetpath) == "table" and achar_pastas() or nil
    if pastas == nil then return "o jogo mudou o jeito de procurar arquivos" end
    local texto
    TheSim:GetPersistentString(GUARDADO, function(ok, s) texto = ok and s or nil end)
    g = Guia.ler(texto, APP_VERSION) or Guia.novo(APP_VERSION)
    -- O que foi procurado até aqui não passou por todos os mods: não serve para aprender.
    cedo = {}
    local n = 0
    for nome in pairs(lista) do cedo[nome] = true n = n + 1 end
    herdada = n > HERDADA
    caminhos, quantas = conferir_caminhos(), #package.assetpath
    conhecidos, reais, A.perguntas = Guia.conferir(g, pastas, existe, pasta_data)
    trocar_procuras()
    A.ligado = true
end

-- Com tudo carregado.
function A.terminar()
    if not A.ligado then return end
    local achados = {}
    if not herdada then
        for nome, arquivo in pairs(lista) do
            if not cedo[nome] and arquivo == Guia.caminho(nome) then achados[#achados + 1] = nome end
        end
    end
    for nome in pairs(scripts) do achados[#achados + 1] = nome end
    table.sort(achados)
    A.novos = Guia.aprender(g, achados, pastas, pasta_data)
    if g.mudou then
        TheSim:SetPersistentString(GUARDADO, Guia.escrever(g), true)
        g.mudou = false
    end
end

function A.resumo()
    return ("%d nomes no guia, %d novos; %d atalhos, %d de scripts; %d conferidos; %d mods, %d sem data"):format(g and #g.nomes or 0, A.novos, A.atalhos, A.atalhos_scripts, A.perguntas, pastas and #pastas or 0, reais and #reais or 0)
end

return A
