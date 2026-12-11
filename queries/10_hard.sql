
-- 10. Найти направления маршрутов, которые обслуживают остановки
-- минимум в двух из трёх выбранных зон проекта.
-- Используем GROUP BY, HAVING, COUNT(DISTINCT) и подзапрос.

SELECT
    tm.mode_name,
    r.route_number,
    r.direction,
    COUNT(DISTINCT s.service_zone) AS zones_covered
FROM routes r
JOIN transport_modes tm ON tm.mode_id = r.mode_id
JOIN route_stops rs ON rs.route_id = r.route_id
JOIN stops s ON s.stop_id = rs.stop_id
WHERE s.service_zone IN ('nevsky', 'admiralty', 'vasileostrovsky')
GROUP BY tm.mode_name, r.route_id, r.route_number, r.direction
HAVING COUNT(DISTINCT s.service_zone) >= (
    SELECT COUNT(DISTINCT service_zone) - 1
    FROM stops
    WHERE service_zone IN ('nevsky', 'admiralty', 'vasileostrovsky')
)
ORDER BY tm.mode_name, r.route_number, r.direction;
