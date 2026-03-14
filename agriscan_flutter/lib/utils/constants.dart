class AppConstants {

  // ── AUTO URL — Teenon ke liye kaam karega ──────
  // Emulator use kar rahe ho? → 10.0.2.2:5000
  // Real phone?               → 172.20.10.2:5000
  // Chrome/Browser?           → localhost:5000

  // REAL PHONE ke liye yeh use karo:
  static const String backendUrl = 'http://172.20.10.2:5000';

  // Emulator ke liye comment out karo upar aur yeh uncomment:
  // static const String backendUrl = 'http://10.0.2.2:5000';

  // Chrome ke liye:
  // static const String backendUrl = 'http://localhost:5000';

  // ── ALL API KEYS ──────────────────────────────
  static const String roboflowKey =
      'rf_6mD59DdUZTavg16WJAEg9Ss1HfO2';
  static const String googleMapsKey =
      'AIzaSyCN6uId7lR5SicFnSL-s8cDqpMzuPAtRHo';
  static const String dataGovKey =
      '579b464db66ec23bdd000001cdd3946e44ce4aad7209ff7b23ac571b';
  static const String mandiResourceId =
      '35985678-0d79-46b4-9ed6-6f13308a1d24';
  static const String newsApiKey =
      'a291193a3ce44e9fbbfdf0c4a7e0e25d';

    // ── EXTERNAL APIS ─────────────────────────────
    static const String openMeteoUrl = 'https://api.open-meteo.com/v1/forecast';
    static const String newsApiUrl   = 'https://newsapi.org/v2/everything';
    static const String mandiApiUrl  = 'https://api.data.gov.in/resource/35985678-0d79-46b4-9ed6-6f13308a1d24';
    static const String mySchemeUrl  = 'https://api.myscheme.gov.in/search/v4/schemes';
}
