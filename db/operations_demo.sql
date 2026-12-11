-- Демонстрация работы с транспортными средствами и поездками
-- База данных: spb_transport
-- PostgreSQL 18
--
-- В этом файле создаются учебные записи о транспортных средствах,
-- поездках и времени прохождения остановок.
--
-- Важно:
-- Данные являются условными и используются только для демонстрации.
-- В исходном наборе данных нет номеров транспортных средств,
-- расписания поездок и фактического времени прибытия.
-- Поэтому фактическое время прибытия и отправления не заполняется.
--
-- Дата поездок: 01.12.2026.
-- Создаётся по одной поездке для каждого из 10 выбранных направлений.
-- Интервал между остановками условно составляет 3 минуты,
-- стоянка на остановке — 1 минуту.
--
-- Скрипт можно запускать повторно:
-- транспортные средства обновляются при совпадении номера парка,
-- поездки не дублируются, время на остановках обновляется.

BEGIN;

-- 1. Добавляем 10 учебных транспортных средств.
-- Для каждого выбранного направления используется отдельное
-- условное транспортное средство.

WITH vehicle_seed(mode_code, fleet_number, registration_number, vehicle_model, capacity) AS (
    VALUES
      ('bus',        'DEMO-BUS-03-F', 'DEMO-BUS-03-F', 'Учебный автобус', 80::smallint),
      ('bus',        'DEMO-BUS-03-R', 'DEMO-BUS-03-R', 'Учебный автобус', 80::smallint),
      ('bus',        'DEMO-BUS-07-F', 'DEMO-BUS-07-F', 'Учебный автобус', 80::smallint),
      ('bus',        'DEMO-BUS-07-R', 'DEMO-BUS-07-R', 'Учебный автобус', 80::smallint),
      ('bus',        'DEMO-BUS-22-F', 'DEMO-BUS-22-F', 'Учебный автобус', 80::smallint),
      ('bus',        'DEMO-BUS-22-R', 'DEMO-BUS-22-R', 'Учебный автобус', 80::smallint),
      ('bus',        'DEMO-BUS-24-F', 'DEMO-BUS-24-F', 'Учебный автобус', 80::smallint),
      ('bus',        'DEMO-BUS-27-F', 'DEMO-BUS-27-F', 'Учебный автобус', 80::smallint),
      ('trolleybus', 'DEMO-TB-22-F',  'DEMO-TB-22-F',  'Учебный троллейбус', 80::smallint),
      ('trolleybus', 'DEMO-TB-22-R',  'DEMO-TB-22-R',  'Учебный троллейбус', 80::smallint)
),
inserted_vehicles AS (
    INSERT INTO public.vehicles
        (mode_id, fleet_number, registration_number, vehicle_model, capacity)
    SELECT
        tm.mode_id,
        v.fleet_number,
        v.registration_number,
        v.vehicle_model,
        v.capacity
    FROM vehicle_seed v
    JOIN public.transport_modes tm ON tm.mode_code = v.mode_code
    ON CONFLICT (mode_id, fleet_number)
    DO UPDATE SET
        registration_number = EXCLUDED.registration_number,
        vehicle_model = EXCLUDED.vehicle_model,
        capacity = EXCLUDED.capacity
    RETURNING vehicle_id, mode_id, fleet_number
)
SELECT COUNT(*) AS vehicles_upserted
FROM inserted_vehicles;


-- 2. Создаём по одной учебной поездке для каждого направления.
-- Время отправления задаётся условно для демонстрации работы базы.

