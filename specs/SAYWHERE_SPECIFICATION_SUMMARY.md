# SayWhere Specification Summary

**Project**: SayWhere - Deterministic Geo-Coordinate to Word Encoder
**Status**: Specification Complete
**Date**: 2025-10-10

## 📋 Overview

SayWhere is an **open-source, deterministic algorithm** that converts geographic coordinates into memorable 4-word phrases and back. Unlike proprietary geolocation encoding systems, SayWhere is:

- ✅ **Fully transparent** - Algorithm openly documented
- ✅ **Deterministic** - Same coordinates always produce same words
- ✅ **Error-resistant** - Checksum word detects typos
- ✅ **Reversible** - Perfect roundtrip accuracy (within grid precision)
- ✅ **Self-contained** - No external API dependencies

**Example**:
```
Coordinates: 40.7128° N, 74.0060° W (New York City)
↓
SayWhere: "apple.mountain.sunset.verify"
```

## 🗂️ Specification Documents

All specifications follow the **Specification-Driven Development (SDD)** methodology as defined in `specs/README.md`.

### 1. Feature Specification
**File**: `specs/features/SPEC-002-saywhere-coordinate-encoder.md`

**Purpose**: Complete feature requirements and business logic

**Key Sections**:
- Executive summary and problem statement
- Functional requirements (encoding, decoding, batch operations)
- Non-functional requirements (performance, security, reliability)
- API specification overview
- Data model design
- Implementation plan overview

**Success Criteria**:
- p95 response time < 50ms
- 100% roundtrip accuracy
- Zero collisions in encoding space
- Support 1000+ RPS

### 2. Data Model Specification
**File**: `specs/models/MODEL-004-saywhere-data-model.md`

**Purpose**: File-based data structure definitions

**Key Components**:
- **Wordlist Files**: JSON files containing curated word lists with indices
- **Configuration Files**: YAML files for algorithm parameters
- **Stateless Design**: No persistent storage required

**Design Highlights**:
- In-memory wordlist for performance (loaded from JSON files at startup)
- Immutable wordlist versions for determinism
- Sequential word indices (0 to N-1)
- Version control for backward compatibility
- File-based architecture (no database required)

### 3. API Endpoint Specification
**File**: `specs/endpoints/ENDPOINT-004-saywhere-api.md`

**Purpose**: RESTful API endpoint definitions

**Endpoints**:
| Method | Path | Purpose |
|--------|------|---------|
| POST | `/api/v1/saywhere/encode` | Convert coordinates to words |
| POST | `/api/v1/saywhere/decode` | Convert words to coordinates |
| POST | `/api/v1/saywhere/batch` | Batch encode/decode operations |
| GET | `/api/v1/saywhere/wordlist` | Get wordlist metadata |

**Key Features**:
- JSON request/response format
- Public API with rate limiting (100 req/min)
- Comprehensive error handling
- OpenAPI documentation

### 4. Implementation Plan
**File**: `specs/implementation/IMPL-005-saywhere-implementation.md`

**Purpose**: Step-by-step implementation guide

**Timeline**: 3-4 weeks

**Phases**:
1. **Week 1**: Algorithm development & validation
2. **Week 2**: API & service layer implementation
3. **Week 3**: Wordlist curation & testing
4. **Week 4**: Deployment & monitoring

**Technology Stack**:
- Python 3.11+ with FastAPI
- Geohash library for spatial indexing
- Pydantic for validation
- Static JSON/text files for wordlists
- YAML for configuration
- Docker for containerization
- Completely stateless architecture

### 5. Architecture Decision Record
**File**: `specs/architecture/ADR-001-saywhere-algorithm-design.md`

**Purpose**: Document key architectural decisions

**Core Algorithm**: **3 Location Words + 1 Checksum Word**

**Decision Highlights**:
- **Spatial Hashing**: Geohash for coordinate encoding
- **Word Mapping**: Modulo-based index selection
- **Checksum**: SHA-256 hash of first 3 words → 4th word
- **Wordlist**: 10,000 curated English words (1 trillion combinations)
- **Precision**: 3m × 3m grid (HIGH), 10m × 10m (MEDIUM), 100m × 100m (LOW)

## 🎯 Key Algorithm Features

