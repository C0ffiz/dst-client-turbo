-- Nenhum texto pode passar do espaço dele, em nenhum idioma. Roda uma vez por idioma do jogo.
local H = assert(loadstring(HOST.read("../mods/dst-client-turbo/tests/apoio.lua"), "apoio.lua"))()

T.test("tudo cabe, com e sem o motor", function()
    for i, motor in ipairs({ "nada", "metade", "inteiro" }) do
        H.motor(motor)
        H.menu.abrir()
        H.passar()
        for aba = 1, i == 3 and 4 or 1 do
            H.aba(aba)
            H.cabe(H.tela(), motor .. ", aba " .. aba)
            for _, l in ipairs(H.tela().linhas) do
                l:SetFocus()
                H.cabe(H.tela(), motor .. ", aba " .. aba .. ", dica")
                for _ = 1, aba == 1 and l.giro ~= nil and l.giro.enabled ~= false and #l.giro.options or 0 do
                    l.giro:Next()
                    H.cabe(l, motor .. ", escolha")
                end
            end
            for n, b in ipairs(H.tela().abas.menu.items) do
                local r = ENGINE.rec_of(b.text)
                T.ok(HOST.text_width(tostring(r.font), r.tsize, r.text) <= 158, "aba " .. n .. " larga demais: " .. r.text)
            end
        end
        if motor == "nada" then
            H.aba(1)
            H.tela().linhas[#H.tela().linhas].onclick()
            H.passar()
            H.cabe(H.tela(), "aviso")
            shot("cliente-aviso-" .. (LOC.GetLocaleCode() or "en"))
            H.tela().buttons[2].cb()
        end
        H.aba(1)
        shot("cliente-" .. (LOC.GetLocaleCode() or "en") .. "-" .. motor)
        H.tela():Fechar()
        H.passar()
    end
end)

T.test("cada idioma tem os mesmos textos do inglês", function()
    local en = require("client_turbo/textos/en")
    for _, c in ipairs({ "pt", "es", "fr", "de", "it", "pl", "ru", "ko", "zh", "zht" }) do
        local t = require("client_turbo/textos/" .. c)
        for k, v in pairs(en) do
            T.ok(t[k] ~= nil, c .. " sem " .. k)
            if type(v) == "string" then
                local function trocas(s) local r = {} for x in s:gsub("%%%%", ""):gmatch("%%%a") do r[#r + 1] = x end return table.concat(r) end
                T.eq(trocas(t[k]), trocas(v))
            end
        end
    end
end)

T.test("nenhum erro escondido", H.sem_erros)
