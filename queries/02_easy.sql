-- 2. Вывести маршруты с указанием вида транспорта и направления.
-- Демонстрирует соединение справочника с таблицей маршрутов.
SELECT
    tm.mode_name,
    r.route_number,
    r.direction,
    r.valid_from,
    r.valid_to
FROM routes r
JOIN transport_modes tm ON tm.mode_id = r.mode_id
ORDER BY tm.mode_name, r.route_number, r.direction;
