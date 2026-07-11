/**
 * app.js — SayWhere single-file application
 *
 * Buildless, no-dependency bundle. Combines geohash, checksum, wordlist,
 * encoder, decoder, map and UI into one module to avoid an ES-module request
 * waterfall. Leaflet is loaded lazily so the UI is interactive immediately.
 *
 * Core encode/decode/geohash/checksum logic is preserved verbatim from the
 * original modules (RFC-SAYWHERE-001).
 */

/* ============================================================
 * Geohash
 * ============================================================ */
const BASE32_ALPHABET = '0123456789bcdefghjkmnpqrstuvwxyz';
const base32CharToIndex = (c) => BASE32_ALPHABET.indexOf(c);
const base32IndexToChar = (i) => BASE32_ALPHABET[i];

function geohashEncode(latitude, longitude, precision) {
  let latMin = -90, latMax = 90, lonMin = -180, lonMax = 180;
  const bits = [];
  let isLongitude = true;
  const totalBits = precision * 5;
  for (let i = 0; i < totalBits; i++) {
    if (isLongitude) {
      const mid = (lonMin + lonMax) / 2;
      if (longitude > mid) { bits.push(1); lonMin = mid; } else { bits.push(0); lonMax = mid; }
    } else {
      const mid = (latMin + latMax) / 2;
      if (latitude > mid) { bits.push(1); latMin = mid; } else { bits.push(0); latMax = mid; }
    }
    isLongitude = !isLongitude;
  }
  let result = '';
  for (let i = 0; i < bits.length; i += 5) {
    const value = bits.slice(i, i + 5).reduce((acc, bit) => (acc << 1) | bit, 0);
    result += base32IndexToChar(value);
  }
  return result;
}

function geohashDecode(geohash) {
  let latMin = -90, latMax = 90, lonMin = -180, lonMax = 180;
  let isLongitude = true;
  for (const char of geohash) {
    const index = base32CharToIndex(char);
    if (index === -1) throw new Error(`Invalid geohash character: ${char}`);
    for (let mask = 16; mask > 0; mask >>= 1) {
      const bit = (index & mask) ? 1 : 0;
      if (isLongitude) {
        const mid = (lonMin + lonMax) / 2;
        if (bit === 1) lonMin = mid; else lonMax = mid;
      } else {
        const mid = (latMin + latMax) / 2;
        if (bit === 1) latMin = mid; else latMax = mid;
      }
      isLongitude = !isLongitude;
    }
  }
  return {
    latitude: (latMin + latMax) / 2,
    longitude: (lonMin + lonMax) / 2,
    latError: (latMax - latMin) / 2,
    lonError: (lonMax - lonMin) / 2,
  };
}

function geohashBounds(geohash) {
  const d = geohashDecode(geohash);
  return {
    north: d.latitude + d.latError,
    south: d.latitude - d.latError,
    east: d.longitude + d.lonError,
    west: d.longitude - d.lonError,
  };
}

/* ============================================================
 * Checksum (per-word parity + optional CRC-8 terminal word)
 * ============================================================ */
function popcount(n) { let c = 0; while (n > 0) { c += n & 1; n >>= 1; } return c; }
function computeWordWithParity(chunkValue) { return (chunkValue << 1) | (popcount(chunkValue) % 2); }
function validateWordParity(wordIndex) {
  const storedParity = wordIndex & 1;
  const chunkValue = wordIndex >> 1;
  return storedParity === (popcount(chunkValue) % 2);
}
function extractChunkFromWordIndex(wordIndex) { return wordIndex >> 1; }

// Terminal checksum vocabularies, 32 words each and mutually disjoint. Which
// vocabulary a checksum word belongs to identifies the method that produced it,
// so a validator computes exactly one checksum rather than accepting either.
//
// Every word is exact- and prefix-disjoint from all ten official BIP-39
// wordlists, at least two phonemes from every English location word, spellable
// from hearing it said aloud, and common in spoken English. See
// scripts/checksum_vocab.py, which mechanically re-checks each rule.
const CHECKSUM_CRC_32 = [
  'amber', 'ruby', 'scarlet', 'emerald', 'burgundy', 'crimson', 'lilac', 'indigo',
  'penguin', 'starling', 'walrus', 'chipmunk', 'platypus', 'standard', 'statue', 'rascal',
  'mustard', 'hamlet', 'reactor', 'shaman', 'spectrum', 'sonar', 'relic', 'tactic',
  'pilgrim', 'triad', 'orchid', 'tuxedo', 'outpost', 'pendant', 'hermit', 'surplus',
];

// 31 words, not 32: the additive checksum reduces modulo the prime 31.
const CHECKSUM_ADD_31 = [
  'chestnut', 'hemlock', 'sycamore', 'poplar', 'jasper', 'bedrock', 'garnet', 'mantis',
  'shipyard', 'pretzel', 'fathom', 'stampede', 'tantrum', 'plankton', 'sawdust', 'tapestry',
  'stardust', 'tempest', 'gambit', 'octave', 'tarmac', 'tinder', 'poncho', 'tremor',
  'helix', 'stigma', 'remnant', 'nutmeg', 'anvil', 'cadence', 'trinket',
];

const CRC8_TABLE = new Uint8Array([
  0, 7, 14, 9, 28, 27, 18, 21, 56, 63, 54, 49, 36, 35, 42, 45,
  112, 119, 126, 121, 108, 107, 98, 101, 72, 79, 70, 65, 84, 83, 90, 93,
  224, 231, 238, 233, 252, 251, 242, 245, 216, 223, 214, 209, 196, 195, 202, 205,
  144, 151, 158, 153, 140, 139, 130, 133, 168, 175, 166, 161, 180, 179, 186, 189,
  199, 192, 201, 206, 219, 220, 213, 210, 255, 248, 241, 246, 227, 228, 237, 234,
  183, 176, 185, 190, 171, 172, 165, 162, 143, 136, 129, 134, 147, 148, 157, 154,
  39, 32, 41, 46, 59, 60, 53, 50, 31, 24, 17, 22, 3, 4, 13, 10,
  87, 80, 89, 94, 75, 76, 69, 66, 111, 104, 97, 102, 115, 116, 125, 122,
  137, 142, 135, 128, 149, 146, 155, 156, 177, 182, 191, 184, 173, 170, 163, 164,
  249, 254, 247, 240, 229, 226, 235, 236, 193, 198, 207, 200, 221, 218, 211, 212,
  105, 110, 103, 96, 117, 114, 123, 124, 81, 86, 95, 88, 77, 74, 67, 68,
  25, 30, 23, 16, 5, 2, 11, 12, 33, 38, 47, 40, 61, 58, 51, 52,
  78, 73, 64, 71, 82, 85, 92, 91, 118, 113, 120, 127, 106, 109, 100, 99,
  62, 57, 48, 55, 34, 37, 44, 43, 6, 1, 8, 15, 26, 29, 20, 19,
  174, 169, 160, 167, 178, 181, 188, 187, 150, 145, 152, 159, 138, 141, 132, 131,
  222, 217, 208, 215, 194, 197, 204, 203, 230, 225, 232, 239, 250, 253, 244, 243,
]);

function crc8Bytes(bytes, init = 255) {
  let crc = init;
  for (let i = 0; i < bytes.length; i++) crc = CRC8_TABLE[crc ^ bytes[i]];
  return crc;
}

function computeTerminalChecksumCRC8(wordIndices) {
  const numBytes = Math.ceil((11 * wordIndices.length) / 8);
  const bytes = new Uint8Array(numBytes);
  let bitPos = 0;
  for (const idx of wordIndices) {
    for (let b = 0; b < 11; b++) {
      const bitVal = (idx >> (10 - b)) & 1;
      const byteIdx = Math.floor((bitPos + b) / 8);
      const bitInByte = (bitPos + b) % 8;
      bytes[byteIdx] |= bitVal << (7 - bitInByte);
    }
    bitPos += 11;
  }
  return crc8Bytes(bytes, 255) % 32;
}

// Position-weighted additive checksum: each word's letter sum is multiplied by
// that word's 1-based position. The weighting is what makes it order-sensitive;
// a plain letter sum is unchanged by transposing two words.
//
// The modulus is the prime 31. Every position weight 1..6 and every difference
// between two weights is then invertible mod 31, so detection is uniform across
// positions and error classes. Mod 32 it would not be: gcd(4, 32) = 4, so a
// substitution in the fourth word would slip through ~12.7% of the time.
function computeTerminalChecksumSimple(locationWords) {
  let total = 0;
  locationWords.forEach((word, i) => {
    let letterSum = 0;
    for (const ch of word.toLowerCase()) letterSum += ch.charCodeAt(0) - 96;
    total += (i + 1) * letterSum;
  });
  return total % 31;
}

const isCrcChecksumWord = (w) => CHECKSUM_CRC_32.includes(w.toLowerCase());
const isAdditiveChecksumWord = (w) => CHECKSUM_ADD_31.includes(w.toLowerCase());
const isChecksumWord = (w) => isCrcChecksumWord(w) || isAdditiveChecksumWord(w);

// The terminal checksum vocabulary saywhere.org served before the vocabulary was
// rebuilt for phonetic distinctness (gray/grape, seal/sea, quail/whale). Never
// emitted; kept only so links people already hold still resolve.
//
// The location words never changed, so a legacy phrase still names the right
// place. Only its checksum is unverifiable, because these words no longer index
// into the current vocabulary. None of them is a BIP-39 word, so treating a
// trailing one as a checksum can never swallow a location word.
const LEGACY_CRC_32 = [
  'jade', 'amber', 'khaki', 'teal', 'ruby', 'mint', 'azure', 'onyx',
  'saffron', 'white', 'gray', 'slate', 'pewter', 'lilac', 'fawn', 'beige',
  'bear', 'swan', 'emu', 'robin', 'jay', 'lark', 'moose', 'newt',
  'otter', 'owl', 'quail', 'seal', 'gecko', 'puffin', 'toad', 'wren',
];
const isLegacyChecksumWord = (w) => LEGACY_CRC_32.includes(w.toLowerCase());

// Words that were checksum words and no longer are ("khaki", "toad"). A few
// ("amber", "ruby", "lilac") survive into the current vocabulary at different
// indices and are handled by the normal path.
const isRetiredChecksumWord = (w) => isLegacyChecksumWord(w) && !isChecksumWord(w);

// Anything that should be treated as a trailing checksum for the purposes of
// stripping, routing and highlighting -- current or superseded.
const isAnyChecksumWord = (w) => isChecksumWord(w) || isRetiredChecksumWord(w);

// Would this phrase's checksum have been correct under the superseded vocabulary?
const matchesLegacyChecksum = (wordIndices, word) =>
  LEGACY_CRC_32[computeTerminalChecksumCRC8(wordIndices)] === word.toLowerCase();

function getChecksumWord(index) {
  if (index < 0 || index >= 32) throw new Error(`Checksum index out of range: ${index}`);
  return CHECKSUM_CRC_32[index];
}

// The checksum word says which method produced it, so exactly one checksum is
// computed and compared. Accepting either would double the false-negative rate.
function validateTerminalChecksum(wordIndices, locationWords, providedChecksum) {
  const provided = providedChecksum.toLowerCase();
  if (isAdditiveChecksumWord(provided)) {
    const expectedWord = CHECKSUM_ADD_31[computeTerminalChecksumSimple(locationWords)];
    return expectedWord === provided
      ? { valid: true, algorithm: 'additive', expectedWord }
      : { valid: false, algorithm: null, expectedWord };
  }
  const expectedWord = CHECKSUM_CRC_32[computeTerminalChecksumCRC8(wordIndices)];
  return expectedWord === provided
    ? { valid: true, algorithm: 'crc8', expectedWord }
    : { valid: false, algorithm: null, expectedWord };
}

/* ============================================================
 * Wordlist
 * ============================================================ */
class Wordlist {
  constructor(data) {
    this.version = data.version;
    this.language = data.language;
    this.words = data.words;
    this.wordToIndex = new Map();
    this.words.forEach((word, index) => this.wordToIndex.set(word, index));
    if (this.words.length !== 2048) {
      throw new Error(`Invalid wordlist size: expected 2048, got ${this.words.length}`);
    }
  }
  getWord(index) {
    if (index < 0 || index >= 2048) throw new Error(`Word index out of range: ${index}`);
    return this.words[index];
  }
  getIndex(word) { return this.wordToIndex.get(word.toLowerCase().trim()) ?? null; }
}

// SHA-256 of the canonical wordlist serialization pinned by the spec
// ("Canonical Wordlist and Integrity"): each word in index order, UTF-8,
// every word terminated by a single LF. Computed over the extracted words,
// never over the JSON container, so whitespace and key order can't matter.
const CANONICAL_EN_SHA256 =
  '2f5eed53a4727b4bf8880d8f3f199efc90e58503646d9ff8eff3a2ed3b24dbda';

