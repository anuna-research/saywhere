# Feature Specification: SayWhere Web Application

**Feature Name**: saywhere-web-app
**Purpose**: Provide a lightweight, static web application for encoding/decoding SayWhere phrases and visualizing locations on a map
**User Story**: As a user, I want to convert between geographic coordinates and memorable word phrases, and see these locations on an interactive map, so that I can easily share and communicate locations
**Business KPI Impact**: User adoption rate, encoding operations per day, successful decodings
**Telemetry Spec (SLIs)**:
- `encoding_duration_ms` - p95 < 100ms
- `decoding_duration_ms` - p95 < 50ms
- `map_load_time_ms` - p95 < 2000ms
- `error_rate` - < 1% of operations

**Acceptance Criteria**:
- [ ] User can input lat/lon coordinates and select desired precision level (1-6 words)
- [ ] User sees all hierarchical phrases from 1-word up to selected maximum
- [ ] Precision selector shows clear labels (e.g., "3 words ≈ 610m neighborhood")
- [ ] User can optionally expand altitude control to specify floor level or elevation
- [ ] Altitude control is collapsed by default (ground level assumed when omitted)
- [ ] User sees clear indication when altitude is included (e.g., badge, icon, or suffix)
- [ ] User can use "Use My Location" button to encode their current position
- [ ] User receives clear error messages if geolocation is denied or unavailable
- [ ] User can paste a SayWhere phrase and see the location on the map instantly
- [ ] User can type a SayWhere phrase with real-time validation feedback
- [ ] User sees decoded coordinates, bounding box, and precision level
- [ ] User can click on a map to generate a SayWhere phrase for that location
- [ ] User can see decoded locations visualized on an interactive map
- [ ] User can access locations via path-based URLs (e.g., `/word1/word2/word3`)
- [ ] User can share short, memorable URLs without hash fragments
- [ ] Application works entirely client-side (no server required)
- [ ] Application loads in < 2 seconds on standard broadband connection
- [ ] Per-word parity validation provides immediate error feedback
- [ ] Works on mobile devices (responsive design)
- [ ] Supports hierarchical variable-length phrases (1-6 words)
- [ ] WCAG 2.2 AA compliant (keyboard navigation, screen reader support, contrast ratios)

**Data Classification**: Public (no PII collected)
**Privacy Notes**: No data leaves the user's browser; all processing is client-side; no analytics or tracking

---

## Requirements Analysis

### Functional Requirements

**REQ-001**: Coordinate Input and Encoding
The system SHALL accept latitude (-90 to 90) and longitude (-180 to 180) as input and generate hierarchical SayWhere phrases (1-6 words) using the BIP-39 English wordlist WITH validation feedback and precision level selection.

**REQ-002**: Phrase Input and Decoding
The system SHALL accept dot-separated word phrases (1-6 words) via text input or paste, validate per-word parity checksums, and decode to coordinates WITH automatic map visualization showing marker at center point, bounding box for precision area, and decoded coordinate display WITH real-time validation feedback and error messages for invalid words or checksums.

**REQ-003**: Interactive Map Selection
The system SHALL provide an interactive map where users can click to select a location and automatically generate a SayWhere phrase for that point WITH visual marker placement and coordinate display.

**REQ-009**: Geolocation Support
The system SHALL provide a "Use My Location" button that requests the user's current position via the browser Geolocation API and automatically encodes it to a SayWhere phrase WITH permission request handling, error messages for denied/unavailable geolocation, and fallback to manual coordinate entry.

**REQ-004**: Location Visualization
The system SHALL display decoded locations on an interactive map with markers, bounding boxes showing precision, and hierarchical area visualization WITH zoom controls and layer toggling.

**REQ-005**: Hierarchical Phrase Generation
The system SHALL generate variable-length phrases (1-6 words) with true prefix relationships WHERE each shorter phrase represents an area containing all longer phrases with the same prefix WITH clear precision indicators for each level AND user-selectable maximum precision level (default: 5 words for balance of precision and memorability).

**REQ-010**: Precision Level Selection
The system SHALL provide a precision selector control allowing users to choose the maximum number of words to generate (1-6 words) WITH clear labels showing approximate area size for each level (e.g., "3 words ≈ 610m") AND visual feedback showing all hierarchical levels up to the selected maximum.

**REQ-011**: Optional Altitude Support
The system SHALL provide an optional altitude input control (collapsed by default) allowing users to specify vertical position in meters WITH configurable step size (default: 3.0m per floor level) AND support for positive values (above ground), negative values (below ground), and zero/omitted (ground level, default) WITH clear visual indication when altitude is included in encoding.

**REQ-006**: Format Conversion
The system SHALL support conversion between phrase format (`word1.word2.word3`) and URN format (`urn:saywhere:en:word1.word2.word3`) WITH copy-to-clipboard functionality.

**REQ-007**: URL State Management
The system SHALL encode application state in BOTH URL path format (`/word1/word2/word3`) and hash parameters to enable bookmarking and sharing WITH automatic restoration on page load AND support for memorable, SEO-friendly URLs.

**REQ-008**: Example Locations
The system SHALL provide a curated set of example locations (major cities, landmarks) that users can load WITH descriptions and use case demonstrations.

### Non-Functional Requirements

**NFR-001**: Performance - Client-Side Processing
All encoding and decoding operations SHALL complete in < 100ms on modern browsers (2023+) on desktop and mobile devices WITH progress indicators for operations > 50ms.

**NFR-002**: Performance - Initial Load Time
The application SHALL load and become interactive in < 2 seconds on a 10 Mbps connection WITH critical rendering path optimization and lazy loading of non-critical assets.

**NFR-003**: Scalability - Static Deployment
The application SHALL be deployable as static files (HTML/CSS/JS) on any web server, CDN, or file:// protocol WITH no server-side processing or database requirements.

**NFR-004**: Security - Client-Side Only
The application SHALL NOT transmit any user data to external servers (except map tiles and wordlist CDN) WITH Content Security Policy enforcement and subresource integrity checks.

**NFR-005**: Reliability - Offline Capability
The application SHALL cache the BIP-39 wordlist and core functionality using Service Worker to enable offline operation after initial load WITH cache versioning and updates.

**NFR-006**: Usability - Mobile Responsive
The application SHALL be fully functional on mobile devices (320px+ width) with touch-friendly controls (44px+ touch targets) WITH responsive layout breakpoints at 640px and 1024px.

**NFR-007**: Accessibility - WCAG 2.2 AA
The application SHALL meet WCAG 2.2 AA standards including keyboard navigation, screen reader support, color contrast ≥ 4.5:1 for text, and focus indicators WITH automated accessibility testing in CI.

