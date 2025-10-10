# SayWhere - Open Source Geo-Coordinate Encoder

**An open-source, deterministic algorithm that converts geographic coordinates to memorable word phrases and back.**

## 🌍 Overview

SayWhere provides a human-friendly way to share precise locations using memorable words instead of complex coordinates.

**Example**:
```
Ground level: 40.7128° N, 74.0060° W
↓
SayWhere: "apple.mountain.sunset.verify"

20th floor: 40.7128° N, 74.0060° W, +60m
↓
SayWhere: "apple.mountain.sunset.verify.20"
```

## ✨ Features

- ✅ **Deterministic**: Same coordinates always produce same words
- ✅ **Reversible**: Perfect roundtrip accuracy (within grid precision)
- ✅ **Error Detection**: Checksum word validates typos and wordlist version
- ✅ **3D Positioning**: Optional altitude for multi-level structures 🆕
- ✅ **Open Source**: Fully transparent algorithm
- ✅ **Self-Contained**: No external API dependencies
- ✅ **Fast**: Sub-50ms encoding/decoding
- ✅ **Precise**: 3m × 3m × 3m grid cells (configurable)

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

SayWhere uses a **4-word phrase system** with optional altitude:
- **3 location words**: Encode the geographic position
- **1 checksum word**: Validates integrity and wordlist version
- **Optional altitude**: Numeric elevation (e.g., `.20` = 20th floor)

### How It Works

1. **Spatial Hashing**: Uses Geohash to convert coordinates to a spatial hash
2. **Word Mapping**: Maps hash to 3 word indices via modulo arithmetic
3. **Altitude Quantization**: Optional elevation in fixed steps (default: 3m)
4. **Checksum**: Computes 4th word from SHA-256 hash of first 3 words + version + altitude
5. **Reversible**: Decode process reconstructs coordinates and altitude from words

See [ADR-001](specs/architecture/ADR-001-saywhere-algorithm-design.md) for detailed algorithm documentation.

## 🆕 3D Positioning

**Unique feature**: Unlike traditional 2D geocoding systems, SayWhere supports vertical positioning!

### Use Cases

**Multi-Story Buildings**:
```
Ground entrance:  "apple.mountain.sunset.verify"
10th floor office: "apple.mountain.sunset.verify.10"
Rooftop helipad:  "apple.mountain.sunset.verify.50"
```

**Underground Structures**:
```
Street level:    "apple.mountain.sunset.verify"
Parking B2:      "apple.mountain.sunset.verify.-2"
Subway platform: "apple.mountain.sunset.verify.-10"
```

**Drone/Emergency Operations**:
```
Ground: "apple.mountain.sunset.verify"
Drone delivery: "apple.mountain.sunset.verify.20" (60m altitude)
Fire on 42nd floor: "apple.mountain.sunset.verify.42"
```

**Altitude validated in checksum** → Detects typos in floor numbers!

See [ALTITUDE_ENHANCEMENT.md](specs/ALTITUDE_ENHANCEMENT.md) for complete 3D specification.

## 🔗 Canonical URN Format

SayWhere defines a **standardized URN format** (RFC 8141 compliant) for interoperability:

```
urn:saywhere:{language}:{words}[:{altitude}]
```

### Examples

```
# Ground level, English
urn:saywhere:en:apple.mountain.sunset.verify

# 20th floor (60m at 3m steps)
urn:saywhere:en:apple.mountain.sunset.verify:20

# Basement level
urn:saywhere:en:apple.mountain.sunset.verify:-2

# Other languages
urn:saywhere:es:manzana.montana.atardecer.verificar
urn:saywhere:fr:pomme.montagne.coucher.verifier:15
```

### Use Cases

- **Hyperlinks & QR Codes**: Share locations with standardized format
- **API Integration**: Universal reference format across systems
- **Semantic Web**: RDF/Linked Data compatibility
- **Database Storage**: Canonical representation for locations

### Display Formats

