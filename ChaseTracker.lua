script_name('ChaseTracker')
script_author('Zhukoff')
script_version('2.2')

require 'lib.moonloader'
local sampev = require 'lib.samp.events'
local vk = require 'lib.vkeys'
local inicfg = require 'inicfg'
local imgui = require 'mimgui'
local ffi = require 'ffi'
local encoding = require 'encoding'
local wm = require 'lib.windows.message'
local dlstatus = require('moonloader').download_status

encoding.default = 'CP1251'
local u8 = encoding.UTF8

-- обновления берутся из update.json в корне репозитория (version + url на сам .lua)
local AUTO_UPDATE = true

local VERSION = thisScript().version or '2.2'
local REPO = 'https://raw.githubusercontent.com/Zhukoff42/ChaseTracker/main/'
local DIR = getWorkingDirectory() .. '\\ChaseTracker'
local SOUND = DIR .. '\\notification.mp3'
local JOURNAL = DIR .. '\\journal.json'
local INI = 'ChaseTracker'

local CHANGELOG = {
    { 'Версия 2.2: исправления', {
        'Краш, когда отпускаешь прицел после наведения на игрока (дистанция под прицелом), исправлен.',
        'ПКМ + E больше не открывает HUD погони. Погоня берётся двойным ПКМ или через /pursuit.',
        'ПКМ + E по умолчанию: наручники и вести за собой.',
        '/adv: фразу "Адвокат был вызван, время вызова" теперь говорит сам игрок в чат, после сообщения в рацию.' } },
    { 'Вызов адвоката: /adv', {
        'Включается в /chase, вкладка "Рация и вызовы".',
        'Выбираешь свой департамент и допросную, в рацию уходит готовое сообщение со временем.',
        'Теги департаментов, тег адвокатуры и сам текст можно поменять.' } },
    { 'Запрос подкрепления: /bk', {
        'Одна команда или клавиша: в рацию уходит твой район и текущая цель.',
        'Текст сообщений меняется в настройках.' } },
    { 'Исправления', {
        'Краш при выдаче розыска: команда больше не отправляется изнутри окна.',
        'Назначение клавиш в меню могло убить скрипт, исправлено.',
        'Плавное открытие меню работало только когда не было HUD.',
        'Скрипт больше не качает mp3 с гитхаба на старте, если автообновление выключено.',
        'Оружие 16-18 (гранаты, газ, молотов) теперь считается вооружённым нападением.',
        'Добавлены две цветовые темы.' } },
    { 'Тёмное меню и темы', {
        'Боковые вкладки, карточки, переключатели.',
        '6 цветовых тем и анимированный фон (его можно отключить).',
        'ESC закрывает меню и окна.' } },
    { 'Быстрые действия: ПКМ + E', {
        'Прицелься в игрока, держи ПКМ и нажми E.',
        'Выполняются только включённые пункты: /z, /pursuit, вытащить, наручники, вести за собой, права.',
        'Если игрок не в машине, /pull пропускается.' } },
    { 'Быстрый розыск: ПКМ + Q', {
        'Окно с твоими статьями, один клик выдаёт /su игроку из прицела.',
        'Список статей редактируется во вкладке "Розыск".' } },
    { 'Прочее', {
        'Дистанция до игрока под прицелом, права Миранды (/miranda), журнал смены.',
        'Кастомное оружие Аризоны (ID 71 и выше) считается оружием, холодное задаётся списком ID.',
        '/ctwpn показывает ID оружия в руках.' } },
}

local THEMES = {
    [0] = { name = 'Графит',  accent = {0.36, 0.62, 1.00} },
    [1] = { name = 'Изумруд', accent = {0.24, 0.80, 0.50} },
    [2] = { name = 'Лёд',     accent = {0.25, 0.80, 0.95} },
    [3] = { name = 'Аметист', accent = {0.70, 0.45, 0.98} },
    [4] = { name = 'Рубин',   accent = {0.95, 0.30, 0.38} },
    [5] = { name = 'Янтарь',  accent = {0.98, 0.70, 0.22} },
}
local THEME_MAX = 5

local DEPS = {
    { id = 'swat', tag = 'SWAT', room = 'СВАТ' },
    { id = 'fbi',  tag = 'FBI',  room = 'ФБР' },
    { id = 'lspd', tag = 'LSPD', room = 'ЛСПД' },
    { id = 'rcsd', tag = 'RCSD', room = 'РКШД' },
    { id = 'sfpd', tag = 'SFPD', room = 'СФПД' },
    { id = 'lvpd', tag = 'LVPD', room = 'ЛВПД' },
}

local DEFAULT = {
    main = {
        hud_x = 500, hud_y = 500, hud_scale = 1.0, hud_theme = 0, anim_bg = true,
        show_hud = true, show_nick = true, show_id = true, show_status = true, show_z_timer = true,
        show_dist = true, show_arrow = true, arrow_size = 18.0, arrow_anim = false,
        auto_pursuit = false, auto_chat_alerts = false, auto_z_renew = false, auto_bodycamera = false,
        auto_su = false, su_stars_armed = 4, su_reason_armed = '5.4', su_stars_unarmed = 2, su_reason_unarmed = '5.2', pick_stars = 1, su_x = 300, su_y = 300,
        bind_su_yes = 89, bind_su_no = 78, custom_melee = '111,130,131,133,134,135',
        bind_z = 49, bind_cuff = 0, bind_pull = 0, bind_gotome = 0, bind_domkrat = 53, binds_data = '[]',
        double_rmb = true, aim_dist = true, near_dist = 5.0,
        quick = true, bind_quick = 69, quick_delay = 1.2,
        q_z = false, q_pursuit = false, q_pull = false, q_cuff = true, q_gotome = true, q_miranda = false, cfg_ver = 0,
        quicksu = true, bind_quicksu = 81, articles_data = '[]',
        arrow_r = 0.90, arrow_g = 0.25, arrow_b = 0.25,
        adv_on = false, adv_tag = '', adv_dep = 'lspd', adv_room = 'lspd',
        adv_tpl = '/d {dep} - {adv} Требуется адвокат в допросную {room}. Время вызова: {time}',
        adv_gametime = false, utc = 3,
        bk_on = true, bind_bk = 0,
        bk_tpl = '/r Запрашиваю подкрепление, район: {zone}. Цель: {name} [{id}]',
        bk_tpl_free = '/r Запрашиваю подкрепление, район: {zone}',
        seen_version = ''
    },
    rp = {
        cuff = '/me снял наручники с тактического пояса и резким движением заковал руки подозреваемого',
        pull = '/me силой открыл дверь транспорта и вытащил подозреваемого наружу',
        gotome = '/me взял задержанного за заломленную руку и уверенно повел за собой',
        miranda1 = 'Вы задержаны. Вы имеете право хранить молчание.',
        miranda2 = 'Всё, что вы скажете, может быть использовано против вас в суде.',
        miranda3 = 'Вы имеете право на адвоката. Вам понятны ваши права?'
    }
}
for _, d in ipairs(DEPS) do
    DEFAULT.main['dep_' .. d.id .. '_tag'] = d.tag
    DEFAULT.main['dep_' .. d.id .. '_room'] = d.room
end

local cfg, rp, binds, articles = nil, nil, {}, {}
local chase = { active = false, name = '', id = -1, status = '', z_expiry = 0, z_name = '', alerts = {} }
local su = { active = false, id = -1, name = '', armed = false, till = 0, cooldown = {} }
local adv = { open = false, dep = 'lspd', room = 'lspd', touched = false }
local journal, counters = {}, { target = 0, su = 0, cuff = 0 }
local UI = {
    menu = imgui.new.bool(false), tab = 1, edit_hud = false, edit_su = false,
    waiting = nil, setter = nil, modal = nil, pick = nil, alpha = 0
}
local upd = { state = '', available = false, version = '', url = nil, changelog = nil, reload = false }
local FONT, bufs, anim = {}, {}, {}
local RANGES = ffi.new('unsigned short[7]', { 0x0020, 0x00FF, 0x0400, 0x045F, 0x2013, 0x2022, 0 })

