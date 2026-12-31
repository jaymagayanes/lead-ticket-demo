# Lead and Ticket Workflow

Sorts leads and support tickets, and waits for a person before any risky action.

## Demo

**1. A message comes in**

<img width="1102" height="152" alt="image" src="https://github.com/user-attachments/assets/fff8a63f-2b2e-4833-b893-7460cbd932eb" />


**Duplicates are blocked**

<img width="956" height="135" alt="image" src="https://github.com/user-attachments/assets/3f8d6485-175d-455a-ae40-c5118b394158" />


**Bad input is rejected**

<img width="1042" height="134" alt="image" src="https://github.com/user-attachments/assets/754fe540-f3d8-472b-875a-cea4c367c323" />


**2. Rules sort it and Supabase saves it**

<img width="606" height="350" alt="image" src="https://github.com/user-attachments/assets/cc76c772-b6bd-41ae-b928-d37f0e7530c6" />


**3. Risky requests wait for a person**

<img width="956" height="483" alt="image" src="https://github.com/user-attachments/assets/7ea5800a-81be-437b-b77e-6089955d63b3" />


**4. The decision is saved**

<img width="578" height="197" alt="image" src="https://github.com/user-attachments/assets/3c4dbbaa-5c36-4fe4-b23c-b27bb87c6a9b" />


**5. Each change is logged**

<img width="808" height="310" alt="image" src="https://github.com/user-attachments/assets/fbec58a0-6ff4-46ba-9a68-e73562286cd1" />


**6. The full workflow in n8n**

<img width="1750" height="392" alt="image" src="https://github.com/user-attachments/assets/4001a0a5-2cab-446c-9484-8a7a6960c4a8" />


**7. A separate workflow reports errors**

<img width="1119" height="227" alt="image" src="https://github.com/user-attachments/assets/00aceacf-edbb-419b-b90e-77e63722e031" />


**8. Unanswered approvals time out**

<img width="756" height="196" alt="image" src="https://github.com/user-attachments/assets/b70e6ace-958e-426a-997f-230b96f0e0c6" />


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
