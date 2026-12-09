# BondX as a Meta Tech Provider — owner checklist (specs/028)

Everything in the code is ready; it starts working the moment the values below are saved. Nothing here needs a
redeploy.

## 1. Meta app (developers.facebook.com)

1. App type **Business**, owned by the BondX Business Portfolio (verified business).
2. Products: **WhatsApp**, **Facebook Login for Business**, **Messenger**, **Instagram** (Instagram API with Facebook
   Login), **Webhooks**.
3. App settings › Basic: privacy policy URL, terms URL, app icon, category, **Data deletion request URL** and
   **Deauthorize callback URL** (copy both from the admin console › Meta & AI agent).
4. App domains: `app.bondxtech.com`. Facebook Login for Business › Settings › Allowed domains for the JavaScript SDK:
   `https://app.bondxtech.com`; Valid OAuth redirect URIs: `https://app.bondxtech.com/meta/connect.html`.
5. WhatsApp › Embedded Signup: create a **configuration** (Login for Business › Configurations › "WhatsApp Embedded
   Signup", token type *System-user access token*, permissions `whatsapp_business_management`,
   `whatsapp_business_messaging`, `business_management`). Copy its **configuration id**.
6. Optional second configuration for Pages and Instagram (permissions below). If one configuration covers everything,
   leave the second id empty.

## 2. Webhooks (one address for every clinic)

In Webhooks, subscribe the objects **WhatsApp Business Account**, **Page** and **Instagram** with:

- Callback URL: `https://cusbnavrvygblecvqlcj.supabase.co/functions/v1/meta-webhook`
- Verify token: shown in the admin console (generated once, kept in Vault `meta_verify_token`).
- Fields: WhatsApp `messages`, `message_template_status_update`, `phone_number_quality_update`, `account_update`;
  Page `messages`, `messaging_postbacks`, `message_deliveries`, `message_reads`, `messaging_referrals`, `feed`;
  Instagram `messages`, `comments`, `messaging_seen`.

Each clinic's own WABA and Page are subscribed automatically when the clinic connects.

## 3. BondX settings (admin console › Meta & AI agent)

| Field | Where it comes from |
|---|---|
| App id | App settings › Basic |
| Embedded Signup configuration id | step 1.5 |
| Facebook Login for Business configuration id | step 1.6 (optional) |
| Graph API version | the app's version, e.g. `v26.0` |
| App secret | App settings › Basic › App secret (saved to Vault; or Edge secret `META_APP_SECRET`) |

AI agent: models, prices (USD per 1M tokens, from Google's price list), default monthly quota, test-chat limit and the
global kill switch are on the same page. The Gemini key is the existing one (Engine and spend).

Optional Edge secrets for knowledge-base originals: `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`,
`R2_BUCKET` (without them only the extracted text is kept).

## 4. App Review (permissions and the screen that shows each one)

| Permission / feature | Screen to record |
|---|---|
| `whatsapp_business_management`, `business_management` | Settings › Channels › Connect with Meta (Embedded Signup), health card |
| `whatsapp_business_messaging` | Inbox: reply to a WhatsApp customer; AI agent reply; template outside 24 h |
| `pages_show_list`, `pages_manage_metadata` | Connect: choosing the Page; webhook subscription; health card |
| `pages_messaging` | Inbox: reply on Messenger; AI agent reply |
| `instagram_basic`, `instagram_manage_messages` | Inbox: reply on Instagram |
| `pages_read_engagement`, `pages_read_user_content`, `pages_manage_engagement` | Comments page: list, reply, hide, delete |
| `instagram_manage_comments` | Comments page on an Instagram post |
| Human Agent (`human_agent` feature) | Inbox reply after 24 h on Messenger (Settings › Messages switch) |
| `ads_read`, `ads_management` | Ads screens (owned by the ads workstream) |

Screencast script (one per permission, 1–2 minutes, English UI):
1. Sign in as a clinic owner → Settings › Channels → **Connect with Meta** → Meta's window → choose WABA/number, Page,
   Instagram → back in the app the three cards show **Connected**.
2. From a test phone send "Hello" on WhatsApp → the Inbox shows it → reply by hand → the phone receives it.
3. Settings › AI agent → switch on → send "How much is a cleaning?" → the automated answer arrives, starting with the
   disclosure that it is an automated assistant; type "I want to talk to a person" → hand-over message, the
   conversation shows *Waiting for you* in the Inbox.
4. Comment on a test post → Settings › Comments → **Reply** and **Private message** → both visible on Facebook;
   **Hide** → hidden on Facebook.
5. Settings › Channels → **Disconnect** → card shows *Not connected*; Meta's app list no longer shows BondX.

Test users: add the reviewers' test accounts as app testers and as admins of a test Page and a test WABA.

## 5. Test the setup (before App Review)

1. Admin console › Meta & AI agent: save app id, configuration id, secret. In Meta, verify the webhook (step 2): Meta
   answers "Verified".
2. With a test clinic: Settings › Channels › Connect → finish → the card shows the number and quality; **Check now**
   updates *Last checked*.
3. Send a WhatsApp message to the number → *Last message received* updates; the Inbox shows it.
4. Settings › AI agent › **Try the agent**: ask about prices, doctors, a booking; then switch the agent on and repeat
   from the phone.
5. Admin console usage table shows the replies, tokens and cost.

## 6. What happens when something breaks

- Token expired / permission removed: the channel card turns red with the reason and **Connect again**; the daily
  health check (03:10 UTC) and every failed send find it.
- A webhook event that cannot be routed or stored is kept and retried (1 min, 5 min, 30 min, 2 h, 12 h), then shows
  as a problem on the Channels page.
- AI provider down: replies retry (30 s, 2 min, 10 min); after that the conversation goes to the team.
- Quota reached: the AI stops, conversations go to the team, the owner sees it on the Usage tab; raising the quota in
  the console lifts the stop at once.

## 7. Owner steps still open

- Apply `supabase/migrations/20270531019900_meta_platform_destructive.sql` once (adds `messenger` / `instagram` to
  `appointments.source`; housekeeping). Not required for anything to work.
- Publish the admin console (`tool/publish_admin.sh`).
- Publish the web build so `https://app.bondxtech.com/meta/connect.html` and `/meta/deletion.html` exist.
