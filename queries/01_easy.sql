-- 1. Вывести остановки выбранной зоны 
-- Демонстрирует WHERE и ORDER BY.
SELECT
    stop_name,
    stop_type,
    service_zone,
    location_description
FROM stops
WHERE service_zone = 'nevsky'
ORDER BY stop_name;
