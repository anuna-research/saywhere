# Altitude Enhancement Specification

**Date**: 2025-10-10
**Status**: Extension to SayWhere/SayWhere Base Specification
**Inspiration**: SayWhere (Codeberg) - `ssh://git@codeberg.org/mfrank/SayWhere.git`

## Executive Summary

This document specifies the optional **altitude component** for SayWhere, enabling 3D positioning beyond What3Words' 2D-only system.

**Format Enhancement**: `word1.word2.word3.checksum[.altitude]`

**Key Innovation**: Validates altitude in checksum for complete 3D location integrity.

---

## Problem Statement

Proprietary geolocation encoding systems and most geocoding systems only encode horizontal (lat/lon) positions. This creates limitations for:
- Multi-story buildings (which floor?)
- Underground parking
- Drone operations (altitude required)
- Emergency services (need exact vertical location)
- Complex structures (bridges, tunnels with multiple levels)

## Solution

Add an **optional numeric altitude component** after the checksum word:
- Ground level: `apple.mountain.sunset.verify` (altitude implicit = 0)
- 20m elevation: `apple.mountain.sunset.verify.7` (if 3m steps: 7 × 3m = 21m)
- Underground: `apple.mountain.sunset.verify.-3` (3 levels below ground)

---

## Specification Changes

### 1. Algorithm (ADR-001) ✅ COMPLETE

**Updated Format**: `word1.word2.word3.checksum[.altitude_units]`

**Altitude Encoding**:
```python
altitude_units = round(altitude_m / altitude_step_m)
if altitude_units != 0:
    phrase += f".{altitude_units}"
```

**Checksum Includes Altitude**:
```python
combined = f"{word1}.{word2}.{word3}|v{version}|alt{altitude_units}"
checksum = SHA256(combined) % wordlist_size
```

**Properties**:
- Optional (ground level = no suffix)
- Quantized to configurable steps (default: 3m)
- Positive (above ground) or negative (underground)
- Integer-only units
- Validated by checksum

### 2. API Endpoints (ENDPOINT-004)

#### Encode Endpoint

**Request**:
```json
{
  "latitude": 40.7128,
  "longitude": -74.0060,
  "altitude_m": 60.0,  // NEW: Optional altitude in meters
  "altitude_step_m": 3.0,  // NEW: Optional step size (default: 3m)
  "precision": "HIGH"
}
```

**Response**:
```json
{
  "words": "apple.mountain.sunset.verify.20",
  "coordinates": {
    "latitude": 40.7128,
    "longitude": -74.0060,
    "altitude_m": 60.0  // NEW
  },
  "bounds": {
    "southwest": {...},
    "northeast": {...}
  },
  "altitude_range": {  // NEW
    "min": 58.5,
    "max": 61.5
  },
  "precision": "HIGH",
  "cellSize": "3m x 3m x 3m"  // Updated to show 3D
}
```

#### Decode Endpoint

**Request**:
```json
{
  "words": "apple.mountain.sunset.verify.20",
  "altitude_step_m": 3.0  // NEW: Optional (must match encoding)
}
```

**Response**: Same as encode response, includes altitude_m and altitude_range

#### New Query Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `altitude_m` | float | 0.0 | Altitude in meters (positive = above, negative = below) |
| `altitude_step_m` | float | 3.0 | Quantization step size in meters |

### 3. Configuration Files (YAML)

#### Configuration File Updates

```yaml
# config/saywhere.yaml
altitude:
  default_step_m: 3.0        # Default altitude step in meters
  min_units: -1000           # Minimum altitude units (underground)
  max_units: 10000           # Maximum altitude units (aircraft)
  enabled: true              # Enable altitude support
```

**Note**: Altitude configuration is stored in YAML files, not in a database. The system loads these configurations at startup for a completely stateless architecture.

### 4. Feature Requirements (SPEC-002)

**NEW: REQ-SW-006: 3D Positioning with Altitude**

- **Input**: Latitude, longitude, altitude in meters
- **Processing**: Quantize altitude to step units, include in checksum
- **Output**: 4-word phrase + altitude suffix (if non-zero)
- **Business Rules**:
  - Ground level (0m) has no altitude suffix
  - Altitude quantized to configurable steps (default 3m)
  - Negative altitude for underground locations
  - Altitude validated in checksum
  - Maximum altitude range: -3000m to +30,000m (configurable)

**Use Cases**:
1. **Building Navigation**: "Meet at apple.mountain.sunset.verify.15" = 15th floor
2. **Underground Parking**: "Parked at apple.mountain.sunset.verify.-2" = B2 level
3. **Drone Delivery**: "Drop package at apple.mountain.sunset.verify.20" = 60m altitude
4. **Emergency Response**: "Fire on apple.mountain.sunset.verify.42" = 42nd floor

### 5. Implementation (IMPL-005)

**Phase 1: Algorithm Updates** (Week 1)
- [ ] Modify encode() to accept altitude_m parameter
- [ ] Modify checksum computation to include altitude
- [ ] Implement altitude quantization
- [ ] Modify decode() to extract and validate altitude
- [ ] Add altitude roundtrip tests

