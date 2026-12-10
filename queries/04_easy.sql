-- 4. Вывести рейсы за выбранную дату с плановым временем отправления и прибытия.
-- Демонстрирует фильтрацию по дате и сортировку.
SELECT
    t.trip_id,
    tm.mode_name,
    r.route_number,
    r.direction,
    t.service_date,
    t.planned_start,
    t.planned_end
FROM trips t
JOIN routes r ON r.route_id = t.route_id
JOIN transport_modes tm ON tm.mode_id = r.mode_id
WHERE t.service_date = DATE '2026-12-01'
ORDER BY t.planned_start;