WITH trip_seed(mode_code, route_number, direction, fleet_number, start_time) AS (
    VALUES
      ('bus',        '3',  'forward', 'DEMO-BUS-03-F', TIME '12:00'),
      ('bus',        '3',  'reverse', 'DEMO-BUS-03-R', TIME '12:10'),
      ('bus',        '7',  'forward', 'DEMO-BUS-07-F', TIME '12:20'),
      ('bus',        '7',  'reverse', 'DEMO-BUS-07-R', TIME '12:30'),
      ('bus',        '22', 'forward', 'DEMO-BUS-22-F', TIME '12:40'),
      ('bus',        '22', 'reverse', 'DEMO-BUS-22-R', TIME '12:50'),
      ('bus',        '24', 'forward', 'DEMO-BUS-24-F', TIME '13:00'),
      ('bus',        '27', 'forward', 'DEMO-BUS-27-F', TIME '13:10'),
      ('trolleybus', '22', 'forward', 'DEMO-TB-22-F',  TIME '13:20'),
      ('trolleybus', '22', 'reverse', 'DEMO-TB-22-R',  TIME '13:30')
),
candidates AS (
    SELECT
        r.route_id,
        v.vehicle_id,
        r.mode_id,
        DATE '2026-12-01' AS service_date,
        DATE '2026-12-01' + ts.start_time AS planned_start,
        DATE '2026-12-01' + ts.start_time
            + (((MAX(rs.stop_sequence)::int - 1) * 3 + 1) * INTERVAL '1 minute')
            AS planned_end
    FROM trip_seed ts
    JOIN public.transport_modes tm
        ON tm.mode_code = ts.mode_code
    JOIN public.routes r
        ON r.mode_id = tm.mode_id
       AND r.route_number = ts.route_number
       AND r.direction = ts.direction
       AND r.valid_from = DATE '2026-09-28'
    JOIN public.vehicles v
        ON v.mode_id = tm.mode_id
       AND v.fleet_number = ts.fleet_number
    JOIN public.route_stops rs
        ON rs.route_id = r.route_id
    GROUP BY
        r.route_id,
        v.vehicle_id,
        r.mode_id,
        ts.start_time
),
inserted_trips AS (
    INSERT INTO public.trips
        (route_id, vehicle_id, service_date, planned_start, planned_end)
    SELECT
        c.route_id,
        c.vehicle_id,
        c.service_date,
        c.planned_start,
        c.planned_end
    FROM candidates c
    WHERE NOT EXISTS (
        SELECT 1
        FROM public.trips t
        WHERE t.route_id = c.route_id
          AND t.vehicle_id = c.vehicle_id
          AND t.service_date = c.service_date
          AND t.planned_start = c.planned_start
    )
    RETURNING
        trip_id,
        route_id,
        vehicle_id,
        service_date,
        planned_start,
        planned_end
),
all_trips AS (
    SELECT
        trip_id,
        route_id,
        vehicle_id,
        service_date,
        planned_start,
        planned_end
    FROM inserted_trips

    UNION ALL

    SELECT
        t.trip_id,
        t.route_id,
        t.vehicle_id,
        t.service_date,
        t.planned_start,
        t.planned_end
    FROM public.trips t
    JOIN candidates c
        ON c.route_id = t.route_id
       AND c.vehicle_id = t.vehicle_id
       AND c.service_date = t.service_date
       AND c.planned_start = t.planned_start
    WHERE NOT EXISTS (
        SELECT 1
        FROM inserted_trips i
        WHERE i.trip_id = t.trip_id
    )
)
SELECT COUNT(*) AS demo_trips_available
FROM all_trips;


-- 3. Добавляем плановое время прибытия и отправления
-- для каждой остановки выбранных поездок.
-- Фактическое время остаётся NULL, так как его нет в исходных данных.

