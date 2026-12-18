--
-- PostgreSQL database dump
--

\restrict 3I9jidAguY8QR7I8JyF7qt9kInd58ctLDiH4zd2QdGgZxd4Tmnq9G8SbWubDoeC

-- Dumped from database version 18.7 (Debian 18.7-1.pgdg13+5)
-- Dumped by pg_dump version 18.6

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

DROP DATABASE IF EXISTS spb_transport;
--
-- Name: spb_transport; Type: DATABASE; Schema: -; Owner: -
--

CREATE DATABASE spb_transport WITH TEMPLATE = template0 ENCODING = 'UTF8' LOCALE_PROVIDER = libc LOCALE = 'en_US.utf8';


\unrestrict 3I9jidAguY8QR7I8JyF7qt9kInd58ctLDiH4zd2QdGgZxd4Tmnq9G8SbWubDoeC
\connect spb_transport
\restrict 3I9jidAguY8QR7I8JyF7qt9kInd58ctLDiH4zd2QdGgZxd4Tmnq9G8SbWubDoeC

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: btree_gist; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;


--
-- Name: EXTENSION btree_gist; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION btree_gist IS 'support for indexing common datatypes in GiST';


--
-- Name: check_route_mode_change(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.check_route_mode_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.mode_id <> OLD.mode_id
       AND EXISTS (
           SELECT 1
           FROM trips t
           JOIN vehicles v ON v.vehicle_id = t.vehicle_id
           WHERE t.route_id = OLD.route_id
             AND v.mode_id <> NEW.mode_id
       )
    THEN
        RAISE EXCEPTION
            'Cannot change route mode: assigned vehicle has another mode';
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: check_route_stop_route_change(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.check_route_stop_route_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.route_id <> OLD.route_id
       AND EXISTS (
           SELECT 1
           FROM trip_stops ts
           JOIN trips t ON t.trip_id = ts.trip_id
           WHERE ts.route_stop_id = OLD.route_stop_id
             AND t.route_id <> NEW.route_id
       )
    THEN
        RAISE EXCEPTION
            'Cannot move route stop: it is used by a trip of another route';
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: check_trip_route_change(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.check_trip_route_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.route_id <> OLD.route_id
       AND EXISTS (
           SELECT 1
           FROM trip_stops ts
           JOIN route_stops rs
             ON rs.route_stop_id = ts.route_stop_id
           WHERE ts.trip_id = OLD.trip_id
             AND rs.route_id <> NEW.route_id
       )
    THEN
        RAISE EXCEPTION
            'Cannot change trip route: existing trip stops belong to another route';
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: check_trip_route_vehicle_mode(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.check_trip_route_vehicle_mode() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    route_mode_id smallint;
    vehicle_mode_id smallint;
BEGIN
    SELECT r.mode_id, v.mode_id
    INTO route_mode_id, vehicle_mode_id
    FROM routes r
    CROSS JOIN vehicles v
    WHERE r.route_id = NEW.route_id
      AND v.vehicle_id = NEW.vehicle_id;

    -- Если запись не найдена, её проверит внешний ключ.
    IF NOT FOUND THEN
        RETURN NEW;
    END IF;

    IF route_mode_id <> vehicle_mode_id THEN
        RAISE EXCEPTION
            'Route and vehicle have different transport modes';
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: check_trip_stop_route_match(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.check_trip_stop_route_match() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    trip_route_id bigint;
    stop_route_id bigint;
BEGIN
    SELECT t.route_id, rs.route_id
    INTO trip_route_id, stop_route_id
    FROM trips t
    CROSS JOIN route_stops rs
    WHERE t.trip_id = NEW.trip_id
      AND rs.route_stop_id = NEW.route_stop_id;

    IF NOT FOUND THEN
        RETURN NEW;
    END IF;

    IF trip_route_id <> stop_route_id THEN
        RAISE EXCEPTION
            'Trip stop does not belong to the route assigned to this trip';
    END IF;

    RETURN NEW;
END;
$$;


--
-- Name: check_vehicle_mode_change(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.check_vehicle_mode_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.mode_id <> OLD.mode_id
       AND EXISTS (
           SELECT 1
           FROM trips t
           JOIN routes r ON r.route_id = t.route_id
           WHERE t.vehicle_id = OLD.vehicle_id
             AND r.mode_id <> NEW.mode_id
       )
    THEN
        RAISE EXCEPTION
            'Cannot change vehicle mode: assigned route has another mode';
    END IF;

    RETURN NEW;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: route_stops; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.route_stops (
    route_stop_id bigint NOT NULL,
    route_id bigint NOT NULL,
    stop_id bigint NOT NULL,
    stop_sequence smallint NOT NULL,
    distance_from_start numeric(8,2),
    CONSTRAINT chk_route_distance CHECK (((distance_from_start IS NULL) OR (distance_from_start >= (0)::numeric))),
    CONSTRAINT route_stops_stop_sequence_check CHECK ((stop_sequence > 0))
);
ALTER TABLE ONLY public.route_stops ALTER COLUMN route_stop_id SET (pg_attver=29892800);
ALTER TABLE ONLY public.route_stops ALTER COLUMN route_id SET (pg_attver=29892800);
ALTER TABLE ONLY public.route_stops ALTER COLUMN stop_id SET (pg_attver=29892800);
ALTER TABLE ONLY public.route_stops ALTER COLUMN stop_sequence SET (pg_attver=29892800);
ALTER TABLE ONLY public.route_stops ALTER COLUMN distance_from_start SET (pg_attver=29892800);


--
-- Name: route_stops_route_stop_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.route_stops ALTER COLUMN route_stop_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.route_stops_route_stop_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: routes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.routes (
    route_id bigint NOT NULL,
    mode_id smallint NOT NULL,
    route_number character varying(12) NOT NULL,
    direction character varying(12) NOT NULL,
    route_name character varying(200),
    valid_from date NOT NULL,
    valid_to date,
    source_note character varying(250),
    CONSTRAINT chk_route_validity CHECK (((valid_to IS NULL) OR (valid_to >= valid_from))),
    CONSTRAINT routes_direction_check CHECK (((direction)::text = ANY (ARRAY[('forward'::character varying)::text, ('reverse'::character varying)::text])))
);
ALTER TABLE ONLY public.routes ALTER COLUMN route_id SET (pg_attver=29910312);
ALTER TABLE ONLY public.routes ALTER COLUMN mode_id SET (pg_attver=29910312);
ALTER TABLE ONLY public.routes ALTER COLUMN route_number SET (pg_attver=29910312);
ALTER TABLE ONLY public.routes ALTER COLUMN direction SET (pg_attver=29910312);
ALTER TABLE ONLY public.routes ALTER COLUMN route_name SET (pg_attver=29910312);
ALTER TABLE ONLY public.routes ALTER COLUMN valid_from SET (pg_attver=29910312);
ALTER TABLE ONLY public.routes ALTER COLUMN valid_to SET (pg_attver=29910312);
ALTER TABLE ONLY public.routes ALTER COLUMN source_note SET (pg_attver=29910312);


--
-- Name: routes_route_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.routes ALTER COLUMN route_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.routes_route_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: stops; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stops (
    stop_id bigint NOT NULL,
    stop_name character varying(200) NOT NULL,
    stop_type character varying(20) NOT NULL,
    coord_x numeric(12,3),
    coord_y numeric(12,3),
    coordinate_system character varying(80) DEFAULT 'unknown'::character varying NOT NULL,
    location_description character varying(250),
    service_zone character varying(30) NOT NULL,
    source_date date,
    CONSTRAINT chk_stop_coordinates CHECK ((((coord_x IS NULL) AND (coord_y IS NULL)) OR ((coord_x IS NOT NULL) AND (coord_y IS NOT NULL)))),
    CONSTRAINT stops_service_zone_check CHECK (((service_zone)::text = ANY (ARRAY[('nevsky'::character varying)::text, ('admiralty'::character varying)::text, ('vasileostrovsky'::character varying)::text]))),
    CONSTRAINT stops_stop_type_check CHECK (((stop_type)::text = ANY (ARRAY[('surface_stop'::character varying)::text, ('metro_station'::character varying)::text])))
);
ALTER TABLE ONLY public.stops ALTER COLUMN stop_id SET (pg_attver=29929784);
ALTER TABLE ONLY public.stops ALTER COLUMN stop_name SET (pg_attver=29929784);
ALTER TABLE ONLY public.stops ALTER COLUMN stop_type SET (pg_attver=29929784);
ALTER TABLE ONLY public.stops ALTER COLUMN coord_x SET (pg_attver=29929784);
ALTER TABLE ONLY public.stops ALTER COLUMN coord_y SET (pg_attver=29929784);
ALTER TABLE ONLY public.stops ALTER COLUMN coordinate_system SET (pg_attver=29929784);
ALTER TABLE ONLY public.stops ALTER COLUMN location_description SET (pg_attver=29929784);
ALTER TABLE ONLY public.stops ALTER COLUMN service_zone SET (pg_attver=29929784);
ALTER TABLE ONLY public.stops ALTER COLUMN source_date SET (pg_attver=29929784);


--
-- Name: stops_stop_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.stops ALTER COLUMN stop_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.stops_stop_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: transport_modes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.transport_modes (
    mode_id smallint NOT NULL,
    mode_code character varying(20) NOT NULL,
    mode_name character varying(40) NOT NULL,
    is_surface boolean NOT NULL
);
ALTER TABLE ONLY public.transport_modes ALTER COLUMN mode_id SET (pg_attver=29960456);
ALTER TABLE ONLY public.transport_modes ALTER COLUMN mode_code SET (pg_attver=29960456);
ALTER TABLE ONLY public.transport_modes ALTER COLUMN mode_name SET (pg_attver=29960456);
ALTER TABLE ONLY public.transport_modes ALTER COLUMN is_surface SET (pg_attver=29960456);


--
-- Name: transport_modes_mode_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.transport_modes ALTER COLUMN mode_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.transport_modes_mode_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: trip_stops; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.trip_stops (
    trip_id bigint NOT NULL,
    route_stop_id bigint NOT NULL,
    planned_arrival timestamp without time zone,
    planned_departure timestamp without time zone,
    actual_arrival timestamp without time zone,
    actual_departure timestamp without time zone,
    CONSTRAINT chk_actual_stop_times CHECK (((actual_arrival IS NULL) OR (actual_departure IS NULL) OR (actual_departure >= actual_arrival))),
    CONSTRAINT chk_planned_stop_times CHECK (((planned_arrival IS NULL) OR (planned_departure IS NULL) OR (planned_departure >= planned_arrival)))
);
ALTER TABLE ONLY public.trip_stops ALTER COLUMN trip_id SET (pg_attver=29973464);
ALTER TABLE ONLY public.trip_stops ALTER COLUMN route_stop_id SET (pg_attver=29973464);
ALTER TABLE ONLY public.trip_stops ALTER COLUMN planned_arrival SET (pg_attver=29973464);
ALTER TABLE ONLY public.trip_stops ALTER COLUMN planned_departure SET (pg_attver=29973464);
ALTER TABLE ONLY public.trip_stops ALTER COLUMN actual_arrival SET (pg_attver=29973464);
ALTER TABLE ONLY public.trip_stops ALTER COLUMN actual_departure SET (pg_attver=29973464);


--
-- Name: trips; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.trips (
    trip_id bigint NOT NULL,
    route_id bigint NOT NULL,
    vehicle_id bigint NOT NULL,
    service_date date NOT NULL,
    planned_start timestamp without time zone NOT NULL,
    planned_end timestamp without time zone NOT NULL,
    CONSTRAINT chk_trip_interval CHECK ((planned_end > planned_start)),
    CONSTRAINT chk_trip_service_date CHECK (((planned_start)::date = service_date))
);
ALTER TABLE ONLY public.trips ALTER COLUMN trip_id SET (pg_attver=29986024);
ALTER TABLE ONLY public.trips ALTER COLUMN route_id SET (pg_attver=29986024);
ALTER TABLE ONLY public.trips ALTER COLUMN vehicle_id SET (pg_attver=29986024);
ALTER TABLE ONLY public.trips ALTER COLUMN service_date SET (pg_attver=29986024);
ALTER TABLE ONLY public.trips ALTER COLUMN planned_start SET (pg_attver=29986024);
ALTER TABLE ONLY public.trips ALTER COLUMN planned_end SET (pg_attver=29986024);


--
-- Name: trips_trip_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.trips ALTER COLUMN trip_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.trips_trip_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vehicles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vehicles (
    vehicle_id bigint NOT NULL,
    mode_id smallint NOT NULL,
    fleet_number character varying(30) NOT NULL,
    registration_number character varying(20) NOT NULL,
    vehicle_model character varying(100),
    capacity smallint NOT NULL,
    CONSTRAINT vehicles_capacity_check CHECK ((capacity > 0))
);
ALTER TABLE ONLY public.vehicles ALTER COLUMN vehicle_id SET (pg_attver=30005392);
ALTER TABLE ONLY public.vehicles ALTER COLUMN mode_id SET (pg_attver=30005392);
ALTER TABLE ONLY public.vehicles ALTER COLUMN fleet_number SET (pg_attver=30005392);
ALTER TABLE ONLY public.vehicles ALTER COLUMN registration_number SET (pg_attver=30005392);
ALTER TABLE ONLY public.vehicles ALTER COLUMN vehicle_model SET (pg_attver=30005392);
ALTER TABLE ONLY public.vehicles ALTER COLUMN capacity SET (pg_attver=30005392);


--
-- Name: vehicles_vehicle_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vehicles ALTER COLUMN vehicle_id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.vehicles_vehicle_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Data for Name: route_stops; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.route_stops (route_stop_id, route_id, stop_id, stop_sequence, distance_from_start) FROM stdin;
1	6	1	1	\N
2	6	2	2	\N
3	6	3	3	\N
4	6	4	4	\N
5	6	5	5	\N
6	6	6	6	\N
7	6	7	7	\N
8	6	8	8	\N
9	6	9	9	\N
10	6	10	10	\N
11	3	11	1	\N
12	6	11	11	\N
13	7	11	1	\N
14	3	12	2	\N
15	6	12	12	\N
16	7	12	2	\N
17	3	13	3	\N
18	6	13	13	\N
19	7	13	3	\N
20	3	14	4	\N
21	6	14	14	\N
22	7	14	4	\N
23	1	15	1	\N
24	2	15	1	\N
25	4	15	1	\N
26	6	15	15	\N
27	8	15	1	\N
28	1	16	2	\N
29	2	16	2	\N
30	4	16	2	\N
31	5	16	1	\N
32	8	16	2	\N
33	2	17	3	\N
34	5	17	2	\N
35	2	18	4	\N
36	5	18	3	\N
37	1	19	3	\N
38	2	19	5	\N
39	4	19	3	\N
40	5	19	4	\N
41	8	19	3	\N
42	2	20	6	\N
43	5	20	5	\N
44	10	21	1	\N
45	10	22	2	\N
46	10	23	3	\N
47	10	24	4	\N
48	9	25	1	\N
49	9	26	2	\N
50	9	27	3	\N
51	9	28	4	\N
52	13	5	3	\N
53	13	9	4	\N
\.


--
-- Data for Name: routes; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.routes (route_id, mode_id, route_number, direction, route_name, valid_from, valid_to, source_note) FROM stdin;
1	1	27	forward	БЕЛОРУССКАЯ УЛ. - ТЕАТРАЛЬНАЯ ПЛ.	2026-09-28	\N	Источник CSV 28.09.2026; строки № пп 3463–3497; направление выделено по последовательности исходного перечня. В БД включены только остановки из выборки 28 пунктов; промежуточные остановки вне выборки не представлены.
2	1	24	forward	ХАСАНСКАЯ УЛ. - СТ. МЕТРО "ВАСИЛЕОСТРОВСКАЯ"	2026-09-28	\N	Источник CSV 28.09.2026; строки № пп 3065–3099; направление выделено по последовательности исходного перечня. В БД включены только остановки из выборки 28 пунктов; промежуточные остановки вне выборки не представлены.
3	1	22	reverse	УЛ. СТАСОВОЙ - ДВИНСКАЯ УЛ.	2026-09-28	\N	Источник CSV 28.09.2026; строки № пп 2793–2835; направление выделено по последовательности исходного перечня. В БД включены только остановки из выборки 28 пунктов; промежуточные остановки вне выборки не представлены.
4	1	22	forward	УЛ. СТАСОВОЙ - ДВИНСКАЯ УЛ.	2026-09-28	\N	Источник CSV 28.09.2026; строки № пп 2751–2792; направление выделено по последовательности исходного перечня. В БД включены только остановки из выборки 28 пунктов; промежуточные остановки вне выборки не представлены.
5	1	7	reverse	А.С. "НАЛИЧНАЯ УЛ." - МОСКОВСКИЙ ВОКЗАЛ	2026-09-28	\N	Источник CSV 28.09.2026; строки № пп 874–905; направление выделено по последовательности исходного перечня. В БД включены только остановки из выборки 28 пунктов; промежуточные остановки вне выборки не представлены.
6	1	7	forward	А.С. "НАЛИЧНАЯ УЛ." - МОСКОВСКИЙ ВОКЗАЛ	2026-09-28	\N	Источник CSV 28.09.2026; строки № пп 839–873; направление выделено по последовательности исходного перечня. В БД включены только остановки из выборки 28 пунктов; промежуточные остановки вне выборки не представлены.
7	1	3	reverse	А.С. "УЛ. КОСТЮШКО" - ТЕАТРАЛЬНАЯ ПЛ.	2026-09-28	\N	Источник CSV 28.09.2026; строки № пп 358–400; направление выделено по последовательности исходного перечня. В БД включены только остановки из выборки 28 пунктов; промежуточные остановки вне выборки не представлены.
8	1	3	forward	А.С. "УЛ. КОСТЮШКО" - ТЕАТРАЛЬНАЯ ПЛ.	2026-09-28	\N	Источник CSV 28.09.2026; строки № пп 314–357; направление выделено по последовательности исходного перечня. В БД включены только остановки из выборки 28 пунктов; промежуточные остановки вне выборки не представлены.
9	2	22	reverse	Хасанская ул. - пл. Труда	2026-09-28	\N	Источник CSV 28.09.2026; строки № пп 2866–2894; направление выделено по последовательности исходного перечня. В БД включены только остановки из выборки 28 пунктов; промежуточные остановки вне выборки не представлены.
10	2	22	forward	Хасанская ул. - пл. Труда	2026-09-28	\N	Источник CSV 28.09.2026; строки № пп 2836–2865; направление выделено по последовательности исходного перечня. В БД включены только остановки из выборки 28 пунктов; промежуточные остановки вне выборки не представлены.
13	1	1	forward	А.С. "Наличная ул." — Новосибирская ул.	2026-09-28	\N	CSV 28.09.2026, строки 1–34; направление выделено по порядку исходного перечня. Включены только остановки из выборки проекта.
14	1	1	reverse	А.С. "Наличная ул." — Новосибирская ул.	2026-09-28	\N	CSV 28.09.2026, строки 35–68; направление выделено по порядку исходного перечня. Включены только остановки из выборки проекта.
15	1	6	forward	А.С. "Наличная ул." — пл. Стачек	2026-09-28	\N	CSV 28.09.2026, строки 674–701; направление выделено по порядку исходного перечня. Включены только остановки из выборки проекта.
16	1	6	reverse	А.С. "Наличная ул." — пл. Стачек	2026-09-28	\N	CSV 28.09.2026, строки 702–729; направление выделено по порядку исходного перечня. Включены только остановки из выборки проекта.
17	1	2	reverse	А.С. "пр. Маршала Жукова" — ст. метро "Адмиралтейская"	2026-09-28	\N	CSV 28.09.2026, строки 221–267; включено обратное направление, представленное в выборке проекта.
\.


--
-- Data for Name: stops; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.stops (stop_id, stop_name, stop_type, coord_x, coord_y, coordinate_system, location_description, service_zone, source_date) FROM stdin;
1	НАЛИЧНАЯ УЛ., УГОЛ УЛ. НАХИМОВА	surface_stop	94962.679	108993.992	unknown	Наличная ул., Нахимова ул.	vasileostrovsky	2026-09-28
2	МАЛЫЙ ПР. В.О.	surface_stop	94376.894	109127.624	unknown	Наличная ул., Малый пр. В.О.	vasileostrovsky	2026-09-28
3	ШКИПЕРСКИЙ ПРОТОК, УГ. НАЛИЧНОЙ УЛ.	surface_stop	93985.192	109292.169	unknown	Шкиперский проток, Наличная ул.	vasileostrovsky	2026-09-28
4	СРЕДНИЙ ПР. В.О.	surface_stop	93845.181	109479.307	unknown	Гаванская ул., Средний пр.	vasileostrovsky	2026-09-28
5	БОЛЬШОЙ ПР. В.О.	surface_stop	93350.350	109607.068	unknown	Гаванская ул., Большой пр. В.О.	vasileostrovsky	2026-09-28
6	ВЕСЕЛЬНАЯ УЛ.	surface_stop	93414.876	109836.793	unknown	Большой пр. В.О., Весельная ул.	vasileostrovsky	2026-09-28
7	ДЕТСКАЯ УЛ.	surface_stop	93577.210	110114.990	unknown	Большой пр. В.О., Детская ул.	vasileostrovsky	2026-09-28
8	26-27 ЛИНИИ В.О.	surface_stop	93772.931	110445.400	unknown	Большой пр. В.О., 26-27-я линии	vasileostrovsky	2026-09-28
9	СТ. МЕТРО "ГОРНЫЙ ИНСТИТУТ"	surface_stop	93897.293	110658.214	unknown	Большой пр. В.О., 24-25-я линии	vasileostrovsky	2026-09-28
10	БОЛЬШОЙ ПР. В.О., УГОЛ 16-17-Й ЛИНИЙ В.О.	surface_stop	94233.549	111227.835	unknown	Большой пр. В.О., Большой ВО Проспект	vasileostrovsky	2026-09-28
11	СТ. МЕТРО "НЕВСКИЙ ПР."	surface_stop	94233.971	114205.829	unknown	Невский проспект, Казанская улица	nevsky	2026-09-28
12	СТ. МЕТРО "ГОСТИНЫЙ ДВОР"	surface_stop	94129.676	114623.522	unknown	Невский проспект, Перинная линия	nevsky	2026-09-28
13	ДВОРЕЦ ТВОРЧЕСТВА ЮНЫХ	surface_stop	94044.643	114997.316	unknown	Невский проспект, площадь Островского	nevsky	2026-09-28
14	ЛИТЕЙНЫЙ ПР.	surface_stop	93931.094	115452.325	unknown	Невский пр., Рубинштейна ул.	nevsky	2026-09-28
15	СТ. МЕТРО "ПЛОЩАДЬ ВОССТАНИЯ"	surface_stop	93800.483	116127.692	unknown	Невский проспект, Пушкинская улица	nevsky	2026-09-28
16	ЛИТЕЙНЫЙ ПР.	surface_stop	93960.133	115464.435	unknown	Невский пр., Рубинштейна ул.	nevsky	2026-09-28
17	СТ. МЕТРО "ГОСТИНЫЙ ДВОР"	surface_stop	94099.457	114905.749	unknown	Невский проспект, площадь Островского	nevsky	2026-09-28
18	СТ. МЕТРО "НЕВСКИЙ ПР."	surface_stop	94215.563	114415.789	unknown	Невский проспект, набережная канала Грибоедова	nevsky	2026-09-28
19	Б. КОНЮШЕННАЯ УЛ.	surface_stop	94302.955	114045.643	unknown	Невский проспект, Большая Конюшенная улица	nevsky	2026-09-28
20	МАЛАЯ МОРСКАЯ УЛ., СТ. МЕТРО "АДМИРАЛТЕЙСКАЯ"	surface_stop	94404.535	113605.497	unknown	Невский проспект, Дворцовая площадь	nevsky	2026-09-28
21	Ст. метро "Адмиралтейская"	surface_stop	94294.343	113601.003	unknown	Морская М., Кирпичный	admiralty	2026-09-28
22	Исаакиевская пл.	surface_stop	94176.954	113445.440	unknown	Малая Морская улица, Гороховая улица	admiralty	2026-09-28
23	Почтамтский пер.	surface_stop	94023.149	112830.713	unknown	Конногвардейский, Почтамтский	admiralty	2026-09-28
24	Пл. Труда. Центральный военно-морской музей	surface_stop	93755.114	112488.396	unknown	площадь Труда, улица Якубовича	admiralty	2026-09-28
25	Почтамтский пер.	surface_stop	93955.747	112763.933	unknown	Конногвардейский, Якубовича	admiralty	2026-09-28
26	Ул. Якубовича	surface_stop	94047.722	113036.209	unknown	улица Якубовича, Исаакиевская площадь	admiralty	2026-09-28
27	Малая Морская ул.	surface_stop	94116.061	113386.538	unknown	Малая Морская улица, Вознесенский проспект	admiralty	2026-09-28
28	Ст. метро "Адмиралтейская"	surface_stop	94305.214	113642.648	unknown	Малая Морская улица, Кирпичный переулок	admiralty	2026-09-28
\.


--
-- Data for Name: transport_modes; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.transport_modes (mode_id, mode_code, mode_name, is_surface) FROM stdin;
1	bus	Автобус	t
2	trolleybus	Троллейбус	t
3	tram	Трамвай	t
4	metro	Метро	f
\.


--
-- Data for Name: trip_stops; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.trip_stops (trip_id, route_stop_id, planned_arrival, planned_departure, actual_arrival, actual_departure) FROM stdin;
6	1	2026-12-01 12:20:00	2026-12-01 12:21:00	\N	\N
6	2	2026-12-01 12:23:00	2026-12-01 12:24:00	\N	\N
6	3	2026-12-01 12:26:00	2026-12-01 12:27:00	\N	\N
6	4	2026-12-01 12:29:00	2026-12-01 12:30:00	\N	\N
6	5	2026-12-01 12:32:00	2026-12-01 12:33:00	\N	\N
6	6	2026-12-01 12:35:00	2026-12-01 12:36:00	\N	\N
6	7	2026-12-01 12:38:00	2026-12-01 12:39:00	\N	\N
6	8	2026-12-01 12:41:00	2026-12-01 12:42:00	\N	\N
6	9	2026-12-01 12:44:00	2026-12-01 12:45:00	\N	\N
6	10	2026-12-01 12:47:00	2026-12-01 12:48:00	\N	\N
3	11	2026-12-01 12:50:00	2026-12-01 12:51:00	\N	\N
6	12	2026-12-01 12:50:00	2026-12-01 12:51:00	\N	\N
7	13	2026-12-01 12:10:00	2026-12-01 12:11:00	\N	\N
3	14	2026-12-01 12:53:00	2026-12-01 12:54:00	\N	\N
6	15	2026-12-01 12:53:00	2026-12-01 12:54:00	\N	\N
7	16	2026-12-01 12:13:00	2026-12-01 12:14:00	\N	\N
3	17	2026-12-01 12:56:00	2026-12-01 12:57:00	\N	\N
6	18	2026-12-01 12:56:00	2026-12-01 12:57:00	\N	\N
7	19	2026-12-01 12:16:00	2026-12-01 12:17:00	\N	\N
3	20	2026-12-01 12:59:00	2026-12-01 13:00:00	\N	\N
6	21	2026-12-01 12:59:00	2026-12-01 13:00:00	\N	\N
7	22	2026-12-01 12:19:00	2026-12-01 12:20:00	\N	\N
1	23	2026-12-01 13:10:00	2026-12-01 13:11:00	\N	\N
2	24	2026-12-01 13:00:00	2026-12-01 13:01:00	\N	\N
4	25	2026-12-01 12:40:00	2026-12-01 12:41:00	\N	\N
6	26	2026-12-01 13:02:00	2026-12-01 13:03:00	\N	\N
8	27	2026-12-01 12:00:00	2026-12-01 12:01:00	\N	\N
1	28	2026-12-01 13:13:00	2026-12-01 13:14:00	\N	\N
2	29	2026-12-01 13:03:00	2026-12-01 13:04:00	\N	\N
4	30	2026-12-01 12:43:00	2026-12-01 12:44:00	\N	\N
5	31	2026-12-01 12:30:00	2026-12-01 12:31:00	\N	\N
8	32	2026-12-01 12:03:00	2026-12-01 12:04:00	\N	\N
2	33	2026-12-01 13:06:00	2026-12-01 13:07:00	\N	\N
5	34	2026-12-01 12:33:00	2026-12-01 12:34:00	\N	\N
2	35	2026-12-01 13:09:00	2026-12-01 13:10:00	\N	\N
5	36	2026-12-01 12:36:00	2026-12-01 12:37:00	\N	\N
1	37	2026-12-01 13:16:00	2026-12-01 13:17:00	\N	\N
2	38	2026-12-01 13:12:00	2026-12-01 13:13:00	\N	\N
4	39	2026-12-01 12:46:00	2026-12-01 12:47:00	\N	\N
5	40	2026-12-01 12:39:00	2026-12-01 12:40:00	\N	\N
8	41	2026-12-01 12:06:00	2026-12-01 12:07:00	\N	\N
2	42	2026-12-01 13:15:00	2026-12-01 13:16:00	\N	\N
5	43	2026-12-01 12:42:00	2026-12-01 12:43:00	\N	\N
10	44	2026-12-01 13:20:00	2026-12-01 13:21:00	\N	\N
10	45	2026-12-01 13:23:00	2026-12-01 13:24:00	\N	\N
10	46	2026-12-01 13:26:00	2026-12-01 13:27:00	\N	\N
10	47	2026-12-01 13:29:00	2026-12-01 13:30:00	\N	\N
9	48	2026-12-01 13:30:00	2026-12-01 13:31:00	\N	\N
9	49	2026-12-01 13:33:00	2026-12-01 13:34:00	\N	\N
9	50	2026-12-01 13:36:00	2026-12-01 13:37:00	\N	\N
9	51	2026-12-01 13:39:00	2026-12-01 13:40:00	\N	\N
14	11	2026-12-02 14:00:00	2026-12-02 14:01:00	\N	\N
14	14	2026-12-02 14:03:00	2026-12-02 14:04:00	\N	\N
14	17	2026-12-02 14:06:00	2026-12-02 14:07:00	\N	\N
14	20	2026-12-02 14:09:00	2026-12-02 14:10:00	\N	\N
12	23	2026-12-02 12:00:00	2026-12-02 12:01:00	\N	\N
13	24	2026-12-02 13:00:00	2026-12-02 13:01:00	\N	\N
15	25	2026-12-02 15:00:00	2026-12-02 15:01:00	\N	\N
12	28	2026-12-02 12:03:00	2026-12-02 12:04:00	\N	\N
13	29	2026-12-02 13:03:00	2026-12-02 13:04:00	\N	\N
15	30	2026-12-02 15:03:00	2026-12-02 15:04:00	\N	\N
16	31	2026-12-02 16:00:00	2026-12-02 16:01:00	\N	\N
13	33	2026-12-02 13:06:00	2026-12-02 13:07:00	\N	\N
16	34	2026-12-02 16:03:00	2026-12-02 16:04:00	\N	\N
13	35	2026-12-02 13:09:00	2026-12-02 13:10:00	\N	\N
16	36	2026-12-02 16:06:00	2026-12-02 16:07:00	\N	\N
12	37	2026-12-02 12:06:00	2026-12-02 12:07:00	\N	\N
13	38	2026-12-02 13:12:00	2026-12-02 13:13:00	\N	\N
15	39	2026-12-02 15:06:00	2026-12-02 15:07:00	\N	\N
16	40	2026-12-02 16:09:00	2026-12-02 16:10:00	\N	\N
13	42	2026-12-02 13:15:00	2026-12-02 13:16:00	\N	\N
16	43	2026-12-02 16:12:00	2026-12-02 16:13:00	\N	\N
\.


--
-- Data for Name: trips; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.trips (trip_id, route_id, vehicle_id, service_date, planned_start, planned_end) FROM stdin;
1	1	1	2026-12-01	2026-12-01 13:10:00	2026-12-01 13:18:00
2	2	2	2026-12-01	2026-12-01 13:00:00	2026-12-01 13:17:00
3	3	3	2026-12-01	2026-12-01 12:50:00	2026-12-01 13:01:00
4	4	4	2026-12-01	2026-12-01 12:40:00	2026-12-01 12:48:00
5	5	5	2026-12-01	2026-12-01 12:30:00	2026-12-01 12:44:00
6	6	6	2026-12-01	2026-12-01 12:20:00	2026-12-01 13:04:00
7	7	7	2026-12-01	2026-12-01 12:10:00	2026-12-01 12:21:00
8	8	8	2026-12-01	2026-12-01 12:00:00	2026-12-01 12:08:00
9	9	9	2026-12-01	2026-12-01 13:30:00	2026-12-01 13:41:00
10	10	10	2026-12-01	2026-12-01 13:20:00	2026-12-01 13:31:00
12	1	14	2026-12-02	2026-12-02 12:00:00	2026-12-02 13:00:00
13	2	13	2026-12-02	2026-12-02 13:00:00	2026-12-02 14:00:00
14	3	15	2026-12-02	2026-12-02 14:00:00	2026-12-02 15:00:00
15	4	12	2026-12-02	2026-12-02 15:00:00	2026-12-02 16:00:00
16	5	16	2026-12-02	2026-12-02 16:00:00	2026-12-02 17:00:00
\.


--
-- Data for Name: vehicles; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.vehicles (vehicle_id, mode_id, fleet_number, registration_number, vehicle_model, capacity) FROM stdin;
1	1	DEMO-BUS-27-F	DEMO-BUS-27-F	Учебный автобус	80
2	1	DEMO-BUS-24-F	DEMO-BUS-24-F	Учебный автобус	80
3	1	DEMO-BUS-22-R	DEMO-BUS-22-R	Учебный автобус	80
4	1	DEMO-BUS-22-F	DEMO-BUS-22-F	Учебный автобус	80
5	1	DEMO-BUS-07-R	DEMO-BUS-07-R	Учебный автобус	80
6	1	DEMO-BUS-07-F	DEMO-BUS-07-F	Учебный автобус	80
7	1	DEMO-BUS-03-R	DEMO-BUS-03-R	Учебный автобус	80
8	1	DEMO-BUS-03-F	DEMO-BUS-03-F	Учебный автобус	80
9	2	DEMO-TB-22-R	DEMO-TB-22-R	Учебный троллейбус	80
10	2	DEMO-TB-22-F	DEMO-TB-22-F	Учебный троллейбус	80
12	1	DEMO-BUS-014	DEMO-REG-014	НЕФАЗ-5299 (учебная запись)	105
13	1	DEMO-BUS-012	DEMO-REG-012	ЛиАЗ-5292 (учебная запись)	100
14	1	DEMO-BUS-011	DEMO-REG-011	ЛиАЗ-5292 (учебная запись)	100
15	1	DEMO-BUS-013	DEMO-REG-013	НЕФАЗ-5299 (учебная запись)	105
16	1	DEMO-BUS-015	DEMO-REG-015	Volgabus-5270 (учебная запись)	90
\.


--
-- Name: route_stops_route_stop_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.route_stops_route_stop_id_seq', 53, true);


--
-- Name: routes_route_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.routes_route_id_seq', 17, true);


--
-- Name: stops_stop_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.stops_stop_id_seq', 28, true);


--
-- Name: transport_modes_mode_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.transport_modes_mode_id_seq', 4, true);


--
-- Name: trips_trip_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.trips_trip_id_seq', 16, true);


--
-- Name: vehicles_vehicle_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.vehicles_vehicle_id_seq', 16, true);


--
-- Name: trips ex_vehicle_trip_overlap; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trips
    ADD CONSTRAINT ex_vehicle_trip_overlap EXCLUDE USING gist (vehicle_id WITH =, tsrange(planned_start, planned_end, '[)'::text) WITH &&);


--
-- Name: route_stops route_stops_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.route_stops
    ADD CONSTRAINT route_stops_pkey PRIMARY KEY (route_stop_id);


--
-- Name: routes routes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.routes
    ADD CONSTRAINT routes_pkey PRIMARY KEY (route_id);


--
-- Name: stops stops_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stops
    ADD CONSTRAINT stops_pkey PRIMARY KEY (stop_id);


--
-- Name: transport_modes transport_modes_mode_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.transport_modes
    ADD CONSTRAINT transport_modes_mode_code_key UNIQUE (mode_code);


--
-- Name: transport_modes transport_modes_mode_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.transport_modes
    ADD CONSTRAINT transport_modes_mode_name_key UNIQUE (mode_name);


--
-- Name: transport_modes transport_modes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.transport_modes
    ADD CONSTRAINT transport_modes_pkey PRIMARY KEY (mode_id);


--
-- Name: trip_stops trip_stops_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trip_stops
    ADD CONSTRAINT trip_stops_pkey PRIMARY KEY (trip_id, route_stop_id);


--
-- Name: trips trips_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trips
    ADD CONSTRAINT trips_pkey PRIMARY KEY (trip_id);


--
-- Name: routes uq_route_direction; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.routes
    ADD CONSTRAINT uq_route_direction UNIQUE (mode_id, route_number, direction, valid_from);


--
-- Name: route_stops uq_route_stop_sequence; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.route_stops
    ADD CONSTRAINT uq_route_stop_sequence UNIQUE (route_id, stop_sequence);


--
-- Name: stops uq_stops_physical; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stops
    ADD CONSTRAINT uq_stops_physical UNIQUE (stop_name, coord_x, coord_y, location_description);


--
-- Name: vehicles uq_vehicle_fleet; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vehicles
    ADD CONSTRAINT uq_vehicle_fleet UNIQUE (mode_id, fleet_number);


--
-- Name: vehicles vehicles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vehicles
    ADD CONSTRAINT vehicles_pkey PRIMARY KEY (vehicle_id);


--
-- Name: vehicles vehicles_registration_number_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vehicles
    ADD CONSTRAINT vehicles_registration_number_key UNIQUE (registration_number);


--
-- Name: idx_route_stops_stop_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_route_stops_stop_id ON public.route_stops USING btree (stop_id);


--
-- Name: idx_trip_stops_route_stop_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_trip_stops_route_stop_id ON public.trip_stops USING btree (route_stop_id);


--
-- Name: idx_trips_route_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_trips_route_id ON public.trips USING btree (route_id);


--
-- Name: idx_trips_vehicle_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_trips_vehicle_id ON public.trips USING btree (vehicle_id);


--
-- Name: routes trg_check_route_mode_change; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_check_route_mode_change BEFORE UPDATE OF mode_id ON public.routes FOR EACH ROW EXECUTE FUNCTION public.check_route_mode_change();


--
-- Name: route_stops trg_check_route_stop_route_change; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_check_route_stop_route_change BEFORE UPDATE OF route_id ON public.route_stops FOR EACH ROW EXECUTE FUNCTION public.check_route_stop_route_change();


--
-- Name: trips trg_check_trip_route_change; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_check_trip_route_change BEFORE UPDATE OF route_id ON public.trips FOR EACH ROW EXECUTE FUNCTION public.check_trip_route_change();


--
-- Name: trips trg_check_trip_route_vehicle_mode; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_check_trip_route_vehicle_mode BEFORE INSERT OR UPDATE OF route_id, vehicle_id ON public.trips FOR EACH ROW EXECUTE FUNCTION public.check_trip_route_vehicle_mode();


--
-- Name: trip_stops trg_check_trip_stop_route_match; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_check_trip_stop_route_match BEFORE INSERT OR UPDATE OF trip_id, route_stop_id ON public.trip_stops FOR EACH ROW EXECUTE FUNCTION public.check_trip_stop_route_match();


--
-- Name: vehicles trg_check_vehicle_mode_change; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_check_vehicle_mode_change BEFORE UPDATE OF mode_id ON public.vehicles FOR EACH ROW EXECUTE FUNCTION public.check_vehicle_mode_change();


--
-- Name: route_stops fk_route_stops_route; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.route_stops
    ADD CONSTRAINT fk_route_stops_route FOREIGN KEY (route_id) REFERENCES public.routes(route_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: route_stops fk_route_stops_stop; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.route_stops
    ADD CONSTRAINT fk_route_stops_stop FOREIGN KEY (stop_id) REFERENCES public.stops(stop_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: routes fk_routes_mode; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.routes
    ADD CONSTRAINT fk_routes_mode FOREIGN KEY (mode_id) REFERENCES public.transport_modes(mode_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: trip_stops fk_trip_stops_route_stop; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trip_stops
    ADD CONSTRAINT fk_trip_stops_route_stop FOREIGN KEY (route_stop_id) REFERENCES public.route_stops(route_stop_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: trip_stops fk_trip_stops_trip; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trip_stops
    ADD CONSTRAINT fk_trip_stops_trip FOREIGN KEY (trip_id) REFERENCES public.trips(trip_id) ON UPDATE CASCADE ON DELETE CASCADE;


--
-- Name: trips fk_trips_route; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trips
    ADD CONSTRAINT fk_trips_route FOREIGN KEY (route_id) REFERENCES public.routes(route_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: trips fk_trips_vehicle; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.trips
    ADD CONSTRAINT fk_trips_vehicle FOREIGN KEY (vehicle_id) REFERENCES public.vehicles(vehicle_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: vehicles fk_vehicles_mode; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vehicles
    ADD CONSTRAINT fk_vehicles_mode FOREIGN KEY (mode_id) REFERENCES public.transport_modes(mode_id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- PostgreSQL database dump complete
--

\unrestrict 3I9jidAguY8QR7I8JyF7qt9kInd58ctLDiH4zd2QdGgZxd4Tmnq9G8SbWubDoeC

