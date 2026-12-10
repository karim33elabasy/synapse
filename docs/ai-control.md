# AI control (admin console)

Two panels in `admin/index.html`, backed by `platform-admin` (`ai_control.ts`) and migration `20270607010000_platform_ai_control.sql`.

## Website assistant (Bo): "Website assistant (Bo)"
- Instructions: greeting, personality, always / never rules, four toggles (visitor's language, offer a demo, collect leads, emoji), Core facts (the old knowledge text). Platform rules (automated disclosure, no prices / guarantees / medical or legal advice, no competitors, injection guard, answer only from knowledge) are read-only, always in the prompt and placed after the owner's text (`_shared/bo.ts`).
- Parameters: model (dropdown of the project's Gemini models), creativity (0 to 1.2), reply length (Short 300 / Normal 800 / Detailed 1500 tokens or exact), messages remembered, daily cap, per-conversation cap, per-minute rate, on/off.
- Knowledge files: PDF (read by the model, as in the clinics' knowledge base), DOCX (fflate), TXT / MD / CSV, or a public https page (fetched, markup removed, SSRF-checked). The text is kept in `site_chat_files`; the original goes to Cloudflare R2 under `platform/site-chat-knowledge/<id>/` through the Worker route `/_internal/kb/put|delete` (`sites/worker/kb.ts`, same short-lived token as the purge routes). If the Worker route is not deployed the upload still works as text only and the console says so. Enabled files go into the prompt whole up to 48 000 characters; above that the pieces that share the most words with the visitor's message are used.
- History: every save is a row in `platform_ai_versions` (who, when, note) and can be restored (a restore is a new version). Try it: `bo_try` builds the same prompt (optionally from the unsaved form) and calls the model; nothing is stored.
- `site-chat` reads settings and files with a 30 s cache; `GET site-chat` returns `{enabled, greeting}` for the widget.

## Clinic AI control: "Clinic AI control"
- Master switch (`platform_settings.ai_agent.enabled`, already honoured by `ai_agent_gate`), read-only safety rules, editable platform guidance (added to every clinic's prompt before the clinic's own instructions), model / creativity / reply length for every clinic, defaults for new clinics (working-hours mode, hand-over after N unanswered questions, auto pause, tone, dialect) applied by a trigger on first insert of `ai_agent_settings`, monthly and daily quotas.
- Per clinic (`ai_agent_clinic_override`): platform off switch with a reason, model, creativity, reply length, quota; the list shows the clinic's own on/off, usage, quota, cost and the last error. `ai-agent` reads `ai_agent_platform_for(org)` on every reply; `ai_agent_gate` answers `off` for a switched-off clinic and `daily_cap` past the daily reply limit.
- Try it: `agent_try` -> `ai-agent` action `platform_test` (platform admin only): same pipeline, bookings are dry runs, nothing is sent to Meta.
