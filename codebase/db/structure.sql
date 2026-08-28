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
-- Name: pg_trgm; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pg_trgm WITH SCHEMA public;


--
-- Name: EXTENSION pg_trgm; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION pg_trgm IS 'text similarity measurement and index searching based on trigrams';


--
-- Name: unaccent; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS unaccent WITH SCHEMA public;


--
-- Name: EXTENSION unaccent; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION unaccent IS 'text search dictionary that removes accents';


--
-- Name: admin_audit_events_are_immutable(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.admin_audit_events_are_immutable() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'UPDATE'
     AND OLD.actor_id IS NOT NULL
     AND NEW.actor_id IS NULL
     AND NEW.actor_name   =                    OLD.actor_name
     AND NEW.action       =                    OLD.action
     AND NEW.created_at   =                    OLD.created_at
     AND NEW.metadata     =                    OLD.metadata
     AND NEW.reason       IS NOT DISTINCT FROM OLD.reason
     AND NEW.target_type  IS NOT DISTINCT FROM OLD.target_type
     AND NEW.target_id    IS NOT DISTINCT FROM OLD.target_id
     AND NEW.target_label IS NOT DISTINCT FROM OLD.target_label
  THEN
    RETURN NEW;
  END IF;

  RAISE EXCEPTION
    'admin_audit_events is append-only: % on id % is not permitted',
    TG_OP, OLD.id;
END;
$$;


--
-- Name: consents_are_append_only(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.consents_are_append_only() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  RAISE EXCEPTION
    'consents is append-only: record a new row (granted = false) instead of updating id %',
    OLD.id;
END;
$$;


--
-- Name: investors_set_rateable(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.investors_set_rateable() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.rateable := NEW.kind IN ('fund','angel_syndicate','accelerator','family_office','corporate_vc','grant');
  RETURN NEW;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: active_storage_attachments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.active_storage_attachments (
    id bigint NOT NULL,
    name character varying NOT NULL,
    record_type character varying NOT NULL,
    record_id bigint NOT NULL,
    blob_id bigint NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: active_storage_attachments_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.active_storage_attachments_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: active_storage_attachments_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.active_storage_attachments_id_seq OWNED BY public.active_storage_attachments.id;


--
-- Name: active_storage_blobs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.active_storage_blobs (
    id bigint NOT NULL,
    key character varying NOT NULL,
    filename character varying NOT NULL,
    content_type character varying,
    metadata text,
    service_name character varying NOT NULL,
    byte_size bigint NOT NULL,
    checksum character varying,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: active_storage_blobs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.active_storage_blobs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: active_storage_blobs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.active_storage_blobs_id_seq OWNED BY public.active_storage_blobs.id;


--
-- Name: active_storage_variant_records; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.active_storage_variant_records (
    id bigint NOT NULL,
    blob_id bigint NOT NULL,
    variation_digest character varying NOT NULL
);


--
-- Name: active_storage_variant_records_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.active_storage_variant_records_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: active_storage_variant_records_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.active_storage_variant_records_id_seq OWNED BY public.active_storage_variant_records.id;


--
-- Name: admin_audit_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.admin_audit_events (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    actor_id uuid,
    actor_name character varying NOT NULL,
    action character varying NOT NULL,
    target_type character varying,
    target_id uuid,
    target_label character varying,
    reason text,
    metadata jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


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
-- Name: cities; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cities (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name character varying NOT NULL,
    country_code character varying(2) NOT NULL,
    country character varying NOT NULL,
    lat numeric(9,6) NOT NULL,
    lng numeric(9,6) NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT cities_lat_range CHECK (((lat >= ('-90'::integer)::numeric) AND (lat <= (90)::numeric))),
    CONSTRAINT cities_lng_range CHECK (((lng >= ('-180'::integer)::numeric) AND (lng <= (180)::numeric)))
);


--
-- Name: consents; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.consents (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    person_id uuid NOT NULL,
    purpose character varying NOT NULL,
    granted boolean NOT NULL,
    policy_version character varying NOT NULL,
    recorded_at timestamp(6) without time zone NOT NULL,
    ip character varying,
    user_agent character varying,
    created_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT consents_purpose_valid CHECK (((purpose)::text = ANY ((ARRAY['directory_profile'::character varying, 'contact_relay'::character varying, 'digest_email'::character varying, 'investor_ratings'::character varying])::text[])))
);


--
-- Name: contact_blocks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.contact_blocks (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    blocker_id uuid NOT NULL,
    blocked_id uuid NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: contact_requests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.contact_requests (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    sender_id uuid NOT NULL,
    recipient_id uuid NOT NULL,
    body text NOT NULL,
    sent_at timestamp(6) without time zone NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: data_exports; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.data_exports (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    person_id uuid NOT NULL,
    state character varying DEFAULT 'pending'::character varying NOT NULL,
    requested_at timestamp(6) without time zone NOT NULL,
    completed_at timestamp(6) without time zone,
    expires_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: deletion_requests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.deletion_requests (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    person_id uuid NOT NULL,
    confirmation_token character varying NOT NULL,
    requested_at timestamp(6) without time zone NOT NULL,
    confirmed_at timestamp(6) without time zone,
    executed_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.events (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    person_id uuid,
    name character varying NOT NULL,
    properties jsonb DEFAULT '{}'::jsonb NOT NULL,
    session_key character varying,
    occurred_at timestamp(6) without time zone NOT NULL,
    created_at timestamp(6) without time zone NOT NULL
);


--
-- Name: identities; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.identities (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    person_id uuid NOT NULL,
    provider character varying NOT NULL,
    uid character varying NOT NULL,
    email character varying NOT NULL,
    email_verified_at timestamp(6) without time zone,
    hosted_domain character varying,
    login_token_version integer DEFAULT 0 NOT NULL,
    last_used_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT identities_provider_valid CHECK (((provider)::text = ANY ((ARRAY['google_oauth2'::character varying, 'email_link'::character varying])::text[])))
);


--
-- Name: import_batches; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.import_batches (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    created_by_id uuid,
    source character varying NOT NULL,
    state character varying DEFAULT 'pending'::character varying NOT NULL,
    row_count integer DEFAULT 0 NOT NULL,
    created_count integer DEFAULT 0 NOT NULL,
    updated_count integer DEFAULT 0 NOT NULL,
    failed_count integer DEFAULT 0 NOT NULL,
    errors_report jsonb DEFAULT '[]'::jsonb NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT import_batches_source_valid CHECK (((source)::text = ANY ((ARRAY['csv'::character varying, 'github'::character varying])::text[]))),
    CONSTRAINT import_batches_state_valid CHECK (((state)::text = ANY ((ARRAY['pending'::character varying, 'completed'::character varying, 'failed'::character varying])::text[])))
);


--
-- Name: investor_list_entries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.investor_list_entries (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    investor_list_id uuid NOT NULL,
    investor_id uuid NOT NULL,
    "position" integer DEFAULT 0 NOT NULL,
    note character varying(200),
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: investor_lists; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.investor_lists (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    title character varying NOT NULL,
    slug character varying NOT NULL,
    description text,
    curated_by_id uuid,
    state character varying DEFAULT 'published'::character varying NOT NULL,
    demo_record boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT investor_lists_state_valid CHECK (((state)::text = ANY ((ARRAY['published'::character varying, 'draft'::character varying])::text[])))
);


--
-- Name: investor_ratings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.investor_ratings (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    investor_id uuid NOT NULL,
    author_id uuid NOT NULL,
    investor_rateable boolean DEFAULT true NOT NULL,
    interaction_kind character varying NOT NULL,
    interaction_at date NOT NULL,
    project_id uuid,
    overall integer NOT NULL,
    responsiveness integer,
    process_clarity integer,
    terms_fairness integer,
    helpfulness_after integer,
    would_work_with_again boolean,
    body text,
    state character varying DEFAULT 'published'::character varying NOT NULL,
    moderation_note text,
    demo_record boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT investor_ratings_body_length CHECK (((body IS NULL) OR (length(body) <= 2000))),
    CONSTRAINT investor_ratings_helpfulness_after_in_range CHECK (((helpfulness_after IS NULL) OR ((helpfulness_after >= 1) AND (helpfulness_after <= 5)))),
    CONSTRAINT investor_ratings_interaction_kind_valid CHECK (((interaction_kind)::text = ANY ((ARRAY['pitched'::character varying, 'raised'::character varying, 'passed'::character varying, 'term_sheet_withdrawn'::character varying, 'advised'::character varying, 'intro_only'::character varying])::text[]))),
    CONSTRAINT investor_ratings_overall_in_range CHECK (((overall IS NULL) OR ((overall >= 1) AND (overall <= 5)))),
    CONSTRAINT investor_ratings_process_clarity_in_range CHECK (((process_clarity IS NULL) OR ((process_clarity >= 1) AND (process_clarity <= 5)))),
    CONSTRAINT investor_ratings_require_a_rateable_subject CHECK (investor_rateable),
    CONSTRAINT investor_ratings_responsiveness_in_range CHECK (((responsiveness IS NULL) OR ((responsiveness >= 1) AND (responsiveness <= 5)))),
    CONSTRAINT investor_ratings_state_valid CHECK (((state)::text = ANY ((ARRAY['published'::character varying, 'withdrawn'::character varying, 'hidden_by_moderator'::character varying])::text[]))),
    CONSTRAINT investor_ratings_terms_fairness_in_range CHECK (((terms_fairness IS NULL) OR ((terms_fairness >= 1) AND (terms_fairness <= 5))))
);


--
-- Name: investors; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.investors (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name character varying NOT NULL,
    slug character varying NOT NULL,
    kind character varying NOT NULL,
    rateable boolean DEFAULT true NOT NULL,
    one_liner character varying(140),
    description text,
    website character varying,
    hq_city_id uuid,
    country character varying,
    stages character varying[] DEFAULT '{}'::character varying[] NOT NULL,
    cheque_min_eur integer,
    cheque_max_eur integer,
    state character varying DEFAULT 'published'::character varying NOT NULL,
    curated boolean DEFAULT false NOT NULL,
    merged_into_id uuid,
    proposed_by_id uuid,
    search_doc tsvector,
    search_text text,
    demo_record boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    review_note text,
    CONSTRAINT investors_cheque_range_runs_upwards CHECK (((cheque_min_eur IS NULL) OR (cheque_max_eur IS NULL) OR (cheque_max_eur >= cheque_min_eur))),
    CONSTRAINT investors_kind_valid CHECK (((kind)::text = ANY ((ARRAY['fund'::character varying, 'angel_syndicate'::character varying, 'accelerator'::character varying, 'family_office'::character varying, 'corporate_vc'::character varying, 'grant'::character varying, 'angel'::character varying])::text[]))),
    CONSTRAINT investors_rateable_matches_kind CHECK ((rateable = ((kind)::text = ANY ((ARRAY['fund'::character varying, 'angel_syndicate'::character varying, 'accelerator'::character varying, 'family_office'::character varying, 'corporate_vc'::character varying, 'grant'::character varying])::text[])))),
    CONSTRAINT investors_state_valid CHECK (((state)::text = ANY ((ARRAY['published'::character varying, 'proposed'::character varying, 'hidden'::character varying])::text[])))
);


--
-- Name: people; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.people (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    full_name character varying NOT NULL,
    status character varying DEFAULT 'student'::character varying NOT NULL,
    suspended_at timestamp(6) without time zone,
    suspension_reason character varying,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    pronouns character varying,
    programme character varying,
    cohort_id uuid,
    graduation_semester_id uuid,
    status_source character varying DEFAULT 'self_declared'::character varying NOT NULL,
    status_hidden boolean DEFAULT false NOT NULL,
    headline character varying(120),
    bio text,
    city_id uuid,
    country character varying,
    current_role_title character varying,
    current_role_org character varying,
    current_role_org_url character varying,
    current_role_since date,
    can_help_with character varying[] DEFAULT '{}'::character varying[] NOT NULL,
    looking_for character varying[] DEFAULT '{}'::character varying[] NOT NULL,
    links jsonb DEFAULT '{}'::jsonb NOT NULL,
    contact_email character varying,
    field_visibility jsonb DEFAULT '{}'::jsonb NOT NULL,
    freshness_confirmed_at timestamp(6) without time zone,
    freshness_prompted_at timestamp(6) without time zone,
    graduation_prompt_shown_at timestamp(6) without time zone,
    demo_record boolean DEFAULT false NOT NULL,
    search_doc_public tsvector,
    search_doc_alumni tsvector,
    search_text_public text,
    search_text_alumni text,
    inbound_contact_enabled boolean DEFAULT true NOT NULL,
    relay_unsubscribe_token character varying,
    relay_unsubscribed_at timestamp(6) without time zone,
    digest_frequency character varying DEFAULT 'default'::character varying NOT NULL,
    last_digest_sent_at timestamp(6) without time zone,
    digest_unsubscribe_token character varying,
    directory_listed boolean DEFAULT true NOT NULL,
    last_seen_at timestamp(6) without time zone,
    reconsent_prompted_at timestamp(6) without time zone,
    investor_ratings_listed boolean DEFAULT false NOT NULL,
    CONSTRAINT people_can_help_with_max_five CHECK ((cardinality(can_help_with) <= 5)),
    CONSTRAINT people_digest_frequency_valid CHECK (((digest_frequency)::text = ANY ((ARRAY['default'::character varying, 'weekly'::character varying, 'monthly'::character varying, 'never'::character varying])::text[]))),
    CONSTRAINT people_programme_valid CHECK (((programme IS NULL) OR ((programme)::text = ANY ((ARRAY['se'::character varying, 'ddi'::character varying, 'bme'::character varying, 'msc_tm'::character varying])::text[])))),
    CONSTRAINT people_status_source_valid CHECK (((status_source)::text = ANY ((ARRAY['self_declared'::character varying, 'enrolment_record'::character varying])::text[]))),
    CONSTRAINT people_status_valid CHECK (((status)::text = ANY ((ARRAY['student'::character varying, 'alumnus'::character varying, 'paused'::character varying])::text[])))
);


--
-- Name: person_roles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.person_roles (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    person_id uuid NOT NULL,
    role character varying NOT NULL,
    granted_at timestamp(6) without time zone NOT NULL,
    granted_by_id uuid,
    revoked_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT person_roles_role_valid CHECK (((role)::text = ANY ((ARRAY['member'::character varying, 'admin'::character varying, 'moderator'::character varying, 'staff'::character varying, 'faculty'::character varying, 'mentor'::character varying, 'partner'::character varying])::text[])))
);


--
-- Name: project_memberships; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.project_memberships (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    project_id uuid NOT NULL,
    person_id uuid,
    anonymised_label character varying,
    role character varying,
    state character varying DEFAULT 'pending'::character varying NOT NULL,
    invited_by_id uuid,
    responded_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT project_memberships_have_a_subject CHECK (((person_id IS NOT NULL) OR (anonymised_label IS NOT NULL))),
    CONSTRAINT project_memberships_state_valid CHECK (((state)::text = ANY ((ARRAY['pending'::character varying, 'confirmed'::character varying, 'declined'::character varying])::text[])))
);


--
-- Name: projects; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.projects (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    title character varying NOT NULL,
    one_liner character varying(140) NOT NULL,
    description text,
    type_of character varying NOT NULL,
    start_semester_id uuid,
    end_semester_id uuid,
    status character varying DEFAULT 'active'::character varying NOT NULL,
    visibility character varying DEFAULT 'all_members'::character varying NOT NULL,
    links jsonb DEFAULT '{}'::jsonb NOT NULL,
    looking_for character varying[] DEFAULT '{}'::character varying[] NOT NULL,
    created_by_id uuid,
    deleted_at timestamp(6) without time zone,
    deleted_by_id uuid,
    freshness_confirmed_at timestamp(6) without time zone,
    demo_record boolean DEFAULT false NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    search_doc tsvector,
    search_text text,
    import_key character varying,
    CONSTRAINT projects_status_valid CHECK (((status)::text = ANY ((ARRAY['active'::character varying, 'shipped'::character varying, 'dormant'::character varying, 'archived'::character varying])::text[]))),
    CONSTRAINT projects_type_valid CHECK (((type_of)::text = ANY ((ARRAY['study_project'::character varying, 'startup'::character varying, 'thesis'::character varying, 'client_work'::character varying, 'hackathon'::character varying, 'side_project'::character varying])::text[]))),
    CONSTRAINT projects_visibility_valid CHECK (((visibility)::text = ANY ((ARRAY['all_members'::character varying, 'alumni_only'::character varying, 'private'::character varying])::text[])))
);


--
-- Name: reports; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.reports (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    reporter_id uuid,
    reportable_type character varying NOT NULL,
    reportable_id uuid NOT NULL,
    reason character varying NOT NULL,
    details text,
    state character varying DEFAULT 'open'::character varying NOT NULL,
    handled_by_id uuid,
    handled_at timestamp(6) without time zone,
    resolution text,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT reports_reason_valid CHECK (((reason)::text = ANY ((ARRAY['inaccurate'::character varying, 'impersonation'::character varying, 'abusive'::character varying, 'spam'::character varying, 'not_a_member'::character varying, 'other'::character varying])::text[]))),
    CONSTRAINT reports_state_valid CHECK (((state)::text = ANY ((ARRAY['open'::character varying, 'actioned'::character varying, 'dismissed'::character varying])::text[])))
);


--
-- Name: saved_searches; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.saved_searches (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    person_id uuid NOT NULL,
    name character varying NOT NULL,
    query_params jsonb DEFAULT '{}'::jsonb NOT NULL,
    alert_enabled boolean DEFAULT true NOT NULL,
    last_alerted_at timestamp(6) without time zone,
    alert_watermark timestamp(6) without time zone NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.schema_migrations (
    version character varying NOT NULL
);


--
-- Name: semesters; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.semesters (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    season character varying NOT NULL,
    year integer NOT NULL,
    starts_on date,
    ends_on date,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT semesters_season_valid CHECK (((season)::text = ANY ((ARRAY['winter'::character varying, 'summer'::character varying])::text[])))
);


--
-- Name: sessions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sessions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    person_id uuid NOT NULL,
    token_digest character varying NOT NULL,
    ip character varying,
    user_agent character varying,
    last_active_at timestamp(6) without time zone NOT NULL,
    expires_at timestamp(6) without time zone NOT NULL,
    revoked_at timestamp(6) without time zone,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: taggings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.taggings (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tag_id uuid NOT NULL,
    taggable_type character varying NOT NULL,
    taggable_id uuid NOT NULL,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL
);


--
-- Name: tags; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tags (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    kind character varying NOT NULL,
    slug character varying NOT NULL,
    label character varying NOT NULL,
    curated boolean DEFAULT false NOT NULL,
    merged_into_id uuid,
    created_at timestamp(6) without time zone NOT NULL,
    updated_at timestamp(6) without time zone NOT NULL,
    CONSTRAINT tags_kind_valid CHECK (((kind)::text = ANY ((ARRAY['skill'::character varying, 'tech'::character varying, 'domain'::character varying])::text[])))
);


--
-- Name: active_storage_attachments id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_attachments ALTER COLUMN id SET DEFAULT nextval('public.active_storage_attachments_id_seq'::regclass);


--
-- Name: active_storage_blobs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_blobs ALTER COLUMN id SET DEFAULT nextval('public.active_storage_blobs_id_seq'::regclass);


--
-- Name: active_storage_variant_records id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_variant_records ALTER COLUMN id SET DEFAULT nextval('public.active_storage_variant_records_id_seq'::regclass);


--
-- Name: active_storage_attachments active_storage_attachments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_attachments
    ADD CONSTRAINT active_storage_attachments_pkey PRIMARY KEY (id);


--
-- Name: active_storage_blobs active_storage_blobs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_blobs
    ADD CONSTRAINT active_storage_blobs_pkey PRIMARY KEY (id);


--
-- Name: active_storage_variant_records active_storage_variant_records_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_variant_records
    ADD CONSTRAINT active_storage_variant_records_pkey PRIMARY KEY (id);


--
-- Name: admin_audit_events admin_audit_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.admin_audit_events
    ADD CONSTRAINT admin_audit_events_pkey PRIMARY KEY (id);


--
-- Name: ar_internal_metadata ar_internal_metadata_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ar_internal_metadata
    ADD CONSTRAINT ar_internal_metadata_pkey PRIMARY KEY (key);


--
-- Name: cities cities_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cities
    ADD CONSTRAINT cities_pkey PRIMARY KEY (id);


--
-- Name: consents consents_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consents
    ADD CONSTRAINT consents_pkey PRIMARY KEY (id);


--
-- Name: contact_blocks contact_blocks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contact_blocks
    ADD CONSTRAINT contact_blocks_pkey PRIMARY KEY (id);


--
-- Name: contact_requests contact_requests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contact_requests
    ADD CONSTRAINT contact_requests_pkey PRIMARY KEY (id);


--
-- Name: data_exports data_exports_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.data_exports
    ADD CONSTRAINT data_exports_pkey PRIMARY KEY (id);


--
-- Name: deletion_requests deletion_requests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.deletion_requests
    ADD CONSTRAINT deletion_requests_pkey PRIMARY KEY (id);


--
-- Name: events events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT events_pkey PRIMARY KEY (id);


--
-- Name: identities identities_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identities
    ADD CONSTRAINT identities_pkey PRIMARY KEY (id);


--
-- Name: import_batches import_batches_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.import_batches
    ADD CONSTRAINT import_batches_pkey PRIMARY KEY (id);


--
-- Name: investor_list_entries investor_list_entries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investor_list_entries
    ADD CONSTRAINT investor_list_entries_pkey PRIMARY KEY (id);


--
-- Name: investor_lists investor_lists_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investor_lists
    ADD CONSTRAINT investor_lists_pkey PRIMARY KEY (id);


--
-- Name: investor_ratings investor_ratings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investor_ratings
    ADD CONSTRAINT investor_ratings_pkey PRIMARY KEY (id);


--
-- Name: investors investors_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investors
    ADD CONSTRAINT investors_pkey PRIMARY KEY (id);


--
-- Name: people people_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.people
    ADD CONSTRAINT people_pkey PRIMARY KEY (id);


--
-- Name: person_roles person_roles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.person_roles
    ADD CONSTRAINT person_roles_pkey PRIMARY KEY (id);


--
-- Name: project_memberships project_memberships_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.project_memberships
    ADD CONSTRAINT project_memberships_pkey PRIMARY KEY (id);


--
-- Name: projects projects_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.projects
    ADD CONSTRAINT projects_pkey PRIMARY KEY (id);


--
-- Name: reports reports_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reports
    ADD CONSTRAINT reports_pkey PRIMARY KEY (id);


--
-- Name: saved_searches saved_searches_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saved_searches
    ADD CONSTRAINT saved_searches_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: semesters semesters_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.semesters
    ADD CONSTRAINT semesters_pkey PRIMARY KEY (id);


--
-- Name: sessions sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sessions
    ADD CONSTRAINT sessions_pkey PRIMARY KEY (id);


--
-- Name: taggings taggings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.taggings
    ADD CONSTRAINT taggings_pkey PRIMARY KEY (id);


--
-- Name: tags tags_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tags
    ADD CONSTRAINT tags_pkey PRIMARY KEY (id);


--
-- Name: index_active_storage_attachments_on_blob_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_active_storage_attachments_on_blob_id ON public.active_storage_attachments USING btree (blob_id);


--
-- Name: index_active_storage_attachments_uniqueness; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_active_storage_attachments_uniqueness ON public.active_storage_attachments USING btree (record_type, record_id, name, blob_id);


--
-- Name: index_active_storage_blobs_on_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_active_storage_blobs_on_key ON public.active_storage_blobs USING btree (key);


--
-- Name: index_active_storage_variant_records_uniqueness; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_active_storage_variant_records_uniqueness ON public.active_storage_variant_records USING btree (blob_id, variation_digest);


--
-- Name: index_admin_audit_events_on_actor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_admin_audit_events_on_actor_id ON public.admin_audit_events USING btree (actor_id);


--
-- Name: index_admin_audit_events_on_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_admin_audit_events_on_created_at ON public.admin_audit_events USING btree (created_at);


--
-- Name: index_admin_audit_events_on_target_type_and_target_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_admin_audit_events_on_target_type_and_target_id ON public.admin_audit_events USING btree (target_type, target_id);


--
-- Name: index_cities_on_name_and_country_code; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_cities_on_name_and_country_code ON public.cities USING btree (name, country_code);


--
-- Name: index_cities_on_name_trgm; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_cities_on_name_trgm ON public.cities USING gin (name public.gin_trgm_ops);


--
-- Name: index_consents_on_person_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_consents_on_person_id ON public.consents USING btree (person_id);


--
-- Name: index_consents_on_person_id_and_purpose_and_recorded_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_consents_on_person_id_and_purpose_and_recorded_at ON public.consents USING btree (person_id, purpose, recorded_at);


--
-- Name: index_contact_blocks_on_blocked_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_contact_blocks_on_blocked_id ON public.contact_blocks USING btree (blocked_id);


--
-- Name: index_contact_blocks_on_blocker_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_contact_blocks_on_blocker_id ON public.contact_blocks USING btree (blocker_id);


--
-- Name: index_contact_blocks_on_blocker_id_and_blocked_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_contact_blocks_on_blocker_id_and_blocked_id ON public.contact_blocks USING btree (blocker_id, blocked_id);


--
-- Name: index_contact_requests_on_recipient_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_contact_requests_on_recipient_id ON public.contact_requests USING btree (recipient_id);


--
-- Name: index_contact_requests_on_recipient_id_and_sent_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_contact_requests_on_recipient_id_and_sent_at ON public.contact_requests USING btree (recipient_id, sent_at);


--
-- Name: index_contact_requests_on_sender_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_contact_requests_on_sender_id ON public.contact_requests USING btree (sender_id);


--
-- Name: index_contact_requests_on_sender_id_and_sent_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_contact_requests_on_sender_id_and_sent_at ON public.contact_requests USING btree (sender_id, sent_at);


--
-- Name: index_data_exports_on_person_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_data_exports_on_person_id ON public.data_exports USING btree (person_id);


--
-- Name: index_data_exports_on_person_id_and_requested_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_data_exports_on_person_id_and_requested_at ON public.data_exports USING btree (person_id, requested_at);


--
-- Name: index_deletion_requests_on_confirmation_token; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_deletion_requests_on_confirmation_token ON public.deletion_requests USING btree (confirmation_token);


--
-- Name: index_deletion_requests_on_person_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_deletion_requests_on_person_id ON public.deletion_requests USING btree (person_id);


--
-- Name: index_events_on_name_and_occurred_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_events_on_name_and_occurred_at ON public.events USING btree (name, occurred_at);


--
-- Name: index_events_on_occurred_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_events_on_occurred_at ON public.events USING btree (occurred_at);


--
-- Name: index_events_on_person_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_events_on_person_id ON public.events USING btree (person_id);


--
-- Name: index_events_on_person_id_and_occurred_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_events_on_person_id_and_occurred_at ON public.events USING btree (person_id, occurred_at);


--
-- Name: index_events_on_session_key; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_events_on_session_key ON public.events USING btree (session_key);


--
-- Name: index_identities_on_email; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_identities_on_email ON public.identities USING btree (email);


--
-- Name: index_identities_on_person_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_identities_on_person_id ON public.identities USING btree (person_id);


--
-- Name: index_identities_on_provider_and_uid; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_identities_on_provider_and_uid ON public.identities USING btree (provider, uid);


--
-- Name: index_import_batches_on_created_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_import_batches_on_created_by_id ON public.import_batches USING btree (created_by_id);


--
-- Name: index_investor_list_entries_on_investor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investor_list_entries_on_investor_id ON public.investor_list_entries USING btree (investor_id);


--
-- Name: index_investor_list_entries_on_investor_list_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investor_list_entries_on_investor_list_id ON public.investor_list_entries USING btree (investor_list_id);


--
-- Name: index_investor_list_entries_on_investor_list_id_and_position; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investor_list_entries_on_investor_list_id_and_position ON public.investor_list_entries USING btree (investor_list_id, "position");


--
-- Name: index_investor_list_entries_uniqueness; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_investor_list_entries_uniqueness ON public.investor_list_entries USING btree (investor_list_id, investor_id);


--
-- Name: index_investor_lists_on_curated_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investor_lists_on_curated_by_id ON public.investor_lists USING btree (curated_by_id);


--
-- Name: index_investor_lists_on_slug; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_investor_lists_on_slug ON public.investor_lists USING btree (slug);


--
-- Name: index_investor_ratings_on_author_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investor_ratings_on_author_id ON public.investor_ratings USING btree (author_id);


--
-- Name: index_investor_ratings_on_investor_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investor_ratings_on_investor_id ON public.investor_ratings USING btree (investor_id);


--
-- Name: index_investor_ratings_on_investor_id_and_author_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_investor_ratings_on_investor_id_and_author_id ON public.investor_ratings USING btree (investor_id, author_id);


--
-- Name: index_investor_ratings_on_project_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investor_ratings_on_project_id ON public.investor_ratings USING btree (project_id);


--
-- Name: index_investor_ratings_on_state; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investor_ratings_on_state ON public.investor_ratings USING btree (state);


--
-- Name: index_investors_on_hq_city_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investors_on_hq_city_id ON public.investors USING btree (hq_city_id);


--
-- Name: index_investors_on_id_and_rateable; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_investors_on_id_and_rateable ON public.investors USING btree (id, rateable);


--
-- Name: index_investors_on_kind; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investors_on_kind ON public.investors USING btree (kind);


--
-- Name: index_investors_on_merged_into_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investors_on_merged_into_id ON public.investors USING btree (merged_into_id);


--
-- Name: index_investors_on_proposed_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investors_on_proposed_by_id ON public.investors USING btree (proposed_by_id);


--
-- Name: index_investors_on_search_doc; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investors_on_search_doc ON public.investors USING gin (search_doc);


--
-- Name: index_investors_on_search_text_trgm; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investors_on_search_text_trgm ON public.investors USING gin (search_text public.gin_trgm_ops);


--
-- Name: index_investors_on_slug; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_investors_on_slug ON public.investors USING btree (slug);


--
-- Name: index_investors_on_stages; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investors_on_stages ON public.investors USING gin (stages);


--
-- Name: index_investors_on_state; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_investors_on_state ON public.investors USING btree (state);


--
-- Name: index_people_on_can_help_with; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_can_help_with ON public.people USING gin (can_help_with);


--
-- Name: index_people_on_city_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_city_id ON public.people USING btree (city_id);


--
-- Name: index_people_on_cohort_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_cohort_id ON public.people USING btree (cohort_id);


--
-- Name: index_people_on_demo_record; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_demo_record ON public.people USING btree (demo_record) WHERE demo_record;


--
-- Name: index_people_on_digest_unsubscribe_token; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_people_on_digest_unsubscribe_token ON public.people USING btree (digest_unsubscribe_token);


--
-- Name: index_people_on_directory_listed; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_directory_listed ON public.people USING btree (directory_listed);


--
-- Name: index_people_on_graduation_semester_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_graduation_semester_id ON public.people USING btree (graduation_semester_id);


--
-- Name: index_people_on_investor_ratings_listed; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_investor_ratings_listed ON public.people USING btree (investor_ratings_listed);


--
-- Name: index_people_on_last_digest_sent_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_last_digest_sent_at ON public.people USING btree (last_digest_sent_at);


--
-- Name: index_people_on_last_seen_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_last_seen_at ON public.people USING btree (last_seen_at);


--
-- Name: index_people_on_looking_for; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_looking_for ON public.people USING gin (looking_for);


--
-- Name: index_people_on_programme; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_programme ON public.people USING btree (programme);


--
-- Name: index_people_on_relay_unsubscribe_token; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_people_on_relay_unsubscribe_token ON public.people USING btree (relay_unsubscribe_token);


--
-- Name: index_people_on_search_doc_alumni; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_search_doc_alumni ON public.people USING gin (search_doc_alumni);


--
-- Name: index_people_on_search_doc_public; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_search_doc_public ON public.people USING gin (search_doc_public);


--
-- Name: index_people_on_search_text_alumni_trgm; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_search_text_alumni_trgm ON public.people USING gin (search_text_alumni public.gin_trgm_ops);


--
-- Name: index_people_on_search_text_public_trgm; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_search_text_public_trgm ON public.people USING gin (search_text_public public.gin_trgm_ops);


--
-- Name: index_people_on_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_people_on_status ON public.people USING btree (status);


--
-- Name: index_person_roles_active_uniqueness; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_person_roles_active_uniqueness ON public.person_roles USING btree (person_id, role) WHERE (revoked_at IS NULL);


--
-- Name: index_person_roles_on_granted_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_person_roles_on_granted_by_id ON public.person_roles USING btree (granted_by_id);


--
-- Name: index_person_roles_on_person_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_person_roles_on_person_id ON public.person_roles USING btree (person_id);


--
-- Name: index_project_memberships_on_invited_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_project_memberships_on_invited_by_id ON public.project_memberships USING btree (invited_by_id);


--
-- Name: index_project_memberships_on_person_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_project_memberships_on_person_id ON public.project_memberships USING btree (person_id);


--
-- Name: index_project_memberships_on_project_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_project_memberships_on_project_id ON public.project_memberships USING btree (project_id);


--
-- Name: index_project_memberships_on_project_id_and_person_id; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_project_memberships_on_project_id_and_person_id ON public.project_memberships USING btree (project_id, person_id) WHERE (person_id IS NOT NULL);


--
-- Name: index_project_memberships_on_state; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_project_memberships_on_state ON public.project_memberships USING btree (state);


--
-- Name: index_projects_on_created_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_projects_on_created_by_id ON public.projects USING btree (created_by_id);


--
-- Name: index_projects_on_deleted_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_projects_on_deleted_at ON public.projects USING btree (deleted_at);


--
-- Name: index_projects_on_deleted_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_projects_on_deleted_by_id ON public.projects USING btree (deleted_by_id);


--
-- Name: index_projects_on_end_semester_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_projects_on_end_semester_id ON public.projects USING btree (end_semester_id);


--
-- Name: index_projects_on_import_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_projects_on_import_key ON public.projects USING btree (import_key) WHERE (import_key IS NOT NULL);


--
-- Name: index_projects_on_looking_for; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_projects_on_looking_for ON public.projects USING gin (looking_for);


--
-- Name: index_projects_on_search_doc; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_projects_on_search_doc ON public.projects USING gin (search_doc);


--
-- Name: index_projects_on_search_text_trgm; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_projects_on_search_text_trgm ON public.projects USING gin (search_text public.gin_trgm_ops);


--
-- Name: index_projects_on_start_semester_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_projects_on_start_semester_id ON public.projects USING btree (start_semester_id);


--
-- Name: index_projects_on_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_projects_on_status ON public.projects USING btree (status);


--
-- Name: index_projects_on_type_of; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_projects_on_type_of ON public.projects USING btree (type_of);


--
-- Name: index_projects_on_visibility; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_projects_on_visibility ON public.projects USING btree (visibility);


--
-- Name: index_reports_on_handled_by_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_reports_on_handled_by_id ON public.reports USING btree (handled_by_id);


--
-- Name: index_reports_on_reportable; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_reports_on_reportable ON public.reports USING btree (reportable_type, reportable_id);


--
-- Name: index_reports_on_reporter_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_reports_on_reporter_id ON public.reports USING btree (reporter_id);


--
-- Name: index_reports_on_state; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_reports_on_state ON public.reports USING btree (state);


--
-- Name: index_saved_searches_on_person_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_saved_searches_on_person_id ON public.saved_searches USING btree (person_id);


--
-- Name: index_saved_searches_on_person_id_and_alert_enabled; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_saved_searches_on_person_id_and_alert_enabled ON public.saved_searches USING btree (person_id, alert_enabled);


--
-- Name: index_semesters_on_season_and_year; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_semesters_on_season_and_year ON public.semesters USING btree (season, year);


--
-- Name: index_semesters_on_year_and_season; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_semesters_on_year_and_season ON public.semesters USING btree (year, season);


--
-- Name: index_sessions_on_expires_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_sessions_on_expires_at ON public.sessions USING btree (expires_at);


--
-- Name: index_sessions_on_person_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_sessions_on_person_id ON public.sessions USING btree (person_id);


--
-- Name: index_sessions_on_token_digest; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_sessions_on_token_digest ON public.sessions USING btree (token_digest);


--
-- Name: index_taggings_on_tag_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_taggings_on_tag_id ON public.taggings USING btree (tag_id);


--
-- Name: index_taggings_on_taggable; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_taggings_on_taggable ON public.taggings USING btree (taggable_type, taggable_id);


--
-- Name: index_taggings_uniqueness; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_taggings_uniqueness ON public.taggings USING btree (tag_id, taggable_type, taggable_id);


--
-- Name: index_tags_on_kind_and_slug; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX index_tags_on_kind_and_slug ON public.tags USING btree (kind, slug);


--
-- Name: index_tags_on_merged_into_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_tags_on_merged_into_id ON public.tags USING btree (merged_into_id);


--
-- Name: index_tags_on_slug_trgm; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX index_tags_on_slug_trgm ON public.tags USING gin (slug public.gin_trgm_ops);


--
-- Name: admin_audit_events admin_audit_events_no_change; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER admin_audit_events_no_change BEFORE DELETE OR UPDATE ON public.admin_audit_events FOR EACH ROW EXECUTE FUNCTION public.admin_audit_events_are_immutable();


--
-- Name: consents consents_no_update; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER consents_no_update BEFORE UPDATE ON public.consents FOR EACH ROW EXECUTE FUNCTION public.consents_are_append_only();


--
-- Name: investors investors_rateable_follows_kind; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER investors_rateable_follows_kind BEFORE INSERT OR UPDATE ON public.investors FOR EACH ROW EXECUTE FUNCTION public.investors_set_rateable();


--
-- Name: people fk_rails_04962cd763; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.people
    ADD CONSTRAINT fk_rails_04962cd763 FOREIGN KEY (cohort_id) REFERENCES public.semesters(id);


--
-- Name: investor_list_entries fk_rails_082acfc1a2; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investor_list_entries
    ADD CONSTRAINT fk_rails_082acfc1a2 FOREIGN KEY (investor_id) REFERENCES public.investors(id);


--
-- Name: events fk_rails_0dd58ac981; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.events
    ADD CONSTRAINT fk_rails_0dd58ac981 FOREIGN KEY (person_id) REFERENCES public.people(id) ON DELETE SET NULL;


--
-- Name: investor_list_entries fk_rails_136e0ede07; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investor_list_entries
    ADD CONSTRAINT fk_rails_136e0ede07 FOREIGN KEY (investor_list_id) REFERENCES public.investor_lists(id);


--
-- Name: investor_ratings fk_rails_159320c637; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investor_ratings
    ADD CONSTRAINT fk_rails_159320c637 FOREIGN KEY (investor_id) REFERENCES public.investors(id);


--
-- Name: project_memberships fk_rails_18b611e244; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.project_memberships
    ADD CONSTRAINT fk_rails_18b611e244 FOREIGN KEY (project_id) REFERENCES public.projects(id);


--
-- Name: project_memberships fk_rails_1b0450fca2; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.project_memberships
    ADD CONSTRAINT fk_rails_1b0450fca2 FOREIGN KEY (invited_by_id) REFERENCES public.people(id);


--
-- Name: deletion_requests fk_rails_1e94fd1d0e; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.deletion_requests
    ADD CONSTRAINT fk_rails_1e94fd1d0e FOREIGN KEY (person_id) REFERENCES public.people(id);


--
-- Name: person_roles fk_rails_2744fdabb0; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.person_roles
    ADD CONSTRAINT fk_rails_2744fdabb0 FOREIGN KEY (granted_by_id) REFERENCES public.people(id);


--
-- Name: consents fk_rails_2bcaa92ed2; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.consents
    ADD CONSTRAINT fk_rails_2bcaa92ed2 FOREIGN KEY (person_id) REFERENCES public.people(id);


--
-- Name: data_exports fk_rails_34e6ccf1fe; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.data_exports
    ADD CONSTRAINT fk_rails_34e6ccf1fe FOREIGN KEY (person_id) REFERENCES public.people(id);


--
-- Name: investor_ratings fk_rails_35ff41975b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investor_ratings
    ADD CONSTRAINT fk_rails_35ff41975b FOREIGN KEY (project_id) REFERENCES public.projects(id);


--
-- Name: identities fk_rails_55c9e3785d; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.identities
    ADD CONSTRAINT fk_rails_55c9e3785d FOREIGN KEY (person_id) REFERENCES public.people(id);


--
-- Name: reports fk_rails_6b2c1fa8b0; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reports
    ADD CONSTRAINT fk_rails_6b2c1fa8b0 FOREIGN KEY (handled_by_id) REFERENCES public.people(id) ON DELETE SET NULL;


--
-- Name: project_memberships fk_rails_6eaf4d6a4e; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.project_memberships
    ADD CONSTRAINT fk_rails_6eaf4d6a4e FOREIGN KEY (person_id) REFERENCES public.people(id);


--
-- Name: contact_requests fk_rails_702c09a836; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contact_requests
    ADD CONSTRAINT fk_rails_702c09a836 FOREIGN KEY (sender_id) REFERENCES public.people(id);


--
-- Name: person_roles fk_rails_8139558243; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.person_roles
    ADD CONSTRAINT fk_rails_8139558243 FOREIGN KEY (person_id) REFERENCES public.people(id);


--
-- Name: tags fk_rails_86391b4060; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tags
    ADD CONSTRAINT fk_rails_86391b4060 FOREIGN KEY (merged_into_id) REFERENCES public.tags(id);


--
-- Name: saved_searches fk_rails_8a30bead8e; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.saved_searches
    ADD CONSTRAINT fk_rails_8a30bead8e FOREIGN KEY (person_id) REFERENCES public.people(id);


--
-- Name: contact_requests fk_rails_96fa647d29; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contact_requests
    ADD CONSTRAINT fk_rails_96fa647d29 FOREIGN KEY (recipient_id) REFERENCES public.people(id);


--
-- Name: active_storage_variant_records fk_rails_993965df05; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_variant_records
    ADD CONSTRAINT fk_rails_993965df05 FOREIGN KEY (blob_id) REFERENCES public.active_storage_blobs(id);


--
-- Name: investors fk_rails_9effefe57a; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investors
    ADD CONSTRAINT fk_rails_9effefe57a FOREIGN KEY (proposed_by_id) REFERENCES public.people(id);


--
-- Name: taggings fk_rails_9fcd2e236b; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.taggings
    ADD CONSTRAINT fk_rails_9fcd2e236b FOREIGN KEY (tag_id) REFERENCES public.tags(id);


--
-- Name: people fk_rails_a88a3765a8; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.people
    ADD CONSTRAINT fk_rails_a88a3765a8 FOREIGN KEY (graduation_semester_id) REFERENCES public.semesters(id);


--
-- Name: import_batches fk_rails_acbdbb6599; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.import_batches
    ADD CONSTRAINT fk_rails_acbdbb6599 FOREIGN KEY (created_by_id) REFERENCES public.people(id);


--
-- Name: investors fk_rails_b251185a5c; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investors
    ADD CONSTRAINT fk_rails_b251185a5c FOREIGN KEY (hq_city_id) REFERENCES public.cities(id);


--
-- Name: sessions fk_rails_b92d90be62; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sessions
    ADD CONSTRAINT fk_rails_b92d90be62 FOREIGN KEY (person_id) REFERENCES public.people(id);


--
-- Name: contact_blocks fk_rails_c37af50fba; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contact_blocks
    ADD CONSTRAINT fk_rails_c37af50fba FOREIGN KEY (blocker_id) REFERENCES public.people(id);


--
-- Name: active_storage_attachments fk_rails_c3b3935057; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.active_storage_attachments
    ADD CONSTRAINT fk_rails_c3b3935057 FOREIGN KEY (blob_id) REFERENCES public.active_storage_blobs(id);


--
-- Name: reports fk_rails_c4cb6e6463; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reports
    ADD CONSTRAINT fk_rails_c4cb6e6463 FOREIGN KEY (reporter_id) REFERENCES public.people(id) ON DELETE SET NULL;


--
-- Name: investor_lists fk_rails_c595178f85; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investor_lists
    ADD CONSTRAINT fk_rails_c595178f85 FOREIGN KEY (curated_by_id) REFERENCES public.people(id);


--
-- Name: contact_blocks fk_rails_d0cbba65cc; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.contact_blocks
    ADD CONSTRAINT fk_rails_d0cbba65cc FOREIGN KEY (blocked_id) REFERENCES public.people(id);


--
-- Name: investor_ratings fk_rails_d144141685; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investor_ratings
    ADD CONSTRAINT fk_rails_d144141685 FOREIGN KEY (author_id) REFERENCES public.people(id);


--
-- Name: projects fk_rails_d20cdc38ea; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.projects
    ADD CONSTRAINT fk_rails_d20cdc38ea FOREIGN KEY (end_semester_id) REFERENCES public.semesters(id);


--
-- Name: projects fk_rails_e031b9d5df; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.projects
    ADD CONSTRAINT fk_rails_e031b9d5df FOREIGN KEY (deleted_by_id) REFERENCES public.people(id);


--
-- Name: investors fk_rails_e4b119b010; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investors
    ADD CONSTRAINT fk_rails_e4b119b010 FOREIGN KEY (merged_into_id) REFERENCES public.investors(id);


--
-- Name: admin_audit_events fk_rails_edc6df4553; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.admin_audit_events
    ADD CONSTRAINT fk_rails_edc6df4553 FOREIGN KEY (actor_id) REFERENCES public.people(id) ON DELETE SET NULL;


--
-- Name: people fk_rails_f1ee174d54; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.people
    ADD CONSTRAINT fk_rails_f1ee174d54 FOREIGN KEY (city_id) REFERENCES public.cities(id);


--
-- Name: projects fk_rails_f4cfdb0ffc; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.projects
    ADD CONSTRAINT fk_rails_f4cfdb0ffc FOREIGN KEY (start_semester_id) REFERENCES public.semesters(id);


--
-- Name: projects fk_rails_ff595c9009; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.projects
    ADD CONSTRAINT fk_rails_ff595c9009 FOREIGN KEY (created_by_id) REFERENCES public.people(id);


--
-- Name: investor_ratings investor_ratings_subject_is_not_a_natural_person; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.investor_ratings
    ADD CONSTRAINT investor_ratings_subject_is_not_a_natural_person FOREIGN KEY (investor_id, investor_rateable) REFERENCES public.investors(id, rateable);


--
-- PostgreSQL database dump complete
--

SET search_path TO "$user", public;

INSERT INTO "schema_migrations" (version) VALUES
('20260805190000'),
('20260805160000'),
('20260805120100'),
('20260805120000'),
('20260803233506'),
('20260803232629'),
('20260803232438'),
('20260803231946'),
('20260803152550'),
('20260803151832'),
('20260803151528'),
('20260803150244'),
('20260803145519'),
('20260803110903'),
('20260803110342'),
('20260803104938'),
('20260803104635'),
('20260803104015'),
('20260803102600');

