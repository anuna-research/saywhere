# SayWhere - Open Source Geo-Coordinate Encoder

**An open-source, deterministic algorithm that converts geographic coordinates to memorable word phrases and back.**

## 🌍 Overview

SayWhere provides a human-friendly way to share precise locations using memorable words instead of complex coordinates.

**Example**:
```GeoWords
Ground level: 40.7128° N, 74.0060° W
↓
SayWhere: "grape.column.hip"
URN: urn:saywhere:en:grape.column.hip

20th floor: 40.7128° N, 74.0060° W, +60m
↓
SayWhere: "grape.column.hip:20"
URN: urn:saywhere:en:grape.column.hip:20
```

## ✨ Features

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
- **Optional altitude**: Numeric elevation in altitude steps of 3m

### How It Works

1. **Spatial Hashing**: Uses Geohash to convert coordinates to a spatial hash
2. **Hierarchical Chunking**: Each word encodes 2 geohash characters (10 bits) + 1 parity bit
3. **Word Mapping**: 11-bit indices (0-2047) map to BIP-39 wordlist
4. **Prefix Preservation**: Shorter phrases are prefixes of longer phrases
5. **Altitude Quantization**: Optional elevation in fixed steps (default: 3m)
6. **Reversible**: Decode process reconstructs coordinates from words

See [ADR-001](specs/architecture/ADR-001-saywhere-algorithm-design.md) for detailed algorithm documentation.

## 🆕 3D Positioning

**Unique feature**: Unlike traditional 2D geocoding systems, SayWhere supports vertical positioning!

### Use Cases

**Multi-Story Buildings**:
```
Ground entrance:   grape.column.hip
10th floor office: grape.column.hip:30
```

**Underground Structures**:
```
Street level:    grape.column.hip
Parking B2:      grape.column.hip:-2
Subway platform: grape.column.hip:-10
```

**Drone/Emergency Operations**:
```
Ground:             grape.column.hip
Drone delivery:     grape.column.hip:20 (60m altitude)
Fire on 42nd floor: grape.column.hip:42
```

See [ALTITUDE_ENHANCEMENT.md](specs/ALTITUDE_ENHANCEMENT.md) for complete 3D specification.

## 🔗 Canonical URN Format

SayWhere defines a **standardized URN format** (RFC 8141 compliant) for interoperability:

```
urn:saywhere:{language}:{words}[:{altitude}]
```

### Examples

**Real URN examples** (see [SAYWHERE_URN_EXAMPLES.md](SAYWHERE_URN_EXAMPLES.md) for full catalog):