// Spec MUST: verify before encoding or decoding; a mismatch is fatal. Being
// unable to verify at all (no Web Crypto — only possible outside a secure
// context) is treated the same way rather than silently skipping the check.
async function verifyWordlistDigest(words) {
  if (!globalThis.crypto?.subtle) {
    throw new Error('Cannot verify wordlist digest: Web Crypto is unavailable '
      + '(serve over https or localhost)');
  }
  const canonical = new TextEncoder().encode(words.join('\n') + '\n');
  const digest = await crypto.subtle.digest('SHA-256', canonical);
  const hex = [...new Uint8Array(digest)]
    .map((b) => b.toString(16).padStart(2, '0')).join('');
  if (hex !== CANONICAL_EN_SHA256) {
    throw new Error(`Wordlist digest mismatch: canonical serialization hashes `
      + `to ${hex}, expected ${CANONICAL_EN_SHA256}`);
  }
}

async function loadWordlist(url = '/data/bip39-english.json') {
  const response = await fetch(url);
  if (!response.ok) throw new Error(`Failed to fetch wordlist: ${response.status}`);
  const data = await response.json();
  if (!data.words || !Array.isArray(data.words)) throw new Error('Invalid wordlist format');
  await verifyWordlistDigest(data.words);
  return new Wordlist(data);
}

/* ============================================================
 * Encoder / Decoder
 * ============================================================ */
function geohashChunkToWordIndex(geohash, position) {
  const chunk = geohash.substring(position * 2, position * 2 + 2);
  const chunkValue = (base32CharToIndex(chunk[0]) * 32) + base32CharToIndex(chunk[1]);
  return computeWordWithParity(chunkValue);
}

function wordIndexToGeohashChunk(wordIndex) {
  if (!validateWordParity(wordIndex)) {
    throw new Error(`per-word parity check failed (Layer 1) for word index ${wordIndex}`);
  }
  const chunkValue = extractChunkFromWordIndex(wordIndex);
  return base32IndexToChar(Math.floor(chunkValue / 32)) + base32IndexToChar(chunkValue % 32);
}

class SayWhereEncoder {
  constructor(wordlist) { this.wordlist = wordlist; }
  encode(latitude, longitude, maxPrecision = 5, altitude = null, includeChecksum = false) {
    if (latitude < -90 || latitude > 90) throw new Error(`Invalid latitude: ${latitude}`);
    if (longitude < -180 || longitude > 180) throw new Error(`Invalid longitude: ${longitude}`);
    if (maxPrecision < 1 || maxPrecision > 6) throw new Error(`Invalid maxPrecision: ${maxPrecision}`);

    const geohash = geohashEncode(latitude, longitude, maxPrecision * 2);
    const phrases = [];
    const wordIndicesList = [];

    for (let wordCount = 1; wordCount <= maxPrecision; wordCount++) {
      const wordIndices = [];
      for (let pos = 0; pos < wordCount; pos++) wordIndices.push(geohashChunkToWordIndex(geohash, pos));
      phrases.push(wordIndices.map((idx) => this.wordlist.getWord(idx)).join('.'));
      wordIndicesList.push(wordIndices);
    }

    let checksumWord = null;
    let phrasesWithChecksum = null;
    if (includeChecksum) {
      phrasesWithChecksum = phrases.map((phrase, index) => {
        if (index === 0) return phrase;
        const checksum = getChecksumWord(computeTerminalChecksumCRC8(wordIndicesList[index]));
        return `${phrase}.${checksum}`;
      });
      checksumWord = getChecksumWord(computeTerminalChecksumCRC8(wordIndicesList[maxPrecision - 1]));
    }

    return {
      phrases, phrasesWithChecksum, checksumWord, geohash,
      altitude: altitude !== null ? altitude : null, // metres above WGS-84 (RFC 5870)
      coordinates: { latitude, longitude }, version: this.wordlist.version,
    };
  }
}

class SayWhereDecoder {
  constructor(wordlist) { this.wordlist = wordlist; }

  validateWord(word) {
    const normalized = word.toLowerCase().trim();
    if (normalized.length < 3 || normalized.length > 8) {
      return { valid: false, error: `Word must be 3-8 characters, got ${normalized.length}`, index: null };
    }
    if (!/^[a-z]+$/.test(normalized)) {
      return { valid: false, error: 'Word must contain only lowercase letters', index: null };
    }
    const index = this.wordlist.getIndex(normalized);
    if (index === null) return { valid: false, error: 'Word not found in wordlist', index: null };
    if (!validateWordParity(index)) {
      return { valid: false, error: 'per-word parity check failed (Layer 1) — likely a misheard or mistyped word', index };
    }
    return { valid: true, error: null, index };
  }

  decode(phrase, altitude = null) {
    const words = phrase.toLowerCase().trim().split('.');
    let wordCount = words.length;

    const lastWord = words[words.length - 1];
    const hasChecksum = wordCount > 1 && isAnyChecksumWord(lastWord);
    let locationWords = words;
    let checksumWord = null;
    if (hasChecksum) { locationWords = words.slice(0, -1); checksumWord = lastWord; wordCount = locationWords.length; }

    // The 1-6 limit applies to LOCATION words (checksum already removed): a
    // 6-word phrase plus checksum (7 tokens) is accepted, 7 location words
    // are rejected (spec conformance range).
    if (wordCount < 1 || wordCount > 6) throw new Error(`Invalid phrase length: ${wordCount} location words (expected 1-6)`);

    const wordIndices = [];
    for (const word of locationWords) {
      const v = this.validateWord(word);
      if (!v.valid) throw new Error(`"${word}": ${v.error}`);
      wordIndices.push(v.index);
    }

    // A checksum from the superseded vocabulary cannot be validated against the
    // current one, but the location words are unchanged, so the phrase still
    // names the right place. Resolve it and say the checksum is unverified —
    // never claim it is valid, and never reject the whole phrase over it.
    let checksumValidation = null;
    let legacyChecksum = false;
    if (hasChecksum) {
      if (isRetiredChecksumWord(checksumWord)) {
        legacyChecksum = true;
      } else {
        checksumValidation = validateTerminalChecksum(wordIndices, locationWords, checksumWord);
        if (!checksumValidation.valid) {
          // "amber", "ruby" and "lilac" survive into the current vocabulary at
          // different indices, so a valid legacy phrase can look like a mismatch.
          if (matchesLegacyChecksum(wordIndices, checksumWord)) {
            legacyChecksum = true;
            checksumValidation = null;
          } else {
            throw new Error(`Checksum mismatch: expected "${checksumValidation.expectedWord}", got "${checksumWord}"`);
          }
        }
      }
    }

    const geohash = wordIndices.map(wordIndexToGeohashChunk).join('');
    const decoded = geohashDecode(geohash);
    const bounds = geohashBounds(geohash);
    const decodedAltitude = (altitude !== null && altitude !== 0) ? altitude : null;

    return {
      coordinates: { latitude: decoded.latitude, longitude: decoded.longitude, altitude: decodedAltitude },
      bounds, geohash, precisionLevel: wordCount, altitude: decodedAltitude,
      parityValid: true, // Layer 1: every location word passed per-word LSB parity
      hasChecksum, checksumWord, legacyChecksum,
      checksumValid: checksumValidation ? checksumValidation.valid : null,
      checksumAlgorithm: checksumValidation ? checksumValidation.algorithm : null,
      version: this.wordlist.version,
    };
  }

  validatePhrase(phrase) {
    const words = phrase.toLowerCase().trim().split('.');
    const lastWord = words[words.length - 1];
    const hasChecksum = words.length > 1 && isAnyChecksumWord(lastWord);
    const locationWords = hasChecksum ? words.slice(0, -1) : words;
    if (locationWords.length < 1 || locationWords.length > 6) return { valid: false, errors: [{ word: null, error: 'length' }] };
    const errors = [];
    for (const word of locationWords) {
      const v = this.validateWord(word);
      if (!v.valid) errors.push({ word, error: v.error });
    }
    return { valid: errors.length === 0, errors };
  }
}

/* ============================================================
 * Map (lazy Leaflet)
 * ============================================================ */
const PRECISION_LABELS = ['Regional', 'Metro', 'Neighborhood', 'Street', 'Door', 'Precise'];
// Average cell size per word count (geometric mean of the geohash cell
// dimensions), matching the precision table in the IETF draft.
const PRECISION_SIZES = ['~900 km', '~28 km', '~900 m', '~27 m', '~90 cm', '~2.7 cm'];
const ZOOM_FOR_PRECISION = { 1: 5, 2: 8, 3: 12, 4: 15, 5: 17, 6: 19 };

/* ---- Wayfinding helpers (great-circle distance + initial bearing) ---- */
const COMPASS_16 = ['N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', 'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW'];
const compass16 = (bearing) => COMPASS_16[Math.round((bearing % 360) / 22.5) % 16];

function distanceBearing(lat1, lon1, lat2, lon2) {
  const R = 6371000; // mean Earth radius, metres
  const toRad = (d) => (d * Math.PI) / 180;
  const φ1 = toRad(lat1), φ2 = toRad(lat2);
  const Δφ = toRad(lat2 - lat1), Δλ = toRad(lon2 - lon1);
  const a = Math.sin(Δφ / 2) ** 2 + Math.cos(φ1) * Math.cos(φ2) * Math.sin(Δλ / 2) ** 2;
  const dist = 2 * R * Math.asin(Math.min(1, Math.sqrt(a)));
  const y = Math.sin(Δλ) * Math.cos(φ2);
  const x = Math.cos(φ1) * Math.sin(φ2) - Math.sin(φ1) * Math.cos(φ2) * Math.cos(Δλ);
  const bearing = (Math.atan2(y, x) * 180 / Math.PI + 360) % 360;
  return { dist, bearing };
}

function fmtDistance(m) {
  if (m < 1000) return `${Math.round(m)} m`;
  if (m < 10000) return `${(m / 1000).toFixed(2)} km`;
  if (m < 100000) return `${(m / 1000).toFixed(1)} km`;
  return `${Math.round(m / 1000)} km`;
}

