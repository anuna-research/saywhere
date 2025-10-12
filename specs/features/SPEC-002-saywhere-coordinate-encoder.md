# SPEC-002: SayWhere - Deterministic Geo-Coordinate to Word Encoder

**Status**: Draft
**Created**: 2025-10-10
**Last Updated**: 2025-10-10
**Owner**: Backend Team

## 📝 Executive Summary

### Problem Statement
Location sharing and communication often relies on complex latitude/longitude coordinates or postal addresses that are:
- Difficult to remember and communicate verbally
- Error-prone when transcribed manually
- Not universally precise (addresses vary by region)
- Require internet connectivity for geocoding services

Traditional coordinate systems (e.g., 40.7128° N, 74.0060° W) are unintuitive for humans, while proprietary geolocation encoding systems require licensing and are not open or deterministic from an algorithmic perspective.

### Solution Overview
SayWhere is an **open, deterministic, and algorithmic** system that encodes any geographic location on Earth into exactly three memorable words. The system:
- Divides Earth's surface into a grid of uniform cells (3m x 3m precision)
- Uses a deterministic algorithm to map each cell to a unique 3-word phrase
- Enables bidirectional conversion: coordinates ↔ words
- Works completely offline once the wordlist is loaded
- Provides an open-source alternative to proprietary commercial geolocation encoding systems

**Example**: `40.7128, -74.0060` → `apple.mountain.sunset`

### Success Criteria
- **Precision**: Each 3-word phrase maps to a 3m x 3m area (or configurable resolution)
- **Performance**: Encode/decode operations complete in < 50ms
- **Determinism**: Same coordinates always produce identical word phrases
- **Memorability**: Words are short, pronounceable, and unambiguous
- **Coverage**: 100% of Earth's surface covered with unique phrases
- **Uniqueness**: Zero collisions across the entire encoding space

## 🎯 Requirements

### Functional Requirements

#### Core Functionality

1. **REQ-SW-001: Coordinate to Words Encoding**
   - **Input**: Latitude (-90 to +90), Longitude (-180 to +180), optional precision level
   - **Processing**:
     - Quantize coordinates to grid cell boundaries
     - Apply deterministic spatial hashing algorithm (Geohash or custom)
     - Map hash to 3 words from curated wordlist
   - **Output**: Three-word phrase (e.g., `word1.word2.word3`)
   - **Business Rules**:
     - Same coordinates always produce same words (deterministic)
     - Adjacent cells produce different word combinations
     - Words separated by dots for clarity
     - Support multiple precision levels (3m, 10m, 100m grids)

2. **REQ-SW-002: Words to Coordinate Decoding**
   - **Input**: Three-word phrase (e.g., `apple.mountain.sunset`)
   - **Processing**:
     - Validate word phrase format and word existence
     - Reverse-map words to spatial hash
     - Decode hash to geographic coordinates
   - **Output**: Latitude, longitude, and bounding box coordinates
   - **Business Rules**:
     - Invalid words return clear error messages
     - Return center point of cell and cell boundaries
     - Include precision metadata in response

3. **REQ-SW-003: Wordlist Management**
   - **Input**: Language code (default: 'en')
   - **Processing**: Load curated wordlist optimized for memorability
   - **Output**: Wordlist metadata (count, version, language)
   - **Business Rules**:
     - Words must be 3-15 characters
     - No profanity, ambiguous, or easily confused words
     - Phonetically distinct words (avoid homophones)
     - Common, easy-to-spell words preferred
     - Minimum 10,000 words per language (10^12 combinations)

4. **REQ-SW-004: Batch Operations**
   - **Input**: Array of coordinates or word phrases (max 100 per request)
   - **Processing**: Parallel encode/decode operations
   - **Output**: Array of results with same order as input
   - **Business Rules**:
     - Process all items even if some fail
     - Return success/error status per item
     - Batch size limited to 100 items

5. **REQ-SW-005: Precision Level Support**
   - **Input**: Precision parameter (HIGH=3m, MEDIUM=10m, LOW=100m)
   - **Processing**: Adjust grid cell size based on use case
   - **Output**: Encoded words at specified precision
   - **Business Rules**:
     - Higher precision = more unique cells = longer hashes
     - Default to HIGH (3m) precision
     - Precision level encoded in algorithm

#### API Requirements
- **Endpoints**:
  - `POST /api/v1/saywhere/encode` - Convert coordinates to words
  - `POST /api/v1/saywhere/decode` - Convert words to coordinates
  - `POST /api/v1/saywhere/batch` - Batch encode/decode operations
  - `GET /api/v1/saywhere/wordlist` - Retrieve wordlist metadata
