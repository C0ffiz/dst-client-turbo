-- Mod de cliente: roda desde o menu, em qualquer servidor, e só mexe no jogo de quem instalou.
--   scripts/client_turbo/guia.lua        o que já se sabe sobre onde estão os arquivos (sem nada do jogo; testado fora dele)
--   scripts/client_turbo/arquivos.lua    liga o guia às procuras do jogo
--   scripts/client_turbo/cronometro.lua  quanto demora cada parte de um carregamento
-- Um erro nosso vira uma linha no registro; o jogo segue do jeito normal.
local G = GLOBAL
if G.TheNet:IsDedicated() or G.rawget(G, "CLIENT_TURBO") ~= nil then return end

local function escrever(s) print("[Turbo] " .. s) end
local function seguro(f, ...)
    local ok, r = G.pcall(f, ...)
    if not ok then escrever("ERRO " .. G.tostring(r)) return nil end
    return r
end

local arquivos, cronometro = G.require("client_turbo/arquivos"), G.require("client_turbo/cronometro")
local ligado = GetModConfigData("ARQUIVOS") ~= false
G.rawset(G, "CLIENT_TURBO", { arquivos = arquivos, cronometro = cronometro })
cronometro.versao, cronometro.ligado = modinfo.version, ligado
seguro(cronometro.comecar)

-- Os marcos do carregamento. O primeiro prefab, com os arquivos comuns, vem logo depois do último mod; o segundo é dos
-- eventos; do terceiro em diante são os do mundo ou do menu.
local carregar, vez, nosso = G.LoadPrefabFile, 0, nil
nosso = function(...)
    vez = vez + 1
    if vez == 1 then
        seguro(cronometro.marcar, "mods")
        if ligado then
            local motivo = seguro(arquivos.comecar)
            if motivo ~= nil then escrever("carregamento normal: " .. G.tostring(motivo)) end
        end
        seguro(cronometro.marcar, "guia")
    elseif vez == 3 then
        if G.LoadPrefabFile == nosso then G.LoadPrefabFile = carregar end
        seguro(cronometro.marcar, "comuns")
    end
    return carregar(...)
end
G.LoadPrefabFile = nosso

local registrar = G.ModManager.RegisterPrefabs
G.ModManager.RegisterPrefabs = function(...)
    local r = registrar(...)
    seguro(cronometro.marcar, "prefabs")
    return r
end

AddGamePostInit(function()
    seguro(cronometro.marcar, G.Settings.reset_action == G.RESET_ACTION.JOIN_SERVER and "comuns" or "texturas")
    if ligado and arquivos.ligado then
        seguro(arquivos.terminar)
        escrever(seguro(arquivos.resumo) or "?")
    end
    local tarefa
    tarefa = G.staticScheduler:ExecutePeriodic(.1, function()
        local tela = G.TheFrontEnd ~= nil and G.TheFrontEnd:GetActiveScreen() or nil
        local nome = tela ~= nil and tela.name or nil
        if (G.ThePlayer ~= nil and G.ThePlayer.HUD ~= nil) or nome == "LobbyScreen" or nome == "MultiplayerMainScreen" then
            tarefa:Cancel()
            local s = seguro(cronometro.chegar)
            if s ~= nil then escrever(s) end
        end
    end)
end)
