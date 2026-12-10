--
-- PostgreSQL database dump
--

\restrict QcVEVFyW5IAH3OoJqflwNuruA4JjvibuxePvc1cx5BZDZZjTIXFLfbFDBoliTr1

-- Dumped from database version 18.7 (Debian 18.7-1.pgdg13+5)
-- Dumped by pg_dump version 18.7 (Debian 18.7-1.pgdg13+5)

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
    LANGUAGE plpgsql SET search_path = public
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
    LANGUAGE plpgsql SET search_path = public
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
    LANGUAGE plpgsql SET search_path = public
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
    LANGUAGE plpgsql SET search_path = public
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
    LANGUAGE plpgsql SET search_path = public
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
    LANGUAGE plpgsql SET search_path = public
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

\unrestrict QcVEVFyW5IAH3OoJqflwNuruA4JjvibuxePvc1cx5BZDZZjTIXFLfbFDBoliTr1

