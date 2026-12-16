--[[
  VFR SEMAFORO v2.18 - VFactor Racing
  Semaforo di partenza stile F1 per i server VFACTOR (script online CSP).

  NOVITA' 2.0 - GIRO DI FORMAZIONE
  1) Al via "ufficiale" di Assetto Corsa parte il GIRO DI FORMAZIONE.
     Lo script memorizza la piazzola di griglia di ogni pilota prima del via.
  2) Finito il giro, ogni pilota torna nella SUA piazzola: a video vede
     quanto deve avanzare/arretrare e se e' allineato.
  3) Quando tutti i piloti in pista sono fermi e allineati (oppure scade il
     tempo massimo di attesa), parte il semaforo: 5 luci con beep, attesa
     casuale, luci spente = VIA (beep lungo). Il semaforo e' sincronizzato
     per tutti i piloti del server.
  4) Partenza anticipata: DRIVE THROUGH automatico (come Real Penalty),
     annunciato in chat. Va scontato entro DT_LAPS giri: passaggio in pit
     lane SENZA fermarsi. Se ci si ferma ai box non vale e va rifatto.
     Se non viene scontato in tempo, segnalazione in chat alla Direzione Gara.
     Piloti non allineati allo spegnimento: segnalati in chat.
  5) (v2.3) Posizioni di partenza nel giro di formazione: vietato sorpassare.
     Chi passa un'auto che parte davanti deve restituire la posizione entro
     GIVEBACK_SEC secondi, altrimenti DRIVE THROUGH (da scontare dopo il via).
     Si puo' passare senza penalita' un'auto lenta (sotto SLOW_KMH) o in pit lane.
     (v2.7) Un pilota che finisce fuori pista nel giro di formazione perde la
     protezione della posizione: chi lo passa non deve restituirgliela.
  6) (v2.9) Conto alla rovescia grande (m:ss) AL CENTRO DELLO SCHERMO per tutta
     l'attesa in griglia, da quando il server passa in gara fino al via;
     giallo negli ultimi 10 secondi. (v2.10) Sparisce all'accensione della
     prima luce del semaforo (5 secondi prima del via).
  7) (v2.11) Durante il giro di formazione il semaforo e' nascosto: compaiono
     solo gli avvisi (restituisci la posizione, allineamento in piazzola).
     Il semaforo riappare quando il pilota e' fermo e allineato.
  8) (v2.12) Il semaforo VFR (5 luci + beep) da' anche il via al giro di
     formazione: si accende al posto del conto alla rovescia negli ultimi
     5 secondi, poi "VIA AL GIRO DI FORMAZIONE".
  9) (v2.13) Il riquadro del conto alla rovescia si sposta con il mouse
     (posizione salvata per ogni pilota; !semaforo reset lo rimette al centro).
     (v2.14) Trascinamento rifatto: ora funziona sia per il conto alla rovescia
     sia per il semaforo e gli avvisi (tasto sinistro tenuto premuto).
 10) (v2.15) In griglia, sotto il semaforo, elenco dei piloti NON ALLINEATI
     (posizione di griglia, nome, stato: in giro / in movimento /
     avanti o indietro di x m / fuori linea).
 11) (v2.16) Allineamento piu' affidabile: ogni pilota calcola il proprio
     allineamento con la posizione esatta della sua auto e lo invia a tutti,
     cosi' contatore, elenco e avvio del semaforo usano lo stesso dato.
     (v2.17) Corretto un errore della 2.16 che impediva l'avvio dello script
     (campo del messaggio di rete chiamato "long", parola riservata).
 12) (v2.18) Semaforo dopo il giro di formazione affidabile per tutti: tempi
     calcolati sull'orologio locale di ogni PC, messaggio di partenza inviato
     3 volte, e partenza di riserva se il messaggio non arriva.

  NOTA: il giro di formazione viene contato da AC come giro di gara,
        quindi in ACSM impostate la gara con 1 giro in piu'.

  Opzioni (facoltative) nelle CSP Extra Options dell'evento:
    [VFR_SEMAFORO]
    FORMATION_LAP = 1        ; 1 = giro di formazione, 0 = solo semaforo al via AC
    LONG_TOL = 1.0           ; tolleranza avanti/indietro dalla piazzola (metri)
    LAT_TOL = 0.8            ; tolleranza laterale (metri)
    ANGLE_TOL = 6            ; tolleranza angolo dell'auto (gradi)
    ALIGN_HOLD = 2           ; secondi in cui tutti devono restare allineati
    MAX_WAIT = 60            ; attesa massima dal rientro del primo pilota (secondi)
    MIN_HOLD = 0.4           ; attesa casuale minima a luci accese (secondi)
    MAX_HOLD = 2.5           ; attesa casuale massima a luci accese (secondi)
    AUTO_START = 1           ; 1 = semaforo automatico, 0 = solo dalla Direzione Gara
    JUMP_PENALTY = 1         ; 1 = drive through per partenza anticipata, 0 = solo avviso
    DT_LAPS = 3              ; giri entro cui scontare il drive through
    FORM_ORDER = 1           ; 1 = posizioni di partenza obbligatorie nel giro di formazione
    GIVEBACK_SEC = 10        ; secondi per restituire la posizione
    SLOW_KMH = 40            ; sotto questa velocita' un'auto si puo' passare
    COUNTDOWN_HIDE = 5       ; il conto alla rovescia sparisce a tot secondi dal via (prima luce)
    DIRECTORS = 'ROBERTO DOMINICI'
    ADMIN_STEAMID = '76561199084566416'

  Comandi in chat (per tutti, visibili solo a chi li scrive):
    !semaforo test | size 1.2 | volume 70 | muto | reset
    !semaforo debug  -> mostra cosa legge lo script (griglia, posizioni, avanzamento)
  Comandi Direzione Gara:
    !semaforo via    -> fa partire subito il semaforo
    !semaforo stop   -> annulla la sequenza in corso
]]

-- ======= FILE AUDIO =======
local BEEP_URL = 'https://raw.githubusercontent.com/dominiciroberto-afk/vfr-suoni/main/vfr_semaforo_beep.wav'
local VIA_URL  = 'https://raw.githubusercontent.com/dominiciroberto-afk/vfr-suoni/main/vfr_semaforo_via.wav'

-- ======= CONFIGURAZIONE =======
local ini = nil
pcall(function() ini = ac.INIConfig.onlineExtras() end)
local function opt(key, default)
  if not ini then return default end
  local ok, v = pcall(function() return ini:get('VFR_SEMAFORO', key, default) end)
  if ok and v ~= nil then return v end
  return default