// Parse a "lat, lon" pair (e.g. Google's "-33.881206, 151.127930"); comma or
// whitespace separated. Returns {lat, lon} or null.
function parseLatLon(s) {
  const m = String(s).trim().match(/^(-?\d+(?:\.\d+)?)\s*[,\s]\s*(-?\d+(?:\.\d+)?)$/);
  if (!m) return null;
  const lat = parseFloat(m[1]);
  const lon = parseFloat(m[2]);
  if (isNaN(lat) || isNaN(lon) || lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
  return { lat, lon };
}

/* ---- Offline tiles ---- */
const TILE_URL = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const TILE_ATTR = '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>';
const TILE_CACHE = 'saywhere-tiles-v1';
const OFFLINE_OK = typeof caches !== 'undefined';
const SAVED_KEY = 'saywhere:saved';

// Inline action icons (Feather-style; sized via CSS).
const SVG = (paths) => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${paths}</svg>`;
const ICONS = {
  copy: SVG('<rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/>'),
  directions: SVG('<polygon points="3 11 22 2 13 21 11 13 3 11"/>'),
  share: SVG('<path d="M4 12v8a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-8"/><polyline points="16 6 12 2 8 6"/><line x1="12" y1="2" x2="12" y2="15"/>'),
  save: SVG('<path d="M19 21l-7-5-7 5V5a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2z"/>'),
  cache: SVG('<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/>'),
  qr: SVG('<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><path d="M14 14h3M14 14v3M17.5 17.5h.01M21 14v3M21 17.5v.01M14 21h3M17.5 21h.01M21 21h.01"/>'),
};

// Lazy-load the (vendored) QR generator only when the QR panel is opened.
let qrLibPromise = null;
function loadQRLib() {
  if (window.qrcode) return Promise.resolve(window.qrcode);
  if (qrLibPromise) return qrLibPromise;
  qrLibPromise = new Promise((resolve, reject) => {
    const s = document.createElement('script');
    s.src = '/js/qrcode.js';
    s.async = true;
    s.onload = () => resolve(window.qrcode);
    s.onerror = () => reject(new Error('QR library failed to load'));
    document.head.appendChild(s);
  });
  return qrLibPromise;
}
const tileUrl = (z, x, y) => `https://tile.openstreetmap.org/${z}/${x}/${y}.png`;

// Slippy-map tile coordinates (Web Mercator).
const lonToTileX = (lon, z) => Math.floor(((lon + 180) / 360) * (1 << z));
const latToTileY = (lat, z) => {
  const r = (lat * Math.PI) / 180;
  return Math.floor(((1 - Math.asinh(Math.tan(r)) / Math.PI) / 2) * (1 << z));
};

// A Leaflet tile layer that serves tiles from the Cache Storage API when
// present (so saved areas work offline) and runtime-caches whatever it fetches.
function createTileLayer(L) {
  // OSM renders no real detail past z18 — z19 is the same data scaled. Cap the
  // native zoom at 18 and let Leaflet upscale to 19, so we never fetch (or need
  // to cache) the redundant z19 tiles. ~4x fewer tiles for the same picture.
  const base = { attribution: TILE_ATTR, maxZoom: 19, maxNativeZoom: 18, crossOrigin: true };
  if (!OFFLINE_OK) {
    // Prioritise tiles (the LCP element) and never lazy-load them.
    const Eager = L.TileLayer.extend({
      createTile(coords, done) {
        const img = L.TileLayer.prototype.createTile.call(this, coords, done);
        img.fetchPriority = 'high';
        img.loading = 'eager';
        return img;
      },
    });
    return new Eager(TILE_URL, base);
  }

  let cacheP = null;
  const openCache = () => (cacheP || (cacheP = caches.open(TILE_CACHE)));

  const Cached = L.TileLayer.extend({
    createTile(coords, done) {
      const img = document.createElement('img');
      img.alt = '';
      img.fetchPriority = 'high';  // LCP is a map tile — prioritise it
      img.loading = 'eager';       // never lazy-load tiles (hurts LCP)
      const url = this.getTileUrl(coords);
      (async () => {
        try {
          const cache = await openCache();
          let resp = await cache.match(url);
          if (!resp) {
            resp = await fetch(url, { mode: 'cors', priority: 'high' });
            if (resp && resp.ok) cache.put(url, resp.clone()).catch(() => {});
          }
          if (resp && resp.ok) {
            const obj = URL.createObjectURL(await resp.blob());
            img.onload = () => { URL.revokeObjectURL(obj); done(null, img); };
            img.onerror = () => { URL.revokeObjectURL(obj); done(new Error('tile'), img); };
            img.src = obj;
            return;
          }
        } catch (_) { /* fall through to a direct network load */ }
        img.onload = () => done(null, img);
        img.onerror = () => done(new Error('tile'), img);
        img.src = url;
      })();
      return img;
    },
  });
  return new Cached(TILE_URL, base);
}

let leafletPromise = null;
function loadLeaflet() {
  if (window.L) return Promise.resolve(window.L);
  if (leafletPromise) return leafletPromise;
  leafletPromise = new Promise((resolve, reject) => {
    const css = document.createElement('link');
    css.rel = 'stylesheet';
    css.href = 'https://unpkg.com/leaflet@1.9.4/dist/leaflet.css';
    css.integrity = 'sha256-p4NxAoJBhIIN+hmNHrzRCf9tD/miZyoHS5obTRR9BMY=';
    css.crossOrigin = '';
    document.head.appendChild(css);

    const script = document.createElement('script');
    script.src = 'https://unpkg.com/leaflet@1.9.4/dist/leaflet.js';
    script.integrity = 'sha256-20nQCchB9co0qIjJZRGuk2/Z9VM+kNiyxNV1lvTlZBo=';
    script.crossOrigin = '';
    script.async = true;
    script.onload = () => resolve(window.L);
    script.onerror = () => reject(new Error('Failed to load map library'));
    document.head.appendChild(script);
  });
  return leafletPromise;
}

class MapController {
  constructor(containerId) {
    this.containerId = containerId;
    this.map = null;
    this.marker = null;
    this.boundingBox = null;
    this.clickCallback = null;
    this.pending = null; // location requested before map was ready
    this.fromMarker = null; // "you are here" dot for wayfinding
    this.routeLine = null;  // dashed line from you to the target
  }

  async init() {
    const L = await loadLeaflet();
    // Lowest zoom at which the world still fills the given height (so the map
    // uses the full screen height with no grey letterboxing).
    const fitZoom = (h) => Math.max(1, Math.ceil(Math.log2((h || 256) / 256)));
    this.map = L.map(this.containerId, {
      zoomControl: false,
      attributionControl: false,
      // Set minZoom as a creation option (NOT via setMinZoom afterwards): a
      // post-creation setMinZoom triggers a zoom animation that races with and
      // drops the initial decode's fitBounds, leaving phrase links zoomed out.
      minZoom: fitZoom(window.innerHeight),
      // Google-style: the world repeats east-west, but is locked north-south so
      // you can't over-scroll past the poles. A wide (finite) longitude bound is
      // effectively no horizontal limit; finite avoids a NaN centre.
      maxBounds: [[-85.0511, -1e6], [85.0511, 1e6]],
      maxBoundsViscosity: 1.0,
      // Keep the pin / cell box / route visible as you pan across world copies.
      worldCopyJump: true,
    }).setView([20, 0], 2);
    // Re-fit the min zoom to the height on resize / rotation (post-load, so it
    // won't interfere with the initial framing).
    this.map.on('resize', () => this.map.setMinZoom(fitZoom(this.map.getSize().y)));
    L.control.zoom({ position: 'topright' }).addTo(this.map);
    L.control.attribution({ position: 'bottomright', prefix: false }).addTo(this.map);
    createTileLayer(L).addTo(this.map);

    // Inline SVG marker so the pin needs no CDN image — works offline.
    this.pin = L.divIcon({
      className: 'sw-pin',
      html: '<svg width="28" height="40" viewBox="0 0 28 40" aria-hidden="true" focusable="false" xmlns="http://www.w3.org/2000/svg">'
        + '<path d="M14 39C13 38 1 24 1 14 1 6.8 6.8 1 14 1s13 5.8 13 13c0 10-12 24-13 25z" fill="#2563eb" stroke="#fff" stroke-width="2"/>'
        + '<circle cx="14" cy="14" r="5.5" fill="#fff"/></svg>',
      iconSize: [28, 40],
      iconAnchor: [14, 40],
    });

    this.map.on('click', (e) => {
      if (!this.clickCallback) return;
      // When zoomed out the world repeats, so Leaflet can report a longitude
      // outside [-180,180] (e.g. -323). wrap() normalises it; clamp latitude for
      // clicks in the grey void above/below the map.
      const ll = e.latlng.wrap();
      this.clickCallback(Math.max(-90, Math.min(90, ll.lat)), ll.lng);
    });

    document.body.classList.add('map-ready');
    if (this.pending) { const p = this.pending; this.pending = null; this.setLocation(p.lat, p.lon, p.bounds, p.zoom); }
    return this;
  }

  onMapClick(cb) { this.clickCallback = cb; }

  // fly: animate the camera (smooth contextual zoom) instead of snapping.
  // move: false draws the marker/box without changing the view (caller frames it).
  setLocation(lat, lon, bounds = null, zoom = null, fly = false, move = true, duration = null) {
    if (!this.map) { this.pending = { lat, lon, bounds, zoom }; return; }
    const L = window.L;
    this.clear();
    const rect = bounds ? [[bounds.south, bounds.west], [bounds.north, bounds.east]] : null;

    // Draw the marker + cell box. During a fly we wait for the camera to
    // settle before dropping the marker — otherwise Leaflet translates the map
    // pane while the marker only re-anchors at the ends, so it visibly "swims"
    // across and appears to pass through the view.
    const seq = (this._locSeq = (this._locSeq || 0) + 1);
    let drawn = false;
    const draw = () => {
      if (drawn || seq !== this._locSeq || !this.map) return;
      drawn = true;
      // The marker is informational, not a control — keep it out of the a11y
      // tree (no interactive/button semantics, not keyboard-focusable).
      const markerOpts = { interactive: false, keyboard: false };
      if (this.pin) markerOpts.icon = this.pin;
      this.marker = L.marker([lat, lon], markerOpts).addTo(this.map);
      if (rect) {
        this.boundingBox = L.rectangle(rect, {
          color: '#2563eb', weight: 2, fillColor: '#2563eb', fillOpacity: 0.12, interactive: false,
        }).addTo(this.map);
      }
    };

    if (move && fly) {
      const d = duration || 1.0;
      this.map.once('moveend', draw);
      setTimeout(draw, Math.round(d * 1000) + 250); // fallback if the view doesn't actually move
      if (rect) this.map.flyToBounds(rect, { padding: this.fitPadding(), maxZoom: 19, duration: d });
      else if (zoom !== null) this.map.flyTo([lat, lon], zoom, { duration: d });
      else this.map.flyTo([lat, lon], this.map.getZoom(), { duration: duration || 0.8 });
    } else {
      draw();
      if (move) {
        if (rect) this.map.fitBounds(rect, { padding: this.fitPadding(), maxZoom: 19 });
        else if (zoom !== null) this.map.setView([lat, lon], zoom);
        else this.map.panTo([lat, lon]);
      }
    }
  }

  // Keep the marker clear of the bottom sheet on mobile / the side panel on desktop.
  fitPadding() {
    if (window.matchMedia('(min-width: 768px)').matches) return [60, 60];
    return [40, 40];
  }

  // Draw / update the "you → target" line and start dot. fit=true frames both points once.
  setRoute(fromLat, fromLon, toLat, toLon, fit = false, fly = false) {
    if (!this.map) return;
    const L = window.L;
    const latlngs = [[fromLat, fromLon], [toLat, toLon]];
    if (!this.fromMarker) {
      this.fromMarker = L.circleMarker([fromLat, fromLon], {
        radius: 7, color: '#fff', weight: 2, fillColor: '#2563eb', fillOpacity: 1, interactive: false,
      }).addTo(this.map);
    } else {
      this.fromMarker.setLatLng([fromLat, fromLon]);
    }
    if (!this.routeLine) {
      this.routeLine = L.polyline(latlngs, { color: '#2563eb', weight: 3, dashArray: '6 9', opacity: 0.85, interactive: false }).addTo(this.map);
    } else {
      this.routeLine.setLatLngs(latlngs);
    }
    if (fit) {
      const opts = { padding: this.fitPadding(), maxZoom: 17 };
      if (fly) this.map.flyToBounds(latlngs, { ...opts, duration: 1.0 });
      else this.map.fitBounds(latlngs, opts);
    }
  }

  clearRoute() {
    if (!this.map) return;
    if (this.fromMarker) { this.map.removeLayer(this.fromMarker); this.fromMarker = null; }
    if (this.routeLine) { this.map.removeLayer(this.routeLine); this.routeLine = null; }
  }

  clear() {
    if (!this.map) return;
    if (this.marker) { this.map.removeLayer(this.marker); this.marker = null; }
    if (this.boundingBox) { this.map.removeLayer(this.boundingBox); this.boundingBox = null; }
    this.clearRoute();
  }

  invalidate() { if (this.map) this.map.invalidateSize(); }
  getZoom() { return this.map ? this.map.getZoom() : 12; }

  // Current view as a Nominatim viewbox string (left,top,right,bottom) to bias
  // search results toward what the user is looking at.
  getViewbox() {
    if (!this.map) return null;
    const b = this.map.getBounds();
    return [b.getWest(), b.getNorth(), b.getEast(), b.getSouth()].map((v) => v.toFixed(5)).join(',');
  }

  // Enumerate tiles covering `bounds` from a whole-area-visible zoom up to the
  // deepest zoom that fits within a fixed tile budget. So small areas reach full
  // street detail (z18) while large areas (e.g. a 2-word phrase) are saved as a
  // coarser overview — any phrase is saveable, detail scales to area size.
  // z18 is the deepest native OSM zoom (z19 is just upscaled), so we stop there.
  tilesForArea(bounds) {
    const MAX_NATIVE = 18;
    const BUDGET = 400; // tiles per save — bounded for OSM-policy friendliness
    const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
    const range = (z) => {
      const n = 1 << z;
      let x0 = clamp(lonToTileX(bounds.west, z), 0, n - 1);
      let x1 = clamp(lonToTileX(bounds.east, z), 0, n - 1);
      let y0 = clamp(latToTileY(bounds.north, z), 0, n - 1);
      let y1 = clamp(latToTileY(bounds.south, z), 0, n - 1);
      if (x1 < x0) [x0, x1] = [x1, x0];
      if (y1 < y0) [y0, y1] = [y1, y0];
      return [x0, x1, y0, y1];
    };
    // Lowest zoom where the area roughly fits a tile (so it's visible whole),
    // but never deeper than ~z15 as a floor so small areas keep some context.
    let fitZ = 3;
    for (let z = MAX_NATIVE; z >= 3; z--) {
      const [x0, x1, y0, y1] = range(z);
      if (x1 - x0 <= 1 && y1 - y0 <= 1) { fitZ = z; break; }
    }
    const minZ = clamp(Math.min(fitZ, 15), 3, MAX_NATIVE);
    const tiles = [];
    let maxZoom = minZ;
    for (let z = minZ; z <= MAX_NATIVE; z++) {
      const [x0, x1, y0, y1] = range(z);
      const count = (x1 - x0 + 1) * (y1 - y0 + 1);
      if (tiles.length && tiles.length + count > BUDGET) break; // always keep minZ
      for (let x = x0; x <= x1; x++) for (let y = y0; y <= y1; y++) tiles.push([z, x, y]);
      maxZoom = z;
    }
    return { tiles, minZoom: minZ, maxZoom };
  }

  // Download tiles for `bounds` into Cache Storage so the area works offline.
  // Detail scales to area size (see tilesForArea). onProgress(done, total) opt.
  async downloadArea(bounds, onProgress) {
    if (!OFFLINE_OK) throw new Error('Offline caching is not supported here.');
    const { tiles, minZoom, maxZoom } = this.tilesForArea(bounds);
    const total = tiles.length;
    if (!total) return { total: 0 };

    const cache = await caches.open(TILE_CACHE);
    const queue = tiles.slice();
    let done = 0;
    // OSM tile policy: at most ~2 download threads, no hammering. Throttle each
    // worker so we stay gentle on the public tile servers.
    const THREADS = 2;
    const DELAY_MS = 150;
    const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
    const worker = async () => {
      while (queue.length) {
        const [z, x, y] = queue.pop();
        const url = tileUrl(z, x, y);
        try {
          if (!(await cache.match(url))) {
            const r = await fetch(url, { mode: 'cors' });
            if (r && r.ok) await cache.put(url, r);
            await sleep(DELAY_MS); // only throttle when we actually hit the network
          }
        } catch (_) { /* skip a failed tile */ }
        done++;
        if (onProgress) onProgress(done, total);
      }
    };
    await Promise.all(Array.from({ length: THREADS }, worker));
    return { total, minZoom, maxZoom };
  }
}

/* ============================================================
 * Router (path-based phrase URLs, e.g. /word1/word2/word3)
 * ============================================================ */
class Router {
  constructor() { this.callbacks = []; this.current = null; this.isNavigating = false; }
  init() {
    window.addEventListener('popstate', () => this.handleRouteChange());
    this.handleRouteChange();
    return this;
  }
  handleRouteChange() {
    if (this.isNavigating) return;
    this.current = this.parse();
    this.callbacks.forEach((cb) => cb(this.current));
  }
  parse() {
    const params = new URLSearchParams(window.location.search);
    const altitude = params.has('alt') ? (parseFloat(params.get('alt')) || null) : null;
    const cleanPath = window.location.pathname.replace(/^\/+/, '');
    if (!cleanPath || cleanPath === 'index.html') return { type: 'home', altitude };
    if (params.has('coords')) {
      const c = params.get('coords').split(',');
      if (c.length === 2) {
        return { type: 'coords', coords: { lat: parseFloat(c[0]), lon: parseFloat(c[1]) }, precision: parseInt(params.get('p')) || 5, altitude };
      }
    }
    const words = cleanPath.split('/').filter((w) => w.length > 0);
    if (words.length >= 1 && words.length <= 7 && words.every((w) => /^[a-z]+$/i.test(w))) {
      return { type: 'phrase', phrase: words.join('.').toLowerCase(), altitude };
    }
    return { type: 'home', altitude };
  }
  navigateToPhrase(phrase, altitude = null, replace = false) {
    const path = `/${phrase.split('.').join('/')}`;
    const url = (altitude !== null && altitude !== 0) ? `${path}?alt=${altitude}` : path;
    this.write(url, replace);
  }
  navigateToHome(replace = false) { this.write('/', replace); }
  write(url, replace) {
    this.isNavigating = true;
    if (replace) window.history.replaceState({}, '', url); else window.history.pushState({}, '', url);
    this.current = this.parse();
    this.isNavigating = false;
  }
  onRouteChange(cb) { this.callbacks.push(cb); }
  getCurrentRoute() { return this.current; }
}

/* ============================================================
 * Bottom sheet (mobile) — drag + snap points
 * ============================================================ */
class BottomSheet {
  constructor(el) {
    this.el = el;
    this.handle = el.querySelector('.sheet-grabber');
    this.peek = el.querySelector('.sheet-peek');
    this.state = 'peek'; // peek | full (no intermediate "half" — it confused users)
    this.dragging = false;
    this.moved = false;
    this.startY = 0;
    this.startTranslate = 0;
    this.lastY = 0;
    this.lastT = 0;
    this.velocity = 0; // px/ms, positive = downward
    this.bind();
    this.apply('peek', false);
  }

  isMobile() { return !window.matchMedia('(min-width: 768px)').matches; }

  // Height of the always-visible region (grabber + pinned peek bar).
  peekVisible() {
    return (this.handle ? this.handle.offsetHeight : 0) + (this.peek ? this.peek.offsetHeight : 0);
  }

  snapTranslate(state) {
    const sheetH = this.el.offsetHeight; // == 92vh
    if (state === 'full') return 0;
    return Math.max(0, sheetH - this.peekVisible()); // peek: reveal grabber + words
  }

  currentTranslate() {
    const m = /translateY\(([-\d.]+)px\)/.exec(this.el.style.transform);
    return m ? parseFloat(m[1]) : this.snapTranslate(this.state);
  }

  apply(state, animate = true) {
    if (!this.isMobile()) { this.el.style.transition = 'none'; this.el.style.transform = ''; this.el.dataset.state = 'docked'; return; }
    this.state = state;
    this.el.style.transition = animate ? 'transform .32s cubic-bezier(.22,.61,.36,1)' : 'none';
    this.el.style.transform = `translateY(${this.snapTranslate(state)}px)`;
    this.el.dataset.state = state;
  }

  // Re-apply the current resting position (e.g. after the peek bar's height changes).
  reflow() { if (this.isMobile()) this.apply(this.state, true); }

  expand() { if (this.isMobile() && this.state === 'peek') this.apply('full'); }
  collapse() { if (this.isMobile()) this.apply('peek'); }
  toggle() { if (this.isMobile()) this.apply(this.state === 'peek' ? 'full' : 'peek'); }
  nextState() { return this.state === 'peek' ? 'full' : 'peek'; }

  snapNearest(t) {
    return [['full', this.snapTranslate('full')], ['peek', this.snapTranslate('peek')]]
      .sort((a, b) => Math.abs(a[1] - t) - Math.abs(b[1] - t))[0][0];
  }

  bind() {
    const SLOP = 8;     // px before a press becomes a drag
    const FLICK = 0.5;  // px/ms threshold for a directional flick
    const onDown = (e) => {
      if (!this.isMobile()) return;
      this.dragging = true;
      this.moved = false;
      this.startY = e.clientY;
      this.lastY = e.clientY;
      this.lastT = e.timeStamp;
      this.velocity = 0;
      this.startTranslate = this.currentTranslate();
      this.el.style.transition = 'none';
      try { e.currentTarget.setPointerCapture(e.pointerId); } catch (_) { /* unsupported */ }
    };
    const onMove = (e) => {
      if (!this.dragging) return;
      const dy = e.clientY - this.startY;
      if (Math.abs(dy) > SLOP) this.moved = true;
      const t = Math.max(0, Math.min(this.startTranslate + dy, this.snapTranslate('peek')));
      this.el.style.transform = `translateY(${t}px)`;
      const dt = e.timeStamp - this.lastT;
      if (dt > 0) this.velocity = (e.clientY - this.lastY) / dt;
      this.lastY = e.clientY;
      this.lastT = e.timeStamp;
      if (e.cancelable) e.preventDefault();
    };
    const onUp = () => {
      if (!this.dragging) return;
      this.dragging = false;
      if (!this.moved) { this.apply(this.nextState()); return; } // tap = cycle, no double-jump
      const t = this.currentTranslate();
      let target;
      if (this.velocity > FLICK) target = 'peek';       // flick down → close
      else if (this.velocity < -FLICK) target = 'full'; // flick up → open
      else target = this.snapNearest(t);
      this.apply(target);
    };

    // Pointer Events unify mouse + touch and avoid the synthetic-click double-fire.
    this.handle.addEventListener('pointerdown', onDown);
    this.handle.addEventListener('pointermove', onMove);
    this.handle.addEventListener('pointerup', onUp);
    this.handle.addEventListener('pointercancel', onUp);
    this.handle.addEventListener('keydown', (e) => {
      if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); this.apply(this.nextState()); }
    });

    window.addEventListener('resize', () => this.apply(this.state, false));
  }
}