- **Data Formats**: JSON (primary), URL parameters for simple queries
- **Authentication**: Public API (no auth required) with rate limiting
- **Authorization**: N/A (public service)

#### Data Requirements
- **Data Files**:
  - Wordlist JSON files with versioning
  - YAML configuration files for algorithm parameters
  - Stateless architecture (no persistent storage)
- **Data Validation**:
  - Latitude: -90 ≤ lat ≤ 90
  - Longitude: -180 ≤ lon ≤ 180
  - Words: must exist in wordlist
  - Precision: enum [HIGH, MEDIUM, LOW]
- **File Structure**: Wordlist versioning for backward compatibility via filename conventions

### Non-Functional Requirements

#### Performance
- **Response Time**:
  - Single encode/decode: p95 < 50ms
  - Batch operations (100 items): p95 < 500ms
- **Throughput**: Support 1000+ requests per second
- **Scalability**: Stateless algorithm, horizontally scalable
- **Resource Usage**:
  - Wordlist loaded in memory (~1MB per language)
  - CPU-bound algorithm (minimal memory allocation)

#### Security
- **Data Protection**: No PII stored (coordinates are ephemeral)
- **Access Control**: Public API with rate limiting
- **Audit Trail**: Log usage patterns for abuse detection
- **Compliance**: N/A (no personal data storage)

#### Reliability
- **Availability**: 99.9% uptime (stateless service)
- **Error Handling**:
  - Invalid coordinates → 400 Bad Request
  - Invalid words → 404 Not Found
  - Malformed requests → 400 Bad Request
- **Data Consistency**: Algorithm determinism ensures consistency
- **Backup & Recovery**: Wordlist version controlled in repository

#### Integration
- **External APIs**: None (fully self-contained)
- **Storage**: Static JSON/text files for wordlists, YAML files for configuration
- **Message Queues**: N/A (synchronous service)
- **Caching**: In-memory wordlist loaded at startup (no external cache needed)

## 🏗️ Architecture Overview

### System Components
```mermaid
graph TD
    A[API Gateway] --> B[SayWhere Service]
    B --> C[Encoding Engine]
    B --> D[Decoding Engine]
    C --> E[Spatial Hashing Module]
    D --> E
    E --> F[Wordlist Manager]
    F --> G[In-Memory Wordlist]
    B --> H[Validation Layer]
```

### Service Architecture
- **API Layer**: FastAPI endpoints for encode/decode operations
- **Service Layer**: SayWhereService with encoding/decoding logic
- **Algorithm Layer**: Spatial hashing and word mapping algorithms
- **Data Layer**: File-based wordlist loading with in-memory caching

### Data Flow

#### Encoding Flow (Coordinates → Words)
1. **Input**: Receive latitude, longitude, precision
2. **Validation**: Validate coordinate ranges
3. **Quantization**: Snap coordinates to grid cell center
4. **Hashing**: Apply Geohash algorithm to cell
5. **Word Mapping**: Map hash to 3-word indices via modulo arithmetic
6. **Output**: Return three-word phrase

#### Decoding Flow (Words → Coordinates)
1. **Input**: Receive three-word phrase
2. **Validation**: Verify all words exist in wordlist
3. **Reverse Mapping**: Map words to word indices
4. **Hash Reconstruction**: Reconstruct spatial hash from indices
5. **Coordinate Calculation**: Decode hash to latitude/longitude
6. **Output**: Return coordinates and bounding box

## 🔌 API Specification

### Endpoint Overview
| Method | Endpoint | Purpose | Request | Response |
|--------|----------|---------|---------|----------|
| POST | `/api/v1/saywhere/encode` | Convert coordinates to words | Lat/lon | 3-word phrase |
| POST | `/api/v1/saywhere/decode` | Convert words to coordinates | 3 words | Lat/lon |
| POST | `/api/v1/saywhere/batch` | Batch encode/decode | Array of coords/words | Array of results |
| GET | `/api/v1/saywhere/wordlist` | Get wordlist info | Query params | Wordlist metadata |

### Data Schemas