**NFR-008**: Maintainability - Minimal Dependencies
The application SHALL use minimal external dependencies (CSS framework, map library, geohash library only) WITH documentation for dependency updates and security patch process.

**NFR-009**: Browser Compatibility
The application SHALL work on modern browsers (Chrome 90+, Firefox 88+, Safari 14+, Edge 90+) WITH graceful degradation messages for unsupported browsers.

**NFR-010**: Bundle Size
The total page weight SHALL be < 150 KB (gzipped) for initial load: Pico CSS (~10 KB) + Leaflet.js (~40 KB) + ngeohash (~2 KB) + SayWhere code (~30 KB) + wordlist (~20 KB) + HTML (~5 KB) WITH lazy loading for map tiles.

### Constraints

**Technical**:
- Must use BIP-39 English wordlist (2,048 words) as defined in RFC-SAYWHERE-001
- Must implement chunk-based hierarchical encoding algorithm (RFC Section 5.1)
- Must support 1-6 word precision levels mapping to geohash character lengths 2-12
- Must use standard geohash algorithm for coordinate encoding/decoding
- Must be deployable as static HTML/CSS/JavaScript (no build server required)
- Map tiles must be from open source provider (OpenStreetMap)

**Business**:
- Open source license (MIT or similar)
- No API keys or authentication required for basic functionality
- Privacy-preserving (no analytics without explicit consent)
- Must work in jurisdictions with strict privacy laws (GDPR, CCPA)

**Operational**:
- Deployable via Cloudflare Pages (primary), GitHub Pages, Netlify, Vercel, or any static host
- No backend infrastructure required
- No ongoing hosting costs (Cloudflare Pages free tier)
- Cloudflare CDN for global edge caching and fast delivery
- Updates via simple file replacement (no database migrations)

---

## Architecture Analysis

### Affected Components

**Data**:
- `wordlist`: BIP-39 English wordlist (2,048 words) - loaded as JSON from `/data/bip39-english.json`
- `application-state`: Current phrase, coordinates, precision level, map view - stored in URL hash and localStorage
- `cache`: Service Worker cache for offline support - stores wordlist, core JS, CSS

**Services**:
- `encoding-service`: Coordinates → Geohash → Word indices → Words (client-side module)
- `decoding-service`: Words → Word indices → Geohash → Coordinates (client-side module)
- `geohash-service`: Geohash encoding/decoding, bounds calculation (third-party library: ngeohash)
- `map-service`: Interactive map rendering, marker placement (third-party library: Leaflet.js)
- `validation-service`: Per-word parity checksum validation, input sanitization

**Contracts**:
- `SayWhereEncoder API`: `encode(lat, lon, precision) → { phrases: string[], geohash: string }`
- `SayWhereDecoder API`: `decode(phrase) → { lat: number, lon: number, bounds: object, geohash: string }`
- `Wordlist Format`: JSON with `{ version, language, words: string[] }` (RFC Section 4.3)

**Presentation**:
- `Main Layout`: Single-page application with header, input panel, map panel, output panel
- `Input Panel`: Coordinate input fields, phrase input field, precision selector, action buttons
- `Map Panel`: Interactive Leaflet map with markers, bounding boxes, zoom controls
- `Output Panel`: Generated phrases (hierarchical list), decoded coordinates, URN format, copy buttons
- `Info Panel`: Help text, examples, algorithm information (collapsible)

### New Components

**Component: `saywhere-encoder.js`**
- **Purpose**: Client-side SayWhere encoding implementation
- **Responsibility**: Convert coordinates to hierarchical word phrases
- **Public Interface**:
  ```javascript
  class SayWhereEncoder {
    constructor(wordlist: string[])
    encode(lat: number, lon: number, maxPrecision: number): EncodingResult
    // EncodingResult: { phrases: string[], geohash: string, words: string[][] }
  }
  ```

**Component: `saywhere-decoder.js`**
- **Purpose**: Client-side SayWhere decoding implementation
- **Responsibility**: Convert word phrases to coordinates with validation
- **Public Interface**:
  ```javascript
  class SayWhereDecoder {
    constructor(wordlist: string[])
    decode(phrase: string): DecodingResult
    validateWord(word: string): ValidationResult
    // DecodingResult: { lat, lon, bounds, geohash, precisionLevel }
    // ValidationResult: { valid: boolean, error?: string }
  }
  ```

**Component: `wordlist-loader.js`**
- **Purpose**: Load and cache BIP-39 wordlist
- **Responsibility**: Fetch wordlist JSON, validate structure, provide indexed access
- **Public Interface**:
  ```javascript
  class WordlistLoader {
    static async load(url: string): Promise<Wordlist>
    // Wordlist: { words: string[], wordToIndex: Map<string, number>, version: string }
  }
  ```

**Component: `map-controller.js`**
- **Purpose**: Manage map interactions and visualizations
- **Responsibility**: Initialize map, handle clicks, render markers and bounding boxes
- **Public Interface**:
  ```javascript
  class MapController {
    constructor(containerId: string)
    setLocation(lat: number, lon: number, bounds?: object): void
    onMapClick(callback: (lat: number, lon: number) => void): void
    clear(): void
  }
  ```

**Component: `ui-controller.js`**
- **Purpose**: Coordinate UI interactions and state management
- **Responsibility**: Handle form submissions, update displays, manage URL state
- **Public Interface**:
  ```javascript
  class UIController {
    constructor(encoder, decoder, mapController)
    init(): void
    handleEncode(lat: number, lon: number, precision: number): void
    handleDecode(phrase: string): void
    updateURLState(state: object): void
  }
  ```

**Component: `router.js`**
- **Purpose**: Client-side URL routing for path-based and hash-based navigation
- **Responsibility**: Parse URL paths, update browser history, handle navigation events
- **Public Interface**:
  ```javascript
  class Router {
    constructor()
    init(): void
    navigateToPhrase(phrase: string, replaceState?: boolean): void
    navigateToCoords(lat: number, lon: number): void
    onRouteChange(callback: (route: Route) => void): void
    getCurrentRoute(): Route
    // Route: { type: 'phrase' | 'coords' | 'home', phrase?: string, coords?: {lat, lon} }
  }
  ```

### Dependencies

**Internal**: None (standalone static application)

**External**:
- **Pico CSS** (v2.0+): Minimal CSS framework for semantic HTML (~10 KB gzipped) - https://picocss.com/
- **Leaflet.js** (v1.9+): Open-source interactive maps (~40 KB gzipped) - https://leafletjs.com/
- **ngeohash** (v0.6+): Geohash encoding/decoding library (~2 KB) - https://github.com/sunng87/node-geohash
- **OpenStreetMap Tiles**: Map tile provider (no API key required) - https://tile.openstreetmap.org/

