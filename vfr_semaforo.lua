--[[
  VFR SEMAFORO v1.1 - VFactor Racing
  Semaforo di partenza stile F1 per i server VFACTOR (script online CSP).

  - 5 colonne di luci rosse: si accendono una al secondo negli ultimi 5 secondi,
    allo 0 si spengono tutte = VIA
  - Beep a ogni luce che si accende e beep lungo al VIA (v1.1)
  - Il pannello compare 15 secondi prima della partenza (solo in Gara)
  - Avviso "PARTENZA ANTICIPATA" se l'auto si muove prima del via
  - Spostabile con il mouse (posizione salvata per ogni pilota)

  Comandi in chat (visibili solo a chi li scrive):
    !semaforo test        -> prova del semaforo (sequenza completa)
    !semaforo size 1.2    -> dimensione (da 0.5 a 2.5)
    !semaforo volume 70   -> volume dei beep (da 0 a 100)
    !semaforo muto        -> beep spenti / riaccesi
    !semaforo reset       -> posizione, dimensione e volume di default
]]

-- ======= FILE AUDIO (link raw GitHub dei due WAV) =======
local BEEP_URL = 'https://raw.githubusercontent.com/dominiciroberto-afk/vfr-suoni/main/vfr_semaforo_beep.wav'
local VIA_URL  = 'https://raw.githubusercontent.com/dominiciroberto-afk/vfr-suoni/main/vfr_semaforo_via.wav'
-- ========================================================

local cfg = ac.storage{ x = -1, y = 60, scale = 1.0, volume = 80, muted = false }

-- lettori audio
local function newPlayer(url)
  local p = ui.MediaPlayer()
  p:setSource(url)
  p:setAutoPlay(false)
  p:setLooping(false)
  return p
end
local beepPlayer = newPlayer(BEEP_URL)
local viaPlayer  = newPlayer(VIA_URL)

local function playSound(player)
  if cfg.muted or cfg.volume <= 0 then return end
  player:setVolume(cfg.volume / 100)
  player:setCurrentTime(0)
  player:play()
end

local lastLit = 0

local BASE_W, BASE_H = 440, 150
local SHOW_BEFORE = 15      -- secondi prima del via in cui compare il pannello
local GO_SHOW_TIME = 2.0    -- secondi in cui resta la scritta VIA dopo la partenza

local goTimer = 0
local wasBeforeStart = false
local jumpStart = false
local testTime = nil        -- conto alla rovescia di prova (secondi), nil = off

-- colori
local C_PANEL   = rgbm(0.05, 0.05, 0.06, 0.92)
local C_BORDER  = rgbm(0.85, 0.08, 0.08, 1)
local C_HOUSING = rgbm(0.01, 0.01, 0.01, 1)
local C_OFF     = rgbm(0.20, 0.04, 0.04, 1)
local C_ON      = rgbm(1.00, 0.06, 0.04, 1)
local C_GLOW    = rgbm(1.00, 0.10, 0.05, 0.30)
local C_WHITE   = rgbm(1, 1, 1, 1)
local C_GREEN   = rgbm(0.15, 1, 0.3, 1)
local C_YELLOW  = rgbm(1, 0.8, 0.1, 1)

-- quante luci accese con t secondi al via: 0 = nessuna, 1..5
local function litCount(t)
  if t > 5 or t <= 0 then return 0 end
  return math.max(1, math.min(5, 6 - math.ceil(t)))
end

-- secondi al via (test oppure reale); nil se non siamo in una partenza di gara
local function secondsToStart()
  if testTime then return testTime end
  local sim = ac.getSim()
  if sim.raceSessionType ~= ac.SessionType.Race then return nil end
  return sim.timeToSessionStart / 1000
end

function script.update(dt)
  if testTime then
    testTime = testTime - dt
    if testTime < -GO_SHOW_TIME then testTime = nil end
  end

  local t = secondsToStart()
  if t == nil then
    wasBeforeStart, jumpStart, goTimer, lastLit = false, false, 0, 0
    return
  end

  -- beep a ogni nuova luce accesa
  local lit = (t > 0) and litCount(t) or 0
  if lit > lastLit then playSound(beepPlayer) end
  lastLit = lit

  if t > 0 then
    wasBeforeStart = true
    -- partenza anticipata: l'auto si muove prima che le luci si spengano
    if not testTime and t < 5 and ac.getCar(0).speedKmh > 3 then
      jumpStart = true
    end
  elseif wasBeforeStart then
    -- luci spente: VIA
    wasBeforeStart = false
    goTimer = GO_SHOW_TIME
    playSound(viaPlayer)
  end

  if goTimer > 0 then goTimer = goTimer - dt end
