# SayWhere - Open Source Geocoding System

**Human-Memorable Geographic Coordinates for Emergency Response and Everyday Use**

An open-source, deterministic system for encoding geographic coordinates into memorable word phrases and decoding them back to coordinates. Built upon geohash spatial indexing and the BIP-39 mnemonic wordlist standard.

## 🌍 Overview

SayWhere transforms precise geographic coordinates into easy-to-communicate word phrases, designed for emergency response scenarios where digital systems may be unavailable and verbal location sharing is critical.

## ✨ Key Features
- ✅ **Deterministic**: Same coordinates always produce same words
- ✅ **Reversible**: Perfect roundtrip accuracy (within grid precision)
- ✅ **Error Detection**: Checksum word validates typos and wordlist version
- ✅ **3D Positioning**: Optional altitude for multi-level structures 🆕
- ✅ **Open Source**: Fully transparent algorithm, free software implementations
- ✅ **Self-Contained**: No external API dependencies, can run on client.
- ✅ **Fast**: Sub-50ms encoding/decoding
- ✅ **Precise**: As precise as you can measure, saywhere can describe.

## 🚀 Quick Start

### Prerequisites
- GNU Guile 3.0+ (Scheme implementation)

### Installation
```bash
# Clone repository
git clone https://codeberg.org/anuna/saywhere.git
cd saywhere

# Check if Guile is installed
make check

# Run tests to verify installation
make test

# Start the API server
make server
```

### API Usage

#### Encode Coordinates
```bash
curl -X POST http://localhost:8000/api/v1/saywhere/encode \
  -H "Content-Type: application/json" \
  -d '{
    "latitude": 40.7128,
    "longitude": -74.0060,
    "precision": "HIGH"
  }'

# Response:
# {
#   "words": "apple.mountain.sunset.verify",
#   "coordinates": {"latitude": 40.7128, "longitude": -74.0060},
#   "precision": "HIGH",
#   "cellSize": "3m x 3m"
# }
```

#### Decode Words
```bash
curl -X POST http://localhost:8000/api/v1/saywhere/decode \
  -H "Content-Type: application/json" \
  -d '{
    "words": "apple.mountain.sunset.verify"
  }'

# Response:
# {
#   "coordinates": {"latitude": 40.7128, "longitude": -74.0060},
#   "bounds": {...},
#   "precision": "HIGH"
# }
```

## 📊 Algorithm

SayWhere uses **hierarchical word phrases** with variable precision:
- **1-6 words**: Variable precision from city level (~313km) to sub-metre (~0.027m)
- **BIP-39 wordlist**: 2048 words from Bitcoin standard
- **Parity checking**: Each word includes 1-bit error detection
- **Optional checksum**: CRC-8 checksum to validate word phrases
- **Optional altitude**: Elevation in metres above the WGS-84 ellipsoid

### Core Principles

- **1-6+ words**: Variable precision from region (~630km) to sub-meter (<3cm) - extensible to 7-8 words for future applications
- **BIP-39 wordlist**: 2,048 words from Bitcoin mnemonic standard
- **Two-layer error detection**:
  1. **Per-word LSB parity**: Each word contains built-in 1-bit parity for individual word validation
  2. **Optional terminal checksum**: 32-word vocabulary (colors/animals) for phrase-level validation
- **Hand-calculable**: Terminal checksum can be computed without electronic devices for emergency field verification
- **Optional altitude**: Signed metres above the WGS-84 ellipsoid (e.g., `:60` = 60 m), per RFC 5870

### Encoding Pipeline

1. **Input validation**: Verify latitude [-90, 90], longitude [-180, 180]
2. **Geohash generation**: Convert coordinates to base32 geohash string
3. **Chunk processing**: Split geohash into 2-character chunks (10 bits each)
4. **Parity calculation**: Add 1-bit LSB parity to each chunk (popcount mod 2)
5. **Word mapping**: Map 11-bit values (10 data + 1 parity) to BIP-39 wordlist
6. **Phrase assembly**: Join location words with dots for hierarchical structure
7. **Optional terminal checksum**: Append checksum word from 32-word vocabulary (CRC-8 or simple additive)

