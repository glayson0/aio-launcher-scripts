-- name = "Unicamp 110"
-- description = "Próximos ônibus da Linha 110 (Moradia <-> Campus) via unicamp-api"
-- type = "widget"
-- author = "glayson"
-- version = "1.0"
-- foldable = "false"
-- aio_version = "5.2.1"

-- API do Termux, no mesmo aparelho. Para trocar, edite a linha abaixo.
local API_BASE = "http://127.0.0.1:8000"
local BEFORE = 3
local AFTER = 3
local ROWS = BEFORE + 1 + AFTER

local json = require "json"

local data = { IDA = nil, VOLTA = nil }
local errors = { IDA = nil, VOLTA = nil }
local pending = 0

local ROUTE_CODE = {
    PADRAO = "",
    AREA_SAUDE = "(A)",
    BARA0_GERALDO = "(B)",
    CENTRO_MEDICO = "(C)",
}

local WEEKDAYS = {
    "DOMINGO", "SEGUNDA", "TERÇA", "QUARTA", "QUINTA", "SEXTA", "SÁBADO",
}

local function api_url(direction)
    return API_BASE .. "/bus/110/around?direction=" .. direction
        .. "&before=" .. BEFORE .. "&after=" .. AFTER
end

-- A API calcula tudo em America/Sao_Paulo; o relógio do aparelho pode estar em
-- outro fuso, então derivamos a data exibida do UTC menos 3 horas.
local function sao_paulo_date()
    return os.date("!%d/%m", os.time() - 3 * 3600)
end

local function day_label(payload)
    local weekday = os.date("!%w", os.time() - 3 * 3600) + 1
    local name = WEEKDAYS[weekday]
    local day_type = payload and payload.day_type
    if day_type == "SATURDAY" then
        name = "SÁBADO"
    elseif day_type == "SUNDAY_HOLIDAY" then
        name = weekday == 1 and "DOMINGO" or "FERIADO"
    end
    return sao_paulo_date() .. " - " .. (name or "")
end

local function trip_label(item, show_route)
    local prefix = ""
    if show_route then
        local code = ROUTE_CODE[item.route] or ""
        if code ~= "" then prefix = code .. " " end
    end
    local suffix = item.has_stops and " (P)" or ""
    local marker = item.is_tomorrow and "+" or (item.is_yesterday and "-" or "")
    return marker .. prefix .. item.time .. suffix
end

local function column_rows(payload)
    local cells, minutes = {}, {}
    for i = 1, ROWS do
        cells[i], minutes[i] = "—", nil
    end
    if type(payload) ~= "table" or type(payload.buses) ~= "table" then
        return cells, minutes
    end

    local highlight = payload.highlight_index or 0
    for i = 1, ROWS do
        local item = payload.buses[i]
        if type(item) == "table" then
            cells[i] = trip_label(item, i == highlight)
            if i == highlight then
                minutes[i] = "em " .. tostring(item.minutes_remaining) .. " min"
            end
        end
    end
    return cells, minutes
end

local function render()
    if data.IDA == nil and data.VOLTA == nil then
        if pending > 0 then
            ui:show_text("Carregando horários... …")
        else
            ui:show_text("Erro ao carregar horários\nToque para tentar novamente")
        end
        return
    end

    local colors = aio:colors()
    local ida_cells, ida_minutes = column_rows(data.IDA)
    local volta_cells, volta_minutes = column_rows(data.VOLTA)
    local ida_highlight = data.IDA and data.IDA.highlight_index or 0
    local volta_highlight = data.VOLTA and data.VOLTA.highlight_index or 0

    local stale = (errors.IDA ~= nil and data.IDA ~= nil)
        or (errors.VOLTA ~= nil and data.VOLTA ~= nil)
    local title = "LINHA 110"
        .. (pending > 0 and " …" or (stale and " !" or ""))
    local definition = {
        { "text", title, { size = 15, gravity = "left", font_padding = false } },
        { "text", day_label(data.IDA or data.VOLTA), {
            size = 11, color = colors.secondary_text, gravity = "right",
            font_padding = false,
        } },
        { "new_line", 1 },
        { "text", "IDA", { size = 15, gravity = "center_h", font_padding = false } },
        { "text", "VOLTA", { size = 15, gravity = "center_h", font_padding = false } },
    }

    for i = 1, ROWS do
        local left_is_next = ida_highlight == i
        local right_is_next = volta_highlight == i
        table.insert(definition, { "new_line", 1 })
        table.insert(definition, { "text", ida_cells[i], {
            size = left_is_next and 14 or 11,
            color = left_is_next and colors.primary_text or colors.secondary_text,
            gravity = "center_h", font_padding = false,
        } })
        table.insert(definition, { "text", volta_cells[i], {
            size = right_is_next and 14 or 11,
            color = right_is_next and colors.primary_text or colors.secondary_text,
            gravity = "center_h", font_padding = false,
        } })
        if ida_minutes[i] or volta_minutes[i] then
            table.insert(definition, { "new_line", 0 })
            table.insert(definition, { "text", ida_minutes[i] or "", {
                size = 10, color = colors.secondary_text, gravity = "center_h",
            } })
            table.insert(definition, { "text", volta_minutes[i] or "", {
                size = 10, color = colors.secondary_text, gravity = "center_h",
            } })
        end
    end

    gui(definition).render()
end

local function request_finished()
    pending = math.max(0, pending - 1)
    render()
end

local function handle_result(direction, body, code)
    if code ~= 200 then
        errors[direction] = "HTTP " .. tostring(code)
    else
        local ok, parsed = pcall(json.decode, body)
        if not ok or type(parsed) ~= "table" or type(parsed.buses) ~= "table" then
            errors[direction] = "JSON inválido"
        else
            data[direction] = parsed
            errors[direction] = nil
        end
    end
    request_finished()
end

local function handle_error(direction, message)
    errors[direction] = message
    request_finished()
end

local function refresh()
    if pending > 0 then return end
    pending = 2
    render()
    http:get(api_url("IDA"), "ida")
    http:get(api_url("VOLTA"), "volta")
end

function on_load()
    refresh()
end

function on_resume()
    refresh()
end

function on_alarm()
    refresh()
end

function on_click(index)
    refresh()
end

function on_network_result_ida(body, code)
    handle_result("IDA", body, code)
end

function on_network_result_volta(body, code)
    handle_result("VOLTA", body, code)
end

function on_network_error_ida(message)
    handle_error("IDA", message)
end

function on_network_error_volta(message)
    handle_error("VOLTA", message)
end
