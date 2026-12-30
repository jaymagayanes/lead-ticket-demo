# Lead and Ticket Workflow

Sorts leads and support tickets, and waits for a person before any risky action.

## Demo

**1. A message comes in**

PASTE 1: terminal showing 200

**Duplicates are blocked**

PASTE 2: terminal showing 409

**Bad input is rejected**

PASTE 3: terminal showing 400

**2. Rules sort it and Supabase saves it**

PASTE 4: inbox_items rows

**3. Risky requests wait for a person**

PASTE 5: Gmail approval email

**4. The decision is saved**

PASTE 6: the row after approval

**5. Each change is logged**

PASTE 7: audit_logs rows

**6. The full workflow in n8n**

PASTE 8: main workflow

**7. A separate workflow reports errors**

PASTE 9: error workflow

**8. Unanswered approvals time out**

PASTE 10: sweep workflow

## Flow

```mermaid
flowchart LR
  A[Form data] --> B[Check input] --> C[Rules] --> D[(Save)]
  D -->|Unclear| E[AI sorts it] --> F{Risky?}
  D -->|Clear| F
  F -->|No| G[Done]
  F -->|Yes| H[Email approval] --> I[Simulated action or stop]
```

## Details

```mermaid
flowchart TD
  W[Webhook, header auth] --> V[Validate Input]
  V -->|invalid| R400[400]
  V --> AR[Apply Rules + dedupe_key]
  AR --> S[(inbox_items insert)]
  S -->|duplicate| R409[409] --> L1[(audit_logs)]
  S -->|other error| R500[500] --> EW[Error workflow]
  S -->|ok| L2[(audit_logs)]
  S -->|ok| U{Unclear?}
  U -->|yes| GM[Gemini API] --> P[Parse or fallback] --> S2[(inbox_items update)]
  S2 -->|error| R500
  S2 --> L3[(audit_logs)]
  S2 --> Q{Needs approval?}
  U -->|no| Q
  Q -->|no| R200[200]
  Q -->|yes| R202[202] --> L4[(audit_logs)] --> GA[Gmail send and wait]
  GA -->|approve, reject, error| S3[(inbox_items update)] --> L5[(audit_logs)]
  S3 -->|error| EW
  T[Daily sweep] -->|pending over 25h| TO[(Timed out + audit_logs)]
  EW --> L6[(audit_logs)] --> M[Alert email]
```

## Tools

| Tool | What it does here | Why it was picked |
|---|---|---|
| n8n Cloud | Webhook, rules, approval, errors | Visual, built-in retries |
| Supabase | Stores items and audit logs | Free Postgres with Row Level Security |
| Gemini API (gemini-3.5-flash-lite) | Sorts unclear messages | Returns structured JSON |
| Gmail | Approval and alert emails | Has send and wait for response |

## How to run

1. Run `schema.sql` in the Supabase SQL Editor.
2. Import `error-workflow.json`, `workflow.json` and `sweep-workflow.json` into n8n.
3. Add credentials in n8n: Header Auth (`x-webhook-secret`), Supabase (secret key), Gemini (header `x-goog-api-key`), Gmail OAuth2.
4. Replace `YOUR_ALERT_EMAIL@example.com` in both places.
5. In the main and sweep workflow settings, set the error workflow.
6. Publish all three.
7. Send the fake data in `sample-data/test-cases.json`:

```bash
curl -i -X POST "YOUR_WEBHOOK_URL" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: YOUR_TEST_SECRET" \
  -d '{"name":"Alex Fake","email":"alex.fake@example.com","message":"Interested in pricing for our team"}'
```

## Limits and next steps

- Risky actions are simulated. Nothing real runs.
- Keyword rules can miss wording. A message that matches Lead or Ticket skips the AI. Next: add more test messages.
- The same email and message is blocked forever. Next: add a time window.
- A retried insert that already saved can return 409.
- The sweep runs once a day, so a timeout can show up to a day late.
- No rate limit on the webhook.
