-- PharmMedian schema (PostgreSQL), derived from backend/app/models/schemas.py
DROP TABLE IF EXISTS audit_log, notifications, alerts, moderator_events, workflow_events,
  certificates, destruction_records, disputes, handoffs, return_requests,
  batches, medicines, users CASCADE;

CREATE TABLE users (
  id SERIAL PRIMARY KEY,
  username VARCHAR(100) UNIQUE NOT NULL,
  email VARCHAR(255) UNIQUE NOT NULL,
  hashed_password VARCHAR(255) NOT NULL,
  role VARCHAR(20) NOT NULL CHECK (role IN
    ('PHARMACY','DISTRIBUTOR','MANUFACTURER','FACILITY','REGULATOR')),
  organization_name VARCHAR(255) NOT NULL
);

CREATE TABLE medicines (
  id SERIAL PRIMARY KEY,
  name VARCHAR(255) NOT NULL,
  manufacturer_id INT NOT NULL REFERENCES users(id),
  brand_name VARCHAR(255),
  generic_name VARCHAR(255),
  strength VARCHAR(100),
  dosage_form VARCHAR(100),
  route_of_administration VARCHAR(100),
  composition TEXT,
  pack_size VARCHAR(50),
  storage_conditions VARCHAR(255),
  mrp NUMERIC(10,2),
  prescription_required BOOLEAN DEFAULT FALSE,
  manufacturing_date DATE
);

CREATE TABLE batches (
  id SERIAL PRIMARY KEY,
  batch_number VARCHAR(100) UNIQUE NOT NULL,
  medicine_id INT NOT NULL REFERENCES medicines(id),
  quantity INT NOT NULL CHECK (quantity >= 0),
  expiry_date DATE NOT NULL,
  current_status VARCHAR(30) NOT NULL DEFAULT 'ACTIVE' CHECK (current_status IN
    ('ACTIVE','EXPIRED','RETURN_REQUESTED','PICKUP_CONFIRMED','RECEIVED_BY_DISTRIBUTOR',
     'DISPUTED','RECEIVED_BY_MANUFACTURER','DESTRUCTION_SCHEDULED','DESTROYED',
     'CERTIFICATE_VERIFIED','CLOSED')),
  current_location VARCHAR(255),
  reverse_chain_flag BOOLEAN DEFAULT FALSE,
  destruction_status VARCHAR(50)
);

CREATE TABLE return_requests (
  id SERIAL PRIMARY KEY,
  batch_id INT NOT NULL REFERENCES batches(id),
  declared_quantity INT NOT NULL,
  distributor_id INT NOT NULL REFERENCES users(id),
  status VARCHAR(50) NOT NULL DEFAULT 'PENDING',
  evidence_id VARCHAR(100),
  evidence_url VARCHAR(255)
);

CREATE TABLE handoffs (
  id SERIAL PRIMARY KEY,
  batch_id INT NOT NULL REFERENCES batches(id),
  from_role VARCHAR(20) NOT NULL,
  to_role VARCHAR(20) NOT NULL,
  received_quantity INT,
  discrepancy_flag BOOLEAN DEFAULT FALSE
);

CREATE TABLE disputes (
  id SERIAL PRIMARY KEY,
  batch_id INT NOT NULL REFERENCES batches(id),
  declared_qty INT NOT NULL,
  received_qty INT NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','RESOLVED')),
  resolution_notes TEXT
);

CREATE TABLE destruction_records (
  id SERIAL PRIMARY KEY,
  batch_id INT NOT NULL REFERENCES batches(id),
  facility_id INT NOT NULL REFERENCES users(id),
  quantity_destroyed INT NOT NULL,
  timestamp TIMESTAMP DEFAULT NOW()
);

CREATE TABLE certificates (
  id SERIAL PRIMARY KEY,
  certificate_number VARCHAR(100) UNIQUE NOT NULL,
  batch_id INT NOT NULL REFERENCES batches(id),
  facility_id INT NOT NULL REFERENCES users(id),
  quantity INT NOT NULL,
  issued_date DATE DEFAULT CURRENT_DATE,
  is_verified BOOLEAN DEFAULT FALSE
);

CREATE TABLE workflow_events (
  id SERIAL PRIMARY KEY,
  batch_id INT NOT NULL REFERENCES batches(id),
  actor_id INT NOT NULL REFERENCES users(id),
  event_type VARCHAR(100) NOT NULL,
  from_status VARCHAR(50),
  to_status VARCHAR(50),
  data TEXT,
  created_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE moderator_events (
  id SERIAL PRIMARY KEY,
  workflow_event_id INT UNIQUE NOT NULL REFERENCES workflow_events(id),
  batch_id INT NOT NULL REFERENCES batches(id),
  risk_level VARCHAR(20) NOT NULL,
  analysis TEXT,
  recommended_action TEXT,
  message TEXT
);

CREATE TABLE alerts (
  id SERIAL PRIMARY KEY,
  batch_id INT NOT NULL REFERENCES batches(id),
  severity VARCHAR(20) NOT NULL CHECK (severity IN ('LOW','MEDIUM','HIGH','CRITICAL')),
  title VARCHAR(255) NOT NULL,
  description TEXT,
  is_acknowledged BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE notifications (
  id SERIAL PRIMARY KEY,
  user_id INT NOT NULL REFERENCES users(id),
  title VARCHAR(255) NOT NULL,
  message TEXT,
  read_status BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE audit_log (
  id SERIAL PRIMARY KEY,
  batch_id INT NOT NULL REFERENCES batches(id),
  actor_id INT NOT NULL REFERENCES users(id),
  action VARCHAR(100) NOT NULL,
  event_data TEXT,
  timestamp TIMESTAMP DEFAULT NOW(),
  previous_hash VARCHAR(64) NOT NULL,
  current_hash VARCHAR(64) NOT NULL
);

CREATE INDEX idx_batches_status ON batches(current_status);
CREATE INDEX idx_batches_expiry ON batches(expiry_date);
CREATE INDEX idx_audit_batch ON audit_log(batch_id);
CREATE INDEX idx_events_batch ON workflow_events(batch_id);