### 1. Deterministic Encoding
```
Input: (40.7128, -74.0060, precision="HIGH")
↓
Geohash: "dr5regw3p" (9 characters)
↓
Word Indices: (1234, 5678, 9012) via modulo arithmetic
↓
Words: ("apple", "mountain", "sunset")
↓
Checksum: "verify" (SHA-256 hash of first 3 words)
↓
Output: "apple.mountain.sunset.verify"
```

### 2. Error Detection via Checksum
```python
# Encoding
words = encode(40.7128, -74.0060)  # "apple.mountain.sunset.verify"

# Decoding with typo
decode("apple.mountain.sunet.verify")  # ❌ Raises ValueError: Invalid checksum

# Decoding correct
decode("apple.mountain.sunset.verify")  # ✅ Returns (40.7128, -74.0060)
```

### 3. Multiple Precision Levels
| Level | Cell Size | Use Case |
|-------|-----------|----------|
| HIGH | 3m × 3m | Precise location (door, parking spot) |
| MEDIUM | 10m × 10m | Building entrance |
| LOW | 100m × 100m | General area, landmark |

## 📊 Encoding Space Analysis

### Wordlist Size Impact
- **10,000 words**: 10,000³ = **1 trillion combinations**
- **Earth Surface**: ~510 million km² = 510 trillion m²
- **3m × 3m cells**: 510 trillion ÷ 9 = **57 trillion cells**

**Conclusion**: 10,000 words provide 1 trillion unique combinations, sufficient to cover Earth with room for collision-free encoding.

### Collision Probability
With deterministic mapping, **zero collisions** are guaranteed:
- Each geohash maps to exactly one set of word indices
- Each word combination maps to exactly one geohash
- Perfect bijection (one-to-one mapping)

## 🔒 Security & Privacy

### Privacy Design
- **No Data Storage**: Coordinates are ephemeral (processed on-the-fly)
- **No PII**: System stores no personal information
- **Rate Limiting**: Prevents abuse (100 requests/min for anonymous users)
- **Public API**: No authentication required (utility service)

### Error Handling
- Invalid coordinates → 400 Bad Request
- Invalid words → 404 Not Found (with suggestions)
- Invalid checksum → 400 Bad Request ("Possible typo detected")
- Rate limit exceeded → 429 Too Many Requests

## 🚀 Performance Targets

| Metric | Target | Strategy |
|--------|--------|----------|
| Response Time (p95) | < 50ms | In-memory wordlist, optimized algorithm |
| Response Time (p99) | < 100ms | CPU-bound algorithm (no I/O) |
| Throughput | 1000+ RPS | Stateless service, horizontal scaling |
| Concurrent Users | 10,000+ | Load balancing, containerization |
| Memory Usage | ~1MB per language | Efficient wordlist storage |

## 🧪 Testing Strategy

### Unit Tests
- Algorithm correctness (encode/decode)
- Checksum validation
- Input validation
- Error handling

### Integration Tests
- Full API endpoint testing
- Roundtrip accuracy (1M iterations)
- Batch operations
- Rate limiting

### Performance Tests
- Load testing (1000+ concurrent users)
- Stress testing (find breaking point)
- Memory profiling
- Benchmark response times

### Property-Based Tests
```python
@given(st.floats(min_value=-90, max_value=90),
       st.floats(min_value=-180, max_value=180))
def test_roundtrip_accuracy(lat, lon):
    """Test that encode → decode produces same coordinates."""
    encoded = encode(lat, lon)
    decoded = decode(encoded)
    assert abs(decoded.lat - lat) < 0.0001
    assert abs(decoded.lon - lon) < 0.0001
```

## 📚 Wordlist Curation

### Curation Criteria
1. ✅ **Length**: 3-15 characters
2. ✅ **Commonality**: Frequent, easy-to-spell words
3. ✅ **Phonetic Distinctness**: No homophones (their/there)
4. ✅ **Visual Distinctness**: No confusing spellings
5. ✅ **Family-Friendly**: No profanity
6. ✅ **Unambiguous**: Clear, single meaning
7. ✅ **Pronounceable**: Easy to communicate verbally

### Word Sources
- Oxford 3000 (most common English words)
- Simple English Wikipedia word frequency
- COCA (Corpus of Contemporary American English)

### Quality Filters
- Profanity filter (curated blacklist)
- Phonetic similarity (Soundex/Metaphone)
- Spelling confusion (Levenshtein distance)
- Common usage verification

**Target**: 10,000 high-quality English words

## 🌍 Future Enhancements

