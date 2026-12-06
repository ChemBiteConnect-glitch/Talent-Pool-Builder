# Talent Pool

Builds and maintains role-wise talent pipelines, so sourced candidates can be reused for future or recurring openings.

One page (`index.html`), no build step. Data lives in Supabase and is shared live between recruiters.

## What it does

- **Dashboard:** follow-ups that are due, active roles, recently sourced candidates, pipeline by role, response rates.
- **Company context:** name, website, description, locations and culture, stored once and used in matching, Boolean strings and outreach drafts.
- **Roles:** job description analysis that fills in must-have and preferred skills, the experience range and keywords. Also generates Boolean and X-ray search strings.
- **AI matching:** an explainable score for every candidate and role, split into six weighted factors with the points earned and lost on each.
  - Must-have skills 40%, preferred skills 15%, experience 20%, domain 10%, title 10%, location 5%.
  - Candidates scoring under the threshold (65% by default) can't be added to that role's tracker.
- **Talent pool:** upload PDF, DOCX or TXT resumes in bulk and review the parsed fields before saving. Search and filters, duplicate detection on email, phone and profile URL, and merging. **Recruiters:** each role has an assigned recruiter (Rohan, Anjali, Anita or Sonali; edit `RECRUITERS` in `index.html` to change the list). "Viewing as" in the sidebar shows one recruiter's positions, pipelines and follow-ups; the candidate database stays shared. The choice is remembered per browser. **Download Excel** (Dashboard or Talent pool) exports every candidate, plus a sheet of role pipelines. Resume files are stored in a private Supabase Storage bucket and attached to each profile, where you can view, download, replace or remove them.
- **Outreach & follow-ups:** message drafts, a contact log, next follow-up dates and communication history. Nothing is sent automatically.

## Setup

1. **Database.** In the Supabase dashboard, open **SQL Editor** and run [`supabase/schema.sql`](supabase/schema.sql). This creates:
   - the `tp_company`, `tp_roles` and `tp_candidates` tables
   - a `tp_applications` reporting view
   - open access rules, and realtime for live updates
   - a private `resumes` storage bucket for resume files (10 MB limit, PDF/DOCX/DOC/TXT)
2. **Hosting.** It's a static site with no build step. On Vercel, import this repository and click **Deploy**. Leave everything as it is: no environment variables needed, framework preset "Other". `vercel.json` already sets this up. Every push to `main` redeploys. GitHub Pages works too.

The Supabase connection is in [`config.js`](config.js). To point the app at a different Supabase project, change the URL and publishable key there.

**There is no sign-in.** Anyone who has the page address can read, edit and delete every candidate record. To restrict access later, add Supabase Auth and tighten the policies in `schema.sql`.

The publishable key in `index.html` is meant to be public. Never put the secret key or an access token in this repository.

## AI (optional helpers)

The buttons marked AI call the Supabase Edge Function [`supabase/functions/ai`](supabase/functions/ai/index.ts). It forwards requests to OpenRouter (model `google/gemini-3.8-flash`, which you can change with the `AI_MODEL` secret).

- The OpenRouter key is stored only as the Supabase secret `OPENROUTER_API_KEY`. It is never in this repository or the page.
- The function only answers requests from this app's GitHub Pages and Vercel addresses.
- Matching scores never depend on AI: they are always the explainable rule-based score. AI only helps read JDs and resumes, explain matches and draft messages, and you review everything before it is saved or sent.
- To turn AI off, set `AI: false` in `config.js`.

To redeploy the function: `supabase functions deploy ai --no-verify-jwt`, then `supabase secrets set OPENROUTER_API_KEY=...`.

## Data model

Each record is a JSON document in a `data` column. Generated columns (`name`, `title`, `status`, `email`, …) and the `tp_applications` view make the data easy to query in SQL.