end

local function drawPanel(size, t)
  local s = cfg.scale
  local lit = (t and t > 0) and litCount(t) or 0

  -- pannello
  ui.drawRectFilled(vec2(0, 0), size, C_PANEL, 10 * s)
  ui.drawRect(vec2(0, 0), size, C_BORDER, 10 * s, nil, 2 * s)

  -- 5 colonne di luci
  local cols, rows = 5, 2
  local margin = 20 * s
  local gap = 12 * s
  local colW = (size.x - margin * 2 - gap * (cols - 1)) / cols
  local colH = 92 * s
  local top = 12 * s
  local radius = math.min(colW, colH / rows) * 0.36

  for i = 1, cols do
    local x1 = margin + (i - 1) * (colW + gap)
    ui.drawRectFilled(vec2(x1, top), vec2(x1 + colW, top + colH), C_HOUSING, 8 * s)
    for r = 1, rows do
      local cy = top + colH * (r - 0.5) / rows
      local center = vec2(x1 + colW / 2, cy)
      if i <= lit then
        ui.drawCircleFilled(center, radius * 1.45, C_GLOW, 24)
        ui.drawCircleFilled(center, radius, C_ON, 24)
      else
        ui.drawCircleFilled(center, radius, C_OFF, 24)
      end
    end
  end

  -- riga di testo in basso
  local textTop = top + colH + 4 * s
  local p1, p2 = vec2(0, textTop), vec2(size.x, size.y - 4 * s)
  local label, color = 'VFACTOR RACING', C_WHITE
  if jumpStart then
    label, color = 'PARTENZA ANTICIPATA', C_YELLOW
  elseif goTimer > 0 or (t and t <= 0) then
    label, color = 'VIA!', C_GREEN
  elseif t and t > 5 then
    label = string.format('PARTENZA TRA %d', math.ceil(t))
  end
  ui.dwriteDrawTextClipped(label, 18 * s, p1, p2, ui.Alignment.Center, ui.Alignment.Center, false, color)
end

function script.drawUI()
  local t = secondsToStart()
  local visible = (t and t <= SHOW_BEFORE and t > -GO_SHOW_TIME) or goTimer > 0
  if not visible then return end

  local s = cfg.scale
  local size = vec2(BASE_W * s, BASE_H * s)
  local sim = ac.getSim()
  if cfg.x < 0 then cfg.x = (sim.windowWidth - size.x) / 2 end

  ui.transparentWindow('vfrSemaforo', vec2(cfg.x, cfg.y), size, function()
    drawPanel(size, t)
    -- trascinamento con il mouse
    ui.setCursor(vec2(0, 0))
    ui.invisibleButton('vfrSemaforoDrag', size)
    if ui.itemActive() then
      local d = ui.mouseDelta()
      cfg.x = math.max(0, math.min(sim.windowWidth - size.x, cfg.x + d.x))
      cfg.y = math.max(0, math.min(sim.windowHeight - size.y, cfg.y + d.y))
    end
  end)
end

-- comandi in chat (solo per chi li scrive)
ac.onChatMessage(function(message, senderCarIndex)
  if senderCarIndex ~= 0 then return false end
  local msg = message:lower()
  if msg:sub(1, 9) ~= '!semaforo' then return false end

  local arg = msg:match('^!semaforo%s+(%S+)')
  if arg == 'test' then
    testTime, jumpStart, goTimer = 8, false, 0
    wasBeforeStart, lastLit = false, 0
  elseif arg == 'size' then
    local v = tonumber(msg:match('size%s+([%d%.]+)'))
    if v then cfg.scale = math.max(0.5, math.min(2.5, v)) end
  elseif arg == 'volume' then
    local v = tonumber(msg:match('volume%s+(%d+)'))
    if v then
      cfg.volume = math.max(0, math.min(100, v))
      cfg.muted = false
      playSound(beepPlayer) -- beep di prova
    end
  elseif arg == 'muto' then
    cfg.muted = not cfg.muted
  elseif arg == 'reset' then
    cfg.x, cfg.y, cfg.scale, cfg.volume, cfg.muted = -1, 60, 1.0, 80, false
  end
  return true -- nasconde il comando dalla chat
end)