-- vkeys кроме кодов клавиш хранит ещё и таблицы с функциями, их надо отсеять
local keys, keyList = {}, {}
for name, code in pairs(vk) do
    if type(code) == 'number' and type(name) == 'string' and name:find('^VK_') then
        keys[code] = (name:gsub('VK_', ''))
        if code ~= vk.VK_LBUTTON and code ~= vk.VK_RBUTTON then keyList[#keyList + 1] = code end
    end
end

local seq_busy, dirty_at, audio = false, nil, nil
local bodycam = { on = false, cmd = 0, seen = os.clock() }
local last_pursuit = { id = -1, time = 0 }
local bk_last = -10
local jobs = {}
local fade = 1
local lastErr = ''

-- utils
local function msg(text, color)
    sampAddChatMessage('[ChaseTracker] {' .. (color or 'FF6347') .. '}' .. text, -1)
end

-- команды из окон отправляем не прямо в кадре, а из главного цикла
local function later(fn) jobs[#jobs + 1] = fn end

local function guard(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        err = tostring(err)
        if err ~= lastErr then
            lastErr = err
            print('ChaseTracker: ' .. err)
        end
    end
    return ok
end

local function save()
    cfg.binds_data = encodeJson(binds)
    cfg.articles_data = encodeJson(articles)
    inicfg.save({ main = cfg, rp = rp }, INI)
    dirty_at = nil
end

local function touch() dirty_at = os.clock() end

local function keyName(id)
    if not id or id == 0 then return 'нет' end
    return keys[id] or tostring(id)
end

local function playSound()
    if audio == nil then
        audio = false
        local f = io.open(SOUND, 'rb')
        if f then
            local size = f:seek('end')
            f:close()
            if size and size > 2048 then
                local ok, h = pcall(loadAudioStream, SOUND)
                if ok and h then audio = h end
            end
        end
    end
    if audio then
        setAudioStreamState(audio, 0)
        setAudioStreamState(audio, 1)
    else
        addOneOffSound(0, 0, 0, 1138)
    end
end

local function nickOf(id)
    if id and id >= 0 and sampIsPlayerConnected(id) then return sampGetPlayerNickname(id) end
end

local function pedOf(id)
    if not nickOf(id) then return end
    local ok, ped = sampGetCharHandleBySampPlayerId(id)
    if ok and doesCharExist(ped) then return ped end
end

local function distTo(ped)
    local x, y, z = getCharCoordinates(PLAYER_PED)
    local px, py, pz = getCharCoordinates(ped)
    return getDistanceBetweenCoords3d(x, y, z, px, py, pz)
end

local function aimedPlayer()
    if not isKeyDown(vk.VK_RBUTTON) then return end
    local ok, ped = getCharPlayerIsTargeting(PLAYER_HANDLE)
    if not ok or not doesCharExist(ped) then return end
    local res, id = sampGetPlayerIdByCharHandle(ped)
    if res then return id, ped end
end

local function logEvent(kind, text)
    if counters[kind] then counters[kind] = counters[kind] + 1 end
    table.insert(journal, 1, { t = os.date('%d.%m %H:%M'), text = u8(text) })
    while #journal > 100 do table.remove(journal) end
    local f = io.open(JOURNAL, 'w')
    if f then f:write(encodeJson(journal)); f:close() end
end

-- chase
local function resetChase()
    chase.active, chase.id, chase.name, chase.status, chase.alerts = false, -1, '', '', {}
end

local function setTarget(id, status)
    local name = nickOf(id)
    if not name then return end
    local new = not chase.active or chase.name ~= name
    chase.active, chase.id, chase.name, chase.status = true, id, name, status
    if new then
        msg(string.format('Цель: %s [%d]', name, id), '00FF00')
        logEvent('target', string.format('Цель: %s [%d]', name, id))
    end
end

local function issueSu(id, stars, reason)
    if not nickOf(id) then return msg('Игрок вышел с сервера.') end
    stars = tonumber(stars) or 1
    sampProcessChatInput('/su ' .. id .. ' ' .. stars .. ', ' .. tostring(reason))
end

-- actions
local function say(text)
    if text and text ~= '' then
        sampSendChat(text)
        wait(math.floor(cfg.quick_delay * 1000))
    end
end

local function command(text)
    sampProcessChatInput(text)
    wait(math.floor(cfg.quick_delay * 1000))
end

-- один сценарий за раз, перед каждым шагом смотрим что игрок тот же и рядом
local function runSequence(id, list)
    if seq_busy then return msg('Предыдущее действие ещё выполняется.') end
    local name = nickOf(id)
    if not name then return end
    seq_busy = true
    lua_thread.create(function()
        local ok, err = pcall(function()
            local function valid(needNear)
                if nickOf(id) ~= name then return false end
                if not needNear then return true end
                local ped = pedOf(id)
                return ped ~= nil and distTo(ped) <= cfg.near_dist + 3
            end
            for _, step in ipairs(list) do
                if step == 'z' and valid() then
                    command('/z ' .. id)
                elseif step == 'pursuit' and valid() then
                    command('/pursuit ' .. id)
                elseif step == 'pull' and valid(true) then
                    local ped = pedOf(id)
                    if ped and isCharInAnyCar(ped) then say(rp.pull); command('/pull ' .. id) end
                elseif step == 'cuff' and valid(true) then
                    say(rp.cuff); command('/cuff ' .. id)
                elseif step == 'gotome' and valid(true) then
                    say(rp.gotome); command('/gotome ' .. id)
                elseif step == 'miranda' and valid(true) then
                    say(rp.miranda1); say(rp.miranda2); say(rp.miranda3)
                elseif not valid(step ~= 'z' and step ~= 'pursuit') then
                    msg('Действие прервано: цель далеко или вышла.')
                    break
                end
            end
        end)
        seq_busy = false
        if not ok then print('ChaseTracker: ' .. tostring(err)) end
    end)
end

local QUICK = {
    { 'q_z', 'z', 'Пометить /z' },
    { 'q_pursuit', 'pursuit', 'Начать /pursuit' },
    { 'q_pull', 'pull', 'Вытащить из транспорта /pull' },
    { 'q_cuff', 'cuff', 'Надеть наручники /cuff' },
    { 'q_gotome', 'gotome', 'Вести за собой /gotome' },
    { 'q_miranda', 'miranda', 'Зачитать права' },
}

local function quickAction()
    local id, ped = aimedPlayer()
    if not id then return end
    local list = {}
    for _, q in ipairs(QUICK) do
        if cfg[q[1]] then list[#list + 1] = q[2] end
    end
    if #list == 0 then return end
    if distTo(ped) > cfg.near_dist and (cfg.q_cuff or cfg.q_gotome or cfg.q_pull or cfg.q_miranda) then
        return msg(string.format('Слишком далеко: %.1f м.', distTo(ped)))
    end
    runSequence(id, list)
end

-- адвокат и подкрепление
local function fill(tpl, vars)
    return (tostring(tpl):gsub('{(%w+)}', function(k)
        if vars[k] ~= nil then return tostring(vars[k]) end
    end))
end

local function depById(id)
    for _, d in ipairs(DEPS) do
        if d.id == id then return d end
    end
    return DEPS[3]
end

local function depTag(id) return tostring(cfg['dep_' .. depById(id).id .. '_tag']) end
local function depRoom(id) return tostring(cfg['dep_' .. depById(id).id .. '_room']) end

local function serverTime()
    if cfg.adv_gametime then
        local h, m = getTimeOfDay()
        return string.format('%02d:%02d', h, m)
    end
    return os.date('!%H:%M', os.time() + (tonumber(cfg.utc) or 3) * 3600)
end

local function advMessage()
    return fill(cfg.adv_tpl, {
        dep = depTag(adv.dep), adv = cfg.adv_tag, room = depRoom(adv.room), time = serverTime()
    })
end

local function openAdv()
    adv.dep, adv.room, adv.touched, adv.open = cfg.adv_dep, cfg.adv_room, false, true
end

local function zoneName()
    local x, y, z = getCharCoordinates(PLAYER_PED)
    local ok, key = pcall(getNameOfZone, x, y, z)
    if ok and key and key ~= '' then
        local ok2, txt = pcall(getGxtText, key)
        if ok2 and type(txt) == 'string' and txt ~= '' and not txt:find('ERROR') then return txt end
        return tostring(key)
    end
    return string.format('%.0f, %.0f', x, y)
end

local function sendBackup()
    if os.clock() - bk_last < 4 then return msg('Подкрепление уже запрашивали, подожди пару секунд.') end
    bk_last = os.clock()
    local tpl = chase.active and cfg.bk_tpl or cfg.bk_tpl_free
    local text = fill(tpl, { zone = zoneName(), name = chase.name, id = chase.id })
    sampSendChat(text)
    logEvent('bk', 'Запрос подкрепления')
end

-- updates
local function newer(remote, current)
    local a, b = tostring(remote):gmatch('%d+'), tostring(current):gmatch('%d+')
    while true do
        local x, y = a(), b()
        if not x and not y then return false end
        x, y = tonumber(x) or 0, tonumber(y) or 0
        if x ~= y then return x > y end
    end
end

local function checkUpdate()
    if not AUTO_UPDATE then return end
    upd.state = 'Проверка...'
    local path = DIR .. '\\update.json'
    -- update.json лежит на гитхабе (не на jsDelivr), его кэш сам по себе короткий, поэтому ?t= тут работает
    downloadUrlToFile(REPO .. 'update.json?t=' .. os.time(), path, function(_, status)
        if status ~= dlstatus.STATUSEX_ENDDOWNLOAD then return end
        local f = io.open(path, 'r')
        if not f then upd.state = 'Не удалось проверить обновления'; return end
        local ok, data = pcall(decodeJson, f:read('*a'))
        f:close()
        os.remove(path)
        if ok and data and data.version and data.url and newer(data.version, VERSION) then
            upd.version, upd.url, upd.changelog = tostring(data.version), tostring(data.url), data.changelog
            upd.state = 'Доступна версия ' .. upd.version
            upd.available = true
            UI.modal = 'update'
        else
            upd.state = ok and data and 'Установлена последняя версия' or 'Ошибка в update.json'
        end
    end)
end

local function performUpdate()
    if not upd.url then upd.state = 'Ошибка при скачивании'; return end
    upd.state = 'Скачивание...'
    local tmp = DIR .. '\\update.tmp'
    -- url берём из update.json как есть: это jsDelivr, у него свой CDN-кэш,
    -- добавлять ?t= к нему бессмысленно, он игнорирует query-параметры при кэшировании
    downloadUrlToFile(upd.url, tmp, function(_, status)
        if status ~= dlstatus.STATUSEX_ENDDOWNLOAD then return end
        local f = io.open(tmp, 'rb')
        local body = f and f:read('*a')
        if f then f:close(); os.remove(tmp) end
        -- чтобы не затереть рабочий скрипт пустым файлом или страницей с ошибкой
        if body and body:find("script_name%('ChaseTracker'%)") then
            local out = io.open(thisScript().path, 'wb')
            if out then out:write(body); out:close(); upd.reload = true; return end
        end
        upd.state = 'Ошибка при скачивании'
        msg('Обновление не установлено.')
    end)
end

-- ui helpers
local function V(x, y) return imgui.ImVec2(x, y) end
local function rgba(r, g, b, a) return imgui.ImVec4(r, g, b, a or 1) end
local function accent(a)
    local c = (THEMES[cfg.hud_theme] or THEMES[0]).accent
    return rgba(c[1], c[2], c[3], a or 1)
end
local function U(c) return imgui.ColorConvertFloat4ToU32(c) end
local function col(r, g, b, a) return U(rgba(r, g, b, (a or 1) * fade)) end
local function acc(a) return U(accent((a or 1) * fade)) end

local function textSize(s, font)
    if type(s) ~= 'string' then return V(0, 0) end
    if font then imgui.PushFont(font) end
    local size = imgui.CalcTextSize(s)
    if font then imgui.PopFont() end
    return size
end

local function drawText(dl, x, y, color, s, font)
    if type(s) ~= 'string' then return end
    if font then imgui.PushFont(font) end
    dl:AddText(V(x, y), color, s)
    if font then imgui.PopFont() end
end

local function label(s, color, font)
    if font then imgui.PushFont(font) end
    imgui.PushStyleColor(imgui.Col.Text, color or rgba(0.93, 0.94, 0.96))
    imgui.PushTextWrapPos(0)
    imgui.TextUnformatted(u8(tostring(s or '')))
    imgui.PopTextWrapPos()
    imgui.PopStyleColor()
    if font then imgui.PopFont() end
end

local function hint(s) label(s, rgba(0.52, 0.55, 0.62), FONT.small) end

-- карточка с фоном; ChannelsMerge всегда должен отработать, иначе draw list ломает рендер
local function card(title, body)
    local dl = imgui.GetWindowDrawList()
    local top, w = imgui.GetCursorScreenPos(), imgui.GetContentRegionAvail().x
    dl:ChannelsSplit(2)
    local ok, err = pcall(function()
        dl:ChannelsSetCurrent(1)
        imgui.Dummy(V(0, 4))
        imgui.Indent(14)
        imgui.BeginGroup()
        guard(function()
            if title then label(title, accent(), FONT.bold) end
            body()
        end)
        imgui.EndGroup()
        local mx = imgui.GetItemRectMax()
        imgui.Unindent(14)
        imgui.Dummy(V(0, 4))
        dl:ChannelsSetCurrent(0)
        local a, b = V(top.x, top.y), V(top.x + w, mx.y + 12)
        dl:AddRectFilled(a, b, col(0.08, 0.085, 0.105, 0.82), 10)
        dl:AddRect(a, b, col(1, 1, 1, 0.07), 10)
    end)
    dl:ChannelsMerge()
    if not ok then
        err = tostring(err)
        if err ~= lastErr then
            lastErr = err
            print('ChaseTracker: ' .. err)
        end
    end
    imgui.Dummy(V(0, 8))
end

local function toggle(text, key, tbl)
    tbl = tbl or cfg
    local dl, p = imgui.GetWindowDrawList(), imgui.GetCursorScreenPos()
    local w = imgui.GetContentRegionAvail().x - 14
    if imgui.InvisibleButton('##t' .. key, V(w, 28)) then tbl[key] = not tbl[key]; save() end
    local t = anim[key] or (tbl[key] and 1 or 0)
    t = t + ((tbl[key] and 1 or 0) - t) * math.min(1, imgui.GetIO().DeltaTime * 16)
    anim[key] = t
    drawText(dl, p.x, p.y + 6, col(0.93, 0.94, 0.96), u8(text))
    local x, y = p.x + w - 40, p.y + 4
    dl:AddRectFilled(V(x, y), V(x + 40, y + 20), col(0.17, 0.18, 0.22), 10)
    dl:AddRectFilled(V(x, y), V(x + 40, y + 20), acc(t), 10)
    dl:AddCircleFilled(V(x + 10 + 20 * t, y + 10), 7, col(0.96, 0.97, 1), 20)
end

local function button(text, w, h, primary)
    imgui.PushStyleColor(imgui.Col.Button, primary and accent(0.80) or rgba(0.15, 0.16, 0.20))
    imgui.PushStyleColor(imgui.Col.ButtonHovered, primary and accent(1) or rgba(0.21, 0.23, 0.28))
    imgui.PushStyleColor(imgui.Col.ButtonActive, accent(0.65))
    local clicked = imgui.Button(text, V(w or 0, h or 28))
    imgui.PopStyleColor(3)
    return clicked
end

local function capture(id, setter) UI.waiting, UI.setter = id, setter end

local function bindRow(text, key)
    local y = imgui.GetCursorPosY()
    imgui.SetCursorPosY(y + 5)
    label(text)
    imgui.SameLine(300)
    imgui.SetCursorPosY(y)
    local name = UI.waiting == key and 'Жми клавишу... (ESC)' or keyName(cfg[key])
    if button(u8(name) .. '##' .. key, 190) then
        capture(key, function(v) cfg[key] = v; save() end)
    end
end

-- text может быть nil, тогда поле без подписи; w задаёт ширину
local function input(text, tbl, key, w)
    local id = key .. (tbl == rp and '_rp' or '')
    if not bufs[id] then
        bufs[id] = imgui.new.char[512]()
        imgui.StrCopy(bufs[id], u8(tostring(tbl[key])))
    end
    if text then hint(text) end
    imgui.PushItemWidth(w or (imgui.GetContentRegionAvail().x - 14))
    if imgui.InputText('##' .. id, bufs[id], 512) then
        tbl[key] = u8:decode(ffi.string(bufs[id]))
        touch()
    end
    imgui.PopItemWidth()
end

local function slider(text, key, mn, mx, fmt)
    local ref = imgui.new.float[1](cfg[key])
    hint(text)
    imgui.PushItemWidth(imgui.GetContentRegionAvail().x - 14)
    if imgui.SliderFloat('##' .. key, ref, mn, mx, fmt or '%.1f') then cfg[key] = ref[0]; touch() end
    imgui.PopItemWidth()
end

local function sliderInt(text, key, mn, mx)
    local ref = imgui.new.int(tonumber(cfg[key]) or 0)
    hint(text)
    imgui.PushItemWidth(imgui.GetContentRegionAvail().x - 14)
    if imgui.SliderInt('##' .. key, ref, mn, mx) then cfg[key] = ref[0]; touch() end
    imgui.PopItemWidth()
end

-- сетка кнопок по 3 в ряд, items = { {id=, text=}, ... }
local function pickGrid(items, current, onPick, tag)
    for i, it in ipairs(items) do
        if (i - 1) % 3 ~= 0 then imgui.SameLine() end
        if button(it.text .. '##' .. tag .. it.id, 118, 28, current == it.id) then onPick(it.id) end
    end
end

-- tabs
local tabs = {}

tabs[1] = { 'Быстрые действия', function()
    card('ПКМ + клавиша по игроку в прицеле', function()
        toggle('Быстрые действия включены', 'quick')
        bindRow('Клавиша (вместе с ПКМ)', 'bind_quick')
    end)
    card('Что делать (сверху вниз по порядку). Погоня сюда не входит: она берётся двойным ПКМ', function()
        for _, q in ipairs(QUICK) do toggle(q[3], q[1]) end
        slider('Пауза между сообщениями, сек (против антифлуда)', 'quick_delay', 0.8, 3.0)
        slider('Дистанция задержания, м', 'near_dist', 2.0, 10.0)
    end)
    card('Прицел', function()
        toggle('Показывать дистанцию до игрока в прицеле', 'aim_dist')
        toggle('Захват цели двойным ПКМ', 'double_rmb')
    end)
end }

tabs[2] = { 'Розыск', function()
    card('Авторозыск при уроне', function()
        toggle('Спрашивать о розыске, когда на меня напали', 'auto_su')
        sliderInt('Звёзды без оружия', 'su_stars_unarmed', 1, 6)
        input('Причина без оружия', cfg, 'su_reason_unarmed')
        sliderInt('Звёзды с оружием', 'su_stars_armed', 1, 6)
        input('Причина с оружием', cfg, 'su_reason_armed')
        input('ID кастомного холодного оружия через запятую (узнать: /ctwpn)', cfg, 'custom_melee')
        bindRow('Выдать розыск', 'bind_su_yes')
        bindRow('Отказаться', 'bind_su_no')
        if button(u8(UI.edit_su and 'Сохранить позицию окна' or 'Переместить окно розыска'), 260) then
            UI.edit_su = not UI.edit_su; save()
        end
    end)
    card('Быстрый розыск: ПКМ + клавиша', function()
        toggle('Быстрый розыск включён', 'quicksu')
        bindRow('Клавиша (вместе с ПКМ)', 'bind_quicksu')
        bufs.article = bufs.article or imgui.new.char[128]()
        imgui.PushItemWidth(imgui.GetContentRegionAvail().x - 130)
        imgui.InputTextWithHint('##article', u8'Например: 3 Неподчинение', bufs.article, 128)
        imgui.PopItemWidth()
        imgui.SameLine()
        if button(u8'Добавить', 100) and ffi.string(bufs.article) ~= '' then
            table.insert(articles, ffi.string(bufs.article))
            bufs.article[0] = 0
            save()
        end
        for i, a in ipairs(articles) do
            if button('X##a' .. i, 28, 24) then table.remove(articles, i); save(); break end
            imgui.SameLine()
            imgui.TextUnformatted(tostring(a))
        end
    end)
end }

tabs[3] = { 'Погоня и HUD', function()
    card('Автоматизация', function()
        toggle('Начинать преследование после выдачи розыска', 'auto_pursuit')
        toggle('Оповещать о таймере /z', 'auto_chat_alerts')
        toggle('Автопродление /z (нужны оповещения)', 'auto_z_renew')
        toggle('Автоматически включать боди-камеру', 'auto_bodycamera')
    end)
    card('Окно погони', function()
        toggle('Показывать HUD', 'show_hud')
        toggle('Ник цели', 'show_nick')
        toggle('ID игрока', 'show_id')
        toggle('Статус', 'show_status')
        toggle('Таймер /z', 'show_z_timer')
        toggle('Дистанция до видимой цели', 'show_dist')
        toggle('Маркер над целью', 'show_arrow')
        toggle('Анимация маркера', 'arrow_anim')
        slider('Масштаб HUD', 'hud_scale', 0.7, 2.0)
        slider('Размер маркера', 'arrow_size', 5, 50, '%.0f')
        local c = imgui.new.float[3](cfg.arrow_r, cfg.arrow_g, cfg.arrow_b)
        hint('Цвет маркера')
        if imgui.ColorEdit3('##arrowcol', c) then cfg.arrow_r, cfg.arrow_g, cfg.arrow_b = c[0], c[1], c[2]; touch() end
        if button(u8(UI.edit_hud and 'Сохранить позицию HUD' or 'Переместить HUD'), 260) then
            UI.edit_hud = not UI.edit_hud; save()
        end
    end)
end }

tabs[4] = { 'Бинды и отыгровки', function()
    card('Клавиши по текущей цели', function()
        bindRow('/z', 'bind_z')
        bindRow('/cuff', 'bind_cuff')
        bindRow('/pull', 'bind_pull')
        bindRow('/gotome', 'bind_gotome')
        bindRow('/domkrat', 'bind_domkrat')
    end)
    card('Свои команды', function()
        hint('Тег {id} подставит ID текущей цели.')
        bufs.cmd = bufs.cmd or imgui.new.char[256]()
        imgui.PushItemWidth(imgui.GetContentRegionAvail().x - 240)
        imgui.InputTextWithHint('##cmd', u8'/su {id} 3 Неподчинение', bufs.cmd, 256)
        imgui.PopItemWidth()
        imgui.SameLine()
        local k = UI.waiting == 'newbind' and 'Жми...' or (UI.newkey and keyName(UI.newkey) or 'Клавиша')
        if button(u8(k) .. '##new', 100) then
            capture('newbind', function(v) UI.newkey = v ~= 0 and v or nil end)
        end
        imgui.SameLine()
        if button(u8'Добавить', 100) and UI.newkey and ffi.string(bufs.cmd) ~= '' then
            table.insert(binds, { key = UI.newkey, cmd = ffi.string(bufs.cmd) })
            bufs.cmd[0], UI.newkey = 0, nil
            save()
        end
        for i, b in ipairs(binds) do
            if button('X##b' .. i, 28, 24) then table.remove(binds, i); save(); break end
            imgui.SameLine()
            imgui.TextUnformatted('[' .. keyName(b.key) .. ']  ' .. tostring(b.cmd))
        end
    end)
    card('Отыгровки', function()
        input('Наручники', rp, 'cuff')
        input('Вытащить из транспорта', rp, 'pull')
        input('Вести за собой', rp, 'gotome')
        input('Права, строка 1', rp, 'miranda1')
        input('Права, строка 2', rp, 'miranda2')
        input('Права, строка 3', rp, 'miranda3')
    end)
end }

tabs[5] = { 'Рация и вызовы', function()
    card('Вызов адвоката: /adv', function()
        toggle('Включить команду /adv', 'adv_on')
        if cfg.adv_on then
            input('Тег адвокатуры (обязательно)', cfg, 'adv_tag')
            input('Шаблон сообщения: {dep} {adv} {room} {time}', cfg, 'adv_tpl')
            toggle('Время с игровых часов (вместо UTC)', 'adv_gametime')
            if not cfg.adv_gametime then
                sliderInt('Часовой пояс сервера, UTC+', 'utc', -12, 14)
            end
            hint('Сейчас в сообщении будет: ' .. serverTime())
        else
            hint('После включения в чате пишешь /adv, выбираешь департамент и допросную.')
        end
    end)
    if cfg.adv_on then
        card('Департаменты', function()
            hint('Тег идёт в /d после команды, допросная подставляется в текст.')
            hint('Департамент')
            imgui.SameLine(100); hint('Тег в /d')
            imgui.SameLine(240); hint('Допросная в тексте')
            for _, d in ipairs(DEPS) do
                local y = imgui.GetCursorPosY()
                imgui.SetCursorPosY(y + 4)
                label(d.tag)
                imgui.SameLine(100)
                imgui.SetCursorPosY(y)
                input(nil, cfg, 'dep_' .. d.id .. '_tag', 120)
                imgui.SameLine(240)
                imgui.SetCursorPosY(y)
                input(nil, cfg, 'dep_' .. d.id .. '_room', 200)
            end
        end)
    end
    card('Запрос подкрепления: /bk', function()
        toggle('Включить команду /bk и клавишу', 'bk_on')
        bindRow('Клавиша запроса', 'bind_bk')
        input('Текст при активной цели: {zone} {name} {id}', cfg, 'bk_tpl')
        input('Текст без цели: {zone}', cfg, 'bk_tpl_free')
    end)
end }

tabs[6] = { 'Журнал', function()
    card('За эту сессию', function()
        label(string.format('Целей: %d     Розысков: %d     Наручников: %d', counters.target, counters.su, counters.cuff))
        if button(u8'Скопировать журнал', 200, 28, true) then
            local out = {}
            for _, e in ipairs(journal) do out[#out + 1] = e.t .. ' ' .. u8:decode(e.text) end
            setClipboardText(table.concat(out, '\r\n'))
            msg('Журнал скопирован.', '00FF00')
        end
        imgui.SameLine()
        if button(u8'Очистить', 120) then
            journal, counters = {}, { target = 0, su = 0, cuff = 0 }
            os.remove(JOURNAL)
        end
    end)
    card('Последние события', function()
        if #journal == 0 then hint('Пока пусто.') end
        for i = 1, math.min(#journal, 40) do imgui.TextUnformatted(journal[i].t .. '   ' .. journal[i].text) end
    end)
end }

tabs[7] = { 'Информация', function()
    card('ChaseTracker ' .. VERSION, function()
        label('Автор: Zhukoff')
        hint('/chase - меню\n/trg [id] - цель (без id сброс)\n/pursuit [id] - погоня\n/miranda - зачитать права\n/adv - вызов адвоката\n/bk - запрос подкрепления\n/ctwpn - ID оружия в руках')
        if button(u8'Что нового', 200, 32, true) then UI.modal = 'news' end
    end)
    card('Обновления', function()
        if AUTO_UPDATE then
            label(upd.state ~= '' and upd.state or 'Проверка ещё не запускалась')
            if button(u8'Проверить обновления', 220) then checkUpdate() end
            if upd.available then
                imgui.SameLine()
                if button(u8'Подробнее', 140, 28, true) then UI.modal = 'update' end
            end
        else
            hint('Автообновление выключено на время тестирования.')
        end
    end)
    card('Внешний вид', function()
        for i = 0, THEME_MAX do
            if i % 3 ~= 0 then imgui.SameLine() end
            if button(u8(THEMES[i].name) .. '##th', 120, 28, cfg.hud_theme == i) then cfg.hud_theme = i; save() end
        end
        toggle('Анимированный фон меню', 'anim_bg')
    end)
end }

-- windows
local function pushWindow()
    imgui.PushFont(FONT.body)
    imgui.PushStyleColor(imgui.Col.WindowBg, rgba(0.035, 0.038, 0.050, 0.97))
    imgui.PushStyleColor(imgui.Col.FrameBg, rgba(0.13, 0.14, 0.18))
    imgui.PushStyleColor(imgui.Col.SliderGrab, accent(0.9))
    imgui.PushStyleColor(imgui.Col.SliderGrabActive, accent())
    imgui.PushStyleVarFloat(imgui.StyleVar.WindowRounding, 14)
    imgui.PushStyleVarFloat(imgui.StyleVar.FrameRounding, 7)
    imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, V(0, 0))
end

local function popWindow()
    imgui.PopStyleVar(3)
    imgui.PopStyleColor(4)
    imgui.PopFont()
end

local BARE = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize + imgui.WindowFlags.NoCollapse
    + imgui.WindowFlags.NoScrollbar + imgui.WindowFlags.NoScrollWithMouse + imgui.WindowFlags.NoSavedSettings

local function drawBackground(dl, p, w, h)
    local c = (THEMES[cfg.hud_theme] or THEMES[0]).accent
    local t = os.clock()
    dl:PushClipRect(p, V(p.x + w, p.y + h), true)
    for n = 1, 2 do
        local cx = p.x + w * (0.30 + 0.40 * (n - 1) + 0.12 * math.sin(t / (5 + n * 2)))
        local cy = p.y + h * (0.45 + 0.28 * math.cos(t / (6 + n * 3)))
        for i = 8, 1, -1 do
            dl:AddCircleFilled(V(cx, cy), 36 * i, col(c[1], c[2], c[3], 0.009), 40)
        end
    end
    dl:PopClipRect()
end

imgui.OnFrame(function() return cfg ~= nil and UI.menu[0] and not UI.modal and not UI.pick and not adv.open end, function(self)
    self.HideCursor = false
    UI.alpha = math.min(1, UI.alpha + imgui.GetIO().DeltaTime * 6)
    fade = UI.alpha
    local sw, sh = getScreenResolution()
    local W, H = 780, math.min(540, sh - 40)
    imgui.SetNextWindowPos(V(sw / 2, sh / 2), imgui.Cond.FirstUseEver, V(0.5, 0.5))
    imgui.SetNextWindowSize(V(W, H), imgui.Cond.Always)
    imgui.PushStyleVarFloat(imgui.StyleVar.Alpha, UI.alpha)
    pushWindow()
    if imgui.Begin('##ct_menu', nil, BARE) then
        guard(function()
            local dl, p = imgui.GetWindowDrawList(), imgui.GetWindowPos()
            if cfg.anim_bg then drawBackground(dl, p, W, H) end
            dl:AddRect(p, V(p.x + W, p.y + H), acc(0.28), 14)
            drawText(dl, p.x + 20, p.y + 14, col(0.95, 0.96, 1), 'ChaseTracker', FONT.head)
            drawText(dl, p.x + 150, p.y + 19, acc(), 'v' .. VERSION, FONT.small)
            dl:AddLine(V(p.x, p.y + 50), V(p.x + W, p.y + 50), col(1, 1, 1, 0.07))
            imgui.SetCursorPos(V(W - 42, 11))
            if button('X##close', 28, 28) then UI.menu[0] = false end

            for i, tab in ipairs(tabs) do
                local y = 62 + (i - 1) * 42
                imgui.SetCursorPos(V(10, y))
                if imgui.InvisibleButton('##tab' .. i, V(170, 36)) then UI.tab = i end
                local a, b = V(p.x + 10, p.y + y), V(p.x + 180, p.y + y + 36)
                if UI.tab == i then
                    dl:AddRectFilled(a, b, acc(0.18), 9)
                    dl:AddRectFilled(V(a.x, a.y + 9), V(a.x + 3, b.y - 9), acc(), 2)
                elseif imgui.IsItemHovered() then
                    dl:AddRectFilled(a, b, col(1, 1, 1, 0.05), 9)
                end
                drawText(dl, a.x + 14, a.y + 10, UI.tab == i and col(1, 1, 1) or col(0.58, 0.61, 0.68), u8(tab[1]))
            end

            imgui.SetCursorPos(V(192, 60))
            imgui.PushStyleColor(imgui.Col.ChildBg, rgba(0, 0, 0, 0))
            imgui.BeginChild('##content' .. UI.tab, V(W - 202, H - 70), false)
            guard(tabs[UI.tab][2])
            imgui.EndChild()
            imgui.PopStyleColor()
        end)
    end
    imgui.End()
    popWindow()
    imgui.PopStyleVar()
end)

-- что нового и обновление, поверх затемнённого экрана
imgui.OnFrame(function() return cfg ~= nil and UI.modal ~= nil end, function(self)
    self.HideCursor = false
    fade = 1
    local sw, sh = getScreenResolution()
    local isUpdate = UI.modal == 'update'
    imgui.SetNextWindowPos(V(0, 0), imgui.Cond.Always)
    imgui.SetNextWindowSize(V(sw, sh), imgui.Cond.Always)
    imgui.SetNextWindowFocus()
    imgui.PushStyleColor(imgui.Col.WindowBg, rgba(0, 0, 0, 0.65))
    imgui.PushStyleVarFloat(imgui.StyleVar.WindowRounding, 0)
    imgui.PushStyleVarFloat(imgui.StyleVar.WindowBorderSize, 0)
    imgui.PushFont(FONT.body)
    if imgui.Begin('##ct_dim', nil, BARE + imgui.WindowFlags.NoMove) then
        guard(function()
            local W, H = 560, math.min(520, sh - 60)
            imgui.SetCursorPos(V((sw - W) / 2, (sh - H) / 2))
            imgui.PushStyleColor(imgui.Col.ChildBg, rgba(0.045, 0.05, 0.065, 1))
            imgui.PushStyleVarFloat(imgui.StyleVar.ChildRounding, 14)
            imgui.BeginChild('##ct_modal', V(W, H), false, imgui.WindowFlags.NoScrollbar)
            guard(function()
                local dl, p = imgui.GetWindowDrawList(), imgui.GetWindowPos()
                dl:AddRect(p, V(p.x + W, p.y + H), acc(0.55), 14)
                drawText(dl, p.x + 22, p.y + 18, col(1, 1, 1), u8(isUpdate and 'Доступно обновление' or 'Что нового'), FONT.head)
                local ver = isUpdate and (VERSION .. '  >  ' .. upd.version) or ('ChaseTracker ' .. VERSION)
                drawText(dl, p.x + 22, p.y + 44, acc(), ver, FONT.small)
                imgui.SetCursorPos(V(16, 72))
                imgui.BeginChild('##ct_list', V(W - 24, H - 132), false)
                guard(function()
                    local remote = isUpdate and type(upd.changelog) == 'table'
                    if isUpdate and not remote then hint('Список изменений не опубликован.') end
                    for _, block in ipairs(remote and upd.changelog or (isUpdate and {} or CHANGELOG)) do
                        card(nil, function()
                            -- в Update.json текст уже в UTF-8
                            local function conv(s) if remote then return u8:decode(tostring(s)) end return s end
                            label(conv(block[1]), accent(), FONT.bold)
                            for _, line in ipairs(block[2]) do label('•  ' .. conv(line)) end
                        end)
                    end
                end)
                imgui.EndChild()
                imgui.SetCursorPos(V(22, H - 50))
                if isUpdate then
                    if button(u8'Обновить сейчас', 250, 34, true) then UI.modal = nil; performUpdate() end
                    imgui.SameLine()
                    if button(u8'Позже', 258, 34) then UI.modal = nil end
                elseif button(u8'Понятно', W - 44, 34, true) then
                    UI.modal = nil
                    cfg.seen_version = VERSION
                    save()
                end
            end)
            imgui.EndChild()
            imgui.PopStyleVar()
            imgui.PopStyleColor()
        end)
    end
    imgui.End()
    imgui.PopStyleVar(2)
    imgui.PopStyleColor()
    imgui.PopFont()
end)

-- быстрый розыск. сам /su уходит через later, не из кадра
imgui.OnFrame(function() return cfg ~= nil and UI.pick ~= nil end, function(self)
    self.HideCursor = false
    fade = 1
    local sw, sh = getScreenResolution()
    imgui.SetNextWindowPos(V(sw / 2, sh / 2), imgui.Cond.Always, V(0.5, 0.5))
    imgui.SetNextWindowSize(V(360, math.min(460, 150 + #articles * 36)), imgui.Cond.Always)
    pushWindow()
    if imgui.Begin('##ct_pick', nil, imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize) then
        guard(function()
            local pick = UI.pick
            if not pick then return end
            imgui.Dummy(V(0, 6))
            imgui.Indent(14)
            label('Розыск: ' .. pick.name .. ' [' .. pick.id .. ']', accent(), FONT.bold)
            sliderInt('Звёзды', 'pick_stars', 1, 6)
            if #articles == 0 then hint('Добавь статьи в /chase, вкладка "Розыск".') end
            local chosen
            for i, a in ipairs(articles) do
                if button(tostring(a) .. '##p' .. i, 332) then chosen = a end
            end
            if button(u8'Отмена', 332) then UI.pick = nil end
            imgui.Unindent(14)
            if chosen then
                UI.pick = nil
                local id, name, article, stars = pick.id, pick.name, u8:decode(chosen), cfg.pick_stars
                later(function()
                    if nickOf(id) == name then issueSu(id, stars, article) end
                end)
            end
        end)
    end
    imgui.End()
    popWindow()
end)

-- меню вызова адвоката
imgui.OnFrame(function() return cfg ~= nil and adv.open end, function(self)
    self.HideCursor = false
    fade = 1
    local sw, sh = getScreenResolution()
    imgui.SetNextWindowPos(V(sw / 2, sh / 2), imgui.Cond.Always, V(0.5, 0.5))
    imgui.SetNextWindowSize(V(420, 392), imgui.Cond.Always)
    pushWindow()
    if imgui.Begin('##ct_adv', nil, BARE) then
        guard(function()
            local dl, p = imgui.GetWindowDrawList(), imgui.GetWindowPos()
            dl:AddRect(p, V(p.x + 420, p.y + 392), acc(0.45), 14)
            imgui.Dummy(V(0, 12))
            imgui.Indent(16)
            label('Вызов адвоката', accent(), FONT.head)
            imgui.Dummy(V(0, 4))

            hint('Ты из департамента')
            local deps, rooms = {}, {}
            for _, d in ipairs(DEPS) do
                deps[#deps + 1] = { id = d.id, text = u8(depTag(d.id)) }
                rooms[#rooms + 1] = { id = d.id, text = u8(depRoom(d.id)) }
            end
            pickGrid(deps, adv.dep, function(id)
                adv.dep = id
                if not adv.touched then adv.room = id end
            end, 'dep')

            imgui.Dummy(V(0, 6))
            hint('Допросная, в которой ты находишься')
            pickGrid(rooms, adv.room, function(id) adv.room = id; adv.touched = true end, 'room')

            imgui.Dummy(V(0, 8))
            hint('Будет отправлено:')
            label(advMessage())

            imgui.SetCursorPosY(392 - 52)
            if button(u8'Отправить', 186, 34, true) then
                adv.open = false
                cfg.adv_dep, cfg.adv_room = adv.dep, adv.room
                touch()
                local text = advMessage()
                local callTime = serverTime()
                local roomName = depRoom(adv.room)
                -- из кадра ничего не отправляем: сначала сообщение в рацию, потом фраза задержанному от лица игрока
                later(function()
                    lua_thread.create(function()
                        local ok, err = pcall(function()
                            if #text > 140 then msg('Сообщение длинное, сервер может его обрезать. Сократи шаблон в настройках.') end
                            sampSendChat(text)
                            wait(math.floor(cfg.quick_delay * 1000))
                            sampSendChat('Адвокат был вызван, время вызова "' .. callTime .. '"')
                            logEvent('adv', 'Вызов адвоката: допросная ' .. roomName)
                        end)
                        if not ok then print('ChaseTracker: ' .. tostring(err)) end
                    end)
                end)
            end
            imgui.SameLine()
            if button(u8'Отмена', 186, 34) then adv.open = false end
            imgui.Unindent(16)
        end)
    end
    imgui.End()
    popWindow()
end)

-- вопрос об авторозыске
imgui.OnFrame(function() return cfg ~= nil and (su.active or UI.edit_su) end, function(self)
    self.HideCursor = not UI.edit_su
    fade = 1
    local flags = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize + imgui.WindowFlags.AlwaysAutoResize
    if not UI.edit_su then flags = flags + imgui.WindowFlags.NoInputs + imgui.WindowFlags.NoFocusOnAppearing end
    imgui.SetNextWindowPos(V(cfg.su_x, cfg.su_y), imgui.Cond.FirstUseEver)
    pushWindow()
    imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, V(16, 12))
    if imgui.Begin('##ct_su', nil, flags) then
        guard(function()
            if UI.edit_su then
                local p = imgui.GetWindowPos()
                cfg.su_x, cfg.su_y = p.x, p.y
            end
            local name = su.active and (su.name .. ' [' .. su.id .. ']') or 'Nick_Name [123]'
            imgui.TextColored(rgba(1, 0.45, 0.45), u8('Вас атаковал ' .. name))
            imgui.TextUnformatted(u8(su.armed and 'Вооружённое нападение' or 'Нападение без оружия'))
            imgui.TextColored(accent(), u8('[' .. keyName(cfg.bind_su_yes) .. '] выдать    [' .. keyName(cfg.bind_su_no) .. '] нет'))
        end)
    end
    imgui.End()
    imgui.PopStyleVar()
    popWindow()
end)

-- дистанция под прицелом
local aim = { text = nil, near = false, next = 0 }
imgui.OnFrame(function() return cfg ~= nil and aim.text ~= nil end, function(self)
    self.HideCursor = true
    -- условие считается до кадра, а главный цикл мог уже обнулить aim.text (отпустил прицел).
    -- nil, попавший в AddText, роняет cimguidx9.dll, поэтому берём копию и проверяем её
    local text, near = aim.text, aim.near
    if type(text) ~= 'string' or text == '' then return end
    local sw, sh = getScreenResolution()
    local dl = imgui.GetBackgroundDrawList()
    -- прицел в SA смещён от центра экрана
    local x, y = sw * 0.5299, sh * 0.4 + 28
    local size = textSize(text, FONT.small)
    x = x - size.x / 2
    dl:AddRectFilled(V(x - 8, y - 4), V(x + size.x + 8, y + size.y + 4), U(rgba(0, 0, 0, 0.55)), 6)
    local color = near and rgba(0.4, 1, 0.55) or rgba(1, 1, 1)
    drawText(dl, x, y, U(color), text, FONT.small)
end)

-- HUD погони и маркер над целью
imgui.OnFrame(function() return cfg ~= nil and ((chase.active and cfg.show_hud) or UI.edit_hud) end, function(self)
    self.HideCursor = not UI.edit_hud
    fade = 1
    local flags = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize + imgui.WindowFlags.AlwaysAutoResize
        + imgui.WindowFlags.NoFocusOnAppearing + imgui.WindowFlags.NoBringToFrontOnFocus
    if not UI.edit_hud then flags = flags + imgui.WindowFlags.NoInputs end

    local ped = chase.active and pedOf(chase.id) or nil
    local visible = false
    if ped and isCharOnScreen(ped) then
        local cx, cy, cz = getActiveCameraCoordinates()
        local x, y, z = getCharCoordinates(ped)
        visible = isLineOfSightClear(cx, cy, cz, x, y, z + 0.8, true, false, false, true, false, false, false)
    end

    imgui.SetNextWindowPos(V(cfg.hud_x, cfg.hud_y), imgui.Cond.FirstUseEver)
    pushWindow()
    imgui.PushStyleVarVec2(imgui.StyleVar.WindowPadding, V(16, 12))
    if imgui.Begin('##ct_hud', nil, flags) then
        guard(function()
            local p = imgui.GetWindowPos()
            if UI.edit_hud then cfg.hud_x, cfg.hud_y = p.x, p.y end
            imgui.SetWindowFontScale(cfg.hud_scale)
            local function line(k, v)
                imgui.TextColored(rgba(0.55, 0.58, 0.66), u8(k))
                imgui.SameLine()
                imgui.TextUnformatted(u8(tostring(v)))
            end
            imgui.TextColored(accent(), u8'ПОГОНЯ')
            if cfg.show_nick then line('Цель', chase.active and chase.name or 'Nick_Name') end
            if cfg.show_id then line('ID', chase.active and chase.id or 123) end
            if cfg.show_status then line('Статус', chase.active and chase.status or 'Погоня') end
            if cfg.show_dist then
                line('Дистанция', (visible and ped) and string.format('%.0f м', distTo(ped)) or 'вне видимости')
            end
            if cfg.show_z_timer then
                local z = 'нет'
                if chase.z_expiry > 0 and chase.z_name == chase.name then
                    local left = chase.z_expiry - os.time()
                    z = left > 0 and string.format('%02d:%02d', math.floor(left / 60), left % 60) or 'СПАЛА'
                end
                line('Таймер /z', z)
            end
        end)
    end
    imgui.End()
    imgui.PopStyleVar()
    popWindow()

    if cfg.show_arrow and visible and ped then
        guard(function()
            local x, y, z = getCharCoordinates(ped)
            z = z + 1.2 + (cfg.arrow_anim and math.sin(os.clock() * 5) * 0.15 or 0)
            local size, rot = cfg.arrow_size / 40, os.clock() * 3
            local pts = {}
            local function w2s(px, py, pz)
                local sx, sy = convert3DCoordsToScreen(px, py, pz)
                return V(sx, sy)
            end
            pts[1] = w2s(x, y, z - size)
            for i = 0, 3 do
                local a = rot + i * math.pi / 2
                pts[i + 2] = w2s(x + math.cos(a) * size / 2, y + math.sin(a) * size / 2, z + size / 2)
            end
            pts[6] = w2s(x, y, z + size * 1.5)
            local dl = imgui.GetBackgroundDrawList()
            local fill_c = U(rgba(cfg.arrow_r * 0.6, cfg.arrow_g * 0.6, cfg.arrow_b * 0.6, 0.5))
            local edge = U(rgba(cfg.arrow_r, cfg.arrow_g, cfg.arrow_b))
            local faces = { {1,4,3}, {1,5,4}, {1,2,5}, {1,3,2}, {6,3,4}, {6,4,5}, {6,5,2}, {6,2,3} }
            for _, f in ipairs(faces) do
                local a, b, c = pts[f[1]], pts[f[2]], pts[f[3]]
                if (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) > 0 then
                    dl:AddTriangleFilled(a, b, c, fill_c)
                    dl:AddTriangle(a, b, c, edge, 1.5)
                end
            end
        end)
    end
end)

imgui.OnInitialize(function()
    local io_ = imgui.GetIO()
    io_.IniFilename = nil
    local windir = os.getenv('WINDIR') or 'C:\\Windows'
    local path = windir .. '\\Fonts\\segoeui.ttf'
    if not doesFileExist(path) then path = windir .. '\\Fonts\\arial.ttf' end
    FONT.body = io_.Fonts:AddFontFromFileTTF(path, 16, nil, RANGES)
    FONT.bold = io_.Fonts:AddFontFromFileTTF(path, 17, nil, RANGES)
    FONT.head = io_.Fonts:AddFontFromFileTTF(path, 22, nil, RANGES)
    FONT.small = io_.Fonts:AddFontFromFileTTF(path, 14, nil, RANGES)
end)

-- events
addEventHandler('onWindowMessage', function(message, wparam)
    if (message == wm.WM_KEYDOWN or message == wm.WM_SYSKEYDOWN) and wparam == vk.VK_ESCAPE then
        if not UI.waiting and (UI.menu[0] or UI.pick or UI.modal or adv.open) then
            consumeWindowMessage(true, false)
            if UI.modal == 'news' and cfg then cfg.seen_version = VERSION; save() end
            if UI.modal then UI.modal = nil
            elseif UI.pick then UI.pick = nil
            elseif adv.open then adv.open = false
            else UI.menu[0] = false end
        end
    end
end)

local function askSu(attacker, weapon)
    if not cfg or not cfg.auto_su then return end
    local id = tonumber(attacker)
    if not id or id == 65535 or not nickOf(id) then return end
    local ok, me = sampGetPlayerIdByCharHandle(PLAYER_PED)
    if ok and id == me then return end

    local wpn = tonumber(weapon) or 0
    if wpn == 53 or wpn == 54 then return end -- утопление и падение
    -- если пришёл кулак, смотрим что реально в руках у нападавшего
    if wpn == 0 then
        local ped = pedOf(id)
        if ped then wpn = getCurrentCharWeapon(ped) end
    end
    local melee = (',' .. tostring(cfg.custom_melee):gsub('%s', '') .. ','):find(',' .. wpn .. ',', 1, true)
    local armed = (wpn >= 16 and wpn <= 18) or (wpn >= 22 and wpn <= 38) or (wpn >= 71 and not melee)

    if su.active and su.id == id then
        su.armed = su.armed or armed
        return
    end
    if (su.cooldown[id] or 0) > os.clock() then return end
    su.active, su.id, su.name, su.armed, su.till = true, id, nickOf(id), armed, os.clock() + 15
end

local function closeSu()
    su.cooldown[su.id] = os.clock() + 30
    su.active = false
end

function sampev.onSendTakeDamage(playerId, damage, weapon)
    pcall(askSu, playerId, weapon)
end

function sampev.onBulletSync(playerId, data)
    pcall(function()
        local ok, me = sampGetPlayerIdByCharHandle(PLAYER_PED)
        if not ok then return end
        local hit = data.targetType == 1 and data.targetId == me
        if not hit and data.targetType == 2 and isCharInAnyCar(PLAYER_PED) then
            local res, veh = sampGetVehicleIdByCarHandle(storeCarCharIsInNoSave(PLAYER_PED))
            hit = res and data.targetId == veh
        end
        if hit then askSu(playerId, data.weaponId) end
    end)
end

-- возвращает false, если команду нужно не отправлять на сервер
local function onOutgoing(cmd)
    if not cfg then return end
    local low = cmd:lower()

    if cfg.adv_on and low:match('^%s*/adv%s*$') then
        if tostring(cfg.adv_tag) == '' then
            msg('Сначала впиши тег адвокатуры: /chase, вкладка "Рация и вызовы".')
        else
            later(openAdv)
        end
        return false
    end
    if cfg.bk_on and low:match('^%s*/bk%s*$') then
        later(sendBackup)
        return false
    end

    local name, id = low:match('^%s*/(%a+)%s+(%d+)')
    id = tonumber(id)
    local nick = id and nickOf(id)
    if not nick then return end
    if name == 'su' then
        logEvent('su', string.format('Розыск: %s [%d] (%s)', nick, id, cmd:match('%d+%s+(.+)') or ''))
        local now = os.clock()
        if cfg.auto_pursuit and not (last_pursuit.id == id and now - last_pursuit.time < 3) then
            last_pursuit.id, last_pursuit.time = id, now
            lua_thread.create(function()
                wait(1500)
                if nickOf(id) == nick then sampProcessChatInput('/pursuit ' .. id) end
            end)
        end
    elseif name == 'cuff' then
        logEvent('cuff', string.format('Наручники: %s [%d]', nick, id))
    elseif name == 'pursuit' then
        setTarget(id, 'Погоня (/pursuit)')
    end
end

function sampev.onSendCommand(cmd)
    local ok, res = pcall(onOutgoing, cmd)
    if ok then return res end
    print('ChaseTracker: ' .. tostring(res))
end

function sampev.onServerMessage(color, text)
    pcall(function()
        local t = text:gsub('{%x%x%x%x%x%x}', '')

        if t:find('Бодикамера уже активирована') or t:find('Вы активировали бодикамеру') then
            bodycam.on, bodycam.seen = true, os.clock() + 3600
        end

        if t:find('Вы успешно начали погоню за игроком') or t:find('начали отслеживать') or t:find('начали преследование') then
            local name, id = t:match('([%w_]+_[%w_]+)%s*%[ID:%s*(%d+)%]')
            if not name then name, id = t:match('игроком%s+([%w_]+_[%w_]+).*ID:%s*(%d+)') end
            if name then
                chase.active, chase.name, chase.id, chase.status = true, name, tonumber(id), 'Погоня (/pursuit)'
            end
        end

        if t:find('Вы успешно пометили игрока') and t:find('течение') then
            local name = t:match('пометили игрока%s+(.+)%.%s+Если')
            local min = t:match('течение%s+(%d+)%s+минут')
            if name and min then
                chase.z_expiry, chase.z_name, chase.alerts = os.time() + min * 60, name, {}
            end
        end

        if t:find('Преследование.*приостановлено') or t:find('отправил%(а%) подозреваемого.*в КПЗ')
            or t:find('потеряли из виду') or t:find('погоня была прекращена') then
            resetChase()
        end
    end)
end

local function checkBodycam(text)
    if type(text) ~= 'string' then return end
    local s = text:gsub('~.-~', ''):lower()
    if s:find('axon') or s:find('bodycam') or s:find('бодикамер') or s:match('#%d+.*%d%d:%d%d:%d%d') then
        if bodycam.seen < os.clock() then bodycam.seen = os.clock() end
        bodycam.on = true
    end
end

function sampev.onShowTextDraw(_, data) pcall(checkBodycam, data.text) end
function sampev.onShowPlayerTextDraw(_, data) pcall(checkBodycam, data.text) end
function sampev.onTextDrawSetString(_, text) pcall(checkBodycam, text) end
function sampev.onPlayerTextDrawSetString(_, text) pcall(checkBodycam, text) end

-- main
local function loadConfig()
    local data = inicfg.load(DEFAULT, INI) or DEFAULT
    cfg, rp = data.main, data.rp
    for k, v in pairs(DEFAULT.main) do if cfg[k] == nil then cfg[k] = v end end
    for k, v in pairs(DEFAULT.rp) do if rp[k] == nil then rp[k] = v end end
    if (tonumber(cfg.cfg_ver) or 0) < 1 then
        -- ПКМ + E: только наручники и вести за собой, цель и погона не трогаем
        cfg.q_target = nil
        cfg.q_z, cfg.q_pursuit, cfg.q_pull, cfg.q_miranda = false, false, false, false
        cfg.q_cuff, cfg.q_gotome = true, true
        cfg.cfg_ver = 1
    end
    local ok, t = pcall(decodeJson, cfg.binds_data)
    binds = ok and type(t) == 'table' and t or {}
    ok, t = pcall(decodeJson, cfg.articles_data)
    articles = ok and type(t) == 'table' and t or {}
    local f = io.open(JOURNAL, 'r')
    if f then
        ok, t = pcall(decodeJson, f:read('*a'))
        journal = ok and type(t) == 'table' and t or {}
        f:close()
    end
    save()
end

local function zAlerts()
    if not cfg.auto_chat_alerts or chase.z_expiry <= 0 or chase.name ~= chase.z_name then return end
    local left = chase.z_expiry - os.time()
    for _, s in ipairs({ 60, 30, 10 }) do
        if left <= s and left > s - 3 and not chase.alerts[s] then
            chase.alerts[s] = true
            msg('Метка /z спадёт через ' .. s .. ' сек.')
            playSound()
        end
    end
    if left <= 0 and left > -3 and not chase.alerts[0] then
        chase.alerts[0] = true
        msg('Метка /z спала!')
        playSound()
        if cfg.auto_z_renew then sampProcessChatInput('/z ' .. chase.id) end
    end
end

local function bodycamTick()
    if not cfg.auto_bodycamera then return end
    if sampIsLocalPlayerSpawned() and not isCharDead(PLAYER_PED) then
        if bodycam.on and os.clock() - bodycam.seen > 15 then bodycam.on = false end
        if not bodycam.on and os.clock() - bodycam.cmd > 10 then
            sampSendChat('/bodycamera')
            bodycam.cmd = os.clock()
        end
    else
        bodycam.on, bodycam.seen, bodycam.cmd = false, os.clock(), os.clock()
    end
end

local function pressed(key) return key and key ~= 0 and wasKeyPressed(key) end

function main()
    if not isSampLoaded() then return end
    while not isSampAvailable() do wait(100) end
    if not doesDirectoryExist(DIR) then createDirectory(DIR) end
    if AUTO_UPDATE and not doesFileExist(SOUND) then downloadUrlToFile(REPO .. 'notification.mp3', SOUND) end
    loadConfig()

    sampRegisterChatCommand('chase', function() UI.menu[0] = not UI.menu[0]; UI.alpha = 0 end)
    sampRegisterChatCommand('trg', function(arg)
        local id = tonumber(arg:match('%d+'))
        if arg == '' then resetChase(); msg('Цель сброшена.', 'FFFF00')
        elseif id and nickOf(id) then setTarget(id, 'Задана вручную (/trg)')
        else msg('Игрок с таким ID не найден.') end
    end)
    sampRegisterChatCommand('miranda', function()
        if seq_busy then return end
        seq_busy = true
        lua_thread.create(function()
            pcall(function()
                say(rp.miranda1); say(rp.miranda2); say(rp.miranda3)
            end)
            seq_busy = false
        end)
    end)
    sampRegisterChatCommand('ctwpn', function()
        msg('ID оружия в руках: ' .. getCurrentCharWeapon(PLAYER_PED), 'FFFF00')
    end)

    msg('v' .. VERSION .. ' загружен. Меню: {FFFF00}/chase', '00FF00')
    playSound()
    checkUpdate()

    local lastRmb, doubleTill, newsShown = 0, 0, false
    while true do
        wait(0)
        local now = os.clock()

        while #jobs > 0 do
            local fn = table.remove(jobs, 1)
            local ok, err = pcall(fn)
            if not ok then print('ChaseTracker: ' .. tostring(err)) end
        end

        if upd.reload then
            msg('Скрипт обновлён, перезагружаю...', '00FF00')
            thisScript():reload()
            return
        end
        if dirty_at and now - dirty_at > 0.7 then save() end

        if not newsShown and newer(VERSION, cfg.seen_version) and sampIsLocalPlayerSpawned() and not sampIsDialogActive() then
            newsShown = true
            UI.modal = 'news'
        end

        bodycamTick()

        if chase.active then
            if nickOf(chase.id) ~= chase.name then
                resetChase()
                msg('Цель вышла или сменила ID.')
            else
                zAlerts()
            end
        end

        -- дистанция под прицелом: 10 раз в секунду, чтобы не грузить fps
        if now >= aim.next then
            aim.next, aim.text = now + 0.1, nil
            if cfg.aim_dist and not isPauseMenuActive() then
                local id, ped = aimedPlayer()
                if id and nickOf(id) then
                    local d = distTo(ped)
                    aim.near = d <= cfg.near_dist
                    aim.text = u8(string.format('%s [%d]  %.1f м', nickOf(id), id, d))
                end
            end
        end

        local free = not sampIsChatInputActive() and not sampIsDialogActive()
            and not isSampfuncsConsoleActive() and not isPauseMenuActive()

        if su.active then
            if now > su.till or not nickOf(su.id) then closeSu()
            elseif free and pressed(cfg.bind_su_yes) then
                if su.armed then
                    issueSu(su.id, cfg.su_stars_armed, cfg.su_reason_armed)
                else
                    issueSu(su.id, cfg.su_stars_unarmed, cfg.su_reason_unarmed)
                end
                closeSu()
            elseif free and pressed(cfg.bind_su_no) then closeSu() end
        end

        if UI.waiting then
            if not UI.menu[0] then UI.waiting = nil
            else
                for _, k in ipairs(keyList) do
                    if wasKeyPressed(k) then
                        UI.setter(k == vk.VK_ESCAPE and 0 or k)
                        UI.waiting = nil
                        break
                    end
                end
            end
        elseif free and not UI.menu[0] and not UI.modal and not UI.pick and not adv.open then
            if cfg.double_rmb and wasKeyPressed(vk.VK_RBUTTON) then
                if now - lastRmb < 0.35 then doubleTill, lastRmb = now + 0.4, 0
                else lastRmb = now end
            end
            if now <= doubleTill then
                local id = aimedPlayer()
                if id then setTarget(id, 'Задан (2x ПКМ)'); doubleTill = 0 end
            end

            local aiming = isKeyDown(vk.VK_RBUTTON)
            if aiming and cfg.quick and pressed(cfg.bind_quick) then
                quickAction()
            elseif aiming and cfg.quicksu and pressed(cfg.bind_quicksu) then
                local id = aimedPlayer()
                if id and nickOf(id) then UI.pick = { id = id, name = nickOf(id) } end
            else
                if pressed(cfg.bind_domkrat) then sampSendChat('/domkrat') end
                if cfg.bk_on and pressed(cfg.bind_bk) then sendBackup() end
                if chase.active then
                    if pressed(cfg.bind_z) then sampProcessChatInput('/z ' .. chase.id) end
                    for _, step in ipairs({ 'cuff', 'pull', 'gotome' }) do
                        if pressed(cfg['bind_' .. step]) and not seq_busy then
                            local id, text = chase.id, rp[step]
                            seq_busy = true
                            lua_thread.create(function()
                                pcall(function()
                                    say(text)
                                    sampProcessChatInput('/' .. step .. ' ' .. id)
                                end)
                                seq_busy = false
                            end)
                        end
                    end
                end
                for _, b in ipairs(binds) do
                    if pressed(b.key) then
                        local cmd = u8:decode(b.cmd or '')
                        if cmd:find('{id}') and not chase.active then
                            msg('Для этого бинда нужна цель.')
                        elseif cmd ~= '' then
                            sampProcessChatInput((cmd:gsub('{id}', tostring(chase.id))))
                        end
                    end
                end
            end
        end
    end
end