### Decoding Pipeline

1. **Phrase parsing**: Split on dots, validate word format
2. **Checksum detection**: Identify and separate terminal checksum word (if present)
3. **Word lookup**: Find each location word in BIP-39 wordlist to get 11-bit index
4. **LSB parity validation**: Verify 1-bit parity for each location word
5. **Terminal checksum validation**: If present, validate phrase-level checksum (try CRC-8 first, fallback to simple)
6. **Chunk extraction**: Extract 10-bit chunk value from each location word
7. **Geohash reconstruction**: Concatenate chunks to form geohash string
8. **Coordinate decoding**: Decode geohash to latitude/longitude with bounds

### True Hierarchical Prefixes

Each shorter phrase represents an area that **contains** all longer phrases with the same prefix:

```
honey                           # ~630km region (contains all below)
honey.auction                   # ~20km city (contains all below)
honey.auction.bitter            # ~610m neighborhood (contains all below)
honey.auction.bitter.river      # ~19m building
honey.auction.bitter.river.valley  # ~5m precise position
```

See [draft-saywhere-geocoding-02](specs/ietf/draft-saywhere-geocoding-02.md) for complete IETF specification.

## 🛡️ Two-Layer Error Detection

### Layer 1: Per-Word LSB Parity (Built-in)

Every word contains a built-in 1-bit parity checksum in its least significant bit (LSB):
- **10 bits**: Geohash chunk data (2 base32 characters)
- **1 bit**: Even parity (popcount mod 2)

This catches single-bit errors in individual words automatically during decode, with no additional words required.

### Layer 2: Terminal Checksum (Optional)

An optional terminal checksum word provides phrase-level validation. It is drawn
from one of **two disjoint vocabularies**, and which one it belongs to identifies
the algorithm that produced it — so a validator computes exactly one checksum.

**`CHECKSUM_CRC_32`** — the canonical CRC-8 method (32 words):
```
amber, ruby, scarlet, emerald, burgundy, crimson, lilac, indigo,
penguin, starling, walrus, chipmunk, platypus, standard, statue, rascal,
mustard, hamlet, reactor, shaman, spectrum, sonar, relic, tactic,
pilgrim, triad, orchid, tuxedo, outpost, pendant, hermit, surplus
```

**`CHECKSUM_ADD_31`** — the hand-computable additive method (31 words):
```
chestnut, hemlock, sycamore, poplar, jasper, bedrock, garnet, mantis,
shipyard, pretzel, fathom, stampede, tantrum, plankton, sawdust, tapestry,
stardust, tempest, gambit, octave, tarmac, tinder, poncho, tremor,
helix, stigma, remnant, nutmeg, anvil, cadence, trinket
```

Every one of these 63 words is exact- and prefix-disjoint from all ten official
BIP-39 wordlists, at least two phonemes distant from every English location word
(so `gray`/`grape` and `seal`/`sea` cannot arise), spellable from hearing it said
aloud, and common in spoken English. `scripts/checksum_vocab.py` re-checks each
of these rules mechanically.

**Example with checksum:**
```
Location:    "grape.column.hip"
CRC-8:       "hermit"    (CRC-8 → index 30)
Additive:    "tremor"    (position-weighted sum → index 23)

Full phrase: "grape.column.hip.hermit"   (device-generated)
         or  "grape.column.hip.tremor"   (hand-computed)
```

**Checksum Algorithms:**
1. **CRC-8 (canonical)**: mixes the 11-bit word indices; ~3.1% residual (1-in-32)
2. **Additive (manual)**: hand-calculable without the wordlist; ~3.2% residual (1-in-31)

A validator determines the method from the checksum word and computes **only that
one**. It must never compute both and accept either: that would roughly double the
false-negative rate.

**What it detects:**
- Word substitution: "column" → "color"
- Word omission: "grape.column.hip" → "grape.hip"
- Word transposition: "grape.column" → "column.grape"
- Word addition: Unintended extra words