### Compatibility & Versioning

**Wordlist Compatibility**:
- Application SHALL load wordlist version from JSON metadata
- Phrases encoded with v1.0.0 wordlist MUST decode correctly with same version
- Warning displayed if wordlist version mismatch detected

**Browser API Compatibility**:
- Service Worker (optional, graceful degradation)
- Fetch API (required, polyfill for older browsers)
- History API (required for path routing, fallback to hash routing)
- URL Hash API (fallback routing method)
- Clipboard API (optional, fallback to text selection)

**Deprecation Strategy**:
- Legacy 4-word + checksum format supported for decoding only (not generation)
- Clear UI indication of format type (hierarchical vs. legacy)
- Migration path: Legacy phrases can be decoded and re-encoded as hierarchical

---

## Technical Implementation Plan

### System Design

#### Architecture Decisions

**ADR-001: Static Single-Page Application**
**Decision**: Implement as a client-side SPA with no backend
**Rationale**:
- No server infrastructure required (minimal cost)
- Fast deployment and updates
- Privacy-preserving (no data transmission)
- Easy to host on GitHub Pages, CDN, or any static host
**Trade-offs**:
- Cannot implement server-side analytics without third-party service
- Wordlist must be downloaded by each client (mitigated by caching)
- No server-side validation or rate limiting
**Alternatives Considered**: Server-side rendering, Progressive Web App with backend

**ADR-002: Leaflet.js for Mapping**
**Decision**: Use Leaflet.js as the map library
**Rationale**:
- Open source, no API keys required
- Lightweight (~40 KB gzipped)
- Well-documented, large ecosystem
- Works with OpenStreetMap tiles (free)
**Trade-offs**:
- Less feature-rich than Google Maps
- Requires separate tile provider
**Alternatives Considered**: Google Maps API (requires key), Mapbox GL (requires key), OpenLayers (heavier)

**ADR-003: Vanilla JavaScript (ES6+) with Lightweight CSS Framework**
**Decision**: Use vanilla JavaScript without JS frameworks, but with Pico CSS for styling
**Rationale**:
- Minimal bundle size: Pico CSS is only ~10 KB gzipped (vs. Tailwind ~50KB+ or Bootstrap ~150KB+)
- No JavaScript framework overhead
- Classless/semantic CSS approach (minimal HTML markup changes)
- Built-in responsive design and mobile-first layout
- Beautiful defaults without configuration
- Dark mode support out of the box
- Accessible components (WCAG 2.0 AA compliant)
- Long-term maintainability (CSS-only, no JS dependencies)
**Trade-offs**:
- Less customization than utility-first frameworks (Tailwind)
- Fewer pre-built components than DaisyUI or Bootstrap
- Must write custom JavaScript for interactive components
**Alternatives Considered**:
- DaisyUI (requires Tailwind, larger bundle, utility classes)
- Tailwind (utility-first, larger bundle, more markup)
- Bootstrap (heavy, jQuery heritage, larger bundle)
- Custom CSS (full control, but more work and less consistency)

**ADR-004: ES6 Modules with No Build Step**
**Decision**: Use native ES6 modules, no bundler required
**Rationale**:
- Simplest possible deployment (drop files on server)
- Modern browsers support ES6 modules natively
- Faster development iteration
- Transparent code structure
**Trade-offs**:
- Slightly more HTTP requests (mitigated by HTTP/2)
- No automatic minification (can add optional build script)
- Older browser support requires polyfills
**Alternatives Considered**: Webpack (complex), Rollup (good, adds build step), Vite (good, adds build step)

**ADR-005: Path-Based URL Routing for Static Sites**
**Decision**: Implement client-side path-based routing (`/word1/word2/word3`) using HTML5 History API with fallback to hash-based routing
**Rationale**:
- Clean, memorable URLs (e.g., `saywhere.org/apple/mountain/sunset`)
- Better for sharing on social media and messaging apps
- SEO-friendly (if later adding server-side rendering)
- No visible hash fragments in URLs
- Hierarchical URL structure matches hierarchical phrase structure
**Trade-offs**:
- Requires server configuration to redirect all paths to `index.html` (or 404.html trick)
- Slightly more complex routing logic
- Fallback to hash-based routing for static hosts without rewrite support
**Implementation**:
- **Cloudflare Pages** (primary): Use `_redirects` file with SPA fallback rule
  ```
  /* /index.html 200
  ```
- GitHub Pages: Use 404.html trick (copy of index.html) for path routing
- Netlify: Use `_redirects` file (same as Cloudflare)
- Vercel: Use `vercel.json` configuration
- Manual servers: Configure rewrite rules (nginx, Apache)
- Graceful degradation: Detect routing support, fall back to hash if needed
**Alternatives Considered**: Hash-based only (works everywhere, but ugly URLs), Server-side routing (requires backend)

#### Runtime Topology

**Client-Side Components**:
```
┌─────────────────────────────────────────────────────────────┐
│                        Browser                              │
├─────────────────────────────────────────────────────────────┤
│  index.html (Entry Point)                                   │
│    │                                                         │
│    ├─→ ui-controller.js (UI State Management)              │
│    │     │                                                   │
│    │     ├─→ saywhere-encoder.js (Encoding Logic)          │
│    │     ├─→ saywhere-decoder.js (Decoding Logic)          │
│    │     ├─→ map-controller.js (Map Interactions)          │
│    │     └─→ wordlist-loader.js (Wordlist Management)      │
│    │                                                         │
│    ├─→ styles.css (Presentation Styling)                    │
│    └─→ service-worker.js (Offline Caching - Optional)       │
└─────────────────────────────────────────────────────────────┘
         │                    │
         │                    └─→ Leaflet.js (CDN)
         │                    └─→ ngeohash (CDN or bundled)
         │
         └─→ External Resources:
               - /data/bip39-english.json (Wordlist)
               - https://tile.openstreetmap.org (Map Tiles)
```

**Data Flow**:
1. **Encoding Flow**: User Input (coords/map click/geolocation) → Validation → Geohash Generation → Word Index Calculation → Wordlist Lookup → Display Results + Update Map
2. **Decoding Flow**: User Input (paste/type/URL path) → Phrase Parsing → Word Validation → Parity Check → Index Extraction → Geohash Reconstruction → Coordinate Calculation → Display Results + Map Visualization (marker + bounding box + zoom)
3. **Paste Flow**: Paste Event → Trim/Normalize → Validate Format → Decode → Auto-trigger Map Update

#### Data Model

