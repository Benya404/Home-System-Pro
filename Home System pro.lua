script_name("Home System Pro")
script_author('Dolphy & Howard')
script_version(2.0)

require 'lib.moonloader'
local sampev = require 'lib.samp.events'
local flood = false
local collor = 0x32CD32 -- Зелёный цвет для сообщений в чат
local imgui = require 'imgui'
local inicfg = require 'inicfg'
imgui.ToggleButton = require('imgui_addons').ToggleButton
local encoding = require 'encoding'
encoding.default = 'cp1251'
local u8 = encoding.UTF8
local directIni = "moonloader\\config\\Home System Pro.ini"

-- Загрузка конфигурации или создание стандартной
local mainIni = inicfg.load({
	hotkey = {
		bindFlood = "[109]", 
		bindCheckAll = "[107]",
		bindCheckNoApart = "[106]",
		bindFour = "[16,70]",
		bindFive = "[110]"
	},
	conf = {
		budilnik = true,
		autocheck = true,
		speed = 100,
		ipo = true,
		rent = true,
		monitoring = true,
		monitor_speed = 4,
		monitor_size = 18,
		monitor_style = 10,
		monitor_x = 65.8,
		monitor_y = 528.4,
		autojump = false  -- Настройка автопрыжка
	},
	homes = {}  -- База слетевших домов
}, directIni)

-- Проверка и установка значений по умолчанию если они пустые
if not mainIni.hotkey.bindFlood or mainIni.hotkey.bindFlood == "" then 
	mainIni.hotkey.bindFlood = "[109]"
end
if not mainIni.hotkey.bindCheckAll or mainIni.hotkey.bindCheckAll == "" then 
	mainIni.hotkey.bindCheckAll = "[107]"
end
if not mainIni.hotkey.bindCheckNoApart or mainIni.hotkey.bindCheckNoApart == "" then 
	mainIni.hotkey.bindCheckNoApart = "[106]"
end
if not mainIni.hotkey.bindFour or mainIni.hotkey.bindFour == "" then 
	mainIni.hotkey.bindFour = "[16,70]"
end
if not mainIni.hotkey.bindFive or mainIni.hotkey.bindFive == "" then 
	mainIni.hotkey.bindFive = "[110]"
end

inicfg.save(mainIni, directIni)

-- Импорт библиотек для горячих клавиш
local rkeys = require 'rkeys'
imgui.HotKey = require('imgui_addons').HotKey
local tLastKeys = {} 

-- Переменные
local actire = true
local ngoschek = false
local currentNumOfHouses = { US = 0, AF = 0, RC = 0 }
local lastCurrentNumOfHouses = { US = 0, AF = 0, RC = 0 }
local checkInGosHouse, checkInSaleHouse = false, false 
local goscheckall = false
local checkAllHouse = false
local closeDialog = false
local checkInGosViborGos, checkInSaleViborGos  = false , false
local checkInGosViborGose, checkInSaleViborGose = false, false
local inputPark = false
local inputPrice = false
local neudachaConets = false
local udachaConets = false
local isRunningFirstTime = true
local parksMin = 0
local priceRange = 0
local memory = require 'memory' 
local nowData = os.date("%d.%m.%y")
local nowTime = os.date("%H:%M:%S")
local change_Pos_state = false

-- Переменные для автопрыжка
local race_cp = nil
local cp_coords = {}
local autojump_enabled = imgui.ImBool(mainIni.conf.autojump)
local last_jump_time = 0
local jump_message_cooldown = 3000

-- Переменные для системы отслеживания домов
local home_number_input = imgui.ImBuffer("", 10)
local home_time_input = imgui.ImBuffer("", 10)

-- Путь для логов
local spath = getWorkingDirectory() .. "\\config\\HomeSystemLog.json"
if not doesFileExist(spath) then
    io.close(io.open('moonloader/config/HomeSystemLog.json', 'w'))
    newFile = io.open("moonloader/config/HomeSystemLog.json", "w+")
    newFile:write([[{"log":{}}]])
    newFile:close()
end

-- Загрузка логов
local f = io.open(spath, "r")			
if f then
    db = decodeJson(f:read("*a"))
    io.close(f) 
end

-- Шрифт для мониторинга
local font = renderCreateFont('Century Gothic', mainIni.conf.monitor_size, mainIni.conf.monitor_style)

-- Переменные для настроек (связь с ImGui)
local budilnikk = imgui.ImBool(mainIni.conf.budilnik)
local check = imgui.ImBool(mainIni.conf.autocheck)
local ipo = imgui.ImBool(mainIni.conf.ipo)
local rent = imgui.ImBool(mainIni.conf.rent)
local monitoring = imgui.ImBool(mainIni.conf.monitoring)
local autojump_enabled = imgui.ImBool(mainIni.conf.autojump)
local speed = imgui.ImBuffer(tostring(mainIni.conf.speed), 256)
local monitor_speed = imgui.ImBuffer(tostring(mainIni.conf.monitor_speed), 256)
local monitor_size = imgui.ImFloat(mainIni.conf.monitor_size)
local monitor_style = imgui.ImFloat(mainIni.conf.monitor_style)

-- Состояние окон
local main_window_state = imgui.ImBool(false)
local log_window_state = imgui.ImBool(false)
local homes_window_state = imgui.ImBool(false)
local editCordActiv = false

-- Переменные для хранения ID зарегистрированных горячих клавиш
local bindFlood, bindCheckAll, bindCheckNoApart, bindFour, bindFive

-- Функция безопасного декодирования JSON
local function safeDecodeJson(jsonStr, default)
	if not jsonStr or jsonStr == "" or jsonStr == "[]" then 
		return default or {}
	end
	local success, result = pcall(decodeJson, jsonStr)
	if success and result and type(result) == "table" and #result > 0 then
		return result
	else
		return default or {}
	end
end

-- Загрузка горячих клавиш из конфига
local ActiveFlood = {v = safeDecodeJson(mainIni.hotkey.bindFlood, {109})}
local ActiveCheckAll = {v = safeDecodeJson(mainIni.hotkey.bindCheckAll, {107})}
local ActiveCheckNoApart = {v = safeDecodeJson(mainIni.hotkey.bindCheckNoApart, {106})}
local ActiveFour = {v = safeDecodeJson(mainIni.hotkey.bindFour, {16, 70})}
local ActiveFive = {v = safeDecodeJson(mainIni.hotkey.bindFive, {110})}

-- Функции для работы с базой домов
function addHomeToDatabase(number, time)
    if not number or number == "" then
        sampAddChatMessage('[HSP]: {FF0000}Ошибка: не указан номер дома', -1)
        return false
    end
    
    if not time or time == "" then
        time = os.date("%H:%M")
    end
    
    local homeData = {
        number = tostring(number),
        time = tostring(time),
        date = os.date("%d.%m.%y"),
        added = os.date("%d.%m.%y %H:%M:%S")
    }
    
    -- Проверяем, нет ли уже такого дома в базе
    for i, home in ipairs(mainIni.homes) do
        if home.number == homeData.number then
            sampAddChatMessage(string.format('[HSP]: {FF0000}Дом №%s уже есть в базе (время: %s)', home.number, home.time), -1)
            return false
        end
    end
    
    table.insert(mainIni.homes, homeData)
    inicfg.save(mainIni, directIni)
    sampAddChatMessage(string.format('[HSP]: {32cd32}Дом №%s добавлен в базу (время слета: %s)', homeData.number, homeData.time), -1)
    return true