**Detection rate**: ~97%, uniform across all three error classes and every word
position. A ~3% residual remains: some corruptions survive the check.

### Emergency Field Verification

The additive checksum multiplies each location word's letter sum by that word's
**1-based position**, sums the results, and reduces **modulo 31**. The position
weighting is what makes it order-sensitive — a plain letter sum is unchanged by
transposing two words, so every permutation would validate. The modulus is prime
so that every position weight, and every difference between two weights, is
invertible: detection is uniform at every position. (Modulo 32 it would not be —
`gcd(4, 32) = 4`, and a substitution in the fourth word would slip through ~12.7%
of the time.)

It is hand-calculable with a printed reference card:

```
Example: "grape.column.hip"
Step 1: Letter values a=1, b=2, ..., z=26
Step 2: Sum every letter of each word, then multiply by its position
        grape  = 7+18+1+16+5      = 47   x1 =  47
        column = 3+15+12+21+13+14 = 78   x2 = 156
        hip    = 8+9+16           = 33   x3 =  99
Step 3: Total = 47 + 156 + 99            = 302
Step 4: Index = 302 % 31                 = 23
Result: CHECKSUM_ADD_31[23] = "tremor"
```

Subtract 31 whenever the running total reaches 31 or more, and no step ever
exceeds 61 — you never need to divide.

This enables rescue operations to verify locations over radio without electronic devices.

## 🆕 3D Positioning

**Unique feature**: Unlike traditional 2D geocoding systems, SayWhere supports vertical positioning with an optional altitude value!

### Metres above WGS-84

