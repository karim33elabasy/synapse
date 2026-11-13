// Copy to config.js (git-ignored) next to index.html when you host the console, so it opens
// without asking for the connection. Both values are public (the publishable key is meant for
// browsers; every admin action is checked on the server).
window.SYNAPSE_ADMIN_CONFIG = {
  url: 'https://YOUR-PROJECT.supabase.co',
  key: 'YOUR-PUBLISHABLE-KEY',
};