end

function removeHomeFromDatabase(number)
    if not number or number == "" then
        sampAddChatMessage('[HSP]: {FF0000}Ошибка: не указан номер дома', -1)
        return false
    end
    
    for i, home in ipairs(mainIni.homes) do
        if home.number == tostring(number) then
            table.remove(mainIni.homes, i)
            inicfg.save(mainIni, directIni)
            sampAddChatMessage(string.format('[HSP]: {32cd32}Дом №%s удален из базы', number), -1)
            return true
        end
    end
    
    sampAddChatMessage(string.format('[HSP]: {FF0000}Дом №%s не найден в базе', number), -1)
    return false
end

function clearHomesDatabase()
    mainIni.homes = {}
    inicfg.save(mainIni, directIni)
    sampAddChatMessage('[HSP]: {32cd32}База домов очищена', -1)
end

-- Функции
function checkForNewHouses()
	local cities = {"US", "AF", "RC"}
	for i = 1, #cities do
		local city = cities[i]
		if currentNumOfHouses[city] > lastCurrentNumOfHouses[city] and not isRunningFirstTime then
			local msg = "[HSP]: {AA0000}ВНИМАНИЕ!{ffffff} В " .. city .. " слетел новый дом. При последней проверке было {FFFFFF}" .. lastCurrentNumOfHouses[city] .. " {ffffff}домов, сейчас их {32cd32}" .. currentNumOfHouses[city]
			sampAddChatMessage(msg, 0xFF32cd32)
			local gde, last, now = city, lastCurrentNumOfHouses[city], currentNumOfHouses[city]

			lastCurrentNumOfHouses[city] = currentNumOfHouses[city]
			
			addTxt(gde, last, now)

		end
		lastCurrentNumOfHouses[city] = currentNumOfHouses[city]
	end
	if isRunningFirstTime then isRunningFirstTime = false end
end

function toggleMonitoring(argg)
    if argg == '' then
        monitoring.v = not monitoring.v 
        sampAddChatMessage(monitoring.v and '{32cd32}Мониторинг гос:{FFFFFF} Включен' or "{32cd32}Мониторинг гос:{FFFFFF} Выключен", -1)
        mainIni.conf.monitoring = monitoring.v 
        inicfg.save(mainIni, "Home System Pro")
    else 
        sampAddChatMessage(monitoring.v and '{32cd32}Мониторинг гос:{FFFFFF} Включен' or "{32cd32}Мониторинг гос:{FFFFFF} Выключен", -1)
        mainIni.conf.monitoring = monitoring.v 
        inicfg.save(mainIni, "Home System Pro")
    end
end

function savejs()
    local f = io.open(spath, "w") 
    f:write(encodeJson(db))
    f:close()
end

function addTxt(lok, kolvlast, kolv)
    res = tostring(nowTime..' {32cd32}'..nowData)
    table.insert(db["log"], {
        ["time"] = res,
        ["locat"] = lok,
        ["was"] = kolvlast,
        ["count"] = kolv
    })
    savejs()
end

function removeTxt()
    for i=1, #db['log'] do
        table.remove(db["log"], 1)		
        savejs()
    end
    sampAddChatMessage('[HSP]:{ffffff} {32cd32}Лог слетов:{ffffff} успешно очищен.', 0x32cd32)
end

local editCord = function()
    editCordActiv = 1
    while true do
        if editCordActiv then
            showCursor(true, true)
            local renderposX, renderposY = getCursorPos()
            mainIni.conf.monitor_x = renderposX
            mainIni.conf.monitor_y = renderposY
            wait(50)
        else
            inicfg.save(mainIni, "Home System Pro")
            showCursor(false, false)
            main_window_state.v = true
            return
        end
    end
end