Altitude is a signed value in **metres above the WGS-84 ellipsoid**, following
the convention of the `geo:` URI scheme ([RFC 5870](https://www.rfc-editor.org/info/rfc5870))
and GeoJSON ([RFC 7946](https://www.rfc-editor.org/info/rfc7946)). Using one
universally understood unit keeps a SayWhere URN self-describing and
deterministically resolvable — there are no hidden step sizes or unit
configuration. Sub-metre precision is allowed with up to two decimals.

| Use case | Application view | Wire value (metres) |
|----------|------------------|---------------------|
| Buildings | ~floor 20 | `:60` |
| Drones | 60 m | `:60` |
| Aircraft | ~FL060 | `:1829` |
| Mining/Caves | -50 m | `:-50` |

Applications that think in floors or flight levels convert at their boundary and
present those units in their own UI; the value on the wire is always metres.

### Use Cases

**Multi-Story Building:**
```
Ground entrance:   grape.column.hip
~20th-floor office: grape.column.hip:60
```

**Underground Structure:**
```
Street level:    grape.column.hip.hermit
Parking B2:       grape.column.hip.hermit:-6
Subway platform: grape.column.hip.hermit:-30
```

**Drone / Emergency Operations:**
```
Ground:        grape.column.hip.hermit
Drone at 20 m: grape.column.hip.hermit:20
Sub-metre:     grape.column.hip.hermit:20.5
```

**Range limits:** -30000 to +30000 metres.

See [draft-saywhere-geocoding-02](specs/ietf/draft-saywhere-geocoding-02.md) "Altitude Support" for the complete specification.

## 🔗 Canonical URN Format

SayWhere defines a **standardized URN format** (RFC 8141 compliant) for interoperability:

```
urn:saywhere:{language}:{word1}.{word2}...{wordN}[.{checksum}][:{altitude}]
```

### Examples

**Real URN examples** from the IETF specification:

```
# New York City - hierarchical (no checksum)
urn:saywhere:en:grape
urn:saywhere:en:grape.column
urn:saywhere:en:grape.column.hip

# New York City - with terminal checksum
urn:saywhere:en:grape.column.hip.hermit

# With altitude: 60 metres above the WGS-84 ellipsoid
urn:saywhere:en:grape.column.hip.hermit:60

# Underground: 30 metres below
urn:saywhere:en:grape.column.hip.hermit:-30

# London (from IETF test vectors)
urn:saywhere:en:kit.puzzle.marine.grit

# Equator/Prime Meridian (0°, 0°)
urn:saywhere:en:divert.zone.zone

# Multilingual examples (checksum vocabulary is language-independent)
urn:saywhere:es:manzana.montana.atardecer        # Spanish
urn:saywhere:fr:pomme.montagne.coucher:15        # French with altitude (15 m)
```

### Use Cases

- **Hyperlinks & QR Codes**: Share locations with standardized format
- **API Integration**: Universal reference format across systems
- **Semantic Web**: RDF/Linked Data compatibility
- **Database Storage**: Canonical representation for locations

### Display Formats

```
Canonical:  urn:saywhere:en:grape.column.hip
Short URL:  saywhere://en/grape.column.hip
Display:    grape.column.hip (en)
HTTP:       https://saywhere.org/locate?urn=saywhere:en:grape.column.hip:20
```

See [ADR-001](specs/architecture/ADR-001-saywhere-algorithm-design.md#canonical-urn-format) for complete URN specification including parsing rules and validation.

## 🚨 Emergency Use Cases

SayWhere is designed for scenarios where communication infrastructure may be compromised and rapid verbal location sharing is critical:

### Natural Disasters & Rescue Operations

**Scenario:** Earthquake damage, radio-only communication
```
Hiker (over radio): "My location is honey auction bitter red"
Dispatcher: *validates checksum by hand using reference card*
System: ✓ Checksum valid - location confirmed (40.7128°N, 74.0060°W)
Dispatcher: "Coordinates confirmed, dispatching rescue team to Grid 27"
```

**Why this works:**
- ✅ Radio-friendly: Clear phonetic words from BIP-39 standard
- ✅ Error detection: Checksum catches transmission errors
- ✅ Hand-verifiable: Dispatcher can validate without computers
- ✅ No GPS required: Location can be pre-computed from maps

### Multi-Level Structure Coordination

**Scenario:** Fire in high-rise building
```
Fire Chief: "Teams report positions"
Team A: "honey auction bitter red colon forty-two" → 42nd floor
Team B: "honey auction bitter red colon thirty-eight" → 38th floor
Team C: "honey auction bitter red colon ground" → Ground entrance
```

**Why this works:**
- ✅ Same horizontal location: All teams at "honey.auction.bitter.red"
- ✅ Different vertical positions: Altitude units specify floor
- ✅ Voice-clear: Numbers are easier than coordinates over radio
- ✅ No confusion: Each team knows exact vertical position

### Progressive Disclosure for Privacy

**Scenario:** Meeting coordination with privacy
```
Initial share:    "Meet me in honey"           # City-level (~28km)
Getting closer:   "Meet me in honey.auction"   # Neighborhood (~900m)
At location:      "I'm at honey.auction.bitter" # Building (~27m)
```

## 📚 Documentation

All documentation follows the **Specification-Driven Development (SDD)** methodology.

### Official Specifications

- **[IETF Draft Specification](specs/ietf/draft-saywhere-geocoding-02.md)** - ⭐ **Primary specification for implementers**
  - **IETF Internet Draft**: https://datatracker.ietf.org/doc/draft-saywhere-geocoding/
  - Complete algorithm details with pseudocode
  - Test vectors and reference implementations
  - Security considerations and IANA considerations
  - Formal ABNF grammar for URN format
- **[RFC-SAYWHERE-001](specs/RFC-SAYWHERE-001.md)** - Alternative RFC format specification
- **[Architecture Decision Record](specs/architecture/ADR-001-saywhere-algorithm-design.md)** - Algorithm design rationale

### Implementation Documentation

- **[URN Examples](SAYWHERE_URN_EXAMPLES.md)** - Real-world URN catalog with 25+ locations
- **[Feature Specification](specs/features/SPEC-002-saywhere-coordinate-encoder.md)** - Complete requirements
- **[Data Model](specs/models/MODEL-004-saywhere-data-model.md)** - File-based data structures
- **[API Endpoints](specs/endpoints/ENDPOINT-004-saywhere-api.md)** - REST API specification
- **[Implementation Plan](specs/implementation/IMPL-005-saywhere-implementation.md)** - Development roadmap

### Testing & Validation

- **[URN Test Summary](URN_TEST_SUMMARY.md)** - Comprehensive test coverage (59 tests)
- [Specs Directory Structure](specs/README.md) - Organization and conventions
- [Contributing Guide](CONTRIBUTING.md) - How to contribute (coming soon)

## 🎯 Project Status
- ✅ **Specifications**: Complete
- ✅ **Core Implementation**: Complete (hierarchical encoding)
- ✅ **Testing**: Complete (96 tests passing)
- ✅ **Web API**: saywhere.org/api/v1/saywhere/
- ✅ **Web App**: saywhere.org

**Current Features:**
- ✅ Hierarchical encoding/decoding (1-6+ precision levels)
- ✅ BIP-39 wordlist integration (2,048 words)
- ✅ Geohash-based spatial indexing
- ✅ Per-word LSB parity checking
- ✅ 3D positioning (altitude in metres above WGS-84)
- ✅ Comprehensive test suite (123 tests)
- ✅ IETF draft specification with test vectors

**In Development:**
- 🚧 Terminal checksum implementation (CRC-8 primary, simple additive fallback)
- 🚧 Checksum auto-detection during decode
- 🚧 Hand-calculation reference card for emergency scenarios

See [draft-saywhere-geocoding-02](specs/ietf/draft-saywhere-geocoding-02.md) for complete specification.

## 🔒 Privacy & Security
- **No Data Storage**: Coordinates processed on-the-fly, not stored
- **No PII**: System collects no personal information
- **Public API**: No authentication required (rate-limited)
- **CLient side library**: JS implementation to encode/decode on the client
- **Open Source**: Fully auditable code and algorithm

### Location Privacy

SayWhere phrases encode precise geographic locations. Privacy considerations:

- **Data Minimization**: Implementations should NOT log or store phrases without explicit consent
- **User Awareness**: Phrases reveal precise physical locations that persist over time
- **Progressive Disclosure**: Use hierarchical phrases to share only necessary precision
- **Public Channels**: Phrases shared over radio/public forums should be considered public information
- **Pervasive Monitoring**: Location data transmission may be subject to surveillance (RFC 7258)

### Checksum Limitations

**Important:** Checksums provide error detection, NOT security:

- ❌ **No Authentication**: Checksums do not provide cryptographic authentication
- ❌ **Accidental Errors Only**: Detect transmission errors, not deliberate tampering
- ❌ **Not Security Critical**: Do not rely on checksums for authenticated location data
- ✅ **Malicious Modification**: An attacker can easily generate valid phrases with correct checksums
- ✅ **Limited Entropy**: Terminal checksum uses only 5 bits (~3% false negative rate)

For security-critical applications requiring authenticated location assertions, implement additional cryptographic signatures or message authentication codes.

### Wordlist Integrity

Implementations depend on wordlist consistency:

- ✅ **Verification Required**: Verify wordlist integrity using SHA-256 or better
- ⚠️ **Corruption Impact**: Corrupted wordlists produce incorrect encodings (safety risk)
- ✅ **Supply Chain Security**: Consider signing wordlist files and verifying signatures
- ✅ **Version Control**: Verify wordlist version matches expected version

A compromised wordlist could enable attacks where locations are systematically mistranslated.

See [draft-saywhere-geocoding-02 Security Considerations](specs/ietf/draft-saywhere-geocoding-02.md#security-considerations) for complete security considerations.

## 🌐 Precision Levels

SayWhere supports 6+ hierarchical precision levels (extensible to 7-8 words for future high-precision applications):

| Words | Geohash Chars | Grid Dimensions | Avg Size | Use Case | Example |
|-------|---------------|-----------------|----------|----------|---------|
| 1 | 2 | 1,252km × 624km | ~900km | Country/Large Region | `honey` |
| 2 | 4 | 39.1km × 19.5km | ~28km | City | `honey.auction` |
| 3 | 6 | 1.2km × 609m | ~900m | Neighborhood ⭐ | `honey.auction.bitter` |
| 4 | 8 | 38.2m × 19m | ~27m | Building | `honey.auction.bitter.river` |
| 5 | 10 | 1.2m × 59.5cm | ~90cm | Room/Precise Position | `honey.auction.bitter.river.valley` |
| 6 | 12 | 3.7cm × 1.9cm | ~2.7cm | Sub-Meter Precision | `honey.auction.bitter.river.valley.music` |
| 7 | 14 | 1.2mm × 0.6mm | ~0.85mm | Millimeter Precision | (future use) |
| 8 | 16 | 37μm × 19μm | ~27μm | Micron-Level Precision | (future use) |

**⭐ Recommended:** 3 words (~900m) for most use cases - optimal balance between memorability and precision.

**Extensibility:** The algorithm supports phrases of any length. As measurement devices improve, applications can use 7, 8, or more words while maintaining full backward compatibility with shorter phrases.

### Understanding Geohash Precision

Geohash precision is based on base-32 encoding where each character represents 5 bits of spatial information. The algorithm alternates between longitude and latitude refinement, progressively narrowing the geographic area.

**How it works:**

Each base-32 character (5 bits) refines the location:
- **First bit**: Determines high or low window (splits the range in half)
- **Remaining 4 bits**: Continue subdividing by 2 with each bit

The algorithm alternates between longitude and latitude:
- **First character**: World split into 8 columns (longitude) × 4 rows (latitude)
  - Each cell: 360°/8 = 45° longitude, 180°/4 = 45° latitude
  - Maximum error: ±22.5° in each direction
- **Alternating precision**: Longitude and latitude precision alternate, with precision halving differently:
  - Odd geohash characters: Equal precision for both dimensions
  - Even geohash characters: Latitude precision is half of longitude precision

**Maximum Location Error by Geohash Length** (at equator, ~110km per degree):

| Geohash Chars | SayWhere Words | Max Error (±km) | Notes |
|---------------|----------------|-----------------|-------|
| 1 | 0.5 | ±2,500 | Initial window split |
| 2 | 1 | ±630 | First complete word |
| 3 | 1.5 | ±78 | |
| 4 | 2 | ±20 | Second word complete |
| 5 | 2.5 | ±2.4 | |
| 6 | 3 | ±0.61 | Third word complete ⭐ |
| 7 | 3.5 | ±0.076 | |
| 8 | 4 | ±0.019 | Fourth word complete |
| 9 | 4.5 | ±0.0024 | |
| 10 | 5 | ±0.00060 | Fifth word complete |
| 11 | 5.5 | ±0.000074 | |

**Note on latitude effects:** The maximum error along the X-axis (longitude) decreases with higher latitudes due to meridian convergence. For example, at 45° latitude, multiply the longitude error by cos(45°) ≈ 0.707, reducing the effective error from ±2,500km to ±1,770km for the first character.

**SayWhere encoding:** Each SayWhere word encodes 2 geohash characters (10 bits of spatial data + 1 parity bit = 11 bits total), which is why the precision table shows words at every 2 geohash characters.

## 🔧 Technology Stack

- **Language**: GNU Guile Scheme 3.0+
- **Framework**: Built-in web server (ice-9 web)
- **Algorithm**: Geohash-based spatial indexing
- **Testing**: SRFI-64 (Scheme testing framework)
- **Storage**: Static wordlist files (JSON)
- **Architecture**: Completely stateless, functional programming

## 🧪 Testing

```bash
# Run all tests
make test

# Run individual test suites
make test-geohash       # 15 tests - geohash encoding/decoding
make test-wordlist      # 13 tests - BIP-39 wordlist operations
make test-core          # 36 tests - hierarchical encoding core
make test-urn-examples  # 59 tests - real-world URN examples

# Run simple integration test
make test-simple
```

**Current Test Results:**
- ✅ Geohash: 15/15 passing
- ✅ Wordlist: 13/13 passing
- ✅ Core: 36/36 passing
- ✅ URN Examples: 59/59 passing
- **Total: 123 tests passing**

See [URN_TEST_SUMMARY.md](URN_TEST_SUMMARY.md) for detailed test coverage including major cities, landmarks, edge cases, and extreme locations.

## 📈 Performance Targets

| Metric | Target | Strategy |
|--------|--------|----------|
| Response Time (p95) | < 50ms | In-memory wordlist, optimized algorithm |
| Throughput | 1000+ RPS | Stateless, horizontally scalable |
| Concurrent Users | 10,000+ | Load balancing |
| Error Rate | < 1% | Comprehensive validation |

## 🌍 Roadmap

### Phase 1: Core Algorithm ✅ Complete
- ✅ Hierarchical encoding algorithm (1-6+ words)
- ✅ BIP-39 wordlist integration (2,048 words)
- ✅ Geohash-based spatial indexing
- ✅ Per-word LSB parity checking
- ✅ 3D positioning (altitude in metres above WGS-84)
- ✅ IETF draft specification
- ✅ Comprehensive test suite (123 tests)

### Phase 2: Error Detection 🚧 In Progress
- [ ] Terminal checksum implementation
  - [ ] CRC-8 algorithm (primary)
  - [ ] Simple additive algorithm (fallback)
  - [ ] 32-word checksum vocabulary (colors/animals)
- [ ] Checksum auto-detection during decode
- [ ] Hand-calculation reference card for field verification
- [ ] Checksum validation test suite

### Phase 3: Web API (Upcoming)
- [ ] REST API implementation with checksum support
- [ ] OpenAPI/Swagger documentation
- [ ] Rate limiting and validation
- [ ] Batch encoding/decoding endpoints

### Phase 4: Deployment (Upcoming)
- [ ] Docker containerization
- [ ] Production deployment
- [ ] Performance benchmarking
- [ ] Monitoring and logging
- [ ] DoS protection (rate limiting, batch size limits)

### Future Enhancements
- [ ] Multi-language wordlists (Spanish, French, Japanese, Chinese, Korean, Portuguese, Italian, Czech)
- [ ] Mobile SDKs (iOS, Android)
- [ ] Emergency reference card generator (printable PDF)
- [ ] Voice-optimized phonetic wordlists for radio communication
- [ ] CRC-8 lookup table optimization
- [ ] Extended precision support (7-8 words for millimeter accuracy)

## 🤝 Contributing

Contributions welcome! Please read [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines. (Coming soon)

### Development Setup

```bash
# Clone and setup
git clone https://codeberg.org/anuna/saywhere.git
cd saywhere

# Verify Guile installation
make check

# Run tests
make test

# Start development server
make dev-server

# Or start server on custom port
make server PORT=3000
```

## 📜 License

GPL v3

## 🙏 Acknowledgments

The SayWhere system builds upon established open technologies as prior art:

- **Geohash** (Gustavo Niemeyer, 2008): Spatial indexing system using base-32 strings
- **BIP-39** (Palatinus et al., 2013): Mnemonic wordlist standard with 2,048 words, used by millions in cryptocurrency wallets since 2013
- **GeoWords (Codeberg)** by mfrank: Inspiration for optional altitude component

Special thanks to the open-source community for feedback and testing of the SayWhere implementation.

## 📞 Contact

- **Issues**: [Codeberg Issues](https://codeberg.org/anuna/saywhere/issues)
- **Discussions**: [Codeberg Discussions](https://codeberg.org/anuna/saywhere/issues)

---

**Status**: ✅ Core Algorithm Complete | ✅ IETF Draft Complete | ✅ Terminal Checksum In Progress

**Created**: 2025-10-10 | **Updated**: 2025-10-12 | **Version**: 1.0.0-alpha | **Tests**: 123/123 passing

**Specification**: [draft-saywhere-geocoding](https://datatracker.ietf.org/doc/draft-saywhere-geocoding/)
