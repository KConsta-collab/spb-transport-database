-- 6. Сформировать сводку по рейсам: маршрут, транспортное средство,
-- число остановок и число остановок с фактическим временем прибытия.
-- Демонстрирует JOIN, LEFT JOIN и агрегатные функции.
SELECT
    t.trip_id,
    tm.mode_name,
    r.route_number,
    r.direction,
    v.fleet_number,
    t.planned_start,
    t.planned_end,
    COUNT(ts.route_stop_id) AS scheduled_stops,
    COUNT(ts.actual_arrival) AS stops_with_actual_arrival
FROM trips t
JOIN routes r ON r.route_id = t.route_id
JOIN transport_modes tm ON tm.mode_id = r.mode_id
JOIN vehicles v ON v.vehicle_id = t.vehicle_id
LEFT JOIN trip_stops ts ON ts.trip_id = t.trip_id
GROUP BY
    t.trip_id, tm.mode_name, r.route_number, r.direction,
    v.fleet_number, t.planned_start, t.planned_end
ORDER BY t.planned_start;