**Application State** (stored in URL path/hash + localStorage):
```javascript
{
  mode: "encode" | "decode",
  coordinates: { lat: number, lon: number },
  altitude: number | null,         // meters, null = ground level (omitted)
  altitudeStepSize: number,        // default: 3.0 meters per step
  phrase: string,
  precision: number,               // 1-6 words
  mapView: { center: [number, number], zoom: number }
}
```

**URL Routing Patterns**:
```
# Path-based (preferred, requires server rewrite config)
/                                    → Home page with empty state
/word1                              → Decode 1-word phrase, ground level
/word1/word2                        → Decode 2-word phrase, ground level
/word1/word2/word3                  → Decode 3-word phrase, ground level
/word1/word2/word3/word4/word5/word6 → Decode 6-word phrase, ground level

# With altitude (NOT part of RFC-SAYWHERE-001 hierarchical format)
# Altitude encoded in URL parameter or URN suffix
/word1/word2/word3?alt=20           → Decode 3-word phrase at +20 altitude units
/word1/word2/word3?alt=-3           → Decode 3-word phrase at -3 altitude units (basement)

# Hash-based (fallback for servers without rewrite)
/#/word1/word2/word3                → Same as path-based, with hash prefix
/#/word1/word2/word3?alt=20         → With altitude parameter

# Coordinate mode (for encoding workflow)
/#coords=40.7128,-74.0060           → Encode coordinates, ground level
/#coords=40.7128,-74.0060&p=5       → Encode with precision=5 words
/#coords=40.7128,-74.0060&p=5&alt=60 → Encode with precision=5 and altitude=60m
```

**Note**: Altitude support is an application-level extension. The core hierarchical phrase format (RFC Section 7) does NOT include altitude to maintain prefix relationships. Altitude is stored separately in URL parameters or URN suffixes.

**Wordlist Structure** (loaded from JSON):
```javascript
{
  version: "1.0.0",
  language: "en",
  words: string[],  // 2048 words
  // Computed at load time:
  wordToIndex: Map<string, number>,
  indexToWord: Map<number, string>
}
```

**Encoding Result**:
```javascript
{
  phrases: [
    "word1",              // 1-word (~630km)
    "word1.word2",        // 2-word (~156km)
    "word1.word2.word3"   // 3-word (~610m)
    // ... up to 6 words
  ],
  geohash: string,
  altitude: number | null,  // meters, null = ground level
  altitudeUnits: number | null,  // quantized units (altitude / stepSize)
  words: [
    ["word1"],
    ["word1", "word2"],
    ["word1", "word2", "word3"]
  ]
}
```

**Decoding Result**:
```javascript
{
  coordinates: { lat: number, lon: number },
  altitude: number | null,  // meters, from URL parameter
  bounds: {
    north: number, south: number,
    east: number, west: number
  },
  geohash: string,
  precisionLevel: number,  // 1-6
  urn: string,  // urn:saywhere:en:word1.word2.word3 or with :altitude
  url: string   // https://saywhere.org/word1/word2/word3 or with ?alt=N
}
```

#### Contracts

**Encoding API Contract**:
```javascript
/**
 * Encode geographic coordinates to SayWhere hierarchical phrases
 * @param {number} lat - Latitude (-90 to 90)
 * @param {number} lon - Longitude (-180 to 180)
 * @param {number} maxPrecision - Maximum words (1-6)
 * @param {number|null} altitude - Optional altitude in meters (null = ground level)
 * @param {number} altitudeStepSize - Step size for altitude quantization (default: 3.0m)
 * @returns {EncodingResult}
 * @throws {ValidationError} if coordinates out of range or precision invalid
 */
encode(lat, lon, maxPrecision, altitude = null, altitudeStepSize = 3.0)
```

**Decoding API Contract**:
```javascript
/**
 * Decode SayWhere phrase to geographic coordinates
 * @param {string} phrase - Dot-separated words (e.g., "word1.word2.word3")
 * @returns {DecodingResult}
 * @throws {ValidationError} if phrase format invalid
 * @throws {ChecksumError} if per-word parity validation fails
 * @throws {WordNotFoundError} if word not in wordlist
 */
decode(phrase)
```

**Per-Word Validation Contract**:
```javascript
/**
 * Validate a single word and its parity checksum
 * @param {string} word - Word to validate
 * @returns {ValidationResult} { valid: boolean, error?: string }
 */
validateWord(word)
```

#### Security Considerations

**Content Security Policy**:
```html
<meta http-equiv="Content-Security-Policy" content="
  default-src 'self';
  script-src 'self' https://unpkg.com https://cdn.jsdelivr.net;
  style-src 'self' https://unpkg.com https://cdn.jsdelivr.net;
  img-src 'self' https://*.openstreetmap.org data:;
  connect-src 'self' https://*.openstreetmap.org;
  font-src 'self';
">
```

**Note**: Pico CSS and other dependencies served via CDN (unpkg or jsDelivr) with Subresource Integrity (SRI) hashes.

**Subresource Integrity**:
- All CDN resources (Pico CSS, Leaflet.js, ngeohash) MUST use SRI hashes
- Example: `<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/@picocss/pico@2/css/pico.min.css" integrity="sha384-..." crossorigin="anonymous">`
- Wordlist JSON MUST be integrity-checked on load

**Input Sanitization**:
- Latitude/longitude parsed as floats, range-validated
- Phrase input sanitized: lowercase, alphanumeric + dots only
- URL hash parameters validated before applying to state

**Privacy Protection**:
- No analytics without explicit user consent
- No cookies or persistent storage without notification
- Location data never transmitted to external servers (except map tiles)
- Clear privacy policy displayed in UI

#### Resiliency Budget

**Error Handling**:
- Invalid coordinate input: Display inline error, prevent encoding
- Invalid phrase input: Display word-level errors, highlight problem words
- Wordlist load failure: Retry 3 times with exponential backoff, display fatal error
- Map tile load failure: Retry, degrade to fallback tile server
- Network timeout: 5 seconds for wordlist, 3 seconds for map tiles

**Graceful Degradation**:
- Service Worker unavailable: Application works without offline support
- Clipboard API unavailable: Fallback to text selection + prompt
- Geolocation API unavailable: Manual coordinate entry only
- Local Storage unavailable: State persists in URL hash only

---

## Implementation Phases

### Phase 1: Foundation
**Duration**: 2-3 days

- [ ] Project structure and static HTML skeleton
- [ ] Integrate Pico CSS via CDN with SRI hash
- [ ] BIP-39 wordlist JSON file (`/data/bip39-english.json`)
- [ ] Wordlist loader module with validation
- [ ] Cloudflare Pages configuration (`_redirects` file for SPA routing)
- [ ] Basic semantic HTML layout with Pico CSS (responsive by default)
- [ ] Unit tests for wordlist loading