function main()
	-- Ожидание загрузки SAMP
	if not isSampLoaded() or not isSampfuncsLoaded() then return end
	while not isSampAvailable() do wait(300) end
	
	-- Переменная для контроля будильника
	res = false
	
	-- Сообщение о успешной загрузке
	sampAddChatMessage('[HSP]: Home System Pro {ffffff}v2.0 {32CD32}загружен. {ffffff}Меню - /hshelp', collor)
	sampAddChatMessage('[HSP]: Авторы: {ffffff}Dolphy & Howard', collor)	
	
	-- Регистрация команд
	sampRegisterChatCommand('hshelp', function()
		main_window_state.v = not main_window_state.v
	end)
	
	sampRegisterChatCommand('hmonitor', toggleMonitoring)
	sampRegisterChatCommand('hslog', function() log_window_state.v = not log_window_state.v end)
	sampRegisterChatCommand('hshomes', function() homes_window_state.v = not homes_window_state.v end)
	sampRegisterChatCommand('hshelp', cmd_help)
	
	-- Команда для добавления домов в базу
	sampRegisterChatCommand('hsh', function(arg)
		local number, time = arg:match("(%d+)%s*(.*)")
		if number then
			if time == "" then
				time = os.date("%H:%M")
			end
			addHomeToDatabase(number, time)
		else
			sampAddChatMessage('[HSP]: {FFFFFF}Использование: {32cd32}/hsh номер_дома [время]', -1)
			sampAddChatMessage('[HSP]: {FFFFFF}Пример: {32cd32}/hsh 1894 14:00', -1)
		end
	end)
	
	-- Команда для удаления домов из базы
	sampRegisterChatCommand('hsremove', function(arg)
		if arg and arg ~= "" then
			removeHomeFromDatabase(arg)
		else
			sampAddChatMessage('[HSP]: {FFFFFF}Использование: {32cd32}/hsremove номер_дома', -1)
		end
	end)
	
	-- Команды автопрыжка
	sampRegisterChatCommand('jmp', function()
		autojump_enabled.v = not autojump_enabled.v
		mainIni.conf.autojump = autojump_enabled.v
		inicfg.save(mainIni, directIni)
		sampAddChatMessage(autojump_enabled.v and '[HSP]: {32cd32}Автопрыжок включен{ffffff}.' or '[HSP]: {FF0000}Автопрыжок выключен{ffffff}.', 0xFF32CD32)
	end)
	
	sampRegisterChatCommand('dlt', function()
		if race_cp ~= nil then 
			deleteCheckpoint(race_cp)
			race_cp = nil
			sampAddChatMessage("[HSP]: {32cd32}Чекпоинт удален.", -1)
		else
			sampAddChatMessage("[HSP]: {FF0000}Нет активного чекпоинта для удаления.", -1)
		end
	end)
	
	sampRegisterChatCommand("gos", function (pars)
		local parks, price = pars:match("(%d+) (.*)") 
		parksMin = parks
		priceRange = price
		if pars == "" then
			sampSendChat('/call realty')
			actire = true
			goscheckall = true
		elseif pars ~= '' and getCharActiveInterior(PLAYER_PED) ~= 0 then
			return sampAddChatMessage("[HSP]:{ffffff} Вы не можете использовать эту функцию, находясь в интерьере.", 0xFF32cd32)
		elseif not parks or not price or parks >= '3' and price ~= '%-' then
			return sampAddChatMessage('[HSP]:{ffffff} Вводите правильно: {32cd32}/gos (Коль-во парковок до 2х) (Цена от-до или 0){ffffff}.', 0xFF32cd32)
		end
		if parksMin ~= 0 and priceRange ~= 0 and pars ~= '' and not getCharActiveInterior(PLAYER_PED) ~= 0 then
			if price:find('%-') or price == '0' then
			sampSendChat('/call realty')
			checkInGosHouse = true
			end
		end		
	end)
	
	sampRegisterChatCommand("ngos", function (pars)
		local parks, price = pars:match("(%d+) (.*)")
		parksMin = parks
		priceRange = price
		if pars == "" then
			sampSendChat('/call realty')
			ngoschek = true
			goscheckall = true
		elseif pars ~= '' and getCharActiveInterior(PLAYER_PED) ~= 0 then
			return sampAddChatMessage("[HSP]:{ffffff} Вы не можете использовать эту функцию, находясь в интерьере.", 0xFF32cd32)
		elseif not parks or not price or parks >= '3' and price ~= '%-'  then
			return sampAddChatMessage('[HSP]:{ffffff} Вводите правильно: {32cd32}/ngos (Коль-во парковок до 2х) (Цена от-до или 0){ffffff}.', 0xFF32cd32)
		end
		if parksMin ~= 0 and priceRange ~= 0 and pars ~= '' and not getCharActiveInterior(PLAYER_PED) ~= 0 then
			if price:find('%-') or price == '0' then
			sampSendChat('/call realty')
			checkInSaleHouse = true
			end
		end		
	end)
	
	-- Изначально окно скрыто
	imgui.Process = false	
	
	-- Регистрация горячих клавиш
	bindFlood = rkeys.registerHotKey(ActiveFlood.v, true, toggleFlood) 
	bindCheckAll = rkeys.registerHotKey(ActiveCheckAll.v, true, checkAll)
	bindCheckNoApart = rkeys.registerHotKey(ActiveCheckNoApart.v, true, checkNoApart) 
	bindFour = rkeys.registerHotKey(ActiveFour.v, true, four)
	bindFive = rkeys.registerHotKey(ActiveFive.v, true, five)
	
	-- Запуск таймера мониторинга
	lua_thread.create(monitoringTimer) 
	
	-- Главный цикл скрипта
	while true do 
		wait(0)
		imgui.Process = main_window_state.v or log_window_state.v or homes_window_state.v
		
		if editCordActiv then
            if isKeyJustPressed(0x01) then editCordActiv = false end
        end
        
        -- Отрисовка мониторинга
		if monitoring.v then
			local clrus, clrrc, clraf = '{FFFFFF}', '{FFFFFF}', '{FFFFFF}'
			local _, myid = sampGetPlayerIdByCharHandle(PLAYER_PED)
			local ping = sampGetPlayerPing(myid)
			local fps = memory.getfloat(0xB7CB50, true)
			local fps = math.floor(fps)
			
			local clrping = ping > 90 and '{FF0000}' or '{FFFFFF}'
			
			if currentNumOfHouses["US"] ~= 0 then
                clrus = '{FF0000}' 
            else
                clrus = '{ffffff}'
            end
			
			local text = "{32cd32}US:{US} {32cd32}RC:{RC} {32cd32}AF:{AF}"
			local text = text:gsub("{US}", clrus..currentNumOfHouses["US"])
			local text = text:gsub("{RC}", clrrc..currentNumOfHouses["RC"])
			local text = text:gsub("{AF}", clraf..currentNumOfHouses["AF"])
			
			renderFontDrawText(font, text, mainIni.conf.monitor_x, mainIni.conf.monitor_y, 0xFF32CD32)
		end
		
		-- Логика автопрыжка
		if autojump_enabled.v and race_cp ~= nil then
            if sampIsLocalPlayerSpawned() then
                local ch_x, ch_y, ch_z = getCharCoordinates(PLAYER_PED)
                local d = getDistanceBetweenCoords3d(ch_x, ch_y, ch_z, cp_coords[1], cp_coords[2], cp_coords[3])
				
				-- Автопрыжок при приближении к чекпоинту
				if d < 20 then
					setGameKeyState(15, 255) -- Код 15 = прыжок
					wait(1)
					
					-- Отправляем сообщение только если прошло достаточно времени с последнего
					local current_time = os.clock() * 1000
					if current_time - last_jump_time > jump_message_cooldown then
						sampAddChatMessage('[HSP]: {32cd32}Автопрыжок{ffffff} выполнен.', 0xFF32CD32)
						last_jump_time = current_time
					end
				end
				
				-- Автопрыжок по времени (как в оригинальном marker.lua)
				local sec = os.date("%S") + 0
				if sec >= 0 and sec <= 3 then
					local xyDist = math.sqrt((ch_x - cp_coords[1])^2 + (ch_y - cp_coords[2])^2)
					if xyDist <= 40 then
						setGameKeyState(15, 255)
						wait(1)
						
						-- Отправляем сообщение только если прошло достаточно времени с последнего
						local current_time = os.clock() * 1000
						if current_time - last_jump_time > jump_message_cooldown then
							sampAddChatMessage('[HSP]: {32cd32}Автопрыжок{ffffff} выполнен.', 0xFF32CD32)
							last_jump_time = current_time
						end
					end
				end
				
				-- Удаление чекпоинта при достижении
				if d < 4 then
					deleteCheckpoint(race_cp)
					race_cp = nil
					sampAddChatMessage("[HSP]: {32cd32}Вы достигли чекпоинта, он будет убран.", -1)
				end
            else
                deleteCheckpoint(race_cp)
                race_cp = nil
            end
        end
		
		nowData = os.date("%d.%m.%y")
		nowTime = os.date("%H:%M:%S")
		
		-- Флуд домов/ипотек
        if flood then
			sampSendChat(ipo.v and '/mortgage' or '/buy')
			wait(mainIni.conf.speed) 
		end	
		
		-- Будильник в 58 минуту каждого часа
		if mainIni.conf.budilnik == true then
			if res == false and os.date("%M", os.time()) == "58" then
				if os.date("%S", os.time()) == "00" then
					-- Спам сообщениями о слете
					for i = 1, 10 do
						sampAddChatMessage("ВСТАВАЙ! СЛЁТ СЛЁТ СЛЁТ", collor)
						wait(100)
					end
					res = true
				elseif os.date("%S", os.time()) == "05" then
					res = false
				end
			end
		end
    end