// Levenshtein edit distance, with early-out once it exceeds `max` (for "did
// you mean" suggestions over the wordlist).
function editDistance(a, b, max = 2) {
  if (Math.abs(a.length - b.length) > max) return max + 1;
  let prev = Array.from({ length: b.length + 1 }, (_, i) => i);
  for (let i = 1; i <= a.length; i++) {
    const cur = [i];
    let rowMin = i;
    for (let j = 1; j <= b.length; j++) {
      const cost = a[i - 1] === b[j - 1] ? 0 : 1;
      cur[j] = Math.min(cur[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost);
      if (cur[j] < rowMin) rowMin = cur[j];
    }
    if (rowMin > max) return max + 1;
    prev = cur;
  }
  return prev[b.length];
}

/* ============================================================
 * UI Controller
 * ============================================================ */
class UIController {
  constructor(encoder, decoder, mapController, router) {
    this.encoder = encoder;
    this.decoder = decoder;
    this.map = mapController;
    this.router = router;
    this.mode = 'encode';
    this.el = {};
    this.target = null;   // {lat, lon} of the currently shown place
    this.watchId = null;  // geolocation watch handle while directions are active
    this._dirFirst = false;
  }

  init() {
    this.cache();
    this.saved = this.loadSaved();
    this.bind();
    this.sheet = new BottomSheet(this.el.sheet);

    // Re-fit the peek phrase to one line when the width changes (rotation, etc.).
    window.addEventListener('resize', () => this.fitPeek());

    // Tapping the pinned peek bar toggles the sheet open/closed.
    this.el.peekWords.addEventListener('click', () => this.sheet.toggle());
    this.el.peekCopy.addEventListener('click', (e) => {
      e.stopPropagation();
      if (this._lastPhrase) this.copy(this._lastPhrase, this.el.peekCopy);
    });

    const clearOfflineLink = document.getElementById('clear-offline');
    if (clearOfflineLink) clearOfflineLink.addEventListener('click', (e) => { e.preventDefault(); this.clearOffline(); });

    this.map.onMapClick((lat, lon) => {
      this.setMode('encode');
      this.el.lat.value = lat.toFixed(6);
      this.el.lon.value = lon.toFixed(6);
      this.handleEncode(true); // fly in + collapse the sheet so the map stays prominent
    });

    // QR overlay controls (the overlay is a single shared element).
    this.el.qrClose.addEventListener('click', () => this.closeQR());
    this.el.qrOverlay.querySelector('.qr-backdrop').addEventListener('click', () => this.closeQR());
    this.el.qrTabPlace.addEventListener('click', () => this.setQrMode('place'));
    this.el.qrTabDir.addEventListener('click', () => this.setQrMode('geo'));
    window.addEventListener('keydown', (e) => { if (e.key === 'Escape') this.closeQR(); });

    this.resetPeek();
    this.router.onRouteChange((route) => this.handleRoute(route));
    const route = this.router.getCurrentRoute();
    if (route) this.handleRoute(route);
    this.updatePrecisionLabel(parseInt(this.el.precision.value));
    return this;
  }

  cache() {
    const $ = (id) => document.getElementById(id);
    this.el = {
      sheet: $('sheet'),
      lat: $('latitude'), lon: $('longitude'),
      phrase: $('phrase'), phraseSuggest: $('phrase-suggest'),
      precision: $('precision'), precisionLabel: $('precision-label'),
      checksum: $('include-checksum'),
      altitude: $('altitude'),
      encodeBtn: $('encode-btn'), decodeBtn: $('decode-btn'),
      locateBtn: $('locate-btn'), locateFab: $('locate-fab'), clearBtn: $('clear-btn'),
      results: $('results'), error: $('error'),
      address: $('address'), searchBtn: $('search-btn'), addressSuggest: $('address-suggest'),
      tabEncode: $('tab-encode'), tabDecode: $('tab-decode'), tabRoute: $('tab-route'), tabSaved: $('tab-saved'),
      paneEncode: $('pane-encode'), paneDecode: $('pane-decode'), paneRoute: $('pane-route'), paneSaved: $('pane-saved'),
      savedList: $('saved-list'),
      routeFrom: $('route-from'), routeTo: $('route-to'), routeBtn: $('route-btn'), routeSwap: $('route-swap'),
      routeFromSuggest: $('route-from-suggest'), routeToSuggest: $('route-to-suggest'),
      peekWords: $('peek-words'), peekCopy: $('peek-copy'), peekWay: $('peek-way'),
      wayfinding: $('wayfinding'), wayTop: $('way-top'),
      qrOverlay: $('qr-overlay'), qrClose: $('qr-close'), qrCode: $('qr-code'), qrCaption: $('qr-caption'),
      qrTabPlace: $('qr-tab-place'), qrTabDir: $('qr-tab-dir'),
      qrGmaps: $('qr-gmaps'), qrAmaps: $('qr-amaps'), qrOsm: $('qr-osm'),
    };
  }

  /* ---- Wayfinding: my location → the shown place ---- */
  setTarget(lat, lon) {
    const changed = !this.target || Math.abs(this.target.lat - lat) > 1e-9 || Math.abs(this.target.lon - lon) > 1e-9;
    this.target = { lat, lon };
    if (changed && this.watchId !== null) this.stopDirections(); // target moved — drop the old route
  }

  toggleDirections() { this.watchId !== null ? this.stopDirections() : this.startDirections(); }

  startDirections() {
    if (!this.target) return;
    if (!navigator.geolocation) { this.showError('Geolocation is not supported by your browser.'); return; }
    this._dirFirst = true;
    this.updateDirectionsButton(true);
    if (this.sheet) this.sheet.collapse(); // minimise the sheet so the map shows
    this.startCompass(); // rotate the arrow as the phone turns (needs a gesture on iOS)
    this.watchId = navigator.geolocation.watchPosition(
      (pos) => {
        const me = { lat: pos.coords.latitude, lon: pos.coords.longitude };
        const { dist, bearing } = distanceBearing(me.lat, me.lon, this.target.lat, this.target.lon);
        this.map.setRoute(me.lat, me.lon, this.target.lat, this.target.lon, this._dirFirst);
        this._dirFirst = false;
        this.updateWay(dist, bearing);
        this.updateDirectionsButton(true);
      },
      (err) => {
        const msg = err.code === err.PERMISSION_DENIED
          ? 'Location permission denied — can’t show directions.'
          : 'Could not get your location for directions.';
        this.showError(msg);
        this.stopDirections();
      },
      { enableHighAccuracy: true, maximumAge: 3000, timeout: 15000 }
    );
  }

  stopDirections() {
    if (this.watchId !== null) { navigator.geolocation.clearWatch(this.watchId); this.watchId = null; }
    this.stopCompass();
    this.map.clearRoute();
    this.clearWay();
    this.updateDirectionsButton(false);
  }

  // The arrow points to the destination. With a live device heading (Directions
  // on a phone) it rotates as you turn — bearing − heading; otherwise it's
  // north-relative (matches the north-up map / static Route).
  updateWay(dist, bearing) {
    this._bearing = bearing;
    const html = '<span class="way-arrow" aria-hidden="true"></span>'
      + `${fmtDistance(dist)} · ${compass16(bearing)} · ${Math.round(bearing)}°`;
    for (const el of [this.el.peekWay, this.el.wayfinding, this.el.wayTop]) {
      if (!el) continue;
      el.innerHTML = html;
      el.hidden = false;
    }
    this.applyRotation();
    if (this.sheet) this.sheet.reflow();
  }

  applyRotation() {
    if (this._bearing == null) return;
    const rot = ((((this._heading != null ? this._bearing - this._heading : this._bearing)) % 360) + 360) % 360;
    for (const el of [this.el.peekWay, this.el.wayfinding, this.el.wayTop]) {
      const a = el && el.querySelector('.way-arrow');
      if (a) a.style.transform = `rotate(${rot.toFixed(0)}deg)`;
    }
  }

  // Device compass (DeviceOrientation). iOS needs a permission prompt from a
  // user gesture — hence started from the Directions button tap.
  startCompass() {
    if (this._compassOn) return;
    const begin = () => {
      if (this._compassOn) return;
      this._onOrient = (e) => {
        let h = null;
        if (typeof e.webkitCompassHeading === 'number') h = e.webkitCompassHeading; // iOS
        else if (e.absolute && typeof e.alpha === 'number') h = (360 - e.alpha) % 360; // standard
        if (h == null || isNaN(h)) return;
        if (this._heading == null || Math.abs(h - this._heading) > 1) { this._heading = h; this.applyRotation(); }
      };
      window.addEventListener('deviceorientationabsolute', this._onOrient, true);
      window.addEventListener('deviceorientation', this._onOrient, true);
      this._compassOn = true;
    };
    const D = window.DeviceOrientationEvent;
    if (D && typeof D.requestPermission === 'function') {
      D.requestPermission().then((r) => { if (r === 'granted') begin(); }).catch(() => {});
    } else if (D) {
      begin();
    }
  }

  stopCompass() {
    if (this._onOrient) {
      window.removeEventListener('deviceorientationabsolute', this._onOrient, true);
      window.removeEventListener('deviceorientation', this._onOrient, true);
      this._onOrient = null;
    }
    this._compassOn = false;
    this._heading = null;
  }

  clearWay() {
    for (const el of [this.el.peekWay, this.el.wayfinding, this.el.wayTop]) {
      if (!el) continue;
      el.hidden = true;
      el.innerHTML = '';
    }
    if (this.sheet) this.sheet.reflow();
  }

  /* ---- QR hand-off ---- */
  // SayWhere share link for the current place (words + optional altitude).
  shareUrl() {
    const phrase = this._lastPhrase || '';
    const path = `${window.location.origin}/${phrase.split('.').join('/')}`;
    return this._altitude ? `${path}?alt=${this._altitude}` : path;
  }
  // Google Maps turn-by-turn directions to the destination.
  directionsUrl() {
    const { lat, lon } = this.target;
    return `https://www.google.com/maps/dir/?api=1&destination=${lat},${lon}`;
  }
  // geo: URI (RFC 5870 core) for handing off to any map app. The bare
  // `geo:lat,lon` only *centres* the map in Google Maps; the `?q=lat,lon` query
  // (Android geo-intent extension) drops an actual pin. Coordinates go in both
  // the path (read by strict RFC 5870 parsers) and the query (read by map apps);
  // no label, to stay unambiguous for apps that text-search the query.
  geoUri() {
    const { lat, lon } = this.target;
    const ll = `${lat.toFixed(6)},${lon.toFixed(6)}`;
    return `geo:${ll}?q=${ll}`;
  }

  openQR() {
    if (!this.target) return;
    this.setQrMode('place');
    this.el.qrOverlay.hidden = false;
  }
  closeQR() { this.el.qrOverlay.hidden = true; }

  // Map links that just open the location (a pin) — used for a single place.
  locationLinks(lat, lon) {
    return {
      google: `https://www.google.com/maps/search/?api=1&query=${lat},${lon}`,
      apple: `https://maps.apple.com/?ll=${lat},${lon}&q=${lat},${lon}`,
      osm: `https://www.openstreetmap.org/?mlat=${lat}&mlon=${lon}#map=18/${lat}/${lon}`,
    };
  }

  setQrMode(mode) {
    this._qrMode = mode;
    this.el.qrTabPlace.classList.toggle('active', mode === 'place');
    this.el.qrTabDir.classList.toggle('active', mode === 'geo');
    this.renderQR();
  }

  async renderQR() {
    if (!this.target) return;
    const { lat, lon } = this.target;
    // "Open in" links just show the location (single place).
    const L = this.locationLinks(lat, lon);
    this.el.qrGmaps.href = L.google;
    this.el.qrAmaps.href = L.apple;
    this.el.qrOsm.href = L.osm;

    const text = this._qrMode === 'geo' ? this.geoUri() : this.shareUrl();
    this.el.qrCaption.textContent = this._qrMode === 'geo'
      ? 'Scan to open in a map app (geo: / RFC 5870)'
      : 'Scan to open this place in SayWhere';
    this.el.qrCode.textContent = '…';
    try {
      const factory = await loadQRLib();
      const qr = factory(0, 'M');
      qr.addData(text);
      qr.make();
      this.el.qrCode.innerHTML = qr.createSvgTag({ cellSize: 6, margin: 2, scalable: true });
    } catch (_) {
      this.el.qrCode.textContent = 'QR unavailable offline';
    }
  }

  updateDirectionsButton(active) {
    const b = this.el.results.querySelector('.btn-directions');
    if (!b) return;
    b.classList.toggle('active', active);
    b.title = active ? 'Stop directions' : 'Directions';
    b.setAttribute('aria-label', b.title);
  }

  // Update the pinned peek bar (the words shown while the sheet is minimised).
  updatePeek(phrase) {
    this._lastPhrase = phrase;
    this.el.peekWords.classList.remove('placeholder');
    this.el.peekWords.innerHTML = this.highlight(this.withAlt(phrase));
    this.el.peekCopy.hidden = false;
    this.fitPeek();
    if (this.sheet) this.sheet.reflow();
  }

  // Shrink the peek phrase's font just enough to keep it on a single line
  // (mono width scales ~linearly with font size), down to a floor. Avoids
  // mid-word wrapping on long phrases.
  fitPeek() {
    const el = this.el.peekWords;
    if (!el) return;
    el.style.fontSize = '';
    if (el.classList.contains('placeholder')) return;
    const avail = el.clientWidth;
    if (avail > 0 && el.scrollWidth > avail) {
      const base = parseFloat(getComputedStyle(el).fontSize);
      el.style.fontSize = `${Math.max(base * (avail / el.scrollWidth) * 0.98, base * 0.6)}px`;
    }
  }

  resetPeek() {
    this._lastPhrase = null;
    this.el.peekWords.classList.add('placeholder');
    this.el.peekWords.style.fontSize = '';
    this.el.peekWords.textContent = 'Your words will appear here';
    this.el.peekCopy.hidden = true;
    this.clearWay();
    if (this.sheet) this.sheet.reflow();
  }

  // Fly faster when the new place is near the last one: the more leading words
  // two phrases share, the closer they are (shared geohash prefix). Steep curve
  // so a 3-word match (same ~600 m neighbourhood) is clearly quicker.
  flyDuration(newWords) {
    const strip = (w) => (w.length && isAnyChecksumWord(w[w.length - 1]) ? w.slice(0, -1) : w);
    const a = strip(this._lastWords || []);
    const b = strip(newWords || []);
    if (!a.length) return 1.0; // no previous location → default
    let k = 0;
    while (k < a.length && k < b.length && a[k] === b[k]) k++;
    const byShared = [1.5, 1.1, 0.8, 0.45, 0.35, 0.3]; // shared words → seconds
    return byShared[Math.min(k, byShared.length - 1)];
  }

  bind() {
    this.el.tabEncode.addEventListener('click', () => this.setMode('encode'));
    this.el.tabDecode.addEventListener('click', () => this.setMode('decode'));
    // Explicit actions fly the camera in for context; typing/dragging stays instant.
    this.el.encodeBtn.addEventListener('click', () => this.handleEncode(true));
    this.el.decodeBtn.addEventListener('click', () => this.handleDecode(true));
    this.el.clearBtn.addEventListener('click', () => this.handleClear());
    this.el.locateBtn.addEventListener('click', () => this.handleUseLocation());
    this.el.locateFab.addEventListener('click', () => this.handleUseLocation());

    this.el.searchBtn.addEventListener('click', () => this.handleSearch());

    // Saved-location typeahead on the search box and both route fields.
    this.attachSuggest(this.el.address, this.el.addressSuggest, (phrase) => {
      this.el.address.value = '';
      this.openSaved(phrase);
    });
    this.attachSuggest(this.el.routeFrom, this.el.routeFromSuggest, (phrase) => {
      this.el.routeFrom.value = this.labelFor(phrase);
      this.runRoute(true);
    });
    this.attachSuggest(this.el.routeTo, this.el.routeToSuggest, (phrase) => {
      this.el.routeTo.value = this.labelFor(phrase);
      this.runRoute(true);
    });

    // Split a pasted "lat, lon" pair across the two coordinate fields. Handled
    // on paste because a type=number field rejects the comma'd string outright.
    this.el.lat.addEventListener('paste', (e) => {
      const text = (e.clipboardData || window.clipboardData)?.getData('text') || '';
      const c = parseLatLon(text);
      if (c) {
        e.preventDefault();
        this.el.lat.value = c.lat.toFixed(6);
        this.el.lon.value = c.lon.toFixed(6);
        this.handleEncode(true);
      }
    });

    this.el.precision.addEventListener('input', (e) => {
      this.updatePrecisionLabel(parseInt(e.target.value));
      if (this.el.lat.value && this.el.lon.value) this.handleEncode(); // instant while dragging
    });

    // Re-encode when the checksum toggle / altitude change so the phrase updates.
    this.el.checksum.addEventListener('change', () => { if (this.el.lat.value && this.el.lon.value) this.handleEncode(); });
    this.el.altitude.addEventListener('input', () => { if (this.mode === 'encode' && this.el.lat.value && this.el.lon.value) this.handleEncode(); });
    this.el.tabSaved.addEventListener('click', () => this.setMode('saved'));

    this.el.phrase.addEventListener('input', () => this.debouncedDecode());
    this.el.phrase.addEventListener('paste', () => setTimeout(() => this.handleDecode(true), 50));
    this.attachPhraseTypeahead();

    // Route tab
    this.el.tabRoute.addEventListener('click', () => this.setMode('route'));
    this.el.routeBtn.addEventListener('click', () => this.runRoute(true));
    this.el.routeSwap.addEventListener('click', () => {
      const f = this.el.routeFrom.value;
      this.el.routeFrom.value = this.el.routeTo.value;
      this.el.routeTo.value = f;
      this.runRoute(true);
    });
    this.el.routeFrom.addEventListener('input', () => this.debouncedRoute());
    this.el.routeTo.addEventListener('input', () => this.debouncedRoute());

    const enter = (input, fn) => input.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); fn(); } });
    enter(this.el.address, () => this.handleSearch());
    enter(this.el.lat, () => this.handleEncode(true));
    enter(this.el.lon, () => this.handleEncode(true));
    enter(this.el.phrase, () => this.handleDecode(true));
    enter(this.el.routeFrom, () => this.runRoute(true));
    enter(this.el.routeTo, () => this.runRoute(true));
  }

  setMode(mode) {
    this.mode = mode;
    const panes = {
      encode: [this.el.tabEncode, this.el.paneEncode],
      decode: [this.el.tabDecode, this.el.paneDecode],
      route: [this.el.tabRoute, this.el.paneRoute],
      saved: [this.el.tabSaved, this.el.paneSaved],
    };
    for (const key of Object.keys(panes)) {
      const [tab, pane] = panes[key];
      const on = key === mode;
      tab.classList.toggle('active', on);
      tab.setAttribute('aria-selected', String(on));
      pane.hidden = !on;
    }
    // Prefill the route destination with the last shown phrase, as a convenience.
    if (mode === 'route' && this._lastPhrase && !this.el.routeFrom.value && !this.el.routeTo.value) {
      this.el.routeTo.value = this._lastPhrase;
    }
    if (mode === 'saved') this.renderSaved();
    // Results panel is the "current location/route" — irrelevant on the Saved list.
    this.el.results.hidden = (mode === 'saved');
    this.clearError();
  }

  /* ---- Saved locations (localStorage) ---- */
  loadSaved() {
    try { return JSON.parse(localStorage.getItem(SAVED_KEY)) || []; } catch (_) { return []; }
  }
  persistSaved() {
    try { localStorage.setItem(SAVED_KEY, JSON.stringify(this.saved)); } catch (_) { /* private mode */ }
  }
  isSaved(phrase) { return (this.saved || []).some((s) => s.phrase === phrase); }

  // Save click: if already saved, remove; otherwise reveal the inline label
  // field (asks for an optional name in-app, no browser prompt).
  onSaveClick(btn) {
    const phrase = btn.dataset.phrase;
    if (!phrase) return;
    if (this.isSaved(phrase)) {
      this.saved = this.saved.filter((s) => s.phrase !== phrase);
      this.persistSaved();
      this.updateSaveButton(btn);
      this.toast('Removed from saved');
      if (this.mode === 'saved') this.renderSaved();
      return;
    }
    const form = btn.closest('.result-card')?.querySelector('.save-form');
    if (!form) { this.addSaved(phrase, ''); this.updateSaveButton(btn); this.toast('Saved'); return; }
    form.hidden = false;
    const input = form.querySelector('.save-label');
    input.value = '';
    input.focus();
  }

  confirmSave(form) {
    const card = form.closest('.result-card');
    const btn = card.querySelector('.btn-save');
    const phrase = btn.dataset.phrase;
    const label = form.querySelector('.save-label').value.trim();
    this.addSaved(phrase, label);
    form.hidden = true;
    this.updateSaveButton(btn);
    this.toast(label ? `Saved as “${label}”` : 'Saved');
    if (this.mode === 'saved') this.renderSaved();
  }

  addSaved(phrase, label) {
    const existing = this.saved.find((s) => s.phrase === phrase);
    if (existing) existing.label = label;
    else this.saved.unshift({ phrase, label, ts: Date.now() });
    this.persistSaved();
  }

  updateSaveButton(btn) {
    const on = this.isSaved(btn.dataset.phrase);
    btn.classList.toggle('active', on);
    btn.title = on ? 'Saved (tap to remove)' : 'Save';
    btn.setAttribute('aria-label', btn.title);
  }

  renderSaved() {
    if (!this.saved || !this.saved.length) {
      this.el.savedList.innerHTML = '<p class="saved-empty">No saved locations yet. Tap “Save” on a result to keep it here (stored only on this device).</p>';
      return;
    }
    this.el.savedList.innerHTML = this.saved.map((s) => `
      <div class="saved-item">
        <button type="button" class="s-open" data-phrase="${s.phrase}">
          ${s.label ? `<span class="s-label">${this.esc(s.label)}</span>` : ''}
          <code>${this.highlight(s.phrase)}</code>
        </button>
        <button type="button" class="s-rename" data-phrase="${s.phrase}" aria-label="Rename">✎</button>
        <button type="button" class="saved-del" data-phrase="${s.phrase}" aria-label="Remove">×</button>
      </div>`).join('');
    this.el.savedList.querySelectorAll('.s-open').forEach((b) => b.addEventListener('click', () => this.openSaved(b.dataset.phrase)));
    this.el.savedList.querySelectorAll('.s-rename').forEach((b) => b.addEventListener('click', () => this.renameSaved(b.dataset.phrase)));
    this.el.savedList.querySelectorAll('.saved-del').forEach((b) => b.addEventListener('click', () => this.removeSaved(b.dataset.phrase)));
  }

  openSaved(phrase) {
    this.setMode('decode');
    this.el.phrase.value = phrase;
    this.handleDecode(true);
  }
  renameSaved(phrase) {
    const s = this.saved.find((x) => x.phrase === phrase);
    if (!s) return;
    const label = prompt('Label for this place:', s.label || '');
    if (label === null) return;
    s.label = label.trim();
    this.persistSaved();
    this.renderSaved();
  }
  removeSaved(phrase) {
    this.saved = this.saved.filter((s) => s.phrase !== phrase);
    this.persistSaved();
    this.renderSaved();
  }

  esc(s) {
    return String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  }

  normalizePhrase(v) {
    return v.trim().toLowerCase().replace(/\s+/g, '.').replace(/\.+/g, '.').replace(/^\.|\.$/g, '');
  }

  // Parse a phrase that may carry altitude per draft-saywhere-geocoding-02:
  //   a bare phrase, the spec "word.word.word[.checksum]:METRES" form, a full
  //   "urn:saywhere:LANG:...:METRES" URN, or a shared URL/path (?alt= in metres).
  // Altitude is signed metres above the WGS-84 ellipsoid (RFC 5870).
  // Returns { phrase, altitude } with altitude in metres.
  parsePhraseInput(raw) {
    let s = String(raw || '').trim();
    let altitude = null;
    // URL query form: ?alt=<metres>
    const q = s.match(/[?&]alt=(-?\d+(?:\.\d+)?)/i);
    if (q) altitude = parseFloat(q[1]);
    s = s.replace(/[?#].*$/, '').replace(/^https?:\/\/[^/]+/i, '');
    const urn = s.match(/^urn:saywhere:[a-z]{2}:(.+)$/i);
    if (urn) s = urn[1];
    if (s.includes('/')) s = s.split('/').filter(Boolean).join('.'); // path → dotted
    // Spec altitude: trailing ":<METRES>" (signed decimal metres).
    const u = s.match(/:(-?\d+(?:\.\d+)?)\s*$/);
    if (u) { altitude = parseFloat(u[1]); s = s.replace(/:-?\d+(?:\.\d+)?\s*$/, ''); }
    return { phrase: this.normalizePhrase(s), altitude };
  }

  // Phrase carrying the current altitude as spec metres (word.word.word:METRES).
  // Up to two decimals, trailing zeros trimmed (canonical form, RFC 5870 metres).
  withAlt(phrase) {
    if (!this._altitude) return phrase;
    const m = Number(this._altitude.toFixed(2));
    return m ? `${phrase}:${m}` : phrase;
  }

  // True when the search input is a SayWhere phrase / URN / saywhere URL rather
  // than an address: no spaces, and every word is a known location or checksum
  // word. A bare dotted phrase needs 2+ words to avoid matching a common word.
  looksLikePhrase(q) {
    const s = q.trim();
    if (/\s/.test(s)) return false; // addresses have spaces; phrases don't
    const explicit = /^urn:saywhere:/i.test(s) || /saywhere\.(org|pages\.dev)/i.test(s);
    if (!explicit && !s.includes('.')) return false;
    const segs = this.parsePhraseInput(s).phrase.split('.').filter(Boolean);
    if (!segs.length || (!explicit && segs.length < 2)) return false;
    const wl = this.decoder.wordlist;
    return segs.every((w) => wl.getIndex(w) !== null || isAnyChecksumWord(w));
  }

  // Forward-geocode an address via OpenStreetMap Nominatim, then encode it.
  // Search-on-submit only (no per-keystroke autocomplete), throttled ≥1s and
  // cached — per Nominatim's usage policy.
  async handleSearch() {
    const q = this.el.address.value.trim();
    if (!q) return;

    // Accept a pasted "lat, lon" pair directly — no geocoding needed.
    const coord = parseLatLon(q);
    if (coord) {
      this.setMode('encode');
      this.el.lat.value = coord.lat.toFixed(6);
      this.el.lon.value = coord.lon.toFixed(6);
      this.handleEncode(true);
      return;
    }

    // A SayWhere phrase / URN / saywhere URL → decode it directly (no geocoding).
    if (this.looksLikePhrase(q)) {
      const { phrase, altitude } = this.parsePhraseInput(q);
      this.el.address.value = '';
      if (this.el.addressSuggest) this.el.addressSuggest.hidden = true;
      this.setMode('decode');
      this.el.phrase.value = altitude != null ? `${phrase}:${altitude}` : phrase;
      this.handleDecode(true);
      return;
    }

    // Exact saved-label match → navigate to that saved place (no geocoding).
    const labelHit = (this.saved || []).find((sv) => sv.label && sv.label.toLowerCase() === q.toLowerCase());
    if (labelHit) { this.el.address.value = ''; if (this.el.addressSuggest) this.el.addressSuggest.hidden = true; this.openSaved(labelHit.phrase); return; }

    if (!this._geoCache) this._geoCache = new Map();

    const apply = (hit) => {
      this.setMode('encode');
      this.el.lat.value = (+hit.lat).toFixed(6);
      this.el.lon.value = (+hit.lon).toFixed(6);
      this.handleEncode(true);
      if (hit.display_name) this.toast(hit.display_name.split(',').slice(0, 2).join(',').trim());
    };

    const key = q.toLowerCase();
    if (this._geoCache.has(key)) { const h = this._geoCache.get(key); h ? apply(h) : this.showError(`No match for “${q}”.`); return; }

    // The button is disabled for the duration of each request, so searches are
    // naturally serialised (one in flight at a time) — well within 1 req/sec.
    const btn = this.el.searchBtn;
    const orig = btn.textContent;
    btn.disabled = true; btn.textContent = 'Searching…';
    try {
      this.clearError();
      const lang = navigator.language || 'en';
      const vb = this.map.getViewbox();
      let url = `https://nominatim.openstreetmap.org/search?format=jsonv2&addressdetails=1&limit=1`
        + `&accept-language=${encodeURIComponent(lang)}&q=${encodeURIComponent(q)}`;
      if (vb) url += `&viewbox=${vb}&bounded=0`; // bias toward the current view
      const resp = await fetch(url, { headers: { Accept: 'application/json' } });
      if (!resp.ok) throw new Error(`search failed (${resp.status})`);
      const data = await resp.json();
      const hit = Array.isArray(data) && data[0] ? data[0] : null;
      this._geoCache.set(key, hit);
      if (hit) apply(hit); else this.showError(`No match for “${q}”.`);
    } catch (_) {
      this.showError('Address search is unavailable right now.');
    } finally {
      btn.disabled = false; btn.textContent = orig;
    }
  }

  // Reusable saved-location typeahead for a text input + a <ul> dropdown.
  attachSuggest(input, listEl, onPick) {
    if (!input || !listEl) return;
    const hide = () => { listEl.hidden = true; listEl.innerHTML = ''; };
    const render = () => {
      const q = input.value.trim().toLowerCase();
      const matches = (!q || !this.saved || !this.saved.length) ? [] : this.saved.filter((sv) =>
        (sv.label && sv.label.toLowerCase().includes(q)) || sv.phrase.toLowerCase().includes(q)).slice(0, 6);
      if (!matches.length) { hide(); return; }
      listEl.innerHTML = matches.map((sv) => `
        <li data-phrase="${sv.phrase}">
          <span class="sg-label">${sv.label ? this.esc(sv.label) : sv.phrase}</span>
          <span class="sg-phrase">${sv.phrase}</span>
        </li>`).join('');
      // mousedown fires before the input's blur, so the pick isn't lost.
      listEl.querySelectorAll('li').forEach((li) => li.addEventListener('mousedown', (e) => {
        e.preventDefault(); hide(); onPick(li.dataset.phrase);
      }));
      listEl.hidden = false;
    };
    input.addEventListener('input', render);
    input.addEventListener('focus', render);
    input.addEventListener('blur', () => setTimeout(hide, 150));
  }

  // Words that actually decode: BIP-39 words with valid LSB parity (the real
  // location-word set, ~1024) plus the 32 terminal-checksum words.
  decodableWords() {
    if (!this._decodable) {
      const pool = [];
      this.decoder.wordlist.words.forEach((w, i) => { if (validateWordParity(i)) pool.push(w); });
      this._decodable = pool.concat(CHECKSUM_32);
    }
    return this._decodable;
  }

  // Typeahead for the phrase field: completes the word currently being typed
  // (prefix match), and when nothing matches offers "Did you mean?" (closest
  // words by edit distance). Suggestions are drawn from decodableWords() so
  // every pick yields a phrase that actually decodes.
  attachPhraseTypeahead() {
    const input = this.el.phrase, listEl = this.el.phraseSuggest;
    if (!input || !listEl) return;
    const hide = () => { listEl.hidden = true; listEl.innerHTML = ''; };
    const render = () => {
      const segs = input.value.toLowerCase().split(/[.\s]+/);
      const cur = segs[segs.length - 1];
      if (!cur) { hide(); return; }
      const pool = this.decodableWords();
      let head = '';
      let words = pool.filter((w) => w.startsWith(cur) && w !== cur).slice(0, 6);
      if (!words.length) {
        // Already a valid word (or too short) → nothing to suggest.
        if (cur.length < 2 || pool.includes(cur)) { hide(); return; }
        words = pool.map((w) => [w, editDistance(cur, w)])
          .filter(([, d]) => d <= 2).sort((a, b) => a[1] - b[1]).slice(0, 5).map((x) => x[0]);
        if (!words.length) { hide(); return; }
        head = `<li class="sg-head">Did you mean?</li>`;
      }
      listEl.innerHTML = head + words.map((w) => `<li class="sg-word" data-word="${w}">${w}</li>`).join('');
      listEl.querySelectorAll('li.sg-word').forEach((li) => li.addEventListener('mousedown', (e) => {
        e.preventDefault();
        input.value = [...segs.slice(0, -1), li.dataset.word].join('.');
        hide();
        input.focus();
        this.handleDecode(true);
      }));
      listEl.hidden = false;
    };
    input.addEventListener('input', render);
    input.addEventListener('focus', render);
    input.addEventListener('blur', () => setTimeout(hide, 150));
  }

  // Friendly name for a saved phrase (its label, or the phrase itself).
  labelFor(phrase) {
    const s = (this.saved || []).find((x) => x.phrase === phrase);
    return s && s.label ? s.label : phrase;
  }

  // Resolve a route field value (a saved label or a raw phrase) to a phrase.
  resolveRouteValue(v) {
    const t = String(v || '').trim();
    if (!t) return '';
    const hit = (this.saved || []).find((s) => s.label && s.label.toLowerCase() === t.toLowerCase());
    return hit ? hit.phrase : this.normalizePhrase(t);
  }

  /* ---- Actions ---- */
  handleEncode(fly = false) {
    try {
      this.clearError();
      this.stopDirections(); // showing a single place — drop any active route line
      const lat = parseFloat(this.el.lat.value);
      const lon = parseFloat(this.el.lon.value);
      const precision = parseInt(this.el.precision.value);
      const altitude = this.getAltitude();
      this._altitude = altitude; // remembered so Copy/Share can include it
      // Surface a set altitude so it isn't hidden in the collapsed section
      // (parity with decode) — makes the ":<metres>" in the result discoverable.
      if (altitude) this.el.altitude.closest('details')?.setAttribute('open', '');
      const includeChecksum = this.el.checksum.checked;
      if (isNaN(lat) || isNaN(lon)) throw new Error('Enter a valid latitude and longitude.');

      const result = this.encoder.encode(lat, lon, precision, altitude, includeChecksum);
      this.renderEncode(result, precision);

      const decoded = this.decoder.decode(result.phrases[precision - 1], altitude);
      this._areaBounds = decoded.bounds;
      const newWords = result.phrases[precision - 1].split('.');
      const dur = fly ? this.flyDuration(newWords) : null;
      // Pin the exact input point (the real address/click), but frame the cell
      // box for the phrase — so the marker isn't offset to the cell centre.
      this.map.setLocation(lat, lon, decoded.bounds, ZOOM_FOR_PRECISION[precision], fly, true, dur);
      this._lastWords = newWords;
      this.setTarget(lat, lon);

      const target = includeChecksum && result.phrasesWithChecksum
        ? result.phrasesWithChecksum[precision - 1]
        : result.phrases[precision - 1];
      this.router.navigateToPhrase(target, altitude, true);
      // A committed action (button/Enter/search/locate/map-click) → minimise the
      // sheet so the map + pin show. Live edits (slider, toggles) pass fly=false.
      if (fly && this.sheet) this.sheet.collapse();
    } catch (e) {
      this.showError(e.message);
    }
  }

  handleDecode(fly = false) {
    try {
      this.clearError();
      this.stopDirections(); // showing a single place — drop any active route line
      // Accept a bare phrase, a "phrase?alt=N", or a full shared URL.
      const parsed = this.parsePhraseInput(this.el.phrase.value);
      const phrase = parsed.phrase;
      if (!phrase) { this.el.results.innerHTML = ''; return; }
      const altitude = parsed.altitude != null ? parsed.altitude : this.getAltitude();
      if (parsed.altitude != null) {
        this.el.altitude.value = parsed.altitude;
        this.el.altitude.closest('details')?.setAttribute('open', '');
      }
      this._altitude = altitude;
      const result = this.decoder.decode(phrase, altitude);
      this.renderDecode(result, phrase);
      this._areaBounds = result.bounds;
      // Carry the decoded location into the Encode tab so changing precision
      // there can re-encode (e.g. make the phrase less precise).
      this.el.lat.value = result.coordinates.latitude.toFixed(6);
      this.el.lon.value = result.coordinates.longitude.toFixed(6);
      if (result.precisionLevel >= 1 && result.precisionLevel <= 6) {
        this.el.precision.value = result.precisionLevel;
        this.updatePrecisionLabel(result.precisionLevel);
      }
      const newWords = phrase.split('.');
      const dur = fly ? this.flyDuration(newWords) : null;
      this.map.setLocation(result.coordinates.latitude, result.coordinates.longitude, result.bounds, null, fly, true, dur);
      this._lastWords = newWords;
      this.setTarget(result.coordinates.latitude, result.coordinates.longitude);
      this.router.navigateToPhrase(phrase, altitude, true);
      // Committed decode (button/Enter/paste/open-saved/search) → minimise the
      // sheet so the decoded pin shows. Live typing decodes with fly=false.
      if (fly && this.sheet) this.sheet.collapse();
    } catch (e) {
      this.el.results.innerHTML = '';
      this.stopDirections();
      this.resetPeek();
      this.showError(e.message);
    }
  }

  debouncedDecode() {
    clearTimeout(this._decodeTimer);
    const phrase = this.el.phrase.value.trim().toLowerCase().replace(/\s+/g, '.');
    if (!phrase) { this.el.results.innerHTML = ''; this.clearError(); return; }
    // Only auto-decode once the phrase looks complete (validates cleanly).
    this._decodeTimer = setTimeout(() => {
      const v = this.decoder.validatePhrase(phrase);
      if (v.valid) this.handleDecode();
    }, 250);
  }

  // Distance + bearing between two SayWhere phrases (no GPS needed).
  runRoute(fly = false) {
    try {
      this.clearError();
      this.stopDirections(); // route owns the map line + readout from here
      const from = this.resolveRouteValue(this.el.routeFrom.value); // saved label or phrase
      const to = this.resolveRouteValue(this.el.routeTo.value);
      if (!from || !to) { this.el.results.innerHTML = ''; this.resetPeek(); this.map.clear(); return; }

      const a = this.decoder.decode(from);
      const b = this.decoder.decode(to);
      const { dist, bearing } = distanceBearing(
        a.coordinates.latitude, a.coordinates.longitude,
        b.coordinates.latitude, b.coordinates.longitude,
      );

      this.renderRoute(from, to, a.coordinates, b.coordinates, dist, bearing);
      this.map.setLocation(b.coordinates.latitude, b.coordinates.longitude, null, null, false, false); // destination pin, no view change
      this.map.setRoute(a.coordinates.latitude, a.coordinates.longitude, b.coordinates.latitude, b.coordinates.longitude, true, fly);
      this.updateWay(dist, bearing);
      this.updatePeek(to);
    } catch (e) {
      this.el.results.innerHTML = '';
      this.resetPeek();
      this.showError(e.message);
    }
  }

  debouncedRoute() {
    clearTimeout(this._routeTimer);
    const f = this.resolveRouteValue(this.el.routeFrom.value);
    const t = this.resolveRouteValue(this.el.routeTo.value);
    if (!f || !t) return;
    this._routeTimer = setTimeout(() => {
      if (this.decoder.validatePhrase(f).valid && this.decoder.validatePhrase(t).valid) this.runRoute();
    }, 300);
  }

  handleClear() {
    this.el.lat.value = '';
    this.el.lon.value = '';
    this.el.phrase.value = '';
    this.el.routeFrom.value = '';
    this.el.routeTo.value = '';
    this.el.results.innerHTML = '';
    this.stopDirections();
    this.target = null;
    this._lastWords = null;
    this._areaBounds = null;
    this.resetPeek();
    this.clearError();
    this.map.clear();
    this.router.navigateToHome(true);
  }

  // Save the current place's area for offline use. Detail scales to area size,
  // so any phrase (even 1–2 words) is saveable — coarse areas as an overview.
  async downloadOffline(btn) {
    if (!OFFLINE_OK) { this.toast('Offline maps aren’t supported here'); return; }
    if (!this._areaBounds) return;
    btn.disabled = true;
    btn.classList.add('loading');
    try {
      const res = await this.map.downloadArea(this._areaBounds, (d, t) => {
        btn.title = `Caching ${Math.round((d / t) * 100)}%`;
      });
      btn.classList.remove('loading');
      if (!res.total) { this.toast('Nothing to cache for this area'); btn.disabled = false; btn.title = 'Cache area for offline'; return; }
      btn.classList.add('copied');
      this.toast(`Cached ${res.total} tiles up to z${res.maxZoom} for offline`);
      setTimeout(() => { btn.classList.remove('copied'); btn.disabled = false; btn.title = 'Cache area for offline'; }, 2000);
    } catch (_) {
      btn.classList.remove('loading');
      this.toast('Offline download failed');
      btn.disabled = false;
    }
  }

  async clearOffline() {
    if (!OFFLINE_OK) return;
    try { await caches.delete(TILE_CACHE); this.toast('Offline maps cleared'); }
    catch (_) { this.toast('Could not clear offline maps'); }
  }

  handleUseLocation() {
    if (!navigator.geolocation) { this.showError('Geolocation is not supported by your browser.'); return; }
    const fab = this.el.locateFab;
    fab.classList.add('loading');
    this.el.locateBtn.disabled = true;
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        this.setMode('encode');
        this.el.lat.value = pos.coords.latitude.toFixed(6);
        this.el.lon.value = pos.coords.longitude.toFixed(6);
        this.handleEncode(true); // collapses the sheet so the located pin shows
        fab.classList.remove('loading');
        this.el.locateBtn.disabled = false;
      },
      (err) => {
        let msg = 'Could not get your location.';
        if (err.code === err.PERMISSION_DENIED) msg = 'Location permission denied. Enter coordinates manually.';
        else if (err.code === err.TIMEOUT) msg = 'Location request timed out. Try again.';
        this.showError(msg);
        fab.classList.remove('loading');
        this.el.locateBtn.disabled = false;
      },
      { enableHighAccuracy: true, timeout: 10000, maximumAge: 60000 }
    );
  }

  handleRoute(route) {
    // Apply an altitude from the URL (?alt=) to the form before encoding/decoding,
    // otherwise getAltitude() reads the empty field and the value is dropped.
    if (route.altitude !== null && route.altitude !== undefined) {
      this.el.altitude.value = route.altitude;
      this.el.altitude.closest('details')?.setAttribute('open', '');
    }
    if (route.type === 'phrase' && route.phrase) {
      this.setMode('decode');
      this.el.phrase.value = route.phrase;
      this.handleDecode();
    } else if (route.type === 'coords' && route.coords) {
      this.setMode('encode');
      this.el.lat.value = route.coords.lat.toFixed(6);
      this.el.lon.value = route.coords.lon.toFixed(6);
      if (route.precision) { this.el.precision.value = route.precision; this.updatePrecisionLabel(route.precision); }
      this.handleEncode();
    }
  }

  /* ---- Rendering ---- */
  renderEncode(result, precision) {
    const phrases = result.phrasesWithChecksum || result.phrases;
    const useChecksum = result.checksumWord !== null;
    const primary = phrases[precision - 1];

    const others = phrases
      .map((phrase, i) => ({ phrase, i }))
      .filter((x) => x.i !== precision - 1)
      .map((x) => this.precisionRow(x.phrase, x.i))
      .join('');

    this.el.results.innerHTML = `
      <div class="result-card">
        <div class="result-meta">${precision} word${precision > 1 ? 's' : ''} · ${PRECISION_LABELS[precision - 1]} · ${PRECISION_SIZES[precision - 1]}${useChecksum ? ' · <span class="ok">✓ checksum</span>' : ''}</div>
        <div class="phrase-primary" data-phrase="${primary}">
          <code>${this.highlight(this.withAlt(primary))}</code>
        </div>
        <div class="result-actions">
          <button type="button" class="icon-btn btn-copy" data-phrase="${primary}" aria-label="Copy" title="Copy">${ICONS.copy}</button>
          <button type="button" class="icon-btn btn-directions" aria-label="Directions" title="Directions">${ICONS.directions}</button>
          <button type="button" class="icon-btn btn-share" data-phrase="${primary}" aria-label="Share" title="Share">${ICONS.share}</button>
          <button type="button" class="icon-btn btn-save" data-phrase="${primary}" aria-label="Save" title="Save">${ICONS.save}</button>
          <button type="button" class="icon-btn btn-offline" aria-label="Cache area for offline" title="Cache area for offline">${ICONS.cache}</button>
          <button type="button" class="icon-btn btn-qr" aria-label="Show QR code" title="Show QR code">${ICONS.qr}</button>
        </div>
        <form class="save-form" hidden>
          <input type="text" class="save-label" placeholder="Label (optional)" autocomplete="off" maxlength="60">
          <button type="submit" class="btn-copy save-confirm">Save</button>
          <button type="button" class="btn-ghost save-cancel">Cancel</button>
        </form>
      </div>
      <details class="result-extra">
        <summary>Other precisions</summary>
        <div class="precision-list">${others}</div>
      </details>
      ${this.coordsBlock(result.coordinates, result.geohash, result.altitude, useChecksum ? result.checksumWord : null)}
    `;
    this.bindResultButtons();
    this.updatePeek(primary);
  }

  renderDecode(result, phrase) {
    // No "parity OK" badge: a successful decode always passed Layer 1 (it would
    // have thrown otherwise), so an always-green tick carries no information.
    // Layer 1 still surfaces on FAILURE via the decode error message.
    let checksum = '';
    if (result.legacyChecksum) {
      // The location words are unchanged, so the place is right; only the
      // checksum is from a vocabulary we no longer index into.
      checksum = `<div class="result-meta"><span class="warn">⚠ checksum not verified</span> · <code>${result.checksumWord}</code> is from an older SayWhere version</div>`;
    } else if (result.hasChecksum) {
      checksum = `<div class="result-meta"><span class="ok">✓ checksum valid</span> (${result.checksumAlgorithm}) · <code>${result.checksumWord}</code></div>`;
    }
    this.el.results.innerHTML = `
      <div class="result-card">
        <div class="result-meta">${result.precisionLevel} word${result.precisionLevel > 1 ? 's' : ''} · ${PRECISION_LABELS[result.precisionLevel - 1] || ''}</div>
        <div class="phrase-primary" data-phrase="${phrase}"><code>${this.highlight(this.withAlt(phrase))}</code></div>
        ${checksum}
        <div class="result-actions">
          <button type="button" class="icon-btn btn-copy" data-phrase="${phrase}" aria-label="Copy" title="Copy">${ICONS.copy}</button>
          <button type="button" class="icon-btn btn-directions" aria-label="Directions" title="Directions">${ICONS.directions}</button>
          <button type="button" class="icon-btn btn-share" data-phrase="${phrase}" aria-label="Share" title="Share">${ICONS.share}</button>
          <button type="button" class="icon-btn btn-save" data-phrase="${phrase}" aria-label="Save" title="Save">${ICONS.save}</button>
          <button type="button" class="icon-btn btn-offline" aria-label="Cache area for offline" title="Cache area for offline">${ICONS.cache}</button>
          <button type="button" class="icon-btn btn-qr" aria-label="Show QR code" title="Show QR code">${ICONS.qr}</button>
        </div>
        <form class="save-form" hidden>
          <input type="text" class="save-label" placeholder="Label (optional)" autocomplete="off" maxlength="60">
          <button type="submit" class="btn-copy save-confirm">Save</button>
          <button type="button" class="btn-ghost save-cancel">Cancel</button>
        </form>
      </div>
      ${this.coordsBlock(result.coordinates, result.geohash, result.altitude, null, result.bounds)}
    `;
    this.bindResultButtons();
    this.updatePeek(phrase);
  }

  renderRoute(from, to, a, b, dist, bearing) {
    // In route mode the map links give directions A → B.
    const g = `https://www.google.com/maps/dir/?api=1&origin=${a.latitude},${a.longitude}&destination=${b.latitude},${b.longitude}`;
    const ap = `https://maps.apple.com/?saddr=${a.latitude},${a.longitude}&daddr=${b.latitude},${b.longitude}&dirflg=d`;
    const o = `https://www.openstreetmap.org/directions?from=${a.latitude}%2C${a.longitude}&to=${b.latitude}%2C${b.longitude}`;
    this.el.results.innerHTML = `
      <div class="result-card">
        <div class="result-meta">Route · as the crow flies</div>
        <div class="route-readout">
          <span class="route-dist">${fmtDistance(dist)}</span>
          <span class="route-bear"><span class="way-arrow" aria-hidden="true" style="transform:rotate(${bearing.toFixed(0)}deg)"></span> ${compass16(bearing)} · ${Math.round(bearing)}°</span>
        </div>
        <dl class="coords">
          <dt>From</dt><dd>${this.routeEndpointHtml(from)}</dd>
          <dt>To</dt><dd>${this.routeEndpointHtml(to)}</dd>
        </dl>
        <div class="coords-actions">
          <a class="btn-ghost" href="${g}" target="_blank" rel="noopener">Google&nbsp;Maps</a>
          <a class="btn-ghost" href="${ap}" target="_blank" rel="noopener">Apple&nbsp;Maps</a>
          <a class="btn-ghost" href="${o}" target="_blank" rel="noopener">OSM</a>
        </div>
      </div>
    `;
  }

  // Show a route endpoint as its saved label (with the phrase beneath) or just
  // the phrase if it isn't saved.
  routeEndpointHtml(phrase) {
    const s = (this.saved || []).find((x) => x.phrase === phrase);
    return s && s.label
      ? `${this.esc(s.label)}<br><code>${phrase}</code>`
      : `<code>${phrase}</code>`;
  }

  precisionRow(phrase, index) {
    return `
      <button type="button" class="precision-row btn-copy" data-phrase="${phrase}">
        <span class="precision-tag">${index + 1}w · ${PRECISION_SIZES[index]}</span>
        <code>${phrase}</code>
      </button>`;
  }

  coordsBlock(coords, geohash, altitude, checksumWord, bounds) {
    return `
      <details class="result-extra coords-details">
        <summary>Coordinates & details</summary>
        <dl class="coords">
          <dt>Latitude</dt><dd>${coords.latitude.toFixed(6)}°</dd>
          <dt>Longitude</dt><dd>${coords.longitude.toFixed(6)}°</dd>
          ${altitude ? `<dt>Altitude</dt><dd>${altitude} m</dd>` : ''}
          <dt>Geohash</dt><dd><code>${geohash}</code></dd>
          ${checksumWord ? `<dt>Checksum</dt><dd><code>${checksumWord}</code> (CRC-8)</dd>` : ''}
          <dt>Address</dt><dd class="result-address"><button type="button" class="link-btn addr-show">Show nearest address</button></dd>
        </dl>
        <div class="coords-actions">
          <a class="btn-ghost" href="https://www.google.com/maps/search/?api=1&query=${coords.latitude},${coords.longitude}" target="_blank" rel="noopener">Google&nbsp;Maps</a>
          <a class="btn-ghost" href="https://maps.apple.com/?ll=${coords.latitude},${coords.longitude}&q=${coords.latitude},${coords.longitude}" target="_blank" rel="noopener">Apple&nbsp;Maps</a>
          <a class="btn-ghost" href="https://www.openstreetmap.org/?mlat=${coords.latitude}&mlon=${coords.longitude}#map=18/${coords.latitude}/${coords.longitude}" target="_blank" rel="noopener">OSM</a>
          <button type="button" class="btn-ghost btn-copy-coords" data-coords="${coords.latitude.toFixed(6)}, ${coords.longitude.toFixed(6)}">Copy coords</button>
        </div>
      </details>`;
  }

  highlight(phrase) {
    // Render an optional trailing ":<metres>" altitude as a muted suffix, the
    // words (checksum word underlined) before it.
    const m = /^(.*?)(:-?\d+(?:\.\d+)?)$/.exec(phrase);
    const alt = m ? `<span class="alt">${m[2]}</span>` : '';
    const words = (m ? m[1] : phrase).split('.')
      .map((w) => isAnyChecksumWord(w) ? `<span class="csum">${w}</span>` : w)
      .join('<span class="dot">.</span>');
    return words + alt;
  }

  bindResultButtons() {
    this.el.results.querySelectorAll('.btn-copy').forEach((btn) => {
      btn.addEventListener('click', () => this.copy(this.withAlt(btn.dataset.phrase), btn));
    });
    this.el.results.querySelectorAll('.btn-copy-coords').forEach((btn) => {
      btn.addEventListener('click', () => this.copy(btn.dataset.coords, btn));
    });
    this.el.results.querySelectorAll('.btn-share').forEach((btn) => {
      btn.addEventListener('click', () => this.share(btn.dataset.phrase));
    });
    this.el.results.querySelectorAll('.btn-directions').forEach((btn) => {
      btn.addEventListener('click', () => this.toggleDirections());
    });
    this.el.results.querySelectorAll('.btn-offline').forEach((btn) => {
      btn.addEventListener('click', () => this.downloadOffline(btn));
    });
    this.el.results.querySelectorAll('.btn-qr').forEach((btn) => {
      btn.addEventListener('click', () => this.openQR());
    });
    // Reverse-geocode the nearest address only on an explicit button press.
    const addrBtn = this.el.results.querySelector('.addr-show');
    if (addrBtn) addrBtn.addEventListener('click', () => this.loadAddress(addrBtn.closest('.result-address')));
    this.el.results.querySelectorAll('.btn-save').forEach((btn) => {
      this.updateSaveButton(btn);
      btn.addEventListener('click', () => this.onSaveClick(btn));
    });
    const saveForm = this.el.results.querySelector('.save-form');
    if (saveForm) {
      saveForm.addEventListener('submit', (e) => { e.preventDefault(); this.confirmSave(saveForm); });
      saveForm.querySelector('.save-cancel')?.addEventListener('click', () => { saveForm.hidden = true; });
    }
    // Reflect directions state on the freshly-rendered button.
    this.updateDirectionsButton(this.watchId !== null);
  }

  async reverseGeocode(lat, lon) {
    if (!this._revCache) this._revCache = new Map();
    const key = `${lat.toFixed(5)},${lon.toFixed(5)}`;
    if (this._revCache.has(key)) return this._revCache.get(key);
    const lang = navigator.language || 'en';
    const url = `https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=18`
      + `&lat=${lat}&lon=${lon}&accept-language=${encodeURIComponent(lang)}`;
    const resp = await fetch(url, { headers: { Accept: 'application/json' } });
    const d = resp.ok ? await resp.json() : null;
    const name = d && d.display_name ? d.display_name : null;
    this._revCache.set(key, name);
    return name;
  }

  // Fill the Address row with the nearest street address — explicit, on demand.
  async loadAddress(dd) {
    if (!dd || dd.dataset.state === 'done' || dd.dataset.state === 'loading' || !this.target) return;
    dd.dataset.state = 'loading';
    dd.textContent = 'Looking up…';
    try {
      const name = await this.reverseGeocode(this.target.lat, this.target.lon);
      dd.textContent = name || 'No address found nearby';
      dd.dataset.state = 'done';
    } catch (_) {
      // Restore the trigger so the user can retry.
      dd.dataset.state = '';
      dd.innerHTML = '<button type="button" class="link-btn addr-show">Show nearest address</button>';
      dd.querySelector('.addr-show').addEventListener('click', () => this.loadAddress(dd));
      this.toast('Address lookup failed');
    }
  }

  async share(phrase) {
    // The phrase is already encoded in the URL path — don't also pass it as
    // `text`, or share targets concatenate the two into a malformed link.
    const path = `${window.location.origin}/${phrase.split('.').join('/')}`;
    const url = this._altitude ? `${path}?alt=${this._altitude}` : path;
    if (navigator.share) {
      try { await navigator.share({ title: 'SayWhere location', url }); return; } catch (_) { /* cancelled / unsupported */ }
    }
    this.copy(url); // no button → shows a "Copied" toast
  }

  async copy(text, btn) {
    try {
      await navigator.clipboard.writeText(text);
    } catch (_) {
      const ta = document.createElement('textarea');
      ta.value = text; document.body.appendChild(ta); ta.select();
      document.execCommand('copy'); document.body.removeChild(ta);
    }
    if (!btn) { this.toast('Copied'); return; }
    if (btn.children.length === 0) {
      // Plain text button: swap the label briefly.
      const old = btn.textContent;
      btn.textContent = 'Copied!';
      btn.classList.add('copied');
      setTimeout(() => { btn.textContent = old; btn.classList.remove('copied'); }, 1500);
    } else {
      // Rich button (icon / structured content): never touch its contents —
      // flash a class and show a toast instead.
      btn.classList.add('copied');
      setTimeout(() => btn.classList.remove('copied'), 1200);
      this.toast('Copied');
    }
  }

  toast(message) {
    let el = this._toastEl;
    if (!el) {
      el = document.createElement('div');
      el.className = 'toast';
      el.setAttribute('role', 'status');
      document.body.appendChild(el);
      this._toastEl = el;
    }
    el.textContent = message;
    el.classList.add('show');
    clearTimeout(this._toastTimer);
    this._toastTimer = setTimeout(() => el.classList.remove('show'), 1400);
  }

  /* ---- Helpers ---- */
  getAltitude() {
    const v = parseFloat(this.el.altitude.value);
    return isNaN(v) || v === 0 ? null : v;
  }

  updatePrecisionLabel(precision) {
    this.el.precisionLabel.textContent = `${precision} word${precision > 1 ? 's' : ''} · ${PRECISION_LABELS[precision - 1]} · ${PRECISION_SIZES[precision - 1]}`;
  }

  showError(message) { this.el.error.textContent = message; this.el.error.hidden = false; }
  clearError() { this.el.error.textContent = ''; this.el.error.hidden = true; }
}