### Phase 2: Core Encoding/Decoding Logic
**Duration**: 3-4 days

- [ ] Geohash encoding/decoding integration (ngeohash library)
- [ ] SayWhere encoder implementation (chunk-based algorithm per RFC Section 5.1)
- [ ] Per-word parity checksum computation (popcount + LSB)
- [ ] SayWhere decoder implementation with validation
- [ ] Unit tests for encoding/decoding roundtrips
- [ ] Unit tests for parity checksum validation

### Phase 3: User Interface
**Duration**: 3-4 days

- [ ] Input forms (coordinate entry, phrase entry)
- [ ] Precision selector (1-6 word slider/buttons)
- [ ] Optional altitude section (collapsible `<details>` with input + presets)
- [ ] Output display (hierarchical phrase list, coordinates, URN format)
- [ ] Altitude badges and indicators (collapsed summary, output display)
- [ ] Copy-to-clipboard functionality with fallback
- [ ] Error message display (inline validation feedback)
- [ ] Example location selector (dropdown with major cities)
- [ ] Integration tests for UI workflows

### Phase 4: Interactive Map
**Duration**: 2-3 days

- [ ] Leaflet.js integration with OpenStreetMap tiles
- [ ] Map click handler for coordinate selection
- [ ] Marker placement for decoded locations
- [ ] Bounding box visualization for precision levels
- [ ] Hierarchical area visualization (nested boxes)
- [ ] Map zoom controls and view persistence
- [ ] End-to-end tests for map interactions

### Phase 5: URL Routing and State Management
**Duration**: 2-3 days

- [ ] Router module implementation (path-based + hash fallback)
- [ ] Path parsing: `/word1/word2/word3` → phrase decoding
- [ ] URL hash parameter encoding/decoding for coordinate mode
- [ ] State restoration on page load (from URL path or hash)
- [ ] Browser history integration (pushState, back button support)
- [ ] Deep link testing (shareable phrase URLs)
- [ ] LocalStorage backup for map view preferences

### Phase 6: Offline Support and Polish
**Duration**: 2-3 days

- [ ] Service Worker implementation for offline caching
- [ ] Cache versioning and update strategy
- [ ] Loading indicators and progress feedback
- [ ] Help panel with algorithm explanation
- [ ] About page with RFC link and open source info
- [ ] Performance profiling and optimization
- [ ] Accessibility audit and fixes (WCAG 2.2 AA)

---

## Testing Strategy

### Test Pyramid

**Unit Tests** (70%):
- Wordlist loading and validation
- Geohash encoding/decoding (wrapper functions)
- Per-word parity checksum computation
- Chunk-based word index calculation
- Coordinate validation and range checking
- Phrase parsing and sanitization
- URL hash encoding/decoding

**Integration Tests** (20%):
- Encoder + Decoder roundtrip (coordinates → phrase → coordinates)
- UI Controller + Encoder (form input → phrase generation)
- UI Controller + Decoder (phrase input → coordinate display)
- Map Controller + Decoder (phrase → marker placement)
- Wordlist Loader + Encoder/Decoder (initialization flow)

**End-to-End Tests** (10%):
- User encodes coordinates via form, sees hierarchical phrases, clicks map
- User pastes phrase "word1.word2.word3", sees instant map update with marker and bounding box
- User types phrase character-by-character, sees real-time validation feedback
- User clicks map location, generates phrase, copies to clipboard, shares URL
- User loads deep link with phrase in URL, sees location on map
- User switches precision levels, sees updated phrases
- User clicks "Use My Location", grants permission, sees current location encoded

### Test Scenarios

**Happy Path**:
1. Encode New York City (40.7128, -74.0060) at 3-word precision
2. Verify hierarchical phrases generated: 1-word, 2-word, 3-word
3. Verify prefix preservation (1-word is prefix of 2-word, etc.)
4. Copy 3-word phrase to clipboard
5. Clear form and paste phrase into phrase input field
6. Verify instant decoding: coordinates displayed, map centers on location
7. Verify map visualization: marker at center, bounding box showing ~610m area
8. Verify coordinates within precision bounds (~610m)
9. Verify zoom level appropriate for 3-word precision (zoom ~14-15)

**Edge Cases and Boundary Conditions**:
1. Equator (0°, 0°) and Prime Meridian encoding
2. North Pole (90°, 0°) and South Pole (-90°, 0°) encoding
3. International Date Line crossing (179.99°, -179.99°)
4. 1-word phrase (lowest precision ~630km)
5. 6-word phrase (highest precision ~2.7cm)
6. Phrase with invalid word (not in wordlist)
7. Phrase with parity checksum failure (typo detection)

**Failure Modes and Recovery**:
1. Wordlist fails to load → Display error + retry button
2. Invalid latitude (100°) → Inline validation error, red border
3. Invalid phrase format ("word1-word2") → Format error message, suggest correct format
4. Word not in wordlist ("xyzabc") → Word-level error highlight, "Word not found: xyzabc"
5. Parity checksum failure → Suggest possible typo in specific word, highlight affected word
6. Paste with extra whitespace/capitals → Auto-normalize and decode successfully
7. Paste invalid data (random text) → Show "Not a valid SayWhere phrase" error
8. Network offline → Service Worker serves cached resources
9. Browser unsupported (IE11) → Display upgrade message

**Performance and Load**:
1. Encode 100 locations sequentially (< 100ms each)
2. Decode 100 phrases sequentially (< 50ms each)
3. Initial page load (< 2s on 10 Mbps)
4. Wordlist load and parse (< 500ms)
5. Map tile loading (monitored, not blocking)

**Accessibility**:
1. Keyboard navigation through all controls (Tab, Enter, Esc)
2. Screen reader announces form labels, errors, results
3. Focus indicators visible on all interactive elements
4. Color contrast ≥ 4.5:1 for all text
5. Touch targets ≥ 44px on mobile devices
6. Zoom to 200% without layout breaking

---

## Presentation (Component-First) Specification

### Design Tokens

**Framework**: Pico CSS provides built-in design tokens via CSS custom properties. We use Pico's defaults with minimal overrides.

**Pico CSS Built-in Variables** (examples):
```css
/* Pico provides these automatically */
:root {
  --pico-primary: #1095c1;           /* Primary color */
  --pico-secondary: #607d8b;         /* Secondary color */
  --pico-contrast: #f1f3f5;          /* Contrast color */
  --pico-font-family: system-ui;     /* Font family */
  --pico-font-size: 1rem;            /* Base font size */
  --pico-border-radius: 0.25rem;     /* Border radius */
  --pico-spacing: 1rem;              /* Base spacing */
  /* Many more... */
}
```

