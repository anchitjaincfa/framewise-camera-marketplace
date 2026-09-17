-- Framewise reference schema for PostgreSQL 16+. Design contract; apply through reviewed migrations.
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TYPE custody_state AS ENUM ('owner','in_transit','warehouse','renter','buyer','lost');
CREATE TYPE verification_level AS ENUM ('owner_reported','document_checked','physically_inspected');
CREATE TYPE listing_kind AS ENUM ('owner_sale','consigned_sale','managed_rental');
CREATE TYPE listing_state AS ENUM ('draft','review','active','paused','closed');
CREATE TYPE commitment_kind AS ENUM ('hold','rental','sale','service_block');
CREATE TYPE commitment_state AS ENUM ('held','confirmed','in_fulfillment','completed','cancelled','expired');
CREATE TYPE inspection_kind AS ENUM ('intake','pre_dispatch','return','periodic');
CREATE TYPE claim_state AS ENUM ('open','evidence','approved','rejected','settled');
CREATE TYPE ledger_account_kind AS ENUM ('asset','liability','revenue','expense','equity');

CREATE TABLE app_user (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  auth_subject text NOT NULL UNIQUE,
  email_ciphertext bytea,
  created_at timestamptz NOT NULL DEFAULT now(),
  disabled_at timestamptz
);
CREATE TABLE organization (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE membership (
  organization_id uuid NOT NULL REFERENCES organization(id),
  user_id uuid NOT NULL REFERENCES app_user(id),
  role text NOT NULL CHECK (role IN ('owner','operator','support','finance','viewer')),
  PRIMARY KEY (organization_id,user_id,role)
);
CREATE TABLE product (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  category text NOT NULL,
  brand text NOT NULL,
  model text NOT NULL,
  variant text,
  specs jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (category,brand,model,variant)
);
CREATE TABLE compatibility_rule (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id uuid NOT NULL REFERENCES product(id),
  target_product_id uuid NOT NULL REFERENCES product(id),
  relation text NOT NULL CHECK (relation IN ('compatible','incompatible','requires_adapter','requires_accessory')),
  evidence_url text,
  verified_at timestamptz,
  UNIQUE(product_id,target_product_id,relation)
);
CREATE TABLE unit (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id uuid NOT NULL REFERENCES product(id),
  owner_id uuid NOT NULL REFERENCES app_user(id),
  serial_hmac bytea UNIQUE,
  serial_ciphertext bytea,
  verification verification_level NOT NULL DEFAULT 'owner_reported',
  custody custody_state NOT NULL DEFAULT 'owner',
  condition_grade text CHECK (condition_grade IN ('like_new','excellent','good','fair','parts')),
  intake_at timestamptz,
  retired_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (verification <> 'physically_inspected' OR condition_grade IS NOT NULL)
);
CREATE TABLE custody_event (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  unit_id uuid NOT NULL REFERENCES unit(id),
  from_state custody_state,
  to_state custody_state NOT NULL,
  actor_id uuid REFERENCES app_user(id),
  evidence_ref text,
  occurred_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE inspection (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  unit_id uuid NOT NULL REFERENCES unit(id),
  kind inspection_kind NOT NULL,
  condition_grade text NOT NULL CHECK (condition_grade IN ('like_new','excellent','good','fair','parts')),
  checklist jsonb NOT NULL,
  media_refs jsonb NOT NULL DEFAULT '[]'::jsonb,
  inspector_id uuid REFERENCES app_user(id),
  occurred_at timestamptz NOT NULL DEFAULT now(),
  CHECK (jsonb_typeof(checklist) = 'object'),
  CHECK (jsonb_typeof(media_refs) = 'array')
);
CREATE TABLE listing (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  unit_id uuid NOT NULL REFERENCES unit(id),
  seller_id uuid NOT NULL REFERENCES app_user(id),
  kind listing_kind NOT NULL,
  state listing_state NOT NULL DEFAULT 'draft',
  price_minor bigint NOT NULL CHECK (price_minor >= 0),
  currency char(3) NOT NULL,
  headline text NOT NULL,
  description text NOT NULL DEFAULT '',
  terms_version text NOT NULL,
  current_revision integer NOT NULL DEFAULT 1,
  created_at timestamptz NOT NULL DEFAULT now(),
  published_at timestamptz,
  CHECK ((state <> 'active') OR published_at IS NOT NULL)
);
CREATE UNIQUE INDEX one_active_sale_per_unit ON listing(unit_id)
  WHERE kind IN ('owner_sale','consigned_sale') AND state='active';
CREATE TABLE listing_revision (
  listing_id uuid NOT NULL REFERENCES listing(id),
  revision integer NOT NULL,
  snapshot jsonb NOT NULL,
  actor_id uuid REFERENCES app_user(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(listing_id,revision)
);
CREATE TABLE listing_media (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  listing_id uuid NOT NULL REFERENCES listing(id),
  object_key text NOT NULL,
  media_type text NOT NULL CHECK (media_type IN ('image','video')),
  sort_order integer NOT NULL DEFAULT 0,
  moderated_at timestamptz
);

-- Claims on one unit share one timeline. Sales occupy the interval to infinity.
-- Sale holds use kind='sale' and an open-ended interval from creation; rental holds\n-- use kind='rental'. state='held' records a provisional commitment. Expired holds\n-- remain blocking until an expiry worker transitions them; hold creation expires\n-- stale claims synchronously under the same Unit lock before insert.\n-- Capacity buffers belong in blocked_period; all writes use a serializable transaction
-- or unit row lock, then insert and return the canonical reservation response.
CREATE TABLE commitment (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  unit_id uuid NOT NULL REFERENCES unit(id),
  listing_id uuid REFERENCES listing(id),
  buyer_id uuid REFERENCES app_user(id),
  kind commitment_kind NOT NULL,
  state commitment_state NOT NULL,
  blocked_period tstzrange NOT NULL,
  expires_at timestamptz,
  idempotency_key text,
  created_at timestamptz NOT NULL DEFAULT now(),
  confirmed_at timestamptz,
  CHECK (NOT isempty(blocked_period)),
  CHECK (lower_inc(blocked_period) AND NOT upper_inc(blocked_period)),
  CHECK ((kind <> 'hold') OR (state <> 'held') OR expires_at IS NOT NULL),
  CHECK ((kind <> 'sale') OR upper_inf(blocked_period)),
  UNIQUE(buyer_id,idempotency_key)
);
ALTER TABLE commitment ADD CONSTRAINT no_overlap_active_unit_claims
  EXCLUDE USING gist (unit_id WITH =, blocked_period WITH &&)
  WHERE (state IN ('held','confirmed','in_fulfillment') OR (kind='sale' AND state='completed'));
CREATE INDEX commitment_expiry_idx ON commitment(expires_at) WHERE state='held';
CREATE TABLE fulfillment_event (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  commitment_id uuid NOT NULL REFERENCES commitment(id),
  event_type text NOT NULL CHECK (event_type IN ('label_created','dispatched','delivered','handoff','return_started','returned','exception')),
  event_ref text,
  occurred_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE order_record (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  commitment_id uuid NOT NULL UNIQUE REFERENCES commitment(id),
  buyer_id uuid NOT NULL REFERENCES app_user(id),
  total_minor bigint NOT NULL CHECK (total_minor >= 0),
  currency char(3) NOT NULL,
  price_snapshot jsonb NOT NULL,
  status text NOT NULL CHECK (status IN ('quoted','awaiting_payment','paid','fulfilling','completed','refunded','cancelled')),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE provider_event (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  provider text NOT NULL,
  provider_event_id text NOT NULL,
  payload_digest bytea NOT NULL,
  processed_at timestamptz,
  UNIQUE(provider,provider_event_id)
);
CREATE TABLE ledger_account (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_kind text NOT NULL,
  owner_id uuid,
  kind ledger_account_kind NOT NULL,
  currency char(3) NOT NULL,
  code text NOT NULL,
  UNIQUE(owner_kind,owner_id,currency,code),\n  UNIQUE(id,currency)\n);
CREATE TABLE journal_entry (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  source_kind text NOT NULL,
  source_id text NOT NULL,
  idempotency_key text NOT NULL UNIQUE,
  reversal_of uuid UNIQUE REFERENCES journal_entry(id),
  posted_at timestamptz NOT NULL DEFAULT now(),
  memo text NOT NULL DEFAULT ''
);
CREATE TABLE journal_posting (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  entry_id uuid NOT NULL REFERENCES journal_entry(id),
  account_id uuid NOT NULL,
  amount_minor bigint NOT NULL CHECK (amount_minor <> 0),
  currency char(3) NOT NULL,\n  FOREIGN KEY(account_id,currency) REFERENCES ledger_account(id,currency)\n);\n-- A transaction-scoped deferred trigger must enforce SUM(amount_minor)=0 for each
-- journal_entry and currency, plus posting currency = account currency. Revoke
-- direct INSERT/UPDATE/DELETE on ledger tables from application roles; expose
-- only a SECURITY DEFINER post_journal() function that validates >=2 postings,
-- balance, account currency, idempotency and reversal references atomically.
-- A posting is immutable after commit. Corrections are reversing entries.\nCREATE OR REPLACE FUNCTION validate_journal_entry() RETURNS trigger LANGUAGE plpgsql AS $\nDECLARE entry_id_to_check uuid; posting_count integer; net bigint;\nBEGIN\n  entry_id_to_check := COALESCE(NEW.entry_id, OLD.entry_id);\n  SELECT count(*), COALESCE(sum(amount_minor),0) INTO posting_count,net\n  FROM journal_posting WHERE entry_id=entry_id_to_check;\n  IF posting_count < 2 OR net <> 0 THEN\n    RAISE EXCEPTION 'journal entry % must have at least two balanced postings', entry_id_to_check;\n  END IF;\n  RETURN NULL;\nEND $;\nCREATE CONSTRAINT TRIGGER journal_balance_after_write\n  AFTER INSERT OR UPDATE OR DELETE ON journal_posting\n  DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION validate_journal_entry();\n-- Migrations must REVOKE direct table writes and allow only post_journal() to\n-- insert both postings in one transaction; the trigger is a backstop.\n

CREATE TABLE damage_claim (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  commitment_id uuid NOT NULL REFERENCES commitment(id),
  before_inspection_id uuid REFERENCES inspection(id),
  after_inspection_id uuid REFERENCES inspection(id),
  state claim_state NOT NULL DEFAULT 'open',
  claimed_minor bigint NOT NULL CHECK (claimed_minor >= 0),
  currency char(3) NOT NULL,
  decision_reason text,
  opened_at timestamptz NOT NULL DEFAULT now(),
  resolved_at timestamptz
);
CREATE TABLE audit_event (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id uuid REFERENCES app_user(id),
  action text NOT NULL,
  subject_type text NOT NULL,
  subject_id uuid,
  reason text,
  request_id text,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  occurred_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX audit_subject_idx ON audit_event(subject_type,subject_id,occurred_at DESC);

-- RLS implementation notes:
-- 1. Enable and FORCE RLS on every tenant/user table in production migrations.
-- 2. Resolve user/organization from verified server auth, never client-supplied IDs.
-- 3. Public listing views expose only active, moderated listing fields; never
--    serial ciphertext/HMAC, owner PII, private inspections, risk or payout data.
-- 4. Owner policies limit unit/listing/commitment/claim access to owned units;
--    buyer policies limit order/commitment access to their own records.
-- 5. Operators have narrowly scoped roles with audited break-glass access.
-- 6. Worker/service roles may bypass RLS only for named jobs, with dedicated
--    credentials, least privilege, logging and routine policy tests.
-- 7. Keep audit/ledger append-only using privileges/triggers and external backups.

-- Cross-row ownership and state checks must be enforced in guarded transition
-- functions that lock Unit and read related rows, not in client code alone.
-- These functions enforce seller=unit.owner for owner_sale; the consignment
-- agreement/operator role for consigned_sale; buyer on order=commitment buyer;
-- claim inspections reference the same Unit; price currency consistency; and
-- verification/custody policy for each listing kind. A physically inspected
-- unit may remain in owner custody; an owned unit may be in warehouse custody.
CREATE TABLE api_idempotency (
  actor_id uuid NOT NULL REFERENCES app_user(id),
  route text NOT NULL,
  key text NOT NULL,
  request_digest bytea NOT NULL,
  response_status integer,
  response_body jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(actor_id,route,key)
);
-- A reused key with a different request_digest yields 409; same request
-- returns the stored response. Retain according to action-specific policy.