#### Encode Request Schema
```json
{
  "type": "object",
  "properties": {
    "latitude": {
      "type": "number",
      "minimum": -90,
      "maximum": 90,
      "example": 40.7128
    },
    "longitude": {
      "type": "number",
      "minimum": -180,
      "maximum": 180,
      "example": -74.0060
    },
    "precision": {
      "type": "string",
      "enum": ["HIGH", "MEDIUM", "LOW"],
      "default": "HIGH",
      "example": "HIGH"
    },
    "language": {
      "type": "string",
      "pattern": "^[a-z]{2}$",
      "default": "en",
      "example": "en"
    }
  },
  "required": ["latitude", "longitude"]
}
```

#### Encode Response Schema
```json
{
  "type": "object",
  "properties": {
    "words": {
      "type": "string",
      "pattern": "^[a-z]+\\.[a-z]+\\.[a-z]+$",
      "example": "apple.mountain.sunset"
    },
    "coordinates": {
      "type": "object",
      "properties": {
        "latitude": {"type": "number"},
        "longitude": {"type": "number"}
      }
    },
    "bounds": {
      "type": "object",
      "properties": {
        "southwest": {
          "type": "object",
          "properties": {
            "latitude": {"type": "number"},
            "longitude": {"type": "number"}
          }
        },
        "northeast": {
          "type": "object",
          "properties": {
            "latitude": {"type": "number"},
            "longitude": {"type": "number"}
          }
        }
      }
    },
    "precision": {"type": "string", "example": "HIGH"},
    "cellSize": {"type": "string", "example": "3m x 3m"}
  }
}
```

#### Decode Request Schema
```json
{
  "type": "object",
  "properties": {
    "words": {
      "type": "string",
      "pattern": "^[a-z]+\\.[a-z]+\\.[a-z]+$",
      "example": "apple.mountain.sunset"
    },
    "language": {
      "type": "string",
      "default": "en"
    }
  },
  "required": ["words"]
}
```

#### Decode Response Schema
```json
{
  "type": "object",
  "properties": {
    "coordinates": {
      "type": "object",
      "properties": {
        "latitude": {"type": "number"},
        "longitude": {"type": "number"}
      }
    },
    "bounds": {
      "type": "object",
      "description": "Bounding box of the cell"
    },
    "precision": {"type": "string"},
    "cellSize": {"type": "string"}
  }
}
```

## 💾 Data Model Design

### File Structure
```
data/
├── wordlists/
│   ├── en_v1.0.0.json      # English wordlist v1.0.0
│   ├── en_v1.1.0.json      # English wordlist v1.1.0
│   └── wordlist_schema.json
└── config/
    └── saywhere.yaml        # Algorithm configuration
```

### Core Data Files
- **Wordlist Files**: JSON files containing curated word lists for encoding
- **Configuration Files**: YAML files with precision levels, grid parameters, and algorithm settings
- **No Persistent Storage**: Completely stateless architecture

## 🔐 Security Design

### Authentication Strategy
- **Method**: Rate limiting by IP address (no authentication required)
- **Public API**: Designed as public utility service

### Authorization Model
- **Public Access**: All endpoints publicly accessible
- **Rate Limits**:
  - Anonymous: 100 requests/minute
  - Authenticated (future): 1000 requests/minute

### Security Controls
- **Input Validation**: Strict coordinate and word format validation
- **Rate Limiting**: Prevent abuse via IP-based throttling
- **No Data Storage**: Ephemeral processing only (no PII)
- **Audit Logging**: Track usage patterns for abuse detection

## 📊 Performance Design

### Scalability Strategy
- **Horizontal Scaling**: Completely stateless service, add more instances
- **Vertical Scaling**: CPU-optimized instances
- **File-Based Loading**: Wordlist loaded from JSON files at startup
- **In-Memory Storage**: Wordlist cached in memory for fast access
- **No External Dependencies**: No database or external services required

### Performance Targets
- **API Response Time**: p95 < 50ms, p99 < 100ms
- **Algorithm Execution**: < 10ms per encode/decode
- **Concurrent Users**: Support 10,000+ simultaneous users
- **Throughput**: Handle 100,000+ requests per minute

## 🧪 Testing Strategy

### Test Levels
- **Unit Tests**: Algorithm correctness, edge cases
- **Integration Tests**: API endpoint functionality
- **Performance Tests**: Load testing at scale
- **Property-Based Tests**: Encode/decode roundtrip verification

### Test Scenarios
1. **Determinism Test**: Same coordinates → same words (1M iterations)
2. **Reversibility Test**: Encode → Decode → verify coordinates match
3. **Boundary Test**: Poles, equator, date line, edge cases
4. **Collision Test**: Verify no duplicate word phrases for different cells
5. **Performance Test**: Encode/decode throughput benchmarks
6. **Load Test**: Simulate 10,000 concurrent users