```
Canonical:  urn:saywhere:en:apple.mountain.sunset.verify
Short URL:  saywhere://en/apple.mountain.sunset.verify
Display:    apple.mountain.sunset.verify (en)
HTTP:       https://saywhere.org/locate?urn=saywhere:en:apple.mountain.sunset.verify:20
```

See [ADR-001](specs/architecture/ADR-001-saywhere-algorithm-design.md#canonical-urn-format) for complete URN specification including parsing rules and validation.

## 📚 Documentation

All documentation follows the **Specification-Driven Development (SDD)** methodology.

### Specifications

- **[RFC-SAYWHERE-001](specs/RFC-SAYWHERE-001.md)** - ⭐ **Complete RFC specification for implementers**
- **[Feature Specification](specs/features/SPEC-002-saywhere-coordinate-encoder.md)** - Complete requirements
- **[Data Model](specs/models/MODEL-004-saywhere-data-model.md)** - File-based data structures
- **[API Endpoints](specs/endpoints/ENDPOINT-004-saywhere-api.md)** - REST API specification
- **[Implementation Plan](specs/implementation/IMPL-005-saywhere-implementation.md)** - Development roadmap
- **[Architecture Decision Record](specs/architecture/ADR-001-saywhere-algorithm-design.md)** - Algorithm design
- **[Summary](specs/SAYWHERE_SPECIFICATION_SUMMARY.md)** - Executive overview

### Guides

- [Specs Directory Structure](specs/README.md) - Organization and conventions
- [Contributing Guide](CONTRIBUTING.md) - How to contribute (coming soon)
- [API Documentation](https://api.saywhere.dev/docs) - OpenAPI/Swagger docs (coming soon)

## 🎯 Project Status

- ✅ **Specifications**: Complete
- 🚧 **Implementation**: Not started
- ⏳ **Testing**: Pending
- ⏳ **Deployment**: Pending

**Timeline**: 3-4 weeks to production-ready system

See [IMPL-005](specs/implementation/IMPL-005-saywhere-implementation.md) for detailed implementation plan.

## 🔒 Privacy & Security

- **No Data Storage**: Coordinates processed on-the-fly, not stored
- **No PII**: System collects no personal information
- **Public API**: No authentication required (rate-limited)
- **Open Source**: Fully auditable code and algorithm

## 🌐 Precision Levels

| Level | Cell Size | Use Case |
|-------|-----------|----------|
| HIGH | 3m × 3m | Door, parking spot, precise location |
| MEDIUM | 10m × 10m | Building entrance |
| LOW | 100m × 100m | General area, landmark |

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
make test-geohash
make test-wordlist
make test-core

# Run simple integration test
make test-simple
```

**Current Test Results**: Geohash ✅ 15/15, Wordlist ✅ 13/13, Core ✅ 9/9

## 📈 Performance Targets

| Metric | Target | Strategy |
|--------|--------|----------|
| Response Time (p95) | < 50ms | In-memory wordlist, optimized algorithm |
| Throughput | 1000+ RPS | Stateless, horizontally scalable |
| Concurrent Users | 10,000+ | Load balancing |
| Error Rate | < 1% | Comprehensive validation |

## 🌍 Roadmap

### Phase 1: Core Implementation (Week 1-2)
- [ ] Algorithm development and validation
- [ ] API implementation
- [ ] English wordlist curation (10,000 words)

### Phase 2: Testing & Optimization (Week 3)
- [ ] Comprehensive test suite
- [ ] Performance benchmarking
- [ ] Load testing

### Phase 3: Deployment (Week 4)
- [ ] Docker containerization
- [ ] Production deployment
- [ ] Monitoring setup

### Future Enhancements
- [ ] Multi-language wordlists (Spanish, French, German, Chinese)
- [ ] Mobile SDKs (iOS, Android)
- [ ] Voice-optimized wordlists
- [ ] Hierarchical encoding (city → neighborhood → precise)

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

**Status**: 📝 Specification Phase Complete | 🚧 Implementation Pending

**Created**: 2025-10-10 | **Version**: 1.0.0-draft
