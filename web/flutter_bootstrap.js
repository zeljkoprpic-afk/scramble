{{flutter_js}}
{{flutter_build_config}}

// Offline caching pokriva vlastiti service worker (web/sw.js). Flutterov
// ugrađeni service worker je deprecated, pa ga ovdje ne registriramo.
_flutter.loader.load();
