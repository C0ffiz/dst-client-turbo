-- O que o jogo anda uma quantidade fixa por quadro, e não por segundo. Foi feito para 60 quadros por segundo: a 30 leva o dobro do
-- tempo, a 120 a metade. Aqui passa a depender do tempo que o quadro levou, e a 60 fica tudo igual.
--   * as listas, que andam a cada quadro uma parte do que falta. Medido na de mods, até 90%: 301 ms a 30, 150 a 60, 77 a 120
--   * a neve do menu principal no inverno: a 120 caía e girava duas vezes mais rápido, e nascia o dobro
local R = { listas = { ["widgets/truescrolllist"] = .25, ["widgets/redux/chatscrolllist"] = .25, ["widgets/truescrollarea"] = .3 } }
local SOME = .022 -- quanto um floco some por quadro, no jogo

-- Se o limite de FPS não for do nosso motor, acima de 60 quem manda é outro programa, que pode já cuidar disto.
local motor = function() return "nada" end
local function nosso(dt) return type(dt) == "number" and dt > 0 and (dt > 1 / 62 or motor() == "inteiro") end

local function floco(self, dt)
    if not nosso(dt) then return self.no_jogo(self, dt) end
    local k, queda, giro, some = dt * 60, self.speed, self.rotspeed, self.alpha
    self.speed, self.rotspeed = queda * k, giro * k
    self.alpha = some + SOME * (1 - k) -- a função do jogo vai tirar SOME, se for a hora de sumir
    local posto = self.alpha
    self.no_jogo(self, dt)
    self.speed, self.rotspeed = queda, giro
    if self.alpha == posto then self.alpha = some end
end

-- A nevasca nasce com o menu; cada floco é um filho dela, e os que saem da tela voltam a ser usados.
function R.neve(nevasca)
    if nevasca == nil or nevasca.no_jogo ~= nil then return end
    nevasca.no_jogo = nevasca.OnUpdate
    local por = nevasca.AddChild
    nevasca.AddChild = function(self, filho, ...)
        if filho.OnUpdate ~= nil and filho.OnUpdate ~= floco then filho.no_jogo, filho.OnUpdate = filho.OnUpdate, floco end
        return por(self, filho, ...)
    end
    local devendo = 0
    nevasca.OnUpdate = function(self, dt, ...)
        if not nosso(dt) then return self:no_jogo(dt, ...) end
        devendo = math.min(devendo + dt * 60, 3)
        while devendo >= 1 do
            devendo = devendo - 1
            self:no_jogo(dt, ...)
        end
    end
end

function R.ligar(m)
    motor = m
    for arquivo, parte in pairs(R.listas) do
        local lista = require(arquivo)
        local antes = lista.OnUpdate
        lista.OnUpdate = function(self, dt, ...)
            local de, para = self.current_scroll_pos, self.target_scroll_pos
            if de ~= para and nosso(dt) then
                local falta = (1 - parte) ^ (dt * 60)
                -- a função do jogo vai andar a parte fixa: saindo daqui, ela chega aonde queremos
                self.current_scroll_pos = para + (de - para) * falta / (1 - parte)
            end
            return antes(self, dt, ...)
        end
    end
end

return R
