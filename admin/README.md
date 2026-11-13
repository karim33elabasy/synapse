# SYNAPSE Control Center

The web console for platform admins (see `specs/admin-console/plan.md`).

## Use it

1. Open `index.html` in a browser (double-click works), or host the folder (below).
2. First time only: paste the Supabase project URL and the publishable key
   (Supabase › Project Settings › API Keys). They are public values and stay in that browser.
3. Sign in with your platform-admin email and password.

## Host it (free)

Supabase cannot serve web pages on its own domain, so host this folder on a static host:

- **Netlify:** app.netlify.com › Add new site › Deploy manually › drag the `admin` folder.
- **Cloudflare Pages:** dash.cloudflare.com › Workers & Pages › Create › Pages › Upload assets ›
  drag the `admin` folder.

Optional: copy `config.example.js` to `config.js` with your URL and key before uploading, so the
page does not ask for them.