WITH trip_seed(mode_code, route_number, direction, fleet_number, start_time) AS (
    VALUES
      ('bus',        '3',  'forward', 'DEMO-BUS-03-F', TIME '12:00'),
      ('bus',        '3',  'reverse', 'DEMO-BUS-03-R', TIME '12:10'),
      ('bus',        '7',  'forward', 'DEMO-BUS-07-F', TIME '12:20'),
      ('bus',        '7',  'reverse', 'DEMO-BUS-07-R', TIME '12:30'),
      ('bus',        '22', 'forward', 'DEMO-BUS-22-F', TIME '12:40'),
      ('bus',        '22', 'reverse', 'DEMO-BUS-22-R', TIME '12:50'),
      ('bus',        '24', 'forward', 'DEMO-BUS-24-F', TIME '13:00'),
      ('bus',        '27', 'forward', 'DEMO-BUS-27-F', TIME '13:10'),
      ('trolleybus', '22', 'forward', 'DEMO-TB-22-F',  TIME '13:20'),
      ('trolleybus', '22', 'reverse', 'DEMO-TB-22-R',  TIME '13:30')
),
trip_keys AS (
    SELECT
        r.route_id,
        v.vehicle_id,
        DATE '2026-12-01' + ts.start_time AS planned_start
    FROM trip_seed ts
    JOIN public.transport_modes tm
        ON tm.mode_code = ts.mode_code
    JOIN public.routes r
        ON r.mode_id = tm.mode_id
       AND r.route_number = ts.route_number
       AND r.direction = ts.direction
       AND r.valid_from = DATE '2026-09-28'
    JOIN public.vehicles v
        ON v.mode_id = tm.mode_id
       AND v.fleet_number = ts.fleet_number
),
target_trips AS (
    SELECT
        t.trip_id,
        t.route_id,
        t.planned_start
    FROM public.trips t
    JOIN trip_keys k
        ON k.route_id = t.route_id
       AND k.vehicle_id = t.vehicle_id
       AND k.planned_start = t.planned_start
)
INSERT INTO public.trip_stops
    (trip_id, route_stop_id, planned_arrival, planned_departure,
     actual_arrival, actual_departure)
SELECT
    tt.trip_id,
    rs.route_stop_id,
    tt.planned_start
        + ((rs.stop_sequence::int - 1) * INTERVAL '3 minutes'),
    tt.planned_start
        + ((rs.stop_sequence::int - 1) * INTERVAL '3 minutes')
        + INTERVAL '1 minute',
    NULL::timestamp,
    NULL::timestamp
FROM target_trips tt
JOIN public.route_stops rs
    ON rs.route_id = tt.route_id
ON CONFLICT (trip_id, route_stop_id)
DO UPDATE SET
    planned_arrival = EXCLUDED.planned_arrival,
    planned_departure = EXCLUDED.planned_departure;


-- 4. Проверяем, сколько записей находится в основных таблицах.

SELECT 'vehicles' AS table_name, COUNT(*) AS records
FROM public.vehicles

UNION ALL

SELECT 'trips', COUNT(*)
FROM public.trips

UNION ALL

SELECT 'trip_stops', COUNT(*)
FROM public.trip_stops

ORDER BY table_name;


-- Проверяем созданные учебные поездки:
-- вид транспорта, маршрут, направление, время поездки
-- и количество остановок с плановым и фактическим временем.

SELECT
    tm.mode_name,
    r.route_number,
    r.direction,
    t.service_date,
    t.planned_start,
    t.planned_end,
    COUNT(ts.route_stop_id) AS scheduled_stops,
    COUNT(ts.actual_arrival) AS stops_with_actual_arrival
FROM public.trips t
JOIN public.routes r
    ON r.route_id = t.route_id
JOIN public.transport_modes tm
    ON tm.mode_id = r.mode_id
LEFT JOIN public.trip_stops ts
    ON ts.trip_id = t.trip_id
WHERE t.service_date = DATE '2026-12-01'
  AND t.vehicle_id IN (
      SELECT vehicle_id
      FROM public.vehicles
      WHERE fleet_number LIKE 'DEMO-%'
  )
GROUP BY
    tm.mode_name,
    r.route_number,
    r.direction,
    t.service_date,
    t.planned_start,
    t.planned_end
ORDER BY t.planned_start;

COMMIT;
