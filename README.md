# Venue Booking Automation — n8n + Claude

An AI-assisted booking pipeline for an independent cultural centre.

Artists, collectives and companies apply through a form. Claude reviews each request against the venue's spaces, gear, rates, rules and calendar, then scores programming fit, flags clashes and gaps, estimates a price and drafts three replies. The programmer gets one Telegram card and decides with a single tap. The rest happens on its own: the applicant gets the right email, the HubSpot deal moves stage, and approved events land in Google Calendar.

**What it saves:** a programmer at a small venue spends hours a week reading vague requests, checking the calendar, quoting prices and writing replies. This cuts each request to about 30 seconds of human attention.

```
Form ─▶ venue config (Sheet) ─▶ calendar window ─▶ Claude triage (JSON)
     ─▶ Postgres ─▶ HubSpot contact + deal ─▶ Telegram card [Approve | Decline | Ask]
                                                        │
Telegram tap ─▶ guard (programmer only, not decided yet) ─▶ Gmail reply ─▶ Postgres status
             ─▶ HubSpot stage ─▶ (approve) Google Calendar event ─▶ card updated with outcome
```

## Stack
n8n (self-hosted, Docker) · Postgres · Claude API · Google Sheets · Google Calendar · Gmail · HubSpot CRM · Telegram Bot API · Cloudflare Tunnel

## Design choices
- **Human in the loop.** The AI recommends and drafts; a person decides. Nothing reaches an applicant without a tap.
- **Structured output with a safe fallback.** The model must return strict JSON. If parsing fails, the booking falls back to "ask" so it's never silently lost.
- **Venue knowledge lives in a Sheet.** Staff update rates, gear or rules without touching the workflow.
- **Idempotent decisions.** A second tap on an already-decided booking is rejected, and only the programmer's Telegram account can decide.
- **CRM failures don't block the pipeline.** HubSpot calls continue on error; Postgres stays the source of truth.

---

## Setup (about 1 hour)

### 1. Start the stack
```bash
cp .env.example .env          # set POSTGRES_PASSWORD and N8N_ENCRYPTION_KEY (openssl rand -hex 32)
docker compose --profile tunnel up -d
docker compose logs tunnel | grep trycloudflare.com
# put that https URL into WEBHOOK_URL in .env, then:
docker compose up -d n8n
```
Open http://localhost:5678 and create the owner account.

The `venue.bookings` table is created automatically on a fresh database. If Postgres was already running before you added `db/init.sql`:
```bash
docker compose exec -T postgres psql -U n8n -d n8n < db/init.sql
```

### 2. Outside accounts
| What | How |
|---|---|
| **Venue Sheet** | Import `venue-config.csv` into Google Sheets → File → Share → Publish to web → the sheet as **CSV** → copy the URL |
| **Calendar** | Create a `Venue bookings` calendar; Settings → copy the **Calendar ID**. Add 3–4 fake events in the next 2 months |
| **Telegram** | @BotFather → `/newbot` → token. Message @userinfobot to get your chat ID. Send your bot one message |
| **HubSpot** | Free account → Settings → Integrations → Private apps → scopes `crm.objects.contacts.read/write`, `crm.objects.deals.read/write` → token |
| **Anthropic** | console.anthropic.com → API key |
| **Google OAuth** | Google Cloud → new project → enable Calendar API + Gmail API → OAuth consent screen (External, add yourself as test user) → OAuth client (Web), redirect URI copied from n8n's credential screen |

### 3. n8n credentials (names must match)
| Credential name | Type | Values |
|---|---|---|
| `Venue Postgres` | Postgres | host `postgres`, db/user/password from `.env`, port 5432 |
| `Anthropic key` | Header Auth | name `x-api-key`, value = your API key |
| `HubSpot token` | Header Auth | name `Authorization`, value `Bearer pat-...` |
| `Telegram bot` | Telegram API | bot token |
| `Google Calendar` | Google Calendar OAuth2 | client ID + secret |
| `Gmail` | Gmail OAuth2 | same client ID + secret |

### 4. Import and configure
1. Import `workflows/01-intake-triage.json` and `workflows/02-decision.json` (Workflows → Import from file).
2. In **both** workflows, open the **Config** node and fill in `programmer_chat_id`, `calendar_id` and `venue_csv_url`.
3. Open each node with a credential and pick the credential from the dropdown if it isn't linked.
4. Activate both workflows. The form's production URL is on the **Booking form** node.

HubSpot uses the default sales pipeline, with stages mapped in Config (new → appointment scheduled, waiting → qualified, confirmed → closed won, declined → closed lost). Swap in a custom pipeline's IDs any time.

### 5. Test with these four applications
1. **Strong fit, free date** — modular synth night, Main hall, Friday, 180 people → expect *approve*
2. **Corporate product launch** on a date you already booked → expect *decline*, with an alternative
3. **Vague workshop** — no headcount, "sometime in spring" → expect *ask*
4. **Club night for 350 on a Wednesday until 04:00** → capacity + curfew flags

## Roadmap (Phase 2)
- FAQ chat bot on the venue website (n8n Chat Trigger + Claude, answers from the same Sheet, hands off to the form)
- Automatic follow-ups: reminder if the applicant doesn't reply in 3 days, tech briefing 7 days before the event, thank-you + feedback after
- WhatsApp / SMS channel for applicants (WhatsApp dominates in Latin America and Europe; SMS in North America)
- Weekly digest: requests received, approval rate, revenue pipeline
