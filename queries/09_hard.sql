-- 9. Для каждого рейса рассчитать интервалы между отправлением
-- с предыдущей остановки и прибытием на следующую.
-- Используется LAG для анализа последовательности событий.
WITH stop_intervals AS (
    SELECT
        t.trip_id,
        r.route_number,
        r.direction,
        rs.stop_sequence,
        s.stop_name,
        ts.planned_arrival,
        ts.planned_departure,
        LAG(ts.planned_departure) OVER (
            PARTITION BY t.trip_id
            ORDER BY rs.stop_sequence
        ) AS previous_stop_departure
    FROM trips t
    JOIN routes r ON r.route_id = t.route_id
    JOIN trip_stops ts ON ts.trip_id = t.trip_id
    JOIN route_stops rs
        ON rs.route_stop_id = ts.route_stop_id
    JOIN stops s ON s.stop_id = rs.stop_id
)
SELECT
    trip_id,
    route_number,
    direction,
    stop_sequence,
    stop_name,
    previous_stop_departure,
    planned_arrival,
    planned_arrival - previous_stop_departure AS travel_interval
FROM stop_intervals
WHERE previous_stop_departure IS NOT NULL
ORDER BY trip_id, stop_sequence;