**Custom Overrides** (application-specific):
```css
:root {
  /* Override Pico primary color for brand consistency */
  --pico-primary: #2563eb;           /* Blue 600 - matches SayWhere brand */
  --pico-primary-hover: #1d4ed8;     /* Blue 700 */

  /* Map-specific colors (not in Pico) */
  --color-marker: #ef4444;           /* Red 500 - map markers */
  --color-bounds: rgba(59, 130, 246, 0.3); /* Blue with opacity - bounding boxes */

  /* Monospace font for phrases and coordinates */
  --font-family-mono: "SF Mono", Monaco, "Cascadia Code", "Courier New", monospace;
}
```

**Design Philosophy**:
- **Semantic HTML First**: Pico CSS styles semantic HTML elements directly (no utility classes needed)
- **Minimal Custom CSS**: Leverage Pico's defaults; only override when necessary
- **Responsive by Default**: Pico handles responsive layouts automatically
- **Dark Mode**: Pico includes dark mode via `[data-theme="dark"]` attribute

### Screen Specifications

#### Screen: Main Application View

**Identifier**: `main-view`

**Layout Structure**:
```
┌─────────────────────────────────────────────────────────┐
│  Header (AppBar)                                        │
├─────────────────────┬───────────────────────────────────┤
│                     │                                   │
│  Input Panel        │  Map Panel                        │
│  (Sidebar)          │  (Leaflet Map)                    │
│                     │                                   │
│  - Coordinate Input │  - Interactive Map                │
│  - Phrase Input     │  - Markers & Bounds               │
│  - Precision Select │  - Zoom Controls                  │
│  - Action Buttons   │                                   │
│                     │                                   │
│  Output Panel       │                                   │
│  - Hierarchical     │                                   │
│    Phrase List      │                                   │
│  - Coordinates      │                                   │
│  - URN Format       │                                   │
│  - Copy Buttons     │                                   │
│                     │                                   │
└─────────────────────┴───────────────────────────────────┘
│  Footer (Info, Help, GitHub Link)                      │
└─────────────────────────────────────────────────────────┘
```

**Responsive Breakpoints**:
- **Mobile** (< 640px): Stacked layout, map below input/output
- **Tablet** (640px - 1024px): Sidebar + map side-by-side (60/40 split)
- **Desktop** (> 1024px): Full layout as shown (40/60 split)

**Components**:

1. **Header Component**:
   - Component: `header` (native HTML5)
   - Content: "SayWhere" logo/title, "Geocoding with Words" tagline
   - Styling: `background: var(--color-primary)`, `color: white`, `padding: var(--spacing-4)`
   - Accessibility: `role="banner"`

2. **Input Panel - Coordinate Section**:
   - Component: `form` with text inputs (Pico styled)
   - Fields:
     - `latitude-input`: `<input type="number" step="0.0001" min="-90" max="90" placeholder="40.7128">`
     - `longitude-input`: `<input type="number" step="0.0001" min="-180" max="180" placeholder="-74.0060">`
   - Validation: Real-time range validation, error messages below inputs
   - Accessibility: `<label>` for each input, `aria-describedby` for errors

2a. **Input Panel - Optional Altitude Section** (collapsible):
   - Component: `<details>` + `<summary>` for native collapsible (Pico styled)
   - Summary: "Add altitude (optional)" with expand/collapse icon
   - State: Collapsed by default
   - Content when expanded:
     - **Altitude Input**:
       - `<input type="number" step="3" placeholder="0">` with unit label "meters"
       - Range: -1000m to +10000m (configurable via step size)
       - Helper text: "Enter elevation in meters (0 = ground level, negative = below ground)"
     - **Step Size Selector** (advanced, optional):
       - Preset options: 1m (precise), 3m (floors - default), 5m (parking levels), 100m (flight levels)
       - Label: "Vertical precision"
     - **Quick Presets** (buttons):
       - "Ground Level" (0m) - default
       - "Basement" (-3m, -6m, -9m)
       - "Floor 1-10" (3m, 6m, 9m, 12m, 15m, 18m, 21m, 24m, 27m, 30m)
     - **Visual Indicator**: When altitude ≠ 0, show badge on collapsed summary: "📍 +60m" or "📍 -6m"
   - Accessibility: Native `<details>` semantics, `aria-expanded` state

3. **Input Panel - Phrase Section**:
   - Component: `form` with text input (Pico styled)
   - Field: `phrase-input`: `<input type="text" pattern="[a-z.]+" placeholder="Paste or type: word1.word2.word3">`
   - Behavior:
     - **Paste**: Detect paste event, auto-trim whitespace, normalize to lowercase
     - **Type**: Real-time validation as user types (debounced 300ms)
     - **Auto-decode**: When valid phrase detected, automatically trigger decode + map update
   - Validation Display:
     - Valid phrase: Green checkmark icon, "Valid phrase" message
     - Invalid word: Highlight specific word, show "Word not in wordlist: {word}"
     - Checksum error: Show "Possible typo detected in: {word}"
     - Format error: Show "Format must be: word1.word2.word3"
   - Accessibility: `<label>`, `aria-invalid` when errors present, `aria-live` for validation messages

4. **Precision Selector**:
   - Component: Range slider (`<input type="range">`) or button group / segmented control (Pico styled)
   - Options: 1-6 words
   - Labels with approximate sizes:
     - **1 word**: "Regional (~630km)" - for countries/regions
     - **2 words**: "Metro (~156km)" - for metro areas
     - **3 words**: "Neighborhood (~610m)" - for neighborhoods/districts
     - **4 words**: "Street (~19m)" - for buildings/addresses
     - **5 words**: "Door (~5m)" - for entrances/rooms (DEFAULT)
     - **6 words**: "Precise (~1.5m)" - for exact positions
   - Behavior:
     - Changing slider updates max precision immediately
     - All phrases from 1-word up to selected level are displayed
     - Visual indicator showing which precision levels are active
   - State: Default 5 words (balance of precision and memorability)
   - Accessibility: `role="slider"` or `role="radiogroup"`, `aria-label="Maximum precision level"`, `aria-valuetext` with descriptive label