```
# New York City (precision 3: ~306m grid)
urn:saywhere:en:grape.column.hip

# Tokyo, Japan
urn:saywhere:en:unfair.defy.garden

# London, UK
urn:saywhere:en:kit.puzzle.marine

# With altitude - NYC Empire State Building
urn:saywhere:en:grape.column.hip:86      # 86th floor observation deck
urn:saywhere:en:grape.column.hip:-2      # Basement level B2

# Higher precision - NYC (precision 5: ~0.3m grid)
urn:saywhere:en:grape.column.hip.thought.pull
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

## 📚 Documentation

All documentation follows the **Specification-Driven Development (SDD)** methodology.

### Specifications

- **[RFC-SAYWHERE-001](specs/RFC-SAYWHERE-001.md)** - ⭐ **Complete RFC specification for implementers**
- **[URN Examples](SAYWHERE_URN_EXAMPLES.md)** - Real-world URN catalog with 25+ locations
- **[Feature Specification](specs/features/SPEC-002-saywhere-coordinate-encoder.md)** - Complete requirements
- **[Data Model](specs/models/MODEL-004-saywhere-data-model.md)** - File-based data structures
- **[API Endpoints](specs/endpoints/ENDPOINT-004-saywhere-api.md)** - REST API specification
- **[Implementation Plan](specs/implementation/IMPL-005-saywhere-implementation.md)** - Development roadmap
- **[Architecture Decision Record](specs/architecture/ADR-001-saywhere-algorithm-design.md)** - Algorithm design
- **[Summary](specs/SAYWHERE_SPECIFICATION_SUMMARY.md)** - Executive overview

### Guides

- **[URN Test Summary](URN_TEST_SUMMARY.md)** - Comprehensive test coverage (59 tests)
- [Specs Directory Structure](specs/README.md) - Organization and conventions
- [Contributing Guide](CONTRIBUTING.md) - How to contribute (coming soon)
- [API Documentation](https://api.saywhere.dev/docs) - OpenAPI/Swagger docs (coming soon)

## 🎯 Project Status

- ✅ **Specifications**: Complete
- ✅ **Core Implementation**: Complete (hierarchical encoding)
- ✅ **Testing**: Complete (96 tests passing)
- ✅ **Web API**: saywhere.org/api/v1/saywhere/
- ✅ **Web App**: saywhere.org

**Current Features:**
- ✅ Hierarchical encoding/decoding (1-5 precision levels)
- ✅ BIP-39 wordlist integration (2048 words)
- ✅ Geohash-based spatial indexing
- ✅ Parity checking for error detection
- ✅ Comprehensive test suite (59 URN examples + 37 unit tests)

See [IMPL-005](specs/implementation/IMPL-005-saywhere-implementation.md) for detailed implementation plan.

## 🔒 Privacy & Security

- **No Data Storage**: Coordinates processed on-the-fly, not stored
- **No PII**: System collects no personal information
- **Public API**: No authentication required (rate-limited)
- **CLient side library**: JS implementation to encode/decode on the client
- **Open Source**: Fully auditable code and algorithm

## 🌐 Precision Levels

SayWhere supports 5 hierarchical precision levels:

| Precision | Words | Geohash | Grid Size | Use Case | Example |
|-----------|-------|---------|-----------|----------|---------|
| 1 | 1 word | 2 chars | ~313km × 313km | City/region | `grape` |
| 2 | 2 words | 4 chars | ~10km × 10km | Neighborhood | `grape.column` |
| 3 | 3 words | 6 chars | ~306m × 306m | Street/block ⭐ | `grape.column.hip` |
| 4 | 4 words | 8 chars | ~10m × 10m | Building | `grape.column.hip.thought` |
| 5 | 5 words | 10 chars | ~0.3m × 0.3m | Room | `grape.column.hip.thought.pull` |

**⭐ Recommended:** Precision 3 (3 words) provides optimal balance between memorability and accuracy for most use cases.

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

### Phase 1: Core Implementation ✅ Complete
- ✅ Hierarchical encoding algorithm
- ✅ BIP-39 wordlist integration (2048 words)
- ✅ Geohash-based spatial indexing
- ✅ Comprehensive test suite (123 tests)

### Phase 2: Web API (In Progress)
- [ ] REST API implementation
- [ ] OpenAPI/Swagger documentation
- [ ] Rate limiting and validation

### Phase 3: Deployment (Upcoming)
- [ ] Docker containerization
- [ ] Production deployment
- [ ] Performance benchmarking
- [ ] Monitoring and logging

### Future Enhancements
- [ ] Multi-language wordlists (Spanish, French, German, Chinese)
- [ ] Altitude encoding with checksum validation
- [ ] Mobile SDKs (iOS, Android)
- [ ] Voice-optimized wordlists
- [ ] Geographic region optimization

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

- **GeoWords (Codeberg)** by mfrank: Inspiration for optional altitude component
  Repository: `ssh://git@codeberg.org/mfrank/GeoWords.git`
- **FixPhrase**: Open-source reference implementation
- **Geohash**: Proven spatial indexing algorithm

## 📞 Contact

- **Issues**: [Codeberg Issues](https://codeberg.org/anuna/saywhere/issues)
- **Discussions**: [Codeberg Discussions](https://codeberg.org/anuna/saywhere/issues)

---

**Status**: ✅ Core Implementation Complete | 🚧 Web API In Progress

**Created**: 2025-10-10 | **Version**: 1.0.0-alpha | **Tests**: 123/123 passing
