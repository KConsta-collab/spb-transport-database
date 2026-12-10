-- 3. Посчитать количество остановок на каждом направлении маршрута.
-- Демонстрирует COUNT, GROUP BY и LEFT JOIN.
SELECT
    tm.mode_name,
    r.route_number,
    r.direction,
    COUNT(rs.stop_id) AS stop_count
FROM routes r
JOIN transport_modes tm ON tm.mode_id = r.mode_id
LEFT JOIN route_stops rs ON rs.route_id = r.route_id
GROUP BY tm.mode_name, r.route_id, r.route_number, r.direction
ORDER BY tm.mode_name, r.route_number, r.direction;