end

local FORMATION_LAP = opt('FORMATION_LAP', 1) == 1
local LONG_TOL   = opt('LONG_TOL', 1.0)
local LAT_TOL    = opt('LAT_TOL', 0.8)
local ANGLE_TOL  = opt('ANGLE_TOL', 6)
local ALIGN_HOLD = opt('ALIGN_HOLD', 2)
local MAX_WAIT   = opt('MAX_WAIT', 60)
local MIN_HOLD   = opt('MIN_HOLD', 0.4)
local MAX_HOLD   = opt('MAX_HOLD', 2.5)
local AUTO_START = opt('AUTO_START', 1) == 1
local JUMP_PENALTY = opt('JUMP_PENALTY', 1) == 1
local DT_LAPS    = opt('DT_LAPS', 3)
local FORM_ORDER = opt('FORM_ORDER', 1) == 1
local GIVEBACK_SEC = opt('GIVEBACK_SEC', 10)
local SLOW_KMH   = opt('SLOW_KMH', 40)
local COUNTDOWN_HIDE = opt('COUNTDOWN_HIDE', 5)
local DIRECTORS  = opt('DIRECTORS', 'ROBERTO DOMINICI')
local ADMIN_STEAMID = tostring(opt('ADMIN_STEAMID', '76561199084566416'))

local cfg = ac.storage{ x = -1, y = 60, scale = 1.0, volume = 80, muted = false, cdx = -1, cdy = -1 }

-- ======= AUDIO =======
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

-- ======= UTILITA' =======
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