/* ============================================================
 * Bootstrap
 * ============================================================ */
async function init() {
  const errEl = document.getElementById('error');
  try {
    // Kick off wordlist + map load in parallel.
    const wordlistPromise = loadWordlist();
    const mapController = new MapController('map');
    mapController.init().catch(() => {
      document.body.classList.add('map-failed');
    });

    const wordlist = await wordlistPromise;
    const encoder = new SayWhereEncoder(wordlist);
    const decoder = new SayWhereDecoder(wordlist);
    const router = new Router();
    const ui = new UIController(encoder, decoder, mapController, router);
    ui.init();
    router.init();

    document.body.classList.add('app-ready');

    // Onboarding intro stays until the user has a result, then steps aside.
    // One observer covers every render path (encode/decode/route/clear).
    const resultsEl = document.getElementById('results');
    if (resultsEl) {
      const syncIntro = () =>
        document.body.classList.toggle('has-result', resultsEl.children.length > 0);
      new MutationObserver(syncIntro).observe(resultsEl, { childList: true });
      syncIntro();
    }
  } catch (error) {
    if (errEl) {
      errEl.textContent = 'Failed to start: ' + error.message;
      errEl.hidden = false;
    }
    // eslint-disable-next-line no-console
    console.error(error);
  }
}

init();