5. **Action Buttons**:
   - Component: `<button>` elements (Pico CSS provides beautiful defaults)
   - Buttons:
     - "Encode" (primary): Pico button with `role="button"` class
     - "Decode" (primary): Pico button
     - "Use My Location" (secondary): Pico button with `outline` class + location icon
     - "Clear" (secondary): Pico button with `outline` or `secondary` class
   - States: Default, hover, active, disabled, loading (with spinner for geolocation)
   - Geolocation Behavior:
     - Click → Request permission → Show loading state
     - Success → Fill coordinates, trigger encode, center map
     - Denied → Show error "Location permission denied. Please enter coordinates manually."
     - Unavailable → Show error "Geolocation not supported by your browser."
     - Timeout → Show error "Location request timed out. Please try again."
   - Accessibility: `aria-label` for each, `aria-busy` during geolocation, disabled during processing

6. **Output Panel - Hierarchical Phrase List**:
   - Component: `<ol>` (ordered list) or `<article>` cards (Pico component)
   - Items: Each precision level as `<li>` or card
   - Content per item:
     - Word phrase (monospace font, large, selectable text)
     - Precision label (e.g., "~610m neighborhood")
     - Copy button (icon + "Copy" text, Pico secondary button)
   - Copy Button Behavior:
     - Click → Copy phrase to clipboard → Show "Copied!" feedback (2s)
     - Fallback: If Clipboard API unavailable, select text + show "Press Ctrl+C"
   - Styling: `font-family: var(--font-family-mono)` for phrases
   - States: Each phrase clickable to update map view
   - Accessibility: `aria-label="Generated phrases at different precision levels"`, each copy button has `aria-label="Copy {precision} phrase"`

7. **Output Panel - Coordinates Display**:
   - Component: `<dl>` (definition list) or `<table>` for better layout
   - Items: Latitude, Longitude, Precision Level, Geohash
   - Styling: `font-family: var(--font-family-mono)` for numeric values
   - Copy Button: Per-field copy button (optional, or single "Copy Coordinates" button)
   - Format Examples:
     - Latitude: `40.7128°N`
     - Longitude: `74.0060°W`
     - Coordinates: `40.7128, -74.0060` (copyable format)
   - Accessibility: Semantic HTML, copyable text, copy buttons with aria-labels

8. **Output Panel - URL and URN Formats**:
   - Component: `<code>` elements within Pico `<article>` or similar container
   - Formats displayed (altitude shown when ≠ 0):
     - **Path URL (ground level)**: `https://saywhere.org/word1/word2/word3`
     - **Path URL (with altitude)**: `https://saywhere.org/word1/word2/word3?alt=20`
     - **URN (ground level)**: `urn:saywhere:en:word1.word2.word3`
     - **URN (with altitude)**: `urn:saywhere:en:word1.word2.word3:20` (per RFC Section 10)
   - Altitude Display:
     - When altitude = 0 or null: Show "Ground level" badge, no altitude in URLs
     - When altitude > 0: Show "+{n}m" badge (e.g., "+60m"), include in URLs
     - When altitude < 0: Show "-{n}m" badge (e.g., "-6m basement"), include in URLs
   - Each format with its own copy button
   - Styling: Pico's default `<code>` styling (monospace, subtle background)
   - Copy Button: Icon + "Copy URL" or "Copy URN" text
   - Accessibility: `role="textbox"`, `aria-readonly="true"`, descriptive labels

9. **Map Panel**:
   - Component: Leaflet Map (`<div id="map">`)
   - Layers: OpenStreetMap tiles, markers, bounding boxes
   - Visualization Elements:
     - **Marker**: Red pin at center point of decoded location
     - **Bounding Box**: Semi-transparent blue rectangle showing precision area
     - **Hierarchical Boxes** (optional): Nested boxes for each precision level
     - **Popup**: Shows phrase + coordinates on marker click
   - Controls: Zoom buttons, attribution, fullscreen (optional)
   - Interaction:
     - Click to encode (generates phrase for that location)
     - Drag to pan
     - Scroll/pinch to zoom
   - Auto-Behavior on Decode:
     - Center map on decoded location
     - Zoom to appropriate level for precision (1-word → zoom 5, 6-word → zoom 18)
     - Show marker + bounding box
     - Animate transition (smooth pan + zoom)
   - States: Loading, interactive, error (tile load failure)
   - Accessibility: `aria-label="Interactive map"`, keyboard controls for zoom

10. **Example Locations Dropdown**:
    - Component: `<select>` or custom dropdown
    - Options: Major cities (New York, London, Tokyo, etc.)
    - Action: Loads coordinates and encodes automatically
    - Accessibility: `<label>`, `aria-label="Load example location"`

11. **Error Message Component**:
    - Component: `<div role="alert">`
    - Content: Error icon + message text
    - Styling: `background: var(--color-error)`, `color: white`, `padding: var(--spacing-3)`, `border-radius: var(--radius-md)`
    - States: Hidden (default), visible (error), dismissed (user click)
    - Accessibility: `aria-live="polite"`, `aria-atomic="true"`

12. **Help Panel (Collapsible)**:
    - Component: `<details>` + `<summary>`
    - Content: Algorithm explanation, RFC link, examples
    - States: Collapsed (default), expanded (user click)
    - Accessibility: Native `<details>` semantics

**Validation Rules**:
- Latitude: Must be number in range [-90, 90], up to 4 decimal places
- Longitude: Must be number in range [-180, 180], up to 4 decimal places
- Phrase: Must match pattern `[a-z]+(\.[a-z]+)*`, 1-6 words, each word 3-8 characters
- Per-word parity: Computed automatically, errors highlighted

**Navigation**:
- On successful encode: Update output panel, update map, update URL hash
- On successful decode: Update output panel, update map, update URL hash
- On error: Display inline error, focus error field, do not update map/URL

### Accessibility Requirements

**Keyboard Navigation**:
- Tab order: Header → Input fields → Buttons → Output (copy buttons) → Map → Footer
- Enter: Submits active form (encode or decode)
- Escape: Clears focused input field
- Arrow keys: Navigate map when focused
- +/- keys: Zoom map in/out

**Screen Reader Support**:
- All form inputs have associated `<label>` elements
- Error messages announced via `aria-live="polite"`
- Success messages announced via `aria-live="polite"`
- Map state changes announced (e.g., "Location updated")
- Button states announced (disabled, processing)

**Color Contrast**:
- Text on background: ≥ 4.5:1 (WCAG AA)
- Large text (18px+): ≥ 3:1 (WCAG AA)
- Error text: ≥ 4.5:1 on error background
- Button text: ≥ 4.5:1 on primary background

**Focus Indicators**:
- All interactive elements: `outline: 2px solid var(--color-primary)`, `outline-offset: 2px`
- Visible in high contrast mode
- Not removed via `outline: none` without replacement

**Touch Targets**:
- All buttons and links: Minimum 44px × 44px
- Form inputs: Minimum 44px height
- Map zoom controls: Minimum 44px × 44px

---

## Constitutional Gates