end

function cmd_help()
    sampAddChatMessage('Home System Pro {ffffff}commands list.', 0xFF32cd32)
    sampAddChatMessage('/hmonitor - {ffffff}включить/выключить мониторинг гос домов.', 0xFF32cd32)
    sampAddChatMessage('/hsspeed [сек] - {ffffff}скорость обновления мониторинга гос домов.', 0xFF32cd32)
    sampAddChatMessage('/hslog - {ffffff}лог количества, даты и времени слетевших домов.', 0xFF32cd32)
    sampAddChatMessage('/hshomes - {ffffff}база номеров слетевших домов.', 0xFF32cd32)
    sampAddChatMessage('/hshelp - {ffffff} меню изменения настроек.', 0xFF32cd32)
    sampAddChatMessage('/gos [Park] [Price] - {ffffff}ближайший дом в госе.', 0xFF32cd32)
    sampAddChatMessage('/ngos [Park] [Price] - {ffffff}ближайший дом на продаже.', 0xFF32cd32)
    sampAddChatMessage('/gos - {ffffff}количество домов в госе во всех странах.', 0xFF32cd32)
    sampAddChatMessage('/ngos - {ffffff}количество домов на продаже во всех странах.', 0xFF32cd32)
    sampAddChatMessage('/hsh номер [время] - {ffffff}добавить дом в базу.', 0xFF32cd32)
    sampAddChatMessage('/hsremove номер - {ffffff}удалить дом из базы.', 0xFF32cd32)
    sampAddChatMessage('/jmp - {ffffff}включить/выключить автопрыжок.', 0xFF32cd32)
    sampAddChatMessage('/dlt - {ffffff}удалить чекпоинт.', 0xFF32cd32)
end

function monitoringTimer()
	while true do wait(0)
		if monitoring.v then
			if not sampIsDialogActive() then
				 goscheckall = true
				sampSendChat("/call realty")
			end
			wait(mainIni.conf.monitor_speed*1000)
		end
	end
end

-- Обработчик диалогов
function sampev.onShowDialog(id, stytle, title, btn1, btn2, text)
    if goscheckall and id == 2110 and title:find('Поиск выставленных на продажу домов') then
        sampSendDialogResponse(2110, 1, 0, '')
        checkAllHouse = true
        goscheckall = false
        return false
    end
    if checkAllHouse and id == 2111 then
        local i = 1
        local usngos, rcngos, afngos = '', '', ''
        for num in string.gmatch(text, "%{abcdef%}(%d+)") do
            if i == 3 then usngos = tonumber(num) end
            if i == 4 then currentNumOfHouses.US = tonumber(num) end
            if i == 5 then afngos = tonumber(num) end
            if i == 6 then currentNumOfHouses.AF = tonumber(num) end
            if i == 7 then rcngos = tonumber(num) end
            if i == 8 then currentNumOfHouses.RC = tonumber(num) end
            i = i + 1
        end
        if actire then
        sampAddChatMessage(	"[HSP]:{ffffff} Количество домов в госе:   US - {32cd32}" .. currentNumOfHouses.US .. "{ffffff}  |  AF - {32cd32}" ..
        currentNumOfHouses.AF .. "{ffffff}  |  RC - {32cd32}" .. currentNumOfHouses.RC, 0xFF32cd32)
        actire = false
        end
        if ngoschek then
        sampAddChatMessage(	"[HSP]:{ffffff} Количество домов на продаже:   US - {32cd32}" .. usngos .. "{ffffff}  |  AF - {32cd32}" ..
        afngos .. "{ffffff}  |  RC - {32cd32}" .. rcngos, 0xFF32cd32)
        ngoschek = false
        end
        checkForNewHouses()
        checkAllHouse = false
        sampSendDialogResponse(2111, 1, 0, '')
        closeDialog = true
        return false	
    end
    if closeDialog and id == 2110 then
        sampSendDialogResponse(2110, 0, 0, '')
        closeDialog = false
        return false
    end
    if checkInGosHouse and id == 2110 and title:find('Поиск выставленных на продажу домов') then
        sampSendDialogResponse(2110, 1, 2, '')
        checkInGosHouse = false
        checkInGosViborGos = true
        return false
    elseif checkInSaleHouse and id == 2110 and title:find('Поиск выставленных на продажу домов') then
        sampSendDialogResponse(2110, 1, 2, '')
        checkInSaleHouse = false
        checkInSaleViborGos = true
        return false
    end
    if checkInGosViborGos and id == 2112 and title:find('Мастер поиска домов') then
        sampSendDialogResponse(2112, 1, 1, '')
        checkInGosViborGos = false
        checkInGosViborGose = true
        return false
    elseif checkInSaleViborGos and id == 2112 and title:find('Мастер поиска домов') then
        sampSendDialogResponse(2112, 1, 0, '')
        checkInSaleViborGos = false
        checkInSaleViborGose = true
        return false
    end
    if checkInGosViborGose and id == 2112 and title:find('Мастер поиска домов') or checkInSaleViborGose and id == 2112 and title:find('Мастер поиска домов') then
        sampSendDialogResponse(2112, 1, 2, '')
        checkInGosViborGose = false
        checkInSaleViborGose = false
        inputPark = true
        return false
    end
    if inputPark and id == 2116 then
        sampSendDialogResponse(2116, 1, 0, parksMin)
        inputPark = false
        inputPrice = true
        return false
    end
    if inputPrice and id == 2118 then
        sampSendDialogResponse(2118, 1, 0, priceRange)
        inputPrice = false
        neudachaConets = true
        udachaConets = true
        return false
    end
    if neudachaConets and id == 2111 and text:find('По вашему запросу не найдено') then
        sampAddChatMessage('[HSP]:{ffffff} По вашему запросу не найдено ни одного предложения о продаже.', 0xFF32cd32)
        sampSendDialogResponse(2111, 1, 0, '')
        neudachaConets = false
        udachaConets = false
        closeDialog = true
        return false
    end
    if udachaConets and id == 2111 and text:find('По вашему запросу найдено') then
        local kolvoGosHouse = text:match('{fbec5d}(%d+){ffffff}')
        sampSendDialogResponse(2111, 1, 0, '')
        sampAddChatMessage('[HSP]:{ffffff} По вашему запросу найдено {32cd32}'..kolvoGosHouse.. '{ffffff} предложений. Ближайшее к вам отмечено на радаре.', 0xFF32cd32)	
        udachaConets = false
        neudachaConets = false
        closeDialog = true
        return false
    end
    
    -- Обработчики из Home System
    if flood then
        if id == 4205 and title:find('Оформление') then
            sampSendDialogResponse(4205, 1, 0, '')
            return false
        end
        if id == 45 and text:find('Ипотека на дом') then
            sampSendDialogResponse(45, 1, 0, '')
            return false
        end
    end
    
    -- Автопринятие других диалогов
    if id == 45 and text:find('Ваш самолет.*') then
        sampSendDialogResponse(45, 1, 0, '')
        return false
    end
    if text:find("Договор на аренду транспортного средства.*") then
        sampSendDialogResponse(id, 1, 0, '')
        return false
    end
    if text:find("Вы не можете использовать.*") then
        sampSendDialogResponse(id, 1, 0, '')
        return false
    end
