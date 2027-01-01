-- Pergunta à Steam pela versão nova deste mod, no menu. O jogo só acompanha os mods enviados pelo programa da Klei, e este foi
-- enviado de outro jeito: sem isto, a versão nova só viria quando a Steam percebesse. Se não houver uma, nada é baixado.
-- Ela vale na próxima vez que os mods carregarem.
local NO_MENU = { "client_turbo/painel/tela", "client_turbo/painel/mods" } -- o que só se lê ao abrir o menu do mod

return function(pasta)
    if TheWorld ~= nil or not IsWorkshopMod(pasta) or not TheSim:IsLoggedOn() then return false end
    -- a Steam troca os arquivos com o jogo aberto: o que falta ler é lido antes, para não misturar duas versões
    for _, arquivo in ipairs(NO_MENU) do require(arquivo) end
    TheSim:UpdateWorkshopMod(pasta)
    return true
end
