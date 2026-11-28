# PharmMedian: Closed-Loop Drug Return Platform

Full-stack web application that tracks expired and returned pharmaceutical batches from pharmacy to certified destruction, with role-based access, a tamper-evident SHA-256 audit trail, fraud detection and an AI compliance moderator.

**Tech stack:** Python, FastAPI, SQLAlchemy, PostgreSQL, SQL, React, Vite, Tailwind CSS, JWT authentication, REST API, Google Gemini API, Twilio, Telegram Bot API, Git, GitHub

---

## Problem Statement

Expired and returned medicines can leak back into the supply chain, and destruction is often hard to prove. PharmMedian enforces a single, authoritative workflow for every batch so that each handoff, discrepancy and destruction is recorded, verified and auditable by a regulator.

## Key Features

- **Workflow state machine:** every batch moves through a fixed lifecycle, and invalid transitions are rejected.
  `ACTIVE → EXPIRED → RETURN_REQUESTED → PICKUP_CONFIRMED → RECEIVED_BY_DISTRIBUTOR → DISPUTED (if discrepancy) → RECEIVED_BY_MANUFACTURER → DESTRUCTION_SCHEDULED → DESTROYED → CERTIFICATE_VERIFIED → CLOSED`
- **Cryptographic audit chain:** each audit record stores the previous record's hash and its own SHA-256 hash. `POST /audit/verify` checks the chain for tampering.
- **Re-entry fraud detection:** flags scans of destroyed or closed batches without resetting their state.
- **AI compliance moderator:** Google Gemini analyses workflow events and assigns a risk level (LOW, MEDIUM, HIGH, CRITICAL), with a rule-based fallback engine.
- **Role-based access control (RBAC):** five roles (Pharmacy, Distributor, Manufacturer, Facility, Regulator), each with its own dashboard and permissions, secured with JWT and bcrypt password hashing.
- **Dispute handling:** quantity mismatches between declared and received units open a dispute that must be resolved.
- **Destruction certificates:** certificates are issued per destroyed batch and verified before a batch can be closed.
- **Evidence uploads:** photo evidence is attached to return requests.
- **Notifications and alerts:** in-app alerts plus Telegram and Twilio integrations.

## Architecture

```
React (Vite + Tailwind)  →  FastAPI REST API  →  SQLAlchemy ORM  →  PostgreSQL
                                   │
                                   ├── Workflow service (state machine)
                                   ├── Audit service (SHA-256 hash chain)
                                   ├── Fraud service (re-entry detection)
                                   └── Moderator (Gemini AI + rule engine)
```

## Database (SQL)

The database layer is PostgreSQL. The `sql/` folder holds the pure SQL version of the schema and queries.

| File | Purpose |
|------|---------|
| `sql/schema.sql` | Creates 13 tables with primary keys, foreign keys, CHECK constraints and indexes |
| `sql/queries.sql` | 11 queries using JOIN, LEFT JOIN, GROUP BY, subqueries, NOT EXISTS and window functions (LAG) |

**Tables:** users, medicines, batches, return_requests, handoffs, disputes, destruction_records, certificates, workflow_events, moderator_events, alerts, notifications, audit_log

**Example: expired batches with no return request**

```sql
SELECT b.batch_number, m.name AS medicine, b.expiry_date
FROM batches b
JOIN medicines m ON m.id = b.medicine_id
LEFT JOIN return_requests r ON r.batch_id = b.id
WHERE b.expiry_date < CURRENT_DATE AND r.id IS NULL;
```

**Example: detect a broken audit hash chain**

```sql
SELECT id, batch_id FROM (
  SELECT id, batch_id, previous_hash,
         LAG(current_hash) OVER (PARTITION BY batch_id ORDER BY id) AS expected_prev
  FROM audit_log
) t
WHERE expected_prev IS NOT NULL AND previous_hash <> expected_prev;
```

## Project Structure

```
pharma-chain/
├── backend/
│   ├── app/
│   │   ├── api/          # REST routes: auth, batches, returns, disputes, destruction,
│   │   │                 # certificates, audit, dashboard, evidence, reallocation, chatbot, telegram
│   │   ├── models/       # SQLAlchemy models and Pydantic schemas
│   │   ├── services/     # workflow, audit, fraud, notification, dashboard, reallocation
│   │   ├── moderator/    # Gemini agent, risk engine, prompts
│   │   ├── config.py, database.py, auth.py, main.py
│   ├── seed.py           # seeds the database with initial data
│   ├── requirements.txt
│   └── .env.example
├── frontend/             # React + Vite + Tailwind dashboards (5 roles)
├── sql/                  # schema.sql, queries.sql
└── README.md
```

## Getting Started

### Prerequisites
Python 3.11+, Node.js 18+, PostgreSQL

### Backend

```bash
cd backend
python -m venv venv
venv\Scripts\activate          # Windows
pip install -r requirements.txt
cp .env.example .env           # set DATABASE_URL and GEMINI_API_KEY
python seed.py
uvicorn app.main:app --reload --port 8000
```

### Frontend

```bash
cd frontend
npm install
npm run dev
```

Open http://localhost:5173. The API runs at http://localhost:8000 (interactive docs at `/docs`).

### SQL only

```bash
createdb pharmamedian
psql -d pharmamedian -f sql/schema.sql
psql -d pharmamedian -f sql/queries.sql
```

## Testing

Backend test scripts cover role-based access control, the audit chain, the full live workflow, the Gemini moderator and the Telegram lifecycle (`test_rbac.py`, `audit_test_suite.py`, `test_full_live_workflow.py`, `test_moderator_gemini.py`, `test_telegram_lifecycle.py`).

## Author

**Sudhan**, B.Tech, RMK Engineering College, Chennai
GitHub: [sudhangowtham](https://github.com/sudhangowtham)