### Multi-Language Support
- Spanish wordlist (10,000 words)
- French wordlist (10,000 words)
- German wordlist (10,000 words)
- Chinese wordlist (10,000 characters)

### Hierarchical Encoding
Inspired by FixPhrase:
- **2 words**: City level (~11km accuracy)
- **3 words**: Neighborhood (~1.1km accuracy)
- **4 words**: Precise location (~3m accuracy)

### Voice Optimization
- Phonetic wordlist optimized for voice assistants
- Homophones completely eliminated
- NATO phonetic alphabet integration option

### Mobile SDKs
- iOS native SDK (Swift)
- Android native SDK (Kotlin)
- Offline encoding/decoding

## 📖 References

### Inspirations
- **Proprietary geolocation encoding systems**: Pioneering word-based geocoding concept
- **FixPhrase**: Open-source implementation (4 words, order-independent)
- **Geohash**: Proven spatial indexing algorithm

### Academic References
- [Geohash Wikipedia](https://en.wikipedia.org/wiki/Geohash)
- [Critique of proprietary geocoding systems](https://cybergibbons.com/security-2/what3words-the-algorithm/) - Analysis of commercial system limitations
- [Luhn Algorithm](https://en.wikipedia.org/wiki/Luhn_algorithm) (checksum reference)
- [BIP39 Mnemonic](https://github.com/bitcoin/bips/blob/master/bip-0039.mediawiki) (checksum reference)

## 🎓 Methodology

All specifications follow the **Unified Specification-Driven Development (SDD)** methodology as defined in:
- `specs/README.md` - Directory structure and conventions
- `specs/methodology/unified-specification-driven-development.md` - Complete SDD guide

### SDD Compliance
- ✅ API-first design (endpoints defined before implementation)
- ✅ Complete data model specifications
- ✅ Comprehensive testing strategy
- ✅ Architecture decision records (ADR)
- ✅ Traceability between specs

## 🛠️ Implementation Checklist

### Phase 1: Algorithm (Week 1)
- [ ] Research and select spatial hashing algorithm
- [ ] Implement encoding algorithm (coordinates → words)
- [ ] Implement decoding algorithm (words → coordinates)
- [ ] Implement checksum computation and validation
- [ ] Unit tests with 1M+ iterations
- [ ] Performance benchmarking

### Phase 2: API (Week 2)
- [ ] Create FastAPI application structure
- [ ] Implement Pydantic models for validation
- [ ] Implement service layer (SayWhereService)
- [ ] Implement API endpoints (encode, decode, batch, wordlist)
- [ ] Add rate limiting middleware
- [ ] Generate OpenAPI documentation

### Phase 3: Wordlist (Week 3)
- [ ] Collect candidate words (20,000+)
- [ ] Apply quality filters
- [ ] Curate final wordlist (10,000 words)
- [ ] Generate wordlist JSON file (v1.0.0)
- [ ] Validate wordlist quality
- [ ] Integration testing with full wordlist

### Phase 4: Testing (Week 3-4)
- [ ] Comprehensive unit tests (90%+ coverage)
- [ ] Integration tests (all endpoints)
- [ ] Property-based tests (roundtrip accuracy)
- [ ] Performance tests (1000+ RPS)
- [ ] Load testing with Locust
- [ ] Security testing

### Phase 5: Deployment (Week 4)
- [ ] Docker containerization
- [ ] CI/CD pipeline setup
- [ ] Staging deployment
- [ ] Production deployment
- [ ] Monitoring and alerting
- [ ] Documentation publishing

## 📞 Contact & Contribution

### Project Structure
```
specs/
├── features/
│   └── SPEC-002-saywhere-coordinate-encoder.md
├── models/
│   └── MODEL-004-saywhere-data-model.md
├── endpoints/
│   └── ENDPOINT-004-saywhere-api.md
├── implementation/
│   └── IMPL-005-saywhere-implementation.md
├── architecture/
│   └── ADR-001-saywhere-algorithm-design.md
└── SAYWHERE_SPECIFICATION_SUMMARY.md (this file)
```

### Next Steps
1. Review and approve specifications
2. Begin Phase 1 implementation (Algorithm)
3. Set up project repository structure
4. Configure development environment
5. Start algorithm prototyping

---

**Last Updated**: 2025-10-10
**Version**: 1.0.0-draft
**Status**: ✅ Specifications Complete, Ready for Implementation
