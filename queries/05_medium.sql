-- 5. Получить упорядоченный список остановок конкретного направления.
-- Демонстрирует JOIN нескольких таблиц и фильтрацию по атрибутам маршрута.
SELECT
    tm.mode_name,
    r.route_number,
    r.direction,
    rs.stop_sequence,
    s.stop_name,
    s.service_zone,
    rs.distance_from_start
FROM routes r
JOIN transport_modes tm ON tm.mode_id = r.mode_id
JOIN route_stops rs ON rs.route_id = r.route_id
JOIN stops s ON s.stop_id = rs.stop_id
WHERE tm.mode_name = 'Автобус'
  AND r.route_number = '7'
  AND r.direction = 'forward'
ORDER BY rs.stop_sequence;