-- nome del pilota (in CSP driverName non e' una stringa: si usa ac.getDriverName)
local function nameOf(car)
  if not car then return '?' end
  local ok, n = pcall(ac.getDriverName, car.index)
  if ok and type(n) == 'string' and n ~= '' then return n end
  return 'Auto ' .. tostring(car.index)
end

local function isDirector()
  local me = ac.getCar(0)
  local name = me and nameOf(me):upper() or ''
  for d in tostring(DIRECTORS):gmatch('[^,;]+') do
    if name ~= '' and d:upper():match('^%s*(.-)%s*$') == name then return true end
  end
  local ok, sid = pcall(function() return ac.getUserSteamID() end)
  return ok and sid ~= nil and tostring(sid) == ADMIN_STEAMID
end

local function sim() return ac.getSim() end
local function isRace() return sim().raceSessionType == ac.SessionType.Race end
-- secondi al via AC (>0 prima, <0 dopo)
local function tts() return sim().timeToSessionStart / 1000 end
-- tempo sincronizzato con il server: secondi trascorsi dal via AC
local function elapsed() return -tts() end

-- ======= STATO =======
local phase = 'idle'       -- idle | pre | formation | lights | done
local grid = {}            -- [sessionID] = { pos, look, side, slot, name }
local laps = {}            -- [sessionID] = { left, half, back }
local seq = nil            -- { nonce, startClock, hold } sequenza semaforo (orologio locale)
local lastLit, goTimer, jumpStart, jumpReported = 0, 0, false, false
local alignedSince, firstBackAt = nil, nil
local myStopPos = nil
local testTime = nil
local debugOn = false
local reportDone = false
local formStartClock = 0
local formGo = false      -- VIA del giro di formazione (solo per la scritta)
local alignSendTimer = 0
local penalty = nil        -- drive through: { lap0, served, inLane, stopped, expired, reason }
local ovTimer, ovNames, ovPenalized = nil, nil, false   -- sorpasso nel giro di formazione

local function resetAll()
  phase, grid, laps, seq, penalty = 'idle', {}, {}, nil, nil
  lastLit, goTimer, jumpStart, jumpReported = 0, 0, false, false
  alignedSince, firstBackAt, myStopPos, reportDone = nil, nil, nil, false
  ovTimer, ovNames, ovPenalized = nil, nil, false
  formGo = false
  remoteAlign = {}
end

-- assegna il drive through al pilota locale (una sola penalita' per gara)
local function givePenalty(reason, chatText)
  local me = ac.getCar(0)
  if penalty then
    ac.sendChatMessage('VFR SEMAFORO: ' .. nameOf(me) .. ' - seconda infrazione (' .. reason:lower() .. ') - DIREZIONE GARA')
    return
  end
  penalty = { lap0 = (phase == 'done') and me.lapCount or nil, served = false, inLane = false,
    stopped = false, expired = false, reason = reason }
  ac.sendChatMessage(chatText)
end

-- errore di allineamento di un'auto rispetto alla sua piazzola
local function alignment(car, g, tolMult, maxKmh)
  tolMult, maxKmh = tolMult or 1, maxKmh or 1
  local d = car.position - g.pos
  local long = d:dot(g.look)
  local lat = d:dot(g.side)
  local cosA = clamp(car.look:dot(g.look), -1, 1)
  local angle = math.deg(math.acos(cosA))
  local ok = math.abs(long) <= LONG_TOL * tolMult and math.abs(lat) <= LAT_TOL * tolMult
    and angle <= ANGLE_TOL * tolMult and car.speedKmh < maxKmh
  return ok, long, lat, angle, d:length()
end

-- (v2.16) ogni pilota calcola il PROPRIO allineamento con la posizione esatta
-- della sua auto (non quella ricevuta via rete) e lo invia a tutti: cosi'
-- tutti vedono lo stesso stato. Per le auto senza dati recenti si usa il
-- calcolo locale con tolleranze piu' larghe (posizioni via rete meno precise).
local remoteAlign = {}     -- [sessionID] = { ok, back, moving, long, lat, t }
local alignEvent = ac.OnlineEvent({
  ac.StructItem.key('vfrSemaforoAlign2'),
  ok = ac.StructItem.byte(),
  back = ac.StructItem.byte(),
  moving = ac.StructItem.byte(),
  offLong = ac.StructItem.float(),
  offLat = ac.StructItem.float(),
}, function(sender, data)
  if not sender then return end
  local sid = sender.sessionID
  if sid == nil and sender.index then
    local c = ac.getCar(sender.index)
    sid = c and c.sessionID
  end
  if sid == nil or sid == ac.getCar(0).sessionID then return end
  remoteAlign[sid] = { ok = data.ok == 1, back = data.back == 1, moving = data.moving == 1,
    long = data.offLong, lat = data.offLat, t = os.clock() }
end)

-- ======= MESSAGGI DI RETE (sincronizzazione semaforo) =======
-- (v2.18) la sequenza delle luci usa il tempo LOCALE di ogni PC (os.clock):
-- il messaggio dice "prima luce tra X secondi", non un orario di sessione,
-- cosi' non dipende da differenze di orologio tra i piloti. Il messaggio viene
-- inviato 3 volte (a 0, 0.5 e 1 s) per chi lo perde la prima volta.
local function onSequence(cmd, nonce, delay, hold)
  if cmd == 2 then
    seq = nil
    lastLit = 0
    if phase == 'lights' then phase = 'formation' end
    alignedSince = nil
    return
  end
  if seq and seq.nonce == nonce then return end
  if phase == 'done' then return end
  seq = { nonce = nonce, startClock = os.clock() + math.max(0, delay), hold = hold }
  phase = 'lights'
  myStopPos = nil
  jumpStart, jumpReported = false, false
end

local seqEvent = ac.OnlineEvent({
  ac.StructItem.key('vfrSemaforoSeq3'),
  cmd = ac.StructItem.byte(),
  nonce = ac.StructItem.float(),
  delay = ac.StructItem.float(),
  hold = ac.StructItem.float(),
}, function(sender, data)
  onSequence(data.cmd, data.nonce, data.delay, data.hold)
end)

local resend = nil   -- { nonce, hold, t0, count }
local function broadcastStart()
  local nonce = math.random(1, 16000000)
  local hold = MIN_HOLD + math.random() * math.max(0, MAX_HOLD - MIN_HOLD)
  seqEvent{ cmd = 1, nonce = nonce, delay = 3, hold = hold }   -- 3 secondi di "PRONTI"
  onSequence(1, nonce, 3, hold)
  resend = { nonce = nonce, hold = hold, t0 = os.clock(), count = 0 }
end

local function updateResend()
  if not resend then return end
  local el = os.clock() - resend.t0
  if el >= 0.5 * (resend.count + 1) then
    resend.count = resend.count + 1
    seqEvent{ cmd = 1, nonce = resend.nonce, delay = 3 - el, hold = resend.hold }
    if resend.count >= 2 then resend = nil end
  end
end

local function broadcastAbort()
  resend = nil
  seqEvent{ cmd = 2, nonce = 0, delay = 0, hold = 0 }
  onSequence(2, 0, 0, 0)
end

-- il "master" e' il pilota connesso con lo slot server piu' basso:
-- solo lui decide l'avvio automatico (cosi' non partono due sequenze)
local function amMaster()
  local mine = ac.getCar(0).sessionID
  for i = 0, sim().carsCount - 1 do
    local c = ac.getCar(i)
    if c and c.isConnected and c.sessionID < mine then return false end
  end
  return true
end

-- ======= LOGICA GRIGLIA / GIRO DI FORMAZIONE =======
local function trackLength()
  local ok, v = pcall(function() return sim().trackLengthM end)
  if ok and type(v) == 'number' and v > 100 then return v end
  return 4500
end

-- la posizione in griglia si calcola dalla geometria della griglia:
-- direzione media delle auto ferme, piu' avanti lungo quella direzione = posizione migliore
-- (non usa racePosition di AC ne' lo zero della spline)
local function captureGrid()
  local list = {}
  local dir = vec3(0, 0, 0)
  for i = 0, sim().carsCount - 1 do
    local c = ac.getCar(i)
    if c and c.isConnected and not c.isInPitlane then
      list[#list + 1] = { car = c }
      dir = dir + c.look
    end
  end
  if #list == 0 then return end
  dir.y = 0
  if dir:length() < 0.001 then return end
  dir = dir:normalize()
  for _, e in ipairs(list) do e.score = e.car.position:dot(dir) end
  table.sort(list, function(a, b) return a.score > b.score end)
  local leaderSp = list[1].car.splinePosition
  grid, laps = {}, {}
  for rank, e in ipairs(list) do
    local c = e.car
    -- avanzamento iniziale relativo al primo in griglia
    local d = c.splinePosition - leaderSp
    if d < -0.5 then d = d + 1 elseif d > 0.5 then d = d - 1 end
    grid[c.sessionID] = {
      pos = c.position:clone(), look = c.look:clone(), side = c.side:clone(),
      slot = rank, name = nameOf(c),
    }
    laps[c.sessionID] = { left = false, half = false, back = false, prog = d, lastSp = c.splinePosition }
  end
end

-- avanzamento continuo di ogni auto (giri + spline) dal momento della griglia
local function updateLaps()
  for i = 0, sim().carsCount - 1 do
    local c = ac.getCar(i)
    local g = c and grid[c.sessionID]
    if g and c.isConnected then
      local l = laps[c.sessionID]
      local d = c.splinePosition - l.lastSp
      if d < -0.5 then d = d + 1 elseif d > 0.5 then d = d - 1 end
      l.prog, l.lastSp = l.prog + d, c.splinePosition
      -- fuori pista (3 o piu' ruote fuori) durante il giro di formazione
      if not l.off and phase == 'formation' then
        local ok, w = pcall(function() return c.wheelsOutside end)
        if ok and type(w) == 'number' and w >= 3 then l.off = true end
      end
      local dist = (c.position - g.pos):length()
      if not l.left and dist > 30 then l.left = true end
      if l.left and not l.half and c.splinePosition > 0.35 and c.splinePosition < 0.65 then l.half = true end
      if l.half and not l.back and dist < 20 then l.back = true end
    end
  end
end

-- posizione attuale in pista nel giro di formazione (1 = primo)
local function formationRank(car)
  local l = laps[car.sessionID]
  if not l then return 0 end
  local rank = 1
  for i = 0, sim().carsCount - 1 do
    local c = ac.getCar(i)
    local lc = c and laps[c.sessionID]
    if lc and c.isConnected and c.sessionID ~= car.sessionID and not c.isInPitlane and lc.prog > l.prog then
      rank = rank + 1
    end
  end
  return rank
end

-- stato di allineamento di un'auto: dato inviato dal pilota stesso se recente,
-- altrimenti calcolo locale (tolleranze x1.5, velocita' < 3 km/h)
local function carState(c, g, l)
  if c.index == 0 then
    local ok, long, lat = alignment(c, g)
    return ok, l.back, long, lat, c.speedKmh >= 1
  end
  local r = remoteAlign[c.sessionID]
  if r and os.clock() - r.t < 3 then
    return r.ok, r.back or l.back, r.long, r.lat, r.moving
  end
  local ok, long, lat = alignment(c, g, 1.5, 3)
  return ok, l.back, long, lat, c.speedKmh >= 3
end

-- conteggio piloti da attendere e piloti pronti
local function gridStatus()
  local total, ready, anyBack, notAligned = 0, 0, false, {}
  for i = 0, sim().carsCount - 1 do
    local c = ac.getCar(i)
    local g = c and grid[c.sessionID]
    if g and c.isConnected and not c.isInPitlane then
      total = total + 1
      local l = laps[c.sessionID]
      local ok, back = carState(c, g, l)
      if back then anyBack = true end
      if back and ok then ready = ready + 1
      else notAligned[#notAligned + 1] = nameOf(c) end
    end
  end
  return total, ready, anyBack, notAligned
end

-- (v2.15) elenco dei piloti non ancora allineati, in ordine di griglia
local function notAlignedList()
  local list = {}
  for i = 0, sim().carsCount - 1 do
    local c = ac.getCar(i)
    local g = c and grid[c.sessionID]
    if g and c.isConnected and not c.isInPitlane then
      local l = laps[c.sessionID]
      local ok, back, long, lat, moving = carState(c, g, l)
      if not (back and ok) then
        local status
        if not back then status = 'in giro'
        elseif moving then status = 'in movimento'
        elseif long < -LONG_TOL then status = string.format('indietro %.1f m', -long)
        elseif long > LONG_TOL then status = string.format('avanti %.1f m', long)
        else status = 'fuori linea' end
        list[#list + 1] = { slot = g.slot, name = nameOf(c), status = status }
      end
    end
  end
  table.sort(list, function(a, b) return a.slot < b.slot end)
  return list
end

local function litCount(t)  -- t = secondi mancanti allo spegnimento luci
  if t > 5 or t <= 0 then return 0 end
  return math.max(1, math.min(5, 6 - math.ceil(t)))
end

-- ======= UPDATE =======
function script.update(dt)
  -- modalita' test locale
  if testTime then
    testTime = testTime - dt
    local lit = testTime > 0 and litCount(testTime) or 0
    if lit > lastLit then playSound(beepPlayer) end
    if lastLit > 0 and testTime <= 0 then playSound(viaPlayer); goTimer = 2 end
    lastLit = lit
    if testTime < -2 then testTime, lastLit = nil, 0 end
    if goTimer > 0 then goTimer = goTimer - dt end
    return
  end

  if not isRace() then
    if phase ~= 'idle' then resetAll() end
    return
  end
  if goTimer > 0 then goTimer = goTimer - dt end

  local t = tts()
  local me = ac.getCar(0)
  updateResend()

  -- drive through da scontare
  if penalty and phase == 'done' and not penalty.lap0 then penalty.lap0 = me.lapCount end
  if penalty and not penalty.served and phase == 'done' then
    if me.isInPitlane then
      if not penalty.inLane then penalty.inLane, penalty.stopped = true, false end
      if me.isInPit or me.speedKmh < 1 then penalty.stopped = true end
    elseif penalty.inLane then
      penalty.inLane = false
      if penalty.stopped then
        ac.sendChatMessage('VFR SEMAFORO: drive through di ' .. nameOf(me) .. ' NON valido (fermata ai box) - da rifare')
      else
        penalty.served = true
        ac.sendChatMessage('VFR SEMAFORO: drive through scontato da ' .. nameOf(me))
      end
    end
    if not penalty.inLane and not penalty.expired and me.lapCount - penalty.lap0 >= DT_LAPS then
      penalty.expired = true
      ac.sendChatMessage(string.format('VFR SEMAFORO: %s NON ha scontato il drive through entro %d giri - DIREZIONE GARA',
        nameOf(me), DT_LAPS))
    end
  end

  -- prima del via AC
  if t > 0 then
    if phase ~= 'pre' then resetAll(); phase = 'pre' end
    if FORMATION_LAP then captureGrid() end
    -- (v2.12) semaforo VFR sul via di AC: per la partenza della gara oppure,
    -- con il giro di formazione attivo, per la partenza del giro di formazione
    local lit = litCount(t)
    if lit > lastLit then playSound(beepPlayer) end
    lastLit = lit
    if not FORMATION_LAP and t < 5 and me.speedKmh > 3 then jumpStart = true end
    return
  end

  -- via di AC appena avvenuto
  if phase == 'pre' then
    if FORMATION_LAP then
      phase = 'formation'
      formStartClock = os.clock()
      goTimer = 2
      formGo = true
      playSound(viaPlayer)
    else
      phase = 'done'
      goTimer = 2
      playSound(viaPlayer)
    end
    lastLit = 0
  end

  -- (v2.16) invio del proprio stato di allineamento a tutti
  if (phase == 'formation' or phase == 'lights') and grid[me.sessionID] then
    alignSendTimer = alignSendTimer - dt
    if alignSendTimer <= 0 then
      alignSendTimer = 0.4
      local g, l = grid[me.sessionID], laps[me.sessionID]
      local ok, long, lat = alignment(me, g)
      alignEvent{ ok = ok and 1 or 0, back = l.back and 1 or 0, moving = me.speedKmh >= 1 and 1 or 0,
        offLong = long, offLat = lat }
    end
  end

  if phase == 'formation' then
    updateLaps()
    if FORM_ORDER then
      -- controllo sorpassi: solo in movimento, prima del rientro in piazzola
      local g = grid[me.sessionID]
      local l = laps[me.sessionID]
      local names = {}
      if g and l and not l.back and not me.isInPitlane and os.clock() - formStartClock > 5 then
        for i = 1, sim().carsCount - 1 do
          local c = ac.getCar(i)
          local gc = c and grid[c.sessionID]
          local lc = laps[c.sessionID]
          -- sono davanti (di almeno 4 m) a un'auto che parte davanti a me
          if gc and lc and c.isConnected and gc.slot < g.slot
            and (l.prog - lc.prog) * trackLength() > 4
            and not lc.off and not c.isInPitlane and c.speedKmh > SLOW_KMH then
            names[#names + 1] = nameOf(c)
          end
        end
      end
      if #names > 0 then
        ovTimer, ovNames = (ovTimer or 0) + dt, names
        if ovTimer >= GIVEBACK_SEC and not ovPenalized then
          ovPenalized = true
          givePenalty('SORPASSO IN FORMAZIONE', string.format(
            'VFR SEMAFORO: %s ha sorpassato %s nel giro di formazione senza restituire la posizione - DRIVE THROUGH dopo il via',
            nameOf(me), table.concat(names, ', ')))
        end
      else
        ovTimer, ovNames = nil, nil
      end
    end
    local total, ready, anyBack = gridStatus()
    local nowc = os.clock()
    if anyBack and not firstBackAt then firstBackAt = nowc end
    local allOk = total > 0 and ready == total
    if allOk then alignedSince = alignedSince or nowc else alignedSince = nil end

    if AUTO_START then
      local waitedAligned = alignedSince and (nowc - alignedSince) or -1
      local waitedBack = firstBackAt and (nowc - firstBackAt) or -1
      if amMaster() then
        if waitedAligned >= ALIGN_HOLD or waitedBack >= MAX_WAIT then broadcastStart() end
      else
        -- (v2.18) riserva: se il messaggio del "master" non arriva entro 4 s,
        -- il semaforo parte comunque sul PC del pilota
        if waitedAligned >= ALIGN_HOLD + 4 or waitedBack >= MAX_WAIT + 4 then
          onSequence(1, -1, 0.5, (MIN_HOLD + MAX_HOLD) / 2)
        end
      end
    end

  elseif phase == 'lights' and seq then
    local outAt = seq.startClock + 5 + seq.hold       -- istante luci spente
    local now = os.clock()
    local lit = 0
    if now >= seq.startClock then lit = math.min(5, math.floor(now - seq.startClock) + 1) end
    if now >= outAt then lit = 0 end
    if lit > lastLit then playSound(beepPlayer) end
    lastLit = lit

    if now < outAt then
      -- partenza anticipata: l'auto si muove prima dello spegnimento
      -- riferimento: posizione dell'auto quando si accende la prima luce;
      -- se in quel momento non era ferma in griglia non viene controllata
      -- (e' gia' segnalata come non allineata)
      if now >= seq.startClock and myStopPos == nil then
        myStopPos = me.speedKmh < 2 and me.position:clone() or false
      end
      if myStopPos and (me.position - myStopPos):length() > 1.5 and me.speedKmh > 3 and not jumpStart then
        jumpStart = true
        if not jumpReported then
          jumpReported = true
          if JUMP_PENALTY then
            givePenalty('PARTENZA ANTICIPATA', string.format('VFR SEMAFORO: partenza anticipata di %s - DRIVE THROUGH da scontare entro %d giri',
              nameOf(me), DT_LAPS))
          else
            ac.sendChatMessage('VFR SEMAFORO: partenza anticipata di ' .. nameOf(me))
          end
        end
      end
    else
      -- VIA
      phase = 'done'
      goTimer = 2
      playSound(viaPlayer)
      if amMaster() and not reportDone then
        reportDone = true
        local _, _, _, notAligned = gridStatus()
        if #notAligned > 0 then
          ac.sendChatMessage('VFR SEMAFORO: non allineati al via: ' .. table.concat(notAligned, ', '))
        end
      end
    end
  end
end

-- ======= GRAFICA (v2.2: nuovo stile gantry F1) =======
local C_WHITE   = rgbm(1, 1, 1, 1)
local C_GREEN   = rgbm(0.20, 1, 0.40, 1)
local C_YELLOW  = rgbm(1, 0.78, 0.10, 1)
local C_GREY    = rgbm(0.70, 0.72, 0.76, 1)
local C_RED     = rgbm(0.92, 0.08, 0.10, 1)
local C_ON      = C_RED

local BASE_W, BASE_H = 470, 202

-- font in grassetto (se disponibile)
local FONT_BOLD = nil
pcall(function() FONT_BOLD = ui.DWriteFont('Segoe UI'):weight(ui.DWriteFont.Weight.Bold) end)

local function text(str, size, p1, p2, color, bold, alignH)
  if bold and FONT_BOLD then ui.pushDWriteFont(FONT_BOLD) end
  ui.dwriteDrawTextClipped(str, size, p1, p2, alignH or ui.Alignment.Center, ui.Alignment.Center, false, color)
  if bold and FONT_BOLD then ui.popDWriteFont() end
end

-- rettangolo con sfumatura verticale (fallback a tinta unita)
local function vgrad(p1, p2, top, bottom, rounding)
  local ok = pcall(function() ui.drawRectFilledMultiColor(p1, p2, top, top, bottom, bottom) end)
  if not ok then ui.drawRectFilled(p1, p2, bottom, rounding or 0) end
end

local function displayState()
  if testTime then
    if testTime > 5 then return 0, 'PROVA SEMAFORO', C_WHITE end
    if testTime > 0 then return litCount(testTime), 'PRONTI ALLA PARTENZA', C_WHITE end
    return 0, 'VIA!', C_GREEN
  end
  if not isRace() then return nil end
  local t = tts()
  local me = ac.getCar(0)

  if jumpStart and (phase == 'lights' or goTimer > 0) then return 0, 'PARTENZA ANTICIPATA', C_YELLOW end
  if goTimer > 0 then
    if formGo and phase == 'formation' then return 0, 'VIA AL GIRO DI FORMAZIONE', C_GREEN end
    return 0, 'VIA!', C_GREEN
  end

  -- prima del via: il conto alla rovescia e' al centro dello schermo (drawCountdown);
  -- il pannello compare solo per le luci quando non c'e' il giro di formazione
  if phase == 'pre' then
    if t > COUNTDOWN_HIDE then return nil end
    return litCount(t), FORMATION_LAP and 'PARTENZA GIRO DI FORMAZIONE' or 'PRONTI ALLA PARTENZA', C_WHITE
  end

  if phase == 'formation' then
    local g = grid[me.sessionID]
    local total, ready = gridStatus()
    local counter = string.format('Allineati %d/%d', ready, total)
    -- (v2.11) nel giro di formazione il semaforo non si vede: solo avvisi compatti
    -- (restituire la posizione, allineamento in piazzola). Il semaforo riappare
    -- quando il pilota e' fermo e allineato nella sua piazzola.
    if not g then return nil end
    local l = laps[me.sessionID]
    if me.isInPitlane then return nil end
    if ovNames and not ovPenalized then
      return 0, string.format('RESTITUISCI LA POSIZIONE  %ds', math.max(0, math.ceil(GIVEBACK_SEC - ovTimer))),
        C_YELLOW, 'fai passare ' .. table.concat(ovNames, ', '), 'banner'
    end
    if not l.back then return nil end
    local ok, long, lat, angle = alignment(me, g)
    if ok then return 0, 'P' .. g.slot .. '  ALLINEATO - ATTENDI IL SEMAFORO', C_GREEN, counter end
    local hint
    if long < -LONG_TOL then hint = string.format('AVANZA %.1f m', -long)
    elseif long > LONG_TOL then hint = string.format('ARRETRA %.1f m', long)
    elseif math.abs(lat) > LAT_TOL then hint = string.format('FUORI LINEA %.1f m', math.abs(lat))
    elseif angle > ANGLE_TOL then hint = 'RADDRIZZA L\'AUTO'
    else hint = 'FERMATI' end
    return 0, 'P' .. g.slot .. '  ' .. hint, C_YELLOW, 'piazzola P' .. g.slot .. '  -  ' .. counter, 'banner'
  end

  if phase == 'lights' and seq then
    if os.clock() < seq.startClock then return 0, 'PRONTI...', C_WHITE end
    return lastLit, 'PRONTI ALLA PARTENZA', C_WHITE
  end
  return nil
end


-- accensione animata delle luci
local lampOnAt, drawnLit = {}, 0
local function lampIntensity(i, lit)
  local now = os.clock()
  if lit < drawnLit then lampOnAt = {} end
  if i <= lit and not lampOnAt[i] then lampOnAt[i] = now end
  if i > lit then return 0 end
  return clamp((now - lampOnAt[i]) / 0.12, 0, 1)
end

local function drawHalo(c, r, k)
  if k <= 0 then return end
  for j = 4, 1, -1 do
    ui.drawCircleFilled(c, r * (1.15 + 0.32 * j), rgbm(1, 0.07, 0.03, 0.06 * k), 32)
  end
end

local function drawLamp(c, r, k, s)
  -- ghiera
  ui.drawCircleFilled(c, r * 1.2, rgbm(0.015, 0.015, 0.02, 1), 32)
  ui.drawCircle(c, r * 1.2, rgbm(0.30, 0.30, 0.33, 1), 32, 1.4 * s)
  -- lente spenta
  ui.drawCircleFilled(c, r, rgbm(0.11, 0.015, 0.02, 1), 32)
  ui.drawCircleFilled(c, r * 0.72, rgbm(0.16, 0.025, 0.03, 1), 32)
  -- lente accesa
  if k > 0 then
    ui.drawCircleFilled(c, r, rgbm(0.70, 0.02, 0.03, k), 32)
    ui.drawCircleFilled(c, r * 0.80, rgbm(1.0, 0.10, 0.06, k), 32)
    ui.drawCircleFilled(c, r * 0.48, rgbm(1.0, 0.50, 0.38, 0.85 * k), 32)
  end
  -- riflesso
  ui.drawCircleFilled(c + vec2(-r * 0.34, -r * 0.38), r * 0.20, rgbm(1, 1, 1, 0.10 + 0.30 * k), 16)
end

local function drawPanel(size, lit, label, color, sub)
  local s = cfg.scale
  local R = 12 * s

  -- ombra e corpo
  ui.drawRectFilled(vec2(3 * s, 5 * s), size + vec2(3 * s, 5 * s), rgbm(0, 0, 0, 0.35), R)
  ui.drawRectFilled(vec2(0, 0), size, rgbm(0.07, 0.07, 0.08, 0.96), R)
  vgrad(vec2(2 * s, 2 * s), vec2(size.x - 2 * s, size.y * 0.55), rgbm(0.16, 0.16, 0.18, 0.55), rgbm(0.07, 0.07, 0.08, 0))
  ui.drawRect(vec2(0, 0), size, rgbm(0.32, 0.32, 0.35, 1), R, nil, 1.5 * s)

  -- intestazione
  local headH = 30 * s
  text('VFACTOR', 15 * s, vec2(14 * s, 0), vec2(110 * s, headH), C_WHITE, true, ui.Alignment.Start)
  text('RACING', 15 * s, vec2(98 * s, 0), vec2(200 * s, headH), C_RED, true, ui.Alignment.Start)
  local tag = (phase == 'formation' or (phase == 'pre' and FORMATION_LAP)) and 'FORMATION LAP' or 'RACE START'
  text(tag, 11 * s, vec2(size.x - 160 * s, 0), vec2(size.x - 14 * s, headH), C_GREY, true, ui.Alignment.End)
  ui.drawRectFilled(vec2(14 * s, headH), vec2(size.x - 14 * s, headH + 2 * s), C_RED)

  -- gantry: 5 colonne x 2 luci
  local cols, rows = 5, 2
  local margin, gap = 18 * s, 10 * s
  local podTop, podH = headH + 12 * s, 108 * s
  local podW = (size.x - margin * 2 - gap * (cols - 1)) / cols
  local r = math.min(podW, podH / rows) * 0.33

  -- trave del gantry
  ui.drawRectFilled(vec2(margin - 6 * s, podTop + podH * 0.5 - 4 * s),
    vec2(size.x - margin + 6 * s, podTop + podH * 0.5 + 4 * s), rgbm(0.18, 0.18, 0.2, 1), 3 * s)

  local centers = {}
  for i = 1, cols do
    local x1 = margin + (i - 1) * (podW + gap)
    local p1, p2 = vec2(x1, podTop), vec2(x1 + podW, podTop + podH)
    ui.drawRectFilled(p1, p2, rgbm(0.025, 0.025, 0.03, 1), 9 * s)
    vgrad(p1 + vec2(2 * s, 2 * s), vec2(p2.x - 2 * s, p1.y + podH * 0.35), rgbm(0.12, 0.12, 0.14, 0.6), rgbm(0.03, 0.03, 0.035, 0))
    ui.drawRect(p1, p2, rgbm(0.22, 0.22, 0.25, 1), 9 * s, nil, 1.2 * s)
    local k = lampIntensity(i, lit)
    for row = 1, rows do
      centers[#centers + 1] = { c = vec2(x1 + podW / 2, podTop + podH * (row - 0.5) / rows), k = k }
    end
  end
  drawnLit = lit
  for _, l in ipairs(centers) do drawHalo(l.c, r, l.k) end
  for _, l in ipairs(centers) do drawLamp(l.c, r, l.k, s) end

  -- barra di stato
  local barTop = podTop + podH + 12 * s
  local b1, b2 = vec2(margin, barTop), vec2(size.x - margin, barTop + 30 * s)
  ui.drawRectFilled(b1, b2, rgbm(color.r, color.g, color.b, 0.14), 15 * s)
  ui.drawRect(b1, b2, rgbm(color.r, color.g, color.b, 0.85), 15 * s, nil, 1.5 * s)
  text(label, 15 * s, b1, b2, color, true)
  if sub then
    text(sub, 12 * s, vec2(0, b2.y + 2 * s), vec2(size.x, size.y - 4 * s), C_GREY, false)
  end
end

-- riquadro del drive through (solo per il pilota penalizzato)
local function drawPenaltyBanner()
  if not penalty or penalty.served or phase ~= 'done' or goTimer > 0 then return end
  local s = cfg.scale
  local size = vec2(BASE_W * s, 62 * s)
  local sm = sim()
  if cfg.x < 0 then cfg.x = (sm.windowWidth - size.x) / 2 end
  local me = ac.getCar(0)
  local left = math.max(0, DT_LAPS - (me.lapCount - penalty.lap0))
  local line1, line2, col
  if penalty.expired then
    line1, line2, col = 'DRIVE THROUGH NON SCONTATO', 'segnalato alla Direzione Gara', C_RED
  elseif penalty.inLane then
    line1, line2, col = 'DRIVE THROUGH IN CORSO', 'non fermarti ai box', C_YELLOW
  else
    line1 = 'DRIVE THROUGH  -  ' .. (penalty.reason or 'PENALITA\'')
    line2 = left <= 1 and 'ENTRA AI BOX IN QUESTO GIRO' or string.format('da scontare entro %d giri', left)
    col = C_YELLOW
  end
  ui.transparentWindow('vfrSemaforoDT', vec2(cfg.x, cfg.y), size, function()
    local R = 10 * s
    ui.drawRectFilled(vec2(3 * s, 4 * s), size + vec2(3 * s, 4 * s), rgbm(0, 0, 0, 0.35), R)
    ui.drawRectFilled(vec2(0, 0), size, rgbm(0.07, 0.07, 0.08, 0.96), R)
    ui.drawRectFilled(vec2(0, 0), vec2(8 * s, size.y), col, R)
    ui.drawRect(vec2(0, 0), size, rgbm(col.r, col.g, col.b, 0.9), R, nil, 1.5 * s)
    text(line1, 16 * s, vec2(16 * s, 4 * s), vec2(size.x - 8 * s, 34 * s), col, true)
    text(line2, 13 * s, vec2(16 * s, 32 * s), vec2(size.x - 8 * s, size.y - 4 * s), C_WHITE, false)
  end)
end

-- schermata di controllo: cosa legge lo script (!semaforo debug)
local function drawDebug()
  if not debugOn then return end
  local rows = {}
  for i = 0, sim().carsCount - 1 do
    local c = ac.getCar(i)
    local g = c and grid[c.sessionID]
    if g then
      local l = laps[c.sessionID]
      rows[#rows + 1] = { slot = g.slot, text = string.format('P%-2d %-22s ora P%-2d  prog %+.4f  %s%s%s  %s',
        g.slot, nameOf(c):sub(1, 22), formationRank(c), l.prog,
        l.left and 'L' or '-', l.half and 'H' or '-', l.back and 'B' or (l.off and 'O' or '-'),
        c.isInPitlane and 'PIT' or '') }
    end
  end
  table.sort(rows, function(a, b) return a.slot < b.slot end)
  local h = 40 + 18 * math.max(1, #rows)
  ui.transparentWindow('vfrSemaforoDebug', vec2(20, 200), vec2(520, h), function()
    ui.drawRectFilled(vec2(0, 0), vec2(520, h), rgbm(0, 0, 0, 0.8), 6)
    ui.dwriteDrawText(string.format('VFR SEMAFORO DEBUG  fase=%s  t=%.1f  griglia=%d', phase, tts(), #rows), 13, vec2(8, 6), C_YELLOW)
    for k, r in ipairs(rows) do
      ui.dwriteDrawText(r.text, 12, vec2(8, 12 + 18 * k), C_WHITE)
    end
  end)
end

-- (v2.9) conto alla rovescia grande al centro dello schermo, da quando il server
-- passa in gara fino al via (giro di formazione o partenza)
-- (v2.14) trascinamento con il mouse fatto "a mano" (come VFR Pit Info):
-- le finestre trasparenti degli script online non ricevono i click,
-- quindi si legge direttamente la posizione e i tasti del mouse
local dragOffset = {}
local function dragArea(id, pos, size, apply)
  local m = ui.mousePos()
  local inside = m.x >= pos.x and m.x <= pos.x + size.x and m.y >= pos.y and m.y <= pos.y + size.y
  if inside and ui.mouseClicked(ui.MouseButton.Left) then dragOffset[id] = m - pos end
  if dragOffset[id] then
    if ui.mouseDown(ui.MouseButton.Left) then
      local sm = sim()
      local np = m - dragOffset[id]
      apply(clamp(np.x, 0, sm.windowWidth - size.x), clamp(np.y, 0, sm.windowHeight - size.y))
    else
      dragOffset[id] = nil
    end
  end
end

local function drawCountdown()
  if testTime or not isRace() or phase ~= 'pre' then return end
  local t = tts()
  -- (v2.10) sparisce quando si accende la prima luce (COUNTDOWN_HIDE secondi prima del via)
  if t <= COUNTDOWN_HIDE then return end
  local s = cfg.scale
  local sm = sim()
  local size = vec2(440 * s, 176 * s)
  -- (v2.13) posizione spostabile con il mouse e salvata per ogni pilota
  if cfg.cdx < 0 or cfg.cdy < 0 then
    cfg.cdx = (sm.windowWidth - size.x) / 2
    cfg.cdy = sm.windowHeight * 0.42 - size.y / 2
  end
  local pos = vec2(cfg.cdx, cfg.cdy)
  local secs = math.max(0, math.ceil(t))
  local clock = string.format('%d:%02d', math.floor(secs / 60), secs % 60)
  local col = secs <= 10 and C_YELLOW or C_WHITE
  local title = FORMATION_LAP and 'GIRO DI FORMAZIONE TRA' or 'PARTENZA TRA'
  ui.transparentWindow('vfrSemaforoCountdown', pos, size + vec2(6 * s, 8 * s), function()
    local R = 14 * s
    ui.drawRectFilled(vec2(3 * s, 5 * s), size + vec2(3 * s, 5 * s), rgbm(0, 0, 0, 0.35), R)
    ui.drawRectFilled(vec2(0, 0), size, rgbm(0.07, 0.07, 0.08, 0.90), R)
    ui.drawRect(vec2(0, 0), size, rgbm(0.32, 0.32, 0.35, 1), R, nil, 1.5 * s)
    ui.drawRectFilled(vec2(0, 0), vec2(size.x, 4 * s), C_RED, R)
    text(title, 17 * s, vec2(0, 10 * s), vec2(size.x, 38 * s), C_GREY, true)
    text(clock, 76 * s, vec2(0, 34 * s), vec2(size.x, 132 * s), col, true)
    text(FORMATION_LAP and 'resta fermo nella tua piazzola' or 'VFACTOR RACING', 13 * s,
      vec2(0, 136 * s), vec2(size.x, size.y - 8 * s), C_GREY, false)
  end)
  dragArea('countdown', pos, size, function(x, y) cfg.cdx, cfg.cdy = x, y end)
end

function script.drawUI()
  drawCountdown()
  drawDebug()
  drawPenaltyBanner()
  local lit, label, color, sub, mode = displayState()
  if lit == nil then return end
  if mode == 'banner' then
    -- avviso compatto (stessa posizione del semaforo)
    local s = cfg.scale
    local size = vec2(BASE_W * s, 62 * s)
    local sm = sim()
    if cfg.x < 0 then cfg.x = (sm.windowWidth - size.x) / 2 end
    ui.transparentWindow('vfrSemaforoWarn', vec2(cfg.x, cfg.y), size + vec2(6 * s, 8 * s), function()
      local R = 10 * s
      ui.drawRectFilled(vec2(3 * s, 4 * s), size + vec2(3 * s, 4 * s), rgbm(0, 0, 0, 0.35), R)
      ui.drawRectFilled(vec2(0, 0), size, rgbm(0.07, 0.07, 0.08, 0.96), R)
      ui.drawRectFilled(vec2(0, 0), vec2(8 * s, size.y), color, R)
      ui.drawRect(vec2(0, 0), size, rgbm(color.r, color.g, color.b, 0.9), R, nil, 1.5 * s)
      text(label, 16 * s, vec2(16 * s, 4 * s), vec2(size.x - 8 * s, 34 * s), color, true)
      if sub then text(sub, 13 * s, vec2(16 * s, 32 * s), vec2(size.x - 8 * s, size.y - 4 * s), C_WHITE, false) end
    end)
    dragArea('panel', vec2(cfg.x, cfg.y), size, function(x, y) cfg.x, cfg.y = x, y end)
    return
  end

  local s = cfg.scale
  local size = vec2(BASE_W * s, (sub and BASE_H + 20 or BASE_H) * s)
  local sm = sim()
  if cfg.x < 0 then cfg.x = (sm.windowWidth - size.x) / 2 end

  ui.transparentWindow('vfrSemaforo', vec2(cfg.x, cfg.y), size + vec2(6 * s, 8 * s), function()
    drawPanel(size, lit, label, color, sub)
  end)
  dragArea('panel', vec2(cfg.x, cfg.y), size, function(x, y) cfg.x, cfg.y = x, y end)

  -- (v2.15) sotto il semaforo, in attesa in griglia: elenco dei piloti non allineati
  if phase == 'formation' then
    local list = notAlignedList()
    if #list > 0 then
      local MAXR = 12
      local rows = math.min(#list, MAXR) + (#list > MAXR and 1 or 0)
      local rowH = 18 * s
      local lsize = vec2(BASE_W * s, (30 + 0) * s + rows * rowH + 8 * s)
      local lpos = vec2(cfg.x, cfg.y + size.y + 8 * s)
      ui.transparentWindow('vfrSemaforoList', lpos, lsize + vec2(6 * s, 8 * s), function()
        local R = 10 * s
        ui.drawRectFilled(vec2(3 * s, 4 * s), lsize + vec2(3 * s, 4 * s), rgbm(0, 0, 0, 0.35), R)
        ui.drawRectFilled(vec2(0, 0), lsize, rgbm(0.07, 0.07, 0.08, 0.94), R)
        ui.drawRect(vec2(0, 0), lsize, rgbm(0.32, 0.32, 0.35, 1), R, nil, 1.5 * s)
        text(string.format('NON ALLINEATI (%d)', #list), 13 * s, vec2(14 * s, 4 * s), vec2(lsize.x - 14 * s, 26 * s), C_YELLOW, true, ui.Alignment.Start)
        for k = 1, math.min(#list, MAXR) do
          local e = list[k]
          local y = 28 * s + (k - 1) * rowH
          text('P' .. e.slot, 12 * s, vec2(14 * s, y), vec2(54 * s, y + rowH), C_GREY, true, ui.Alignment.Start)
          text(e.name, 12 * s, vec2(54 * s, y), vec2(lsize.x - 150 * s, y + rowH), C_WHITE, false, ui.Alignment.Start)
          text(e.status, 12 * s, vec2(lsize.x - 150 * s, y), vec2(lsize.x - 14 * s, y + rowH), C_GREY, false, ui.Alignment.End)
        end
        if #list > MAXR then
          local y = 28 * s + MAXR * rowH
          text(string.format('... e altri %d', #list - MAXR), 12 * s, vec2(14 * s, y), vec2(lsize.x - 14 * s, y + rowH), C_GREY, false, ui.Alignment.Start)
        end
      end)
    end
  end
end

-- ======= CHAT =======
ac.onChatMessage(function(message, senderCarIndex)
  if senderCarIndex ~= 0 then return false end
  local msg = message:lower()
  if msg:sub(1, 9) ~= '!semaforo' then return false end

  local arg = msg:match('^!semaforo%s+(%S+)')
  if arg == 'test' then
    testTime, goTimer, lastLit = 8, 0, 0
  elseif arg == 'size' then
    local v = tonumber(msg:match('size%s+([%d%.]+)'))
    if v then cfg.scale = clamp(v, 0.5, 2.5) end
  elseif arg == 'volume' then
    local v = tonumber(msg:match('volume%s+(%d+)'))
    if v then cfg.volume = clamp(v, 0, 100); cfg.muted = false; playSound(beepPlayer) end
  elseif arg == 'debug' then
    debugOn = not debugOn
  elseif arg == 'muto' then
    cfg.muted = not cfg.muted
  elseif arg == 'reset' then
    cfg.x, cfg.y, cfg.scale, cfg.volume, cfg.muted = -1, 60, 1.0, 80, false
    cfg.cdx, cfg.cdy = -1, -1
  elseif arg == 'via' and isDirector() and isRace() and phase == 'formation' then
    broadcastStart()
  elseif arg == 'stop' and isDirector() and phase == 'lights' then
    broadcastAbort()
  end
  return true
end)