end

-- Обработчики для автопрыжка
function sampev.onSetCheckpoint(pos, rad)
    if race_cp ~= nil then deleteCheckpoint(race_cp) end
    race_cp = createCheckpoint(2, pos.x, pos.y, pos.z, 0.0, 0.0, 0.0, rad)
    cp_coords = {pos.x, pos.y, pos.z}
end

function sampev.onDeleteCheckpoint()
    if race_cp ~= nil then 
        deleteCheckpoint(race_cp)
        race_cp = nil
    end
end

-- Обработчик сообщений сервера
function sampev.onServerMessage(collor, text)
    -- Сообщения
    if string.find(text, 'Вы уже разговариваете по мобильному телефону. Для следующего звонка завершите предыдущий командой /h.', 1, true) and monitoring.v then
        return false
    end
    if string.find(text, 'Вы уже пытаетесь дозвониться до другого абонента. Для следующего звонка завершите предыдущий командой /h.', 1, true) and monitoring.v then
        return false
    end
    if string.find(text, 'Для обращения', 1, true) and monitoring.v then
        return false
    end
    
    -- Сообщения из Home System
    -- Автопробив при сообщении от администрации
    if string.find(text, 'Администрация', 1, true) and mainIni.conf.autocheck == true then
        lua_thread.create(function()
            sampProcessChatInput("/gos 0 1000-5000000")
            wait(1200)
            sampProcessChatInput('/gos')
        end)
    end
    
    -- Блокировка сообщений при активном флуде
    if string.find(text, 'Поблизости нет', 1, true) and flood then
        return false
    end
    if string.find(text, 'оформить', 1, true) and flood then
        return false
    end
    
    -- Обработчик из marker.lua
    if text:find("„екпоинт GPS подсказки успешно сн€т.") and race_cp ~= nil then 
        deleteCheckpoint(race_cp)
        race_cp = nil
    end
end

