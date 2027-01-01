-- O personagem começa a se mexer logo que se aperta a tecla. Só no PC do jogador, e sem mudar a velocidade de nada.
--   * andar, virar e parar: o jogo só olha as teclas 30 vezes por segundo. Aqui, no quadro em que elas mudam, chamamos a mesma
--     função que ele chamaria no próximo ciclo. Também quando uma ação solta o personagem com a tecla já apertada.
--   * o começo das animações: em quase todas, os primeiros quadros (a 30 por segundo) são iguais ao personagem parado. O comando já
--     valeu e nada se mexe na tela por mais 67 a 100 ms. Pulamos esses quadros.
-- quanto() diz quanto dessa espera é cortada, de 0 (como o jogo) a 100. No meio disso, esperamos o resto.
local R = { quanto = function() return 100 end }

-- quantos quadros parados há no começo de cada animação, vistos lado a lado na versão 770015
local PARADOS = { run_pre = 2, pickup = 2, atk_pre = 2, chop_pre = 3, pickaxe_pre = 2, shovel_pre = 3, bugnet_pre = 2, eat_pre = 2,
    quick_eat_pre = 2 }
-- Quando este PC é o servidor, o fim da animação decide quando algumas ações acabam (cortar, minerar, comer): essas ficam como
-- são. Nestas quem decide é o relógio, ou, ao começar a correr, tanto faz: a velocidade é a mesma.
local NO_SERVIDOR = { run_start = true, doshortaction = true, attack = true }

local function pular_parados(inst, dados)
    local quanto = R.quanto()
    if quanto <= 0 or TheWorld.ismastersim and not NO_SERVIDOR[dados ~= nil and dados.statename or ""] then return end
    local a = inst.AnimState
    -- nil: nenhuma animação na tela. Acontece ao reviver, quando o jogo pede a pose parada com o corpo ainda de fantasma.
    local quadro = a:GetCurrentAnimationFrame()
    if quadro == nil or quadro > 0 then return end
    for nome, quadros in pairs(PARADOS) do
        if a:IsCurrentAnimation(nome) then
            if quanto >= 100 then a:SetFrame(quadros) else a:SetTime(quadros * FRAMES * quanto / 100) end
            return
        end
    end
end

-- O jogo chama isto no meio da troca de estado: um erro aqui derrubaria a partida. Errou uma vez, não tenta mais.
local parou = false
local function mudou_estado(inst, dados)
    if parou then return end
    local ok, erro = pcall(pular_parados, inst, dados)
    if not ok then
        parou = true
        print("[Turbo] ERRO na resposta: " .. tostring(erro))
    end
end

local function teclas()
    return TheInput:GetAnalogControlValue(CONTROL_MOVE_RIGHT) - TheInput:GetAnalogControlValue(CONTROL_MOVE_LEFT),
        TheInput:GetAnalogControlValue(CONTROL_MOVE_UP) - TheInput:GetAnalogControlValue(CONTROL_MOVE_DOWN)
end

-- as mesmas condições do jogo para andar pelas teclas (PlayerController:OnUpdate)
local function pode(inst, pc)
    if pc == nil or pc.handler == nil or pc.locomotor == nil or pc.draggingonground or inst.sg == nil or inst.sg.currentstate == nil then return false end
    local vale, so_a_tela = pc:IsEnabled()
    if not vale and not so_a_tela or pc:IsBusy() or TheNet:IsServerPaused() then return false end
    local canhao = inst.components.boatcannonuser
    return not (canhao ~= nil and canhao:GetCannon() ~= nil or inst:HasTag("steeringboat") or inst:HasTag("rotatingboat"))
end

local function olhar(self, dt)
    local x, y = teclas()
    if x ~= self.x or y ~= self.y then
        self.falta = self.x ~= nil
        self.x, self.y, self.passou = x, y, 0
    end
    -- no meio de uma ação que trava o personagem (pegar: 200 ms), fica faltando: vale no quadro em que ela solta
    if not self.falta then return end
    local inst = self.inst
    local quanto = R.quanto()
    if quanto <= 0 then self.falta = false return end
    if not pode(inst, inst.components.playercontroller) then self.passou = 0 return end
    if quanto < 100 then
        self.passou = self.passou + dt
        if self.passou < FRAMES * (1 - quanto / 100) then return end
    end
    self.falta = false
    inst.components.playercontroller:DoDirectWalking(0)
    inst.sg:HandleEvents() -- o pedido de andar espera na fila até o próximo ciclo; aqui ele vale já
end

-- Chamada quando a tela do jogador nasce. O personagem pode ser outro, depois de trocar no portal.
function R.entrar(inst)
    if inst == nil or inst.AnimState == nil or inst.turbo_resposta ~= nil then return end
    inst.turbo_resposta = { inst = inst, OnWallUpdate = function(self, dt) -- a cada quadro, antes do ciclo do jogo
        local ok, erro = pcall(olhar, self, dt or 0)
        if not ok then
            print("[Turbo] ERRO na resposta: " .. tostring(erro))
            inst:StopWallUpdatingComponent(self)
        end
    end }
    inst:StartWallUpdatingComponent(inst.turbo_resposta)
    inst:ListenForEvent("newstate", mudou_estado)
end

return R