## 📈 Monitoring & Observability

### Metrics to Track
- **Request Rates**: Encode/decode requests per second
- **Response Times**: p50, p95, p99 latency
- **Error Rates**: Invalid coordinates, invalid words
- **Cache Hit Rates**: If caching implemented
- **Geographic Distribution**: Popular regions/coordinates

### Logging Requirements
- **Request Logs**: Endpoint, method, response time
- **Error Logs**: Validation failures, algorithm errors
- **Performance Logs**: Slow requests (> 100ms)

### Alerting Rules
- **Error Rate**: > 5% error rate for 5 minutes
- **Response Time**: p95 > 100ms for 10 minutes
- **Service Availability**: < 99% uptime over 1 hour

## 🚀 Implementation Plan

### Phase 1: Algorithm Development (Week 1)
- [ ] Research geohash and spatial indexing algorithms
- [ ] Implement deterministic coordinate-to-hash encoding
- [ ] Implement hash-to-word mapping algorithm
- [ ] Develop reverse decoding algorithm
- [ ] Unit tests for algorithm correctness

### Phase 2: Wordlist Curation (Week 1-2)
- [ ] Curate English wordlist (10,000+ words)
- [ ] Filter profanity, ambiguous, and confusing words
- [ ] Verify phonetic distinctness
- [ ] Create wordlist version management
- [ ] Generate wordlist JSON file

### Phase 3: API Development (Week 2-3)
- [ ] Create FastAPI endpoints (encode, decode, batch)
- [ ] Implement request/response validation
- [ ] Add rate limiting middleware
- [ ] Error handling and logging
- [ ] API documentation (OpenAPI)

### Phase 4: Testing & Optimization (Week 3-4)
- [ ] Comprehensive unit and integration tests
- [ ] Property-based testing for roundtrip verification
- [ ] Performance benchmarking and optimization
- [ ] Load testing with realistic traffic patterns
- [ ] Security testing and rate limit verification

### Phase 5: Deployment & Documentation (Week 4)
- [ ] Deploy to staging environment
- [ ] Production deployment
- [ ] Monitoring and alerting setup
- [ ] User documentation and examples
- [ ] Open-source release preparation

## 🔗 Dependencies & Integrations

### Internal Dependencies
- **Services**: None (standalone service)
- **Libraries**:
  - FastAPI for API framework
  - Geohash library or custom implementation
  - Pydantic for validation

### External Dependencies
- **None**: Fully self-contained service

### Risk Assessment
- **Low Risk**: No external dependencies, deterministic algorithm

## 📚 Related Specifications

### Backend Specifications
- **MODEL-004**: SayWhere Data Model
- **ENDPOINT-004**: SayWhere API Endpoints
- **IMPL-005**: SayWhere Implementation Plan
- **ADR-001**: Spatial Hashing Algorithm Selection

## ✅ Acceptance Criteria

### Functional Acceptance
- [ ] Encoding produces deterministic 3-word phrases
- [ ] Decoding accurately reverses encoding
- [ ] All Earth surface covered with unique phrases
- [ ] Boundary cases handled correctly (poles, dateline)
- [ ] Error messages clear and actionable

### Non-Functional Acceptance
- [ ] p95 response time < 50ms
- [ ] Zero collisions in encoding space
- [ ] Rate limiting prevents abuse
- [ ] 99.9% uptime achieved

### Quality Gates
- [ ] Code coverage > 90%
- [ ] All property-based tests pass (1M+ iterations)
- [ ] Load tests pass at 10,000 concurrent users
- [ ] No security vulnerabilities detected

## 📝 Notes & Considerations

### Assumptions
- English wordlist sufficient for initial release
- 3m x 3m precision adequate for most use cases
- Users prefer simple dot-separated format
- No need for persistent storage of coordinates

### Constraints
- Wordlist size determines encoding space
- Precision affects cell size and uniqueness
- Must maintain determinism for algorithm integrity

### Future Enhancements
- Multi-language wordlist support
- Voice-optimized phonetic wordlists
- Hierarchical encoding (country.region.street.cell)
- Mobile SDK for offline encoding
- Geographic context hints (nearby landmarks)

### Open Questions
- Should we support custom precision levels beyond 3 options?
- Should we provide reverse geocoding (address lookup)?
- Do we need persistent storage for analytics?
