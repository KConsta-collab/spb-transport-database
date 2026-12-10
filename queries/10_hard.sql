-- 10. Найти направления маршрутов, которые обслуживают остановки
-- во всех трёх выбранных зонах проекта.
-- Сравниваем число зон маршрута с числом зон проекта,
-- вычисленным отдельным подзапросом.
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
HAVING COUNT(DISTINCT s.service_zone) = (
    SELECT COUNT(DISTINCT service_zone)
    FROM stops
    WHERE service_zone IN ('nevsky', 'admiralty', 'vasileostrovsky')
)
ORDER BY tm.mode_name, r.route_number, r.direction;

