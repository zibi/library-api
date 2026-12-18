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


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: ar_internal_metadata; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ar_internal_metadata (
    key character varying NOT NULL,
    value character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: book_serial_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.book_serial_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    MAXVALUE 999999
    CACHE 1;


--
-- Name: books; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.books (
    id bigint NOT NULL,
    serial_number character varying(6) NOT NULL,
    title character varying NOT NULL,
    author character varying NOT NULL,
    deleted_at timestamp(6) with time zone,
    created_at timestamp(6) with time zone NOT NULL,
    updated_at timestamp(6) with time zone NOT NULL,
    CONSTRAINT books_author_present CHECK ((btrim((author)::text) <> ''::text)),
    CONSTRAINT books_serial_number_six_digits CHECK (((serial_number)::text ~ '^[0-9]{6}$'::text)),
    CONSTRAINT books_title_present CHECK ((btrim((title)::text) <> ''::text))
);


--
-- Name: books_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.books_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: books_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.books_id_seq OWNED BY public.books.id;


--
-- Name: loan_reminders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.loan_reminders (
    id bigint NOT NULL,
    loan_id bigint NOT NULL,
    kind character varying NOT NULL,
    sent_at timestamp(6) with time zone NOT NULL,
    created_at timestamp(6) with time zone NOT NULL,
    updated_at timestamp(6) with time zone NOT NULL,
    CONSTRAINT loan_reminders_kind_known CHECK (((kind)::text = ANY ((ARRAY['due_soon'::character varying, 'due_today'::character varying])::text[])))
);


--
-- Name: loan_reminders_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.loan_reminders_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: loan_reminders_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.loan_reminders_id_seq OWNED BY public.loan_reminders.id;


--
-- Name: loans; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.loans (
    id bigint NOT NULL,
    book_id bigint NOT NULL,
    reader_id bigint NOT NULL,
    borrowed_at timestamp(6) with time zone NOT NULL,
    due_on date NOT NULL,
    returned_at timestamp(6) with time zone,
    created_at timestamp(6) with time zone NOT NULL,
    updated_at timestamp(6) with time zone NOT NULL,
    CONSTRAINT loans_returned_after_borrowed CHECK (((returned_at IS NULL) OR (returned_at >= borrowed_at)))
);


--
-- Name: loans_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.loans_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: loans_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.loans_id_seq OWNED BY public.loans.id;


--
-- Name: reader_card_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.reader_card_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    MAXVALUE 999999
    CACHE 1;


--
-- Name: readers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.readers (
    id bigint NOT NULL,
    card_number character varying(6) NOT NULL,
    full_name character varying NOT NULL,
    email character varying NOT NULL,
    time_zone character varying NOT NULL,
    created_at timestamp(6) with time zone NOT NULL,
    updated_at timestamp(6) with time zone NOT NULL,
    CONSTRAINT readers_card_number_six_digits CHECK (((card_number)::text ~ '^[0-9]{6}$'::text)),
    CONSTRAINT readers_full_name_present CHECK ((btrim((full_name)::text) <> ''::text)),
    CONSTRAINT readers_time_zone_known CHECK ((timezone((time_zone)::text, '2000-01-01 00:00:00+00'::timestamp with time zone) IS NOT NULL))
);


--
-- Name: readers_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.readers_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: readers_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.readers_id_seq OWNED BY public.readers.id;


--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.schema_migrations (
    version character varying NOT NULL
);


--
-- Name: books id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.books ALTER COLUMN id SET DEFAULT nextval('public.books_id_seq'::regclass);


--
-- Name: loan_reminders id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loan_reminders ALTER COLUMN id SET DEFAULT nextval('public.loan_reminders_id_seq'::regclass);


--
-- Name: loans id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loans ALTER COLUMN id SET DEFAULT nextval('public.loans_id_seq'::regclass);


--
-- Name: readers id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.readers ALTER COLUMN id SET DEFAULT nextval('public.readers_id_seq'::regclass);


--
-- Name: ar_internal_metadata ar_internal_metadata_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ar_internal_metadata
    ADD CONSTRAINT ar_internal_metadata_pkey PRIMARY KEY (key);


--
-- Name: books books_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.books
    ADD CONSTRAINT books_pkey PRIMARY KEY (id);


--
-- Name: loan_reminders loan_reminders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loan_reminders
    ADD CONSTRAINT loan_reminders_pkey PRIMARY KEY (id);


--
-- Name: loans loans_no_overlap_per_book; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loans
    ADD CONSTRAINT loans_no_overlap_per_book EXCLUDE USING gist (book_id WITH =, tstzrange(borrowed_at, returned_at, '[)'::text) WITH &&);


--
-- Name: loans loans_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loans
    ADD CONSTRAINT loans_pkey PRIMARY KEY (id);


--
-- Name: readers readers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.readers
    ADD CONSTRAINT readers_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: index_active_loans_on_due_on; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_active_loans_on_due_on ON public.loans USING btree (due_on) WHERE (returned_at IS NULL);


--
-- Name: index_books_on_serial_number; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_books_on_serial_number ON public.books USING btree (serial_number);


--
-- Name: index_loan_reminders_on_loan_id_and_kind; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_loan_reminders_on_loan_id_and_kind ON public.loan_reminders USING btree (loan_id, kind);


--
-- Name: index_loans_history; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_loans_history ON public.loans USING btree (book_id, borrowed_at DESC);


--
-- Name: index_loans_on_reader_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_loans_on_reader_id ON public.loans USING btree (reader_id);


--
-- Name: index_loans_one_active_per_book; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_loans_one_active_per_book ON public.loans USING btree (book_id) WHERE (returned_at IS NULL);


--
-- Name: index_readers_on_card_number; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_readers_on_card_number ON public.readers USING btree (card_number);


--
-- Name: index_readers_on_lower_email; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_readers_on_lower_email ON public.readers USING btree (lower((email)::text));


--
-- Name: loans fk_rails_0bae58a826; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loans
    ADD CONSTRAINT fk_rails_0bae58a826 FOREIGN KEY (book_id) REFERENCES public.books(id);


--
-- Name: loans fk_rails_1134f48ef0; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loans
    ADD CONSTRAINT fk_rails_1134f48ef0 FOREIGN KEY (reader_id) REFERENCES public.readers(id);


--
-- Name: loan_reminders fk_rails_7eb472076f; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.loan_reminders
    ADD CONSTRAINT fk_rails_7eb472076f FOREIGN KEY (loan_id) REFERENCES public.loans(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

SET search_path TO "$user", public;

INSERT INTO "schema_migrations" (version) VALUES
('20261218130001'),
('20261217110004'),
('20261217110003'),
('20261217110002'),
('20261217110001');