-- Функция отрисовки ImGui окон
function imgui.OnDrawFrame()
    if not main_window_state.v and not log_window_state.v and not homes_window_state.v then
        imgui.Process = false
    end
    
    -- Главное окно настроек
    if main_window_state.v then
        local sw, sh = getScreenResolution()
        
        imgui.SetNextWindowPos(imgui.ImVec2(sw / 2, sh / 2), imgui.Cond.FirstUseEver, imgui.ImVec2(0.5, 0.5))
        imgui.SetNextWindowSize(imgui.ImVec2(600, 500), imgui.Cond.FirstUseEver)
        
        -- Применение зеленого стиля
        imgui.PushStyleColor(imgui.Col.TitleBgActive, imgui.ImVec4(0.20, 0.60, 0.20, 1.00))
        imgui.PushStyleColor(imgui.Col.TitleBg, imgui.ImVec4(0.15, 0.45, 0.15, 1.00))
        imgui.PushStyleColor(imgui.Col.Button, imgui.ImVec4(0.20, 0.60, 0.20, 1.00))
        imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(0.25, 0.75, 0.25, 1.00))
        imgui.PushStyleColor(imgui.Col.ButtonActive, imgui.ImVec4(0.15, 0.50, 0.15, 1.00))
        imgui.PushStyleColor(imgui.Col.FrameBg, imgui.ImVec4(0.10, 0.30, 0.10, 0.54))
        imgui.PushStyleColor(imgui.Col.FrameBgHovered, imgui.ImVec4(0.20, 0.40, 0.20, 0.40))
        imgui.PushStyleColor(imgui.Col.FrameBgActive, imgui.ImVec4(0.20, 0.50, 0.20, 0.67))
        
        if imgui.Begin(u8'Home System Pro v2.0', main_window_state, imgui.WindowFlags.NoResize + imgui.WindowFlags.NoCollapse) then
            -- Шапка с информацией об авторе
            imgui.TextColored(imgui.ImVec4(0.2, 0.8, 0.2, 1.0), u8'Авторы: Dolphy & Howard')
            imgui.Separator()
            imgui.Spacing()
            
            -- Основное содержимое в двух колонках
            imgui.BeginChild("##main_content", imgui.ImVec2(0, 0), true)
            
            -- ЛЕВАЯ КОЛОНКА - ГОРЯЧИЕ КЛАВИШИ --
            imgui.BeginChild("##binds_column", imgui.ImVec2(280, 0), true)
            imgui.TextColored(imgui.ImVec4(0.2, 0.8, 0.2, 1.0), u8'Горячие клавиши:')
            imgui.Separator()
            imgui.Spacing()
            
            -- Флудер домов/ипотек
            imgui.Text(u8'Флудер домов:')
            imgui.HotKey("##FloodKey", ActiveFlood, tLastKeys, 180)
            imgui.Spacing()
            
            -- Пробив всех домов
            imgui.Text(u8'/gos 1000-5000000:')
            imgui.HotKey("##CheckAllKey", ActiveCheckAll, tLastKeys, 180)
            imgui.Spacing()
            
            -- Пробив домов без квартир
            imgui.Text(u8'/gos 200001-9999999:')
            imgui.HotKey("##CheckNoApartKey", ActiveCheckNoApart, tLastKeys, 180)
            imgui.Spacing()
            
            -- Пробив дешевых домов
            imgui.Text(u8'/gos 1000-120000:')
            imgui.HotKey("##FourKey", ActiveFour, tLastKeys, 180)
            imgui.Spacing()
            
            -- Обычный пробив
            imgui.Text(u8'/gos:')
            imgui.HotKey("##FiveKey", ActiveFive, tLastKeys, 180)
            imgui.Spacing()
            
            -- Кнопка сохранения горячих клавиш
            if imgui.Button(u8'Сохранить бинды', imgui.ImVec2(-1, 30)) then
                saveBinds()
            end
            
            imgui.EndChild() -- Конец левой колонки (бинды)
            
            imgui.SameLine() -- Переход к правой колонке
            
            -- ПРАВАЯ КОЛОНКА - НАСТРОЙКИ --
            imgui.BeginChild("##settings_column", imgui.ImVec2(0, 0), true)
            imgui.TextColored(imgui.ImVec4(0.2, 0.8, 0.2, 1.0), u8'Настройки:')
            imgui.Separator()
            imgui.Spacing()
            
            -- Будильник слета
            imgui.Text(u8'Уведомления:')
            if imgui.ToggleButton(u8'Будильник', budilnikk) then
                mainIni.conf.budilnik = budilnikk.v
                inicfg.save(mainIni, directIni)
                sampAddChatMessage('[HSP]: {00FF00}Будильник ' .. (budilnikk.v and 'включен' or 'выключен'), collor)
            end
            imgui.SameLine()
            imgui.TextColored(imgui.ImVec4(0.6, 0.8, 0.6, 1.0), u8'Напоминание о слете')
            imgui.Spacing()
            
            -- Автопробив при PayDay
            if imgui.ToggleButton(u8'Автопробив PayDay', check) then
                mainIni.conf.autocheck = check.v
                inicfg.save(mainIni, directIni)
                sampAddChatMessage('[HSP]: {00FF00}Автопробив PayDay ' .. (check.v and 'включен' or 'выключен'), collor)
            end
            imgui.SameLine()
            imgui.TextColored(imgui.ImVec4(0.6, 0.8, 0.6, 1.0), u8'Автопробив в PayDay')
            imgui.Spacing()
            
            -- Режим ипотеки
            if imgui.ToggleButton(u8'Ипотека', ipo) then
                mainIni.conf.ipo = ipo.v
                inicfg.save(mainIni, directIni)
                sampAddChatMessage('[HSP]: {00FF00}Режим ипотеки ' .. (ipo.v and 'включен' or 'выключен'), collor)
            end
            imgui.SameLine()
            if ipo.v then
                imgui.TextColored(imgui.ImVec4(0.0, 1.0, 0.0, 1.0), u8'[/mortgage]')
            else
                imgui.TextColored(imgui.ImVec4(1.0, 0.5, 0.0, 1.0), u8'[/buy]')
            end
            
            -- Автопрыжок
            if imgui.ToggleButton(u8'Автопрыжок', autojump_enabled) then
                mainIni.conf.autojump = autojump_enabled.v
                inicfg.save(mainIni, directIni)
                sampAddChatMessage('[HSP]: {00FF00}Автопрыжок ' .. (autojump_enabled.v and 'включен' or 'выключен'), collor)
            end
            imgui.SameLine()
            imgui.TextColored(imgui.ImVec4(0.6, 0.8, 0.6, 1.0), u8'Прыжок на чекпоинтах')
            
            imgui.Spacing()
            imgui.Separator()
            imgui.Spacing()
            
            -- Настройка скорости флуда
            imgui.Text(u8'Скорость флуда (мс):')
            imgui.PushItemWidth(150)
            imgui.InputText("##speed", speed)
            imgui.PopItemWidth()
            imgui.SameLine()
            if imgui.Button(u8'Сохранить', imgui.ImVec2(100, 25)) then
                local speedNum = tonumber(speed.v)
                if speedNum and speedNum >= 50 then
                    mainIni.conf.speed = speedNum
                    inicfg.save(mainIni, directIni)
                    sampAddChatMessage('[HSP]: {00FF00}Скорость сохранена: ' .. speedNum .. ' мс', collor)
                else
                    sampAddChatMessage('[HSP]: {FF0000}Ошибка! Минимум: 50 мс', collor)
                end
            end
            
            -- Подсказка по скорости
            imgui.Spacing()
            imgui.TextColored(imgui.ImVec4(0.6, 0.8, 0.6, 1.0), u8'Рекомендуется: 100-500 мс')
            
            imgui.Spacing()
            imgui.Separator()
            imgui.Spacing()
            
            -- Настройки мониторинга
            imgui.TextColored(imgui.ImVec4(0.2, 0.8, 0.2, 1.0), u8'Настройки мониторинга:')
            imgui.Spacing()
            
            -- Мониторинг гос домов
            if imgui.ToggleButton(u8'Мониторинг', monitoring) then
                mainIni.conf.monitoring = monitoring.v
                inicfg.save(mainIni, directIni)
                sampAddChatMessage(monitoring.v and '{32cd32}Мониторинг гос:{FFFFFF} Включен' or "{32cd32}Мониторинг гос:{FFFFFF} Выключен", -1)
            end
            imgui.SameLine()
            imgui.TextColored(imgui.ImVec4(0.6, 0.8, 0.6, 1.0), u8'Отслеживание слетов')
            imgui.Spacing()
            
            -- Позиция мониторинга
            if imgui.Button(u8'Изменить позицию', imgui.ImVec2(150, 25)) then
                lua_thread.create(function() editCord() end)
                main_window_state.v = false
            end
            imgui.SameLine()
            imgui.TextColored(imgui.ImVec4(0.6, 0.8, 0.6, 1.0), u8'Позиция текста')
            imgui.Spacing()
            
            -- Размер шрифта
            imgui.Text(u8'Размер шрифта:')
            if imgui.SliderFloat(u8"##size", monitor_size, 0, 30, '%.0f') then 
                mainIni.conf.monitor_size = monitor_size.v
                inicfg.save(mainIni, directIni)
                font = renderCreateFont('Century Gothic', mainIni.conf.monitor_size, mainIni.conf.monitor_style)
            end
            imgui.Spacing()
            
            -- Стиль шрифта
            imgui.Text(u8'Стиль шрифта:')
            if imgui.SliderFloat(u8"##style", monitor_style, 0, 63, '%.0f') then 
                mainIni.conf.monitor_style = monitor_style.v
                inicfg.save(mainIni, directIni)
                font = renderCreateFont('Century Gothic', mainIni.conf.monitor_size, mainIni.conf.monitor_style)
            end
            imgui.Spacing()
            
            -- Скорость обновления мониторинга
            imgui.Text(u8'Скорость обновления (сек):')
            imgui.PushItemWidth(100)
            imgui.InputText("##monitor_speed", monitor_speed)
            imgui.PopItemWidth()
            imgui.SameLine()
            if imgui.Button(u8'Применить', imgui.ImVec2(80, 25)) then
                local speedNum = tonumber(monitor_speed.v)
                if speedNum and speedNum >= 1 then
                    mainIni.conf.monitor_speed = speedNum
                    inicfg.save(mainIni, directIni)
                    sampAddChatMessage('[HSP]: {00FF00}Скорость мониторинга: ' .. speedNum .. ' сек', collor)
                else
                    sampAddChatMessage('[HSP]: {FF0000}Ошибка! Минимум: 1 сек', collor)
                end
            end
            
            -- Кнопки управления (вертикальное расположение)
            imgui.Spacing()
            if imgui.Button(u8'Просмотр логов слетов', imgui.ImVec2(-1, 30)) then
                log_window_state.v = true
            end
            
            imgui.Spacing()
            
            if imgui.Button(u8'База номеров домов', imgui.ImVec2(-1, 30)) then
                homes_window_state.v = true
            end
            
            imgui.EndChild() -- Конец правой колонки (настройки)
            imgui.EndChild() -- Конец основного содержимого
            
        imgui.End()
        else
            -- Если окно закрыто через крестик - обновляем состояние
            main_window_state.v = false
        end
        
        -- Восстановление стандартных стилей
        imgui.PopStyleColor(8)
    end
    
    -- Окно логов
    if log_window_state.v then
        local sw, sh = getScreenResolution()
        imgui.SetNextWindowPos(imgui.ImVec2(sw / 2, sh / 2), imgui.Cond.FirstUseEver, imgui.ImVec2(0.5, 0.5))
        imgui.SetNextWindowSize(imgui.ImVec2(715, 400), imgui.Cond.FirstUseEver)
        
        if imgui.Begin(u8'Логи слетов домов', log_window_state, imgui.WindowFlags.NoResize + imgui.WindowFlags.NoCollapse) then
            imgui.BeginChild("ChildWindow", imgui.ImVec2(700, 350), true)
            imgui.TextColoredRGB(u8"{32cd32}Залогировано{ffffff} "..#db['log']..u8' {32cd32}слетов.')
            
            if imgui.Button(u8'Очистить лог', imgui.ImVec2(150, 25)) then 
                removeTxt()
            end 
            
            for r=1, #db['log'] do
                k = #db['log']+1-r
                imgui.TextColoredRGB(u8:encode(tostring(db['log'][k]["time"]..' {AA0000}ВНИМАНИЕ!{ffffff} В {32cd32}'..db['log'][k]["locat"]..' {ffffff}слетел новый дом. При последней проверке было {32cd32}'..db['log'][k]["was"]..' {ffffff}домов, сейчас их {32cd32}'..db['log'][k]["count"])))
            end		
            
            imgui.EndChild()
            imgui.End()
        end
    end
    
-- Окно базы домов
if homes_window_state.v then
    local sw, sh = getScreenResolution()
    imgui.SetNextWindowPos(imgui.ImVec2(sw / 2, sh / 2), imgui.Cond.FirstUseEver, imgui.ImVec2(0.5, 0.5))
    imgui.SetNextWindowSize(imgui.ImVec2(500, 400), imgui.Cond.FirstUseEver)
    
    if imgui.Begin(u8'База номеров домов', homes_window_state, imgui.WindowFlags.NoResize + imgui.WindowFlags.NoCollapse) then
        -- Форма добавления дома
        imgui.Text(u8'Добавить дом в базу:')
        imgui.PushItemWidth(200)
        imgui.InputText(u8'##home_number', home_number_input, imgui.InputTextFlags.CharsDecimal)
        imgui.SameLine()
        imgui.Text(u8'Номер дома')
        
        imgui.PushItemWidth(200)
        imgui.InputText(u8'##home_time', home_time_input)
        imgui.SameLine()
        imgui.Text(u8'Время слета')
        imgui.PopItemWidth()
        
        if imgui.Button(u8'Добавить дом', imgui.ImVec2(120, 25)) then
            if home_number_input.v ~= "" and home_time_input.v ~= "" then
                addHomeToDatabase(home_number_input.v, home_time_input.v)
                home_number_input.v = ""
                home_time_input.v = ""
            end
        end
        
        imgui.SameLine()
        
        if imgui.Button(u8'Очистить базу', imgui.ImVec2(120, 25)) then
            clearHomesDatabase()
        end
        
        imgui.Separator()
        imgui.Text(u8'Список домов в базе:')
        
        if mainIni.homes and #mainIni.homes == 0 then
            imgui.TextColored(imgui.ImVec4(0.5, 0.5, 0.5, 1), u8'База домов пуста')
        elseif mainIni.homes then
            imgui.BeginChild("##homes_list", imgui.ImVec2(0, 250), true)
            
            for i = #mainIni.homes, 1, -1 do
                local home = mainIni.homes[i]
                if home and home.number then
                    imgui.Text(u8(string.format("Дом №%s | Время: %s | Дата: %s", 
                        home.number or "N/A", 
                        home.time or "N/A", 
                        home.date or "N/A")))
                    
                    imgui.SameLine()
                    if imgui.Button(u8('Удалить##' .. i), imgui.ImVec2(60, 20)) then
                        removeHomeFromDatabase(home.number)
                    end
                end
            end
            
            imgui.EndChild()
        end
        
        imgui.End()
    end
end

-- Функция сохранения горячих клавиш
function saveBinds()
	-- Сохранение в конфиг
	mainIni.hotkey.bindFlood = encodeJson(ActiveFlood.v)
	mainIni.hotkey.bindCheckAll = encodeJson(ActiveCheckAll.v)
	mainIni.hotkey.bindCheckNoApart = encodeJson(ActiveCheckNoApart.v)
	mainIni.hotkey.bindFour = encodeJson(ActiveFour.v)
	mainIni.hotkey.bindFive = encodeJson(ActiveFive.v)
	inicfg.save(mainIni, directIni)
	
	-- Перерегистрация горячих клавиш с новыми значениями
	rkeys.unRegisterHotKey(bindFlood)
	rkeys.unRegisterHotKey(bindCheckAll)
	rkeys.unRegisterHotKey(bindCheckNoApart)
	rkeys.unRegisterHotKey(bindFour)
	rkeys.unRegisterHotKey(bindFive)
	
	bindFlood = rkeys.registerHotKey(ActiveFlood.v, true, toggleFlood)
	bindCheckAll = rkeys.registerHotKey(ActiveCheckAll.v, true, checkAll)
	bindCheckNoApart = rkeys.registerHotKey(ActiveCheckNoApart.v, true, checkNoApart)
	bindFour = rkeys.registerHotKey(ActiveFour.v, true, four)
	bindFive = rkeys.registerHotKey(ActiveFive.v, true, five)
	
	sampAddChatMessage('[HSP]: {00FF00}Горячие клавиши сохранены и применены!', collor)
end

-- Функция включения/выключения флуда
function toggleFlood()
	flood = not flood
	sampAddChatMessage('[HSP]: Флуд ' .. (flood and '{00FF00}включен' or '{FF0000}выключен'), collor)
end

-- Функция пробива всех домов
function checkAll()
	lua_thread.create(function()
		sampProcessChatInput("/gos 0 1000-5000000")
	end)
end

-- Функция пробива домов без квартир
function checkNoApart()
	lua_thread.create(function()
		sampAddChatMessage('[HSP]: Пробив {ffffff}RC over {32CD32}(200001-9999999)', collor)
		sampProcessChatInput("/gos 0 200001-9999999")
	end)
end

-- Функция пробива дешевых домов
function four()
	lua_thread.create(function()
		sampAddChatMessage('[HSP]: Пробив {ffffff}RC low {32CD32}(1000-120000)', collor)
		sampProcessChatInput("/gos 0 1000-120000")
	end)
end

-- Функция обычного пробива
function five()
	sampProcessChatInput('/gos')
end

-- Функция для цветного текста в ImGui
function imgui.TextColoredRGB(text, render_text)
    local max_float = imgui.GetWindowWidth()
    local style = imgui.GetStyle()
    local colors = style.Colors
    local ImVec4 = imgui.ImVec4

    local explode_argb = function(argb)
        local a = bit.band(bit.rshift(argb, 24), 0xFF)
        local r = bit.band(bit.rshift(argb, 16), 0xFF)
        local g = bit.band(bit.rshift(argb, 8), 0xFF)
        local b = bit.band(argb, 0xFF)
        return a, r, g, b
    end

    local getcolor = function(color)
        if color:sub(1, 6):upper() == 'SSSSSS' then
            local r, g, b = colors[1].x, colors[1].y, colors[1].z
            local a = tonumber(color:sub(7, 8), 16) or colors[1].w * 255
            return ImVec4(r, g, b, a / 255)
        end
        local color = type(color) == 'string' and tonumber(color, 16) or color
        if type(color) ~= 'number' then return end
        local r, g, b, a = explode_argb(color)
        return imgui.ImColor(r, g, b, a):GetVec4()
    end

    local render_text = function(text_)
        for w in text_:gmatch('[^\r\n]+') do
            local text, colors_, m = {}, {}, 1
            w = w:gsub('{(......)}', '{%1FF}')
            while w:find('{........}') do
                local n, k = w:find('{........}')
                local color = getcolor(w:sub(n + 1, k - 1))
                if color then
                    text[#text], text[#text + 1] = w:sub(m, n - 1), w:sub(k + 1, #w)
                    colors_[#colors_ + 1] = color
                    m = n
                end
                w = w:sub(1, n - 1) .. w:sub(k + 1, #w)
            end

            local length = imgui.CalcTextSize(w)
            if render_text == 2 then
                imgui.NewLine()
                imgui.SameLine(max_float / 2 - ( length.x / 2 ))
            elseif render_text == 3 then
                imgui.NewLine()
                imgui.SameLine(max_float - length.x - 5 )
            end
            if text[0] then
                for i = 0, #text do
                    imgui.TextColored(colors_[i] or colors[1], text[i])
                    imgui.SameLine(nil, 0)
                end
                imgui.NewLine()
            else imgui.Text(w) end
        end
    end

    render_text(text)
end
function theme()
  imgui.SwitchContext()
  local style = imgui.GetStyle()
  local colors = style.Colors
  local clr = imgui.Col
  local ImVec4 = imgui.ImVec4
  local ImVec2 = imgui.ImVec2

  style.WindowPadding = ImVec2(12, 12)
  style.WindowRounding = 7
  style.ChildWindowRounding = 6
  style.FramePadding = ImVec2(8, 5)
  style.FrameRounding = 4
  style.ItemSpacing = ImVec2(8, 7)
  style.ItemInnerSpacing = ImVec2(6, 6)
  style.IndentSpacing = 22
  style.ScrollbarSize = 13.0
  style.ScrollbarRounding = 13
  style.GrabMinSize = 12
  style.GrabRounding = 3
  style.WindowTitleAlign = ImVec2(0.5, 0.5)
  style.ButtonTextAlign = ImVec2(0.5, 0.5)

  -- Beautiful green color scheme
  colors[clr.Text]                 = ImVec4(0.90, 1.00, 0.90, 1.00)
  colors[clr.TextDisabled]         = ImVec4(0.40, 0.50, 0.40, 1.00)
  colors[clr.WindowBg]             = ImVec4(0.08, 0.12, 0.08, 0.98)
  colors[clr.ChildWindowBg]        = ImVec4(0.10, 0.15, 0.10, 1.00)
  colors[clr.PopupBg]              = ImVec4(0.10, 0.15, 0.10, 0.95)
  colors[clr.Border]               = ImVec4(0.20, 0.40, 0.20, 1.00)
  colors[clr.BorderShadow]         = ImVec4(0.00, 0.00, 0.00, 0.10)

  colors[clr.FrameBg]              = ImVec4(0.15, 0.22, 0.15, 1.00)
  colors[clr.FrameBgHovered]       = ImVec4(0.20, 0.35, 0.20, 1.00)
  colors[clr.FrameBgActive]        = ImVec4(0.25, 0.45, 0.25, 1.00)

  colors[clr.TitleBg]              = ImVec4(0.10, 0.15, 0.10, 1.00)
  colors[clr.TitleBgActive]        = ImVec4(0.20, 0.40, 0.20, 1.00)
  colors[clr.TitleBgCollapsed]     = ImVec4(0.00, 0.00, 0.00, 0.60)

  colors[clr.MenuBarBg]            = ImVec4(0.15, 0.22, 0.15, 1.00)

  colors[clr.ScrollbarBg]          = ImVec4(0.08, 0.12, 0.08, 0.39)
  colors[clr.ScrollbarGrab]        = ImVec4(0.30, 0.70, 0.30, 0.85)
  colors[clr.ScrollbarGrabHovered] = ImVec4(0.40, 0.85, 0.40, 0.90)
  colors[clr.ScrollbarGrabActive]  = ImVec4(0.50, 1.00, 0.50, 1.00)

  colors[clr.CheckMark]            = ImVec4(0.40, 1.00, 0.40, 1.00)
  colors[clr.SliderGrab]           = ImVec4(0.30, 0.70, 0.30, 1.00)
  colors[clr.SliderGrabActive]     = ImVec4(0.50, 1.00, 0.50, 1.00)

  colors[clr.Button]               = ImVec4(0.25, 0.60, 0.25, 0.85)
  colors[clr.ButtonHovered]        = ImVec4(0.35, 0.75, 0.35, 0.90)
  colors[clr.ButtonActive]         = ImVec4(0.45, 0.90, 0.45, 1.00)

  colors[clr.Header]               = ImVec4(0.25, 0.60, 0.25, 0.80)
  colors[clr.HeaderHovered]        = ImVec4(0.35, 0.75, 0.35, 0.90)
  colors[clr.HeaderActive]         = ImVec4(0.45, 0.90, 0.45, 1.00)

  colors[clr.ResizeGrip]           = ImVec4(0.30, 0.70, 0.30, 0.60)
  colors[clr.ResizeGripHovered]    = ImVec4(0.40, 0.85, 0.40, 0.80)
  colors[clr.ResizeGripActive]     = ImVec4(0.50, 1.00, 0.50, 1.00)

  colors[clr.CloseButton]          = ImVec4(0.60, 0.30, 0.30, 0.50)
  colors[clr.CloseButtonHovered]   = ImVec4(0.80, 0.40, 0.40, 0.75)
  colors[clr.CloseButtonActive]    = ImVec4(1.00, 0.50, 0.50, 1.00)

  colors[clr.PlotLines]            = ImVec4(0.30, 0.70, 0.30, 1.00)
  colors[clr.PlotLinesHovered]     = ImVec4(0.50, 1.00, 0.50, 1.00)
  colors[clr.PlotHistogram]        = ImVec4(0.40, 0.85, 0.40, 1.00)
  colors[clr.PlotHistogramHovered] = ImVec4(0.50, 1.00, 0.50, 1.00)

  colors[clr.TextSelectedBg]       = ImVec4(0.30, 0.70, 0.30, 0.65)
  colors[clr.ModalWindowDarkening] = ImVec4(0.08, 0.12, 0.08, 0.70)
end
theme()
end