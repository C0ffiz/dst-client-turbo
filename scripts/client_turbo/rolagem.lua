-- As listas do jogo andam, a cada quadro, uma parte fixa do que falta. Foram feitas para 60 quadros por segundo: a 30 levam o
-- dobro do tempo, a 120 a metade. Aqui a parte passa a depender do tempo que o quadro levou, e a 60 fica tudo igual.
-- Medido na lista de mods, até 90% do caminho: 301 ms a 30, 150 a 60 e 77 a 120.
local R = { listas = { ["widgets/truescrolllist"] = .25, ["widgets/redux/chatscrolllist"] = .25, ["widgets/truescrollarea"] = .3 } }

-- motor() diz se o limite de FPS é do nosso motor. Se não for, acima de 60 quem manda é outro programa, que pode já cuidar disto.
function R.ligar(motor)
    for arquivo, parte in pairs(R.listas) do
        local lista = require(arquivo)
        local antes = lista.OnUpdate
        lista.OnUpdate = function(self, dt, ...)
            local de, para = self.current_scroll_pos, self.target_scroll_pos
            if type(dt) == "number" and dt > 0 and de ~= para and (dt > 1 / 62 or motor() == "inteiro") then
                local falta = (1 - parte) ^ (dt * 60)
                -- a função do jogo vai andar a parte fixa: saindo daqui, ela chega aonde queremos
                self.current_scroll_pos = para + (de - para) * falta / (1 - parte)
            end
            return antes(self, dt, ...)
        end
    end
end

return R
