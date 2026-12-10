-- 8. Определить направления с наибольшим количеством остановок
-- внутри каждого вида транспорта. Используется оконная функция RANK.
WITH route_stop_counts AS (
    SELECT
        tm.mode_name,
        r.route_id,
        r.route_number,
        r.direction,
        COUNT(rs.stop_id) AS stop_count
    FROM routes r
    JOIN transport_modes tm ON tm.mode_id = r.mode_id
    LEFT JOIN route_stops rs ON rs.route_id = r.route_id
    GROUP BY tm.mode_name, r.route_id, r.route_number, r.direction
), ranked_routes AS (
    SELECT
        route_stop_counts.*,
        RANK() OVER (
            PARTITION BY mode_name
            ORDER BY stop_count DESC
        ) AS position_in_mode
    FROM route_stop_counts
)
SELECT
    mode_name,
    route_number,
    direction,
    stop_count,
    position_in_mode
FROM ranked_routes
ORDER BY mode_name, position_in_mode, route_number;