### Simplicity Gate
- [ ] Average cyclomatic complexity ≤ 10 per function
- [ ] Public API surface ≤ 15 functions (Encoder, Decoder, Map Controller, UI Controller)
- [ ] No premature optimization (performance profiling required before optimization)
- [ ] Dependencies limited to: Leaflet.js, ngeohash, BIP-39 wordlist (justified: mapping, geohash algorithm, word source)
- [ ] Clear separation: Encoder/Decoder modules independent, UI Controller coordinates, no tight coupling

### Quality Gate
- [ ] All encoding/decoding operations have unit tests with >80% coverage
- [ ] Security addressed: CSP, SRI, input sanitization, no external data transmission
- [ ] Privacy addressed: Client-side only, no tracking, clear privacy notice
- [ ] Performance budgets: p95 encoding ≤ 100ms, p95 decoding ≤ 50ms, initial load ≤ 2s
- [ ] Error handling: All user inputs validated, network failures handled with retry, graceful degradation
- [ ] Observability: Console logging for errors (dev mode), optional performance metrics (opt-in)

### Architecture Gate
- [ ] Adheres to module pattern: ES6 modules, clear exports, no global pollution
- [ ] Composable: Encoder/Decoder can be used standalone, UI optional
- [ ] Extensible: New precision levels, wordlists, map providers can be added without core changes
- [ ] No circular dependencies between modules
- [ ] ADRs documented for key decisions (static SPA, Leaflet, vanilla JS)

### Presentation Composition Gate
- [ ] Uses native HTML5 components: `<form>`, `<input>`, `<button>`, `<select>`, `<details>`
- [ ] Design tokens applied via CSS custom properties (no hard-coded colors, spacing)
- [ ] States defined: Default, hover, focus, active, disabled, loading, error
- [ ] Accessibility verified: WCAG 2.2 AA, keyboard navigation, screen reader tested, contrast checked
- [ ] Responsive breakpoints: Mobile (< 640px), Tablet (640-1024px), Desktop (> 1024px)

### Delivery Gate
- [ ] Acceptance criteria traceable to tests:
  - REQ-001 (Coordinate Input) → `test-encoding.js:encode-coordinates`
  - REQ-002 (Phrase Decoding) → `test-decoding.js:decode-phrase`
  - REQ-003 (Map Click) → `test-map-controller.js:map-click-encoding`
  - REQ-004 (Location Visualization) → `test-map-controller.js:marker-placement`
  - REQ-005 (Hierarchical Phrases) → `test-encoding.js:hierarchical-generation`
- [ ] Coverage plan: Unit tests (70%), integration tests (20%), E2E tests (10%)
- [ ] Deployment: Static files deployable to any host, instructions in README.md
- [ ] Monitoring: Console error logging, optional performance tracking (opt-in via settings)
- [ ] Rollback: Git tags for releases, GitHub Pages deployment history

---

## Dependencies and Links

**Traceability**:
- RFC-SAYWHERE-001 (Section 5.1): Hierarchical encoding algorithm
- RFC-SAYWHERE-001 (Section 6.1): Hierarchical decoding algorithm
- RFC-SAYWHERE-001 (Section 8.2): Per-word parity checksum validation
- RFC-SAYWHERE-001 (Section 4): BIP-39 wordlist specification

**External References**:
- Leaflet.js Documentation: https://leafletjs.com/reference.html
- OpenStreetMap Tile Usage Policy: https://operations.osmfoundation.org/policies/tiles/
- ngeohash Library: https://github.com/sunng87/node-geohash
- WCAG 2.2 Guidelines: https://www.w3.org/WAI/WCAG22/quickref/

**Internal Links**:
- `/data/bip39-english.json`: BIP-39 English wordlist (2,048 words)
- `/specs/RFC-SAYWHERE-001.md`: SayWhere geocoding system specification

---

## Open Questions and Future Enhancements

**Open Questions**:
1. Should we support legacy 4-word + checksum format for encoding (not just decoding)?
   - **Recommendation**: Decode only; encourage hierarchical format
2. Should we include altitude support in the UI?
   - **Recommendation**: Phase 2 feature; add altitude input field and visualization later
3. Should we add QR code generation for phrases?
   - **Recommendation**: Nice-to-have; add after core functionality stable
4. Should we support multiple wordlists (Spanish, French, etc.)?
   - **Recommendation**: Phase 2 feature; add language selector and wordlist loader

**Future Enhancements**:
- **v1.1**: Altitude support with floor notation (`.F12` for buildings)
- **v1.2**: Multi-language wordlist support (Spanish, French, Japanese)
- **v1.3**: QR code generation and scanning for phrases
- **v1.4**: Batch encoding/decoding (CSV upload)
- **v1.5**: Address geocoding integration (search by address)
- **v2.0**: Progressive Web App with full offline support and installability

---

## Success Metrics

**User Adoption**:
- Target: 1,000 unique visitors in first month
- Target: 10,000 encoding/decoding operations in first month
- Target: 50% of users encode at multiple precision levels

**Performance**:
- Initial load time: p95 < 2 seconds (target: 1.5s)
- Encoding duration: p95 < 100ms (target: 50ms)
- Decoding duration: p95 < 50ms (target: 25ms)
- Error rate: < 1% of operations (target: < 0.5%)

**Accessibility**:
- Lighthouse accessibility score: ≥ 95
- 0 critical WCAG violations
- 100% keyboard navigable

**User Satisfaction**:
- GitHub stars: 100+ in first 3 months
- Bug reports: < 5 critical bugs in first month
- Feature requests: Collect and prioritize for v1.1

---

## Conclusion

This specification defines a lightweight, privacy-preserving, static web application for encoding and decoding SayWhere hierarchical word phrases. By leveraging client-side JavaScript, native ES6 modules, and open-source libraries, the application achieves minimal complexity while providing a rich user experience with interactive mapping, real-time validation, and accessibility compliance.

The implementation follows the Specification-Driven Development methodology with clear requirements, architecture decisions, component boundaries, and quality gates. The static nature of the application ensures easy deployment, zero hosting costs, and long-term maintainability without framework dependencies or build tooling.

**Next Steps**:
1. Review and approve this specification with stakeholders
2. Set up project repository and development environment
3. Begin Phase 1 implementation (Foundation)
4. Establish CI/CD pipeline for automated testing and deployment
5. Deploy v1.0 to GitHub Pages for public access

---

**Document Metadata**:
- **Version**: 1.0.0
- **Status**: Draft - Pending Review
- **Authors**: SayWhere Contributors
- **Date**: 2025-10-11
- **Last Updated**: 2025-10-11
- **Related Specifications**: RFC-SAYWHERE-001
