-- Os dois mods no mesmo jogo: um ícone, um menu, e as escolhas num lugar só.
LIGAR = { ["dst-client-turbo"] = true, ["otimizador-servidor"] = true }
local H = assert(loadstring(HOST.read("../mods/dst-client-turbo/tests/apoio.lua"), "apoio.lua"))()
local S = require("painel_servidor/cliente")

local function responder(info)
    S.estado(json.encode({ versao = "1", admin = true, caverna = false, opcoes = { juntar_itens = true, leve = true, salvar_sem_travar = true },
        info = info or { sistema = "windows", motor = "1.3.0", medidor = true, rede = 60, aos_poucos = true, cliente = true } }))
    H.passar()
end

T.test("no menu principal o do servidor não aparece: o ícone é o nosso", function()
    T.ok(H.menu.botao ~= nil, "sem ícone")
    H.menu.botao.onclick()
    H.passar()
    H.aba(2)
    H.tela():Fechar()
    H.passar()
end)

T.test("no mundo aparece um ícone só, o do servidor", function()
    H.motor("inteiro")
    H.no_mundo()
    H.passar(2)
    T.ok(H.menu.icone == nil, "o nosso apareceu antes da resposta")
    responder()
    H.passar(25)
    T.ok(S.icone ~= nil, "sem o do servidor")
    T.ok(H.menu.icone == nil, "dois ícones")
end)

T.test("a nossa página entra no menu dele, sem repetir o que ele já tem", function()
    H.menu.abrir() -- /turbo abre o menu que existir
    H.passar()
    T.eq(H.tela(), S.tela)
    T.eq(table.concat(H.abas(), ","), "Para mim,Mundo,Tela,Mods,Meu PC,Servidor,Para todos")
    shot("juntos-mim")
    H.aba(5)
    H.passar()
    H.linha("Limite de FPS").giro:Next()
    T.eq(H.pedidos[#H.pedidos], -1)
    T.ok(not H.mostra(H.tela(), "Medidor na tela"), "repetiu o medidor")
    H.cabe(H.tela(), "Meu PC no menu do servidor")
    shot("juntos-meu-pc")
    H.aba(6)
    T.ok(H.mostra(H.tela(), "Mod de cliente") and not H.mostra(H.tela(), "Como ativar"), "devia constar como ligado")
    T.ok(H.mostra(H.tela(), "Aos poucos"), "salvar")
    shot("juntos-servidor")
    H.aba(7)
    H.aba(1)
end)

T.test("uma mudança no meio não perde a página aberta", function()
    H.aba(5)
    responder()
    T.eq(H.tela().atual, "meu_pc")
    S.estado(json.encode({ versao = "1", admin = false, caverna = false, opcoes = { leve = true }, info = { cliente = true } })) -- deixou de ser administrador
    H.passar()
    T.eq(H.tela().atual, "meu_pc")
    T.eq(#H.abas(), 6)
    H.tela():Fechar()
    H.passar()
end)

T.test("a escolha de gráficos feita num vale no outro", function()
    S.escolher_preset("minimo")
    T.eq(H.guardado("painel_servidor").graficos.neve, 0)
end)

T.test("servidor com o menu desligado pelo dono: aparece o nosso, inteiro", function()
    H.no_mundo()
    H.passar(25)
    T.ok(S.icone == nil and H.menu.icone ~= nil, "devia ser o nosso")
    H.menu.abrir()
    H.passar()
    T.eq(#H.abas(), 4)
    H.tela():Fechar()
    H.passar()
end)

T.test("mod do servidor antigo, sem lugar para a nossa página: os dois ícones, sem repetir gráficos nem mods", function()
    local abas = S.abas
    S.abas = nil
    H.no_mundo()
    H.passar(1)
    T.ok(H.menu.icone ~= nil, "sem o nosso")
    H.menu.abrir()
    H.passar()
    T.eq(table.concat(H.abas(), ","), "Meu PC")
    H.tela():Fechar()
    S.abas = abas
end)

T.test("nenhum erro escondido", H.sem_erros)
