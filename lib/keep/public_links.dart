// Non-sensitive public URLs — safe to ship as plaintext because they
// also appear inside the in-app game menu (Privacy / Support pages).
// Encoding them would look artificial in a static-analysis scan.

const String publicHomeSite = 'https://dropdelluxe.com';
const String publicPrivacyPolicy = 'https://dropdelluxe.com/privacy-policy.html';
const String publicSupportPage = 'https://dropdelluxe.com/support.html';
