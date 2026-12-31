-- Os textos da página "Meu PC", no idioma do jogo. Os do resto do menu são os da tela, em painel/textos.
local idioma = require("client_turbo/painel/textos").idioma
local T = {}
for k, v in pairs(require("client_turbo/textos/en")) do T[k] = v end
if idioma ~= "en" then
    for k, v in pairs(require("client_turbo/textos/" .. idioma)) do T[k] = v end
end
return T
