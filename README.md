# Smile Talent Pool Builder

Builds and maintains role-wise talent pipelines, so sourced candidates can be reused for future or recurring openings.

One page (`index.html`), no build step. Data lives in Supabase and is shared live between recruiters.

## What it does

- **Dashboard:** follow-ups that are due, active roles, recently sourced candidates, pipeline by role, response rates.
- **Company context:** stored once and used in matching, Boolean strings and outreach drafts.
- **Roles:** job description analysis that fills in must-have and preferred skills, the experience range and keywords. Also generates Boolean and X-ray search strings.
- **AI matching:** an explainable score for every candidate and role, split into six weighted factors with the points earned and lost on each.
  - Must-have skills 40%, preferred skills 15%, experience 20%, domain 10%, title 10%, location 5%.
  - Candidates scoring under the threshold (65% by default) can't be added to that role's tracker.
- **Talent pool:** upload PDF, DOCX or TXT resumes in bulk and review the parsed fields before saving. Search and filters, duplicate detection on email, phone and profile URL, and merging.
- **Outreach & follow-ups:** message drafts, a contact log, next follow-up dates and communication history. Nothing is sent automatically.

## Setup

1. **Database.** In the Supabase dashboard, open **SQL Editor** and run [`supabase/schema.sql`](supabase/schema.sql). This creates:
   - the `tp_company`, `tp_roles`, `tp_candidates` and `tp_team` tables
   - a `tp_applications` reporting view
   - row-level security, and realtime for live updates
2. **Team list.** Add each recruiter's email (in lowercase) to the team list:
   ```sql
   insert into public.tp_team (email) values ('recruiter@yourcompany.com');
   ```
   Only signed-in users on this list can read or change any data.
3. **Sign-in links.** Under **Authentication → URL Configuration**, add the site address (for example `https://<user>.github.io/Talent-Pool-Builder/`) to **Redirect URLs**.
4. **Hosting.** Serve `index.html` from GitHub Pages or any static host.

The publishable key in `index.html` is meant to be public. Row-level security is what protects the data. Never put the secret key or an access token in this repository.

### Email limits

Supabase's built-in email service sends only a few sign-in emails per hour. For a team, add your own SMTP server under **Authentication → Emails**.

## Data model

Each record is a JSON document in a `data` column. Generated columns (`name`, `title`, `status`, `email`, …) and the `tp_applications` view make the data easy to query in SQL.
