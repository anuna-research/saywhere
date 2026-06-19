# SayWhere Web Application

A lightweight, static web application for encoding/decoding SayWhere phrases and visualizing locations on a map.

## Features

- **Hierarchical Encoding**: Convert coordinates to 1-6 word phrases with varying precision
- **Interactive Decoding**: Paste or type phrases to see locations instantly
- **Live Map Visualization**: Click-to-encode, marker placement, bounding boxes
- **URL Sharing**: Clean, memorable URLs for sharing locations (e.g., `/word1/word2/word3`)
- **QR hand-off**: a QR button on results shows a scannable code — "SayWhere" (the share link) or "Map (geo:)", an [RFC 5870](https://www.rfc-editor.org/rfc/rfc5870) `geo:` URI (vendor-neutral, carries altitude) so the scanner's phone opens it in whatever map app they use — e.g. show a taxi driver. (Android handles `geo:` natively; iOS does not.) "Open in" links go to Google/Apple/OSM — to the **location** for a single place, or **directions** A→B in Route mode. QR is generated client-side (no third-party API), lazy-loaded only when opened
- **Address Search**: type a place or address to geocode it (via OpenStreetMap Nominatim) and turn it into a phrase; you can also paste a `lat, lon` pair (e.g. from Google Maps) into the search box or the Latitude field. Search-on-submit, biased to the current view, throttled and cached per Nominatim policy. Note: address queries are sent to OSM — encoding/decoding itself stays in the browser
- **Nearest Address**: expand "Coordinates & details" on a result and the nearest street address is reverse-geocoded into an Address row (via Nominatim; the coordinate is sent to OSM only when you open the section)
- **Geolocation Support**: "Use My Location" button for quick encoding
- **Basic Wayfinding**: "Directions" shows live distance + compass bearing from your location to the shown place. On phones with a compass (DeviceOrientation), the direction arrow points relative to where you're facing (falling back to north-relative otherwise). The "Route" tab does the same between two endpoints — each can be a SayWhere phrase or one of your saved labels (typeahead) — straight line, no GPS, with a line on the map
- **Saved Locations**: "Save" a place to a local favourites list (stored only on this device via localStorage), with an optional label; browse, open, rename, and remove them in the "Saved" tab. The search box also acts as a typeahead over saved labels — start typing a label to jump straight to it (no network)
- **Offline Maps**: "Cache area" caches a phrase's area (via the Cache Storage API) so it works without a connection. Detail scales to area size under a fixed tile budget — a small (5–6 word) area saves full street detail (z18), a coarse (1–2 word) area saves a regional overview — so *any* phrase is saveable. Stops at z18 (OSM's deepest real detail; z19 is upscaled), throttled to 2 download threads to respect [OSM's tile usage policy](https://operations.osmfoundation.org/policies/tiles/). Tiles you pan over are cached too, and the marker pin is an inline SVG (no CDN image). "Clear offline maps" empties the cache
- **Contextual Zoom**: smooth fly-to that speeds up when the new place shares more leading words with the last one (i.e. is nearer)
- **Optional Altitude**: Support for vertical positioning (floors, elevation)
- **Privacy-Preserving**: 100% client-side processing, no data transmission
- **Mobile Responsive**: Works on all devices with touch-friendly controls
- **Accessibility**: WCAG 2.2 AA compliant with keyboard navigation

## Technology Stack

- **No Framework, No Build Step**: A single hand-authored `index.html` (inline CSS) plus one consolidated `js/app.js` — no bundler, no dependencies to install
- **Map-first UI**: Full-screen map with a draggable bottom sheet on mobile, docked side panel on desktop
- **Leaflet.js**: Loaded lazily (after first paint) so the UI is interactive immediately; OpenStreetMap tiles
- **Client-Side Only**: Static HTML/CSS/JS, deployable anywhere

### Performance design

- All encoding/decoding/geohash/checksum logic lives in one `js/app.js` — no ES-module request waterfall
- CSS is inlined into `index.html` (no render-blocking stylesheet fetch); the Pico CSS dependency was removed
- `preconnect`/`preload` hints warm the wordlist and map connections; the wordlist and Leaflet load in parallel
- Leaflet is fetched only when the map initialises, not on the critical path

## Quick Start

### Local Development

1. Start a local web server in the `web` directory:
   ```bash
   cd web
   python3 -m http.server 8000
   ```

2. Open http://localhost:8000 in your browser

### Using npm http-server

```bash
npm install -g http-server
cd web
http-server -p 8000
```

### Using PHP

```bash
cd web
php -S localhost:8000
```

## Deployment

### Cloudflare Pages (Recommended)

1. Push this repository to GitHub
2. Connect to Cloudflare Pages
3. Build settings:
   - Build command: (none)
   - Build output directory: `web`
4. Deploy

The `_redirects` file enables clean URL routing.

### GitHub Pages

1. Push to GitHub
2. Go to Settings → Pages
3. Set source to `main` branch, `/web` folder
4. Deploy

### Netlify

1. Connect repository
2. Build settings:
   - Build command: (none)
   - Publish directory: `web`
3. Deploy

### Other Static Hosts

Simply upload the `web` directory contents to any static host (Vercel, Surge, Firebase Hosting, etc.).

## Project Structure

```
web/
├── index.html              # Page shell + inline CSS (map-first, bottom sheet)
├── _redirects              # Cloudflare Pages SPA routing config
├── data/
│   └── bip39-english.json  # BIP-39 wordlist (2048 words)
├── js/
│   └── app.js              # Entire app: geohash, checksum, encoder/decoder,
│                           # wordlist, map (lazy Leaflet), router, UI, bottom sheet
└── README.md               # This file
```

## Usage

### Encoding Coordinates

1. Enter latitude and longitude (or use "Use My Location")
2. Select precision level (1-6 words)
3. Optionally add altitude
4. Click "Encode"
5. View hierarchical phrases and copy to share

### Decoding Phrases

1. Paste or type a phrase like `abandon.ability.able`
2. Click "Decode" (or just paste for auto-decode)
3. View location on map with bounding box

### Sharing Locations

Share locations using clean URLs:
- 3-word phrase: `https://your-domain.com/word1/word2/word3`
- With altitude: `https://your-domain.com/word1/word2/word3?alt=20`

## Browser Compatibility

- Chrome 90+
- Firefox 88+
- Safari 14+
- Edge 90+

Requires ES6 module support and modern JavaScript features.

## Performance

- Initial load: < 2 seconds (on 10 Mbps connection)
- Encoding: < 100ms (p95)
- Decoding: < 50ms (p95)
- Total page weight: ~120 KB (gzipped)

## Privacy

All processing happens client-side in your browser. No data is transmitted to external servers except:
- Map tiles from OpenStreetMap
- Wordlist loaded once from CDN (cached)

No analytics, no tracking, no cookies.

## License

GPL-3.0 - See LICENSE file for details

## Links

- [RFC Specification](../specs/RFC-SAYWHERE-001.md)
- [GitHub Repository](https://github.com/saywhere/saywhere)
- [Feature Specification](../specs/features/web-app-saywhere-encoder.md)

## Development

### Testing Locally

The application works with ES6 modules, which require a web server (not `file://` protocol).

### Debugging

Open browser console to see initialization logs and any errors.

### Modifying

1. Edit JavaScript modules in `js/` directory
2. Refresh browser (no build step needed)
3. Changes are immediately visible

## Support

For issues, questions, or contributions, visit:
https://github.com/saywhere/saywhere/issues
