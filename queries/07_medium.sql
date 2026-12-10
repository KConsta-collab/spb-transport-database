-- 7. Найти остановки, которые обслуживаются более чем одним
-- направлением маршрута, и показать число таких направлений.
-- Демонстрирует GROUP BY, HAVING и соединение таблиц.
SELECT
    s.stop_id,
    s.stop_name,
    s.service_zone,
    COUNT(DISTINCT rs.route_id) AS route_directions_count
FROM stops s
JOIN route_stops rs ON rs.stop_id = s.stop_id
GROUP BY s.stop_id, s.stop_name, s.service_zone
HAVING COUNT(DISTINCT rs.route_id) > 1
ORDER BY route_directions_count DESC, s.stop_name;