**Phase 2: API Updates** (Week 2)
- [ ] Add altitude parameters to encode endpoint
- [ ] Add altitude parameters to decode endpoint
- [ ] Update response schemas with altitude fields
- [ ] Update OpenAPI documentation

**Phase 3: Testing** (Week 3)
- [ ] Test altitude encoding/decoding
- [ ] Test checksum validation with altitude
- [ ] Test boundary conditions (max/min altitude)
- [ ] Test performance with altitude calculations

---

## Examples

### Ground Level (No Altitude)
```
Input:  (40.7128, -74.0060, 0m)
Output: "apple.mountain.sunset.verify"
```

### 20th Floor Office
```
Input:  (40.7128, -74.0060, 60m)  # 3m steps
Output: "apple.mountain.sunset.verify.20"
Altitude: 20 units × 3m = 60m
```

### Basement Parking
```
Input:  (40.7128, -74.0060, -6m)  # 3m steps
Output: "apple.mountain.sunset.verify.-2"
Altitude: -2 units × 3m = -6m
```

### Drone at 300m
```
Input:  (40.7128, -74.0060, 300m)  # 3m steps
Output: "apple.mountain.sunset.verify.100"
Altitude: 100 units × 3m = 300m
```

---

## Configuration Options

### Altitude Step Size

Different use cases may need different quantization:

| Use Case | Step Size | Precision | Max Range |
|----------|-----------|-----------|-----------|
| Indoor navigation | 3m | Floor-level | -30m to 900m |
| Building management | 1m | Sub-floor | -100m to 500m |
| Drone operations | 10m | Altitude bands | 0m to 10,000m |
| Aviation | 100m | Flight levels | 0m to 30,000m |

### Implementation Example

```python
# Indoor building (1m steps)
encode(40.7128, -74.0060, altitude_m=15, altitude_step_m=1.0)
→ "apple.mountain.sunset.verify.15"  (15th meter)

# Drone operations (10m steps)
encode(40.7128, -74.0060, altitude_m=150, altitude_step_m=10.0)
→ "apple.mountain.sunset.verify.15"  (15th ten-meter band)
```

---

## Advantages Over Competitors

| Feature | Proprietary Systems | FixPhrase | SayWhere (Codeberg) | SayWhere |
|---------|---------------------|-----------|---------------------|---------------|
| 2D Positioning | ✅ | ✅ | ✅ | ✅ |
| 3D Positioning (Altitude) | ❌ | ❌ | ✅ | ✅ |
| Error Detection | ❌ | ❌ | ❌ | ✅ (checksum) |
| Altitude in Checksum | N/A | N/A | ❌ | ✅ |
| Open Source | ❌ | ✅ | ✅ | ✅ |
| Wordlist Versioning | ❌ | ❌ | ❌ | ✅ (in checksum) |

**SayWhere Unique Value**: Only system with **altitude + checksum validation**

---

## Migration Path

### Backward Compatibility

**Existing phrases without altitude remain valid**:
```
"apple.mountain.sunset.verify"
→ Decodes to (lat, lon, altitude=0m)
```

**New phrases with altitude are forward-compatible**:
```
"apple.mountain.sunset.verify.20"
→ Decodes to (lat, lon, altitude=60m)
```

### Versioning Strategy

- **Wordlist v1.0.0**: Supports altitude (but altitude is optional)
- **Clients without altitude support**: Ignore 5th component, treat as ground level
- **Clients with altitude support**: Parse and validate 5th component

---

## Testing Requirements

### Unit Tests
- [ ] Altitude quantization (0m, 60m, -15m, 300m)
- [ ] Checksum validation with altitude
- [ ] Boundary conditions (min/max altitude)
- [ ] Step size variations (1m, 3m, 10m)

### Integration Tests
- [ ] Full encode/decode roundtrip with altitude
- [ ] API requests with altitude parameters
- [ ] Checksum failure on altitude typo

### Property-Based Tests
```python
@given(st.floats(-3000, 30000))  # Altitude range
def test_altitude_roundtrip(altitude_m):
    phrase = encode(40.7128, -74.0060, altitude_m=altitude_m)
    result = decode(phrase)
    assert abs(result['altitude_m'] - altitude_m) < altitude_step_m
```

---

## Acknowledgments

**Inspiration**: SayWhere (Codeberg) by mfrank
**Repository**: `ssh://git@codeberg.org/mfrank/SayWhere.git`
**Key Innovation Adopted**: Optional numeric altitude for 3D positioning

**SayWhere Enhancement**: Added checksum validation of altitude for data integrity

---

## Status

- ✅ **ADR-001**: Algorithm design updated
- ⏳ **SPEC-002**: Feature spec (update during implementation)
- ⏳ **ENDPOINT-004**: API spec (update during implementation)
- ⏳ **MODEL-004**: Data model (update during implementation)
- ⏳ **IMPL-005**: Implementation plan (update during implementation)

**Recommendation**: Use this document as the authoritative reference for altitude support. Detailed updates to other specs can be made during implementation phase.

---

**Last Updated**: 2025-10-10
**Version**: 1.0.0-draft
