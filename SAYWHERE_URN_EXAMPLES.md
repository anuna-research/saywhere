# SayWhere URN Examples

Real saywhere URN examples with expected decoding results.

## URN Format

```
urn:saywhere:{language}:{words}[:{altitude}]
```

## Precision Levels

The SayWhere system supports 5 precision levels using hierarchical encoding:

| Precision | Words | Geohash Chars | Grid Size | Use Case |
|-----------|-------|---------------|-----------|----------|
| 1 | 1 word | 2 chars | ~313km × 313km | City/region level |
| 2 | 2 words | 4 chars | ~10km × 10km | Neighborhood/district |
| 3 | 3 words | 6 chars | ~306m × 306m | Street/block level |
| 4 | 4 words | 8 chars | ~10m × 10m | Building/entrance |
| 5 | 5 words | 10 chars | ~0.3m × 0.3m | Room/precise location |

---

## Example: New York City at All Precision Levels

**Location:** 40.7128°N, 74.0060°W

### Precision 1 (City/Region)
- **URN:** `urn:saywhere:en:grape`
- **Grid size:** ~313km × 313km
- **Use case:** City/region level navigation

### Precision 2 (Neighborhood)
- **URN:** `urn:saywhere:en:grape.column`
- **Grid size:** ~10km × 10km
- **Use case:** Neighborhood/district identification

### Precision 3 (Street/Block) ⭐ Recommended
- **URN:** `urn:saywhere:en:grape.column.hip`
- **Grid size:** ~306m × 306m
- **Decoded:** 40.712585°, -74.009399°
- **Use case:** Street address, parking spot

### Precision 4 (Building)
- **URN:** `urn:saywhere:en:grape.column.hip.thought`
- **Grid size:** ~10m × 10m
- **Use case:** Building entrance, specific door

### Precision 5 (Room)
- **URN:** `urn:saywhere:en:grape.column.hip.thought.pull`
- **Grid size:** ~0.3m × 0.3m
- **Use case:** Room, desk, precise indoor location

---

## Major World Cities

### New York City, USA
- **Coordinates:** 40.7128°N, 74.0060°W
- **URN:** `urn:saywhere:en:grape.column.hip`
- **Decoded:** 40.712585°, -74.009399°

### Tokyo, Japan
- **Coordinates:** 35.6762°N, 139.6503°E
- **URN:** `urn:saywhere:en:unfair.defy.garden`
- **Decoded:** 35.675354°, 139.652710°

### London, UK
- **Coordinates:** 51.5074°N, 0.1278°W
- **URN:** `urn:saywhere:en:kit.puzzle.marine`
- **Decoded:** 51.506653°, -0.126343°

### Sydney, Australia
- **Coordinates:** 33.8688°S, 151.2093°E
- **URN:** `urn:saywhere:en:rhythm.leg.bean`
- **Decoded:** -33.868103°, 151.210327°

### Paris, France
- **Coordinates:** 48.8566°N, 2.3522°E
- **URN:** `urn:saywhere:en:south.example.tennis`
- **Decoded:** 48.858948°, 2.356567°

### Rio de Janeiro, Brazil
- **Coordinates:** 22.9068°S, 43.1729°W
- **URN:** `urn:saywhere:en:defense.fresh.example`
- **Decoded:** -22.909241°, -43.170776°

### Mumbai, India
- **Coordinates:** 19.0760°N, 72.8777°E
- **URN:** `urn:saywhere:en:slender.direct.gaze`
- **Decoded:** 19.075012°, 72.877808°

### Dubai, UAE
- **Coordinates:** 25.2048°N, 55.2708°E
- **URN:** `urn:saywhere:en:slot.saddle.bulk`
- **Decoded:** 25.205383°, 55.266724°

### Moscow, Russia
- **Coordinates:** 55.7558°N, 37.6173°E
- **URN:** `urn:saywhere:en:spot.ivory.agree`
- **Decoded:** 55.758362°, 37.622681°

### Beijing, China
- **Coordinates:** 39.9042°N, 116.4074°E
- **URN:** `urn:saywhere:en:trash.catalog.action`
- **Decoded:** 39.905090°, 116.405640°

---

## Famous Landmarks

### Eiffel Tower, Paris
- **Coordinates:** 48.8584°N, 2.2945°E
- **URN:** `urn:saywhere:en:south.example.steel`
- **Decoded:** 48.858948°, 2.290649°

### Statue of Liberty, New York
- **Coordinates:** 40.6892°N, 74.0445°W
- **URN:** `urn:saywhere:en:grape.column.diary`
- **Decoded:** 40.690613°, -74.042358°

### Great Pyramid of Giza, Egypt
- **Coordinates:** 29.9792°N, 31.1342°E
- **URN:** `urn:saywhere:en:shoe.rain.school`
- **Decoded:** 29.978943°, 31.129761°

### Machu Picchu, Peru
- **Coordinates:** 13.1631°S, 72.5450°W
- **URN:** `urn:saywhere:en:crunch.shaft.matter`
- **Decoded:** -13.164368°, -72.548218°

### Sydney Opera House, Australia
- **Coordinates:** 33.8568°S, 151.2153°E
- **URN:** `urn:saywhere:en:rhythm.leg.bird`
- **Decoded:** -33.857117°, 151.210327°

### Taj Mahal, India
- **Coordinates:** 27.1751°N, 78.0421°E
- **URN:** `urn:saywhere:en:soda.whale.type`
- **Decoded:** 27.177429°, 78.041382°

---

## Geographic Edge Cases

### Null Island (0°, 0°)
- **Coordinates:** 0.0000°, 0.0000°
- **URN:** `urn:saywhere:en:divert.zone.zone`
- **Decoded:** -0.002747°, -0.005493°
- **Note:** Intersection of equator and prime meridian in the Gulf of Guinea

### North Pole
- **Coordinates:** 90.0000°N, 0.0000°
- **URN:** `urn:saywhere:en:lend.zone.zone`
- **Decoded:** 89.997253°, -0.005493°
- **Note:** Geographic North Pole

### South Pole
- **Coordinates:** 90.0000°S, 0.0000°
- **URN:** `urn:saywhere:en:clever.primary.primary`
- **Decoded:** -89.997253°, -0.005493°
- **Note:** Geographic South Pole

### Prime Meridian (Greenwich)
- **Coordinates:** 51.4778°N, 0.0000°
- **URN:** `urn:saywhere:en:kit.purse.winner`
- **Decoded:** 51.479187°, -0.005493°
- **Note:** Royal Observatory, Greenwich, London

### International Date Line
- **Coordinates:** 0.0000°, 180.0000°E
- **URN:** `urn:saywhere:en:say.zone.zone`
- **Decoded:** -0.002747°, 179.994507°

### Equator at Antimeridian
- **Coordinates:** 0.0000°, 180.0000°W
- **URN:** `urn:saywhere:en:best.fever.fever`
- **Decoded:** -0.002747°, -179.994507°

---

## Extreme Locations

### Death Valley, USA
- **Coordinates:** 36.5323°N, 116.9325°W
- **URN:** `urn:saywhere:en:ethics.obey.junior`
- **Decoded:** 36.532288°, -116.932983°
- **Note:** Lowest point in North America (-86m elevation)

### Mt. Everest Base Camp
- **Coordinates:** 28.0026°N, 86.8528°E
- **URN:** `urn:saywhere:en:soldier.that.axis`
- **Decoded:** 28.001404°, 86.852417°
- **Note:** Base camp at ~5,364m elevation

### Mariana Trench (surface position)
- **Coordinates:** 11.3733°N, 142.5917°E
- **URN:** `urn:saywhere:en:truck.master.shy`
- **Decoded:** 11.373596°, 142.597046°
- **Note:** Deepest point in Earth's oceans (~11,000m below surface)

---

## 3D Positioning with Altitude

SayWhere supports optional altitude encoding for multi-level structures. The altitude component is appended after the word phrase.

### Empire State Building Example

**Base Location:** 40.7128°N, 74.0060°W (New York City)

#### Ground Level (Lobby)
- **URN:** `urn:saywhere:en:grape.column.hip`
- **Altitude:** 0m (ground level)

#### 20th Floor
- **URN:** `urn:saywhere:en:grape.column.hip:20`
- **Altitude:** +60m (assuming 3m per floor)
- **Use case:** Office on 20th floor

#### 86th Floor (Observation Deck)
- **URN:** `urn:saywhere:en:grape.column.hip:86`
- **Altitude:** +258m
- **Use case:** Famous observation deck

#### Basement Level B2
- **URN:** `urn:saywhere:en:grape.column.hip:-2`
- **Altitude:** -6m
- **Use case:** Underground parking level 2

### Other Altitude Examples

#### Parking Garage
```
Ground:  urn:saywhere:en:grape.column.hip
Level 1: urn:saywhere:en:grape.column.hip:1
Level 2: urn:saywhere:en:grape.column.hip:2
B1:      urn:saywhere:en:grape.column.hip:-1
B2:      urn:saywhere:en:grape.column.hip:-2
```

#### Airport
```
Arrivals (ground):     urn:saywhere:en:airport.example.words
Departures (level 1):  urn:saywhere:en:airport.example.words:1
Gate on level 2:       urn:saywhere:en:airport.example.words:2
```

#### Drone Delivery
```
Ground pickup:      urn:saywhere:en:grape.column.hip
Deliver at 15m:     urn:saywhere:en:grape.column.hip:5
Deliver at 60m:     urn:saywhere:en:grape.column.hip:20
```

---

## Algorithm Details

### Encoding Process (Precision 3)
1. **Input:** Latitude, Longitude
2. **Geohash:** Generate 6-character geohash
3. **Chunking:** Split into 3 chunks of 2 characters each
4. **Word Mapping:** Each chunk (10 bits) + parity (1 bit) = 11 bits = word index (0-2047)
5. **Wordlist:** Map indices to BIP-39 words
6. **Output:** 3-word phrase

### Decoding Process
1. **Input:** 3-word phrase
2. **Word Lookup:** Map each word to index (0-2047)
3. **Parity Check:** Validate 11th bit for error detection
4. **Chunk Extraction:** Extract 10-bit values from indices
5. **Geohash Reconstruction:** Rebuild 6-character geohash
6. **Coordinate Calculation:** Decode geohash to lat/lon with bounds
7. **Output:** Coordinates + error bounds

### Accuracy Notes

- **Precision 3 (3 words):** Recommended for most use cases
  - Grid cell: ~306m × 306m
  - Suitable for street addresses, buildings, parking spots
  - Balance between memorability and precision

- **Roundtrip Accuracy:** All decoded coordinates fall within the error bounds of the original location
- **Error Bounds:** System provides explicit ±lat/lon error margins
- **Hierarchical:** Shorter phrases are prefixes of longer phrases from the same location

---

## Implementation Notes

- **Wordlist:** BIP-39 standard (2048 words)
- **Encoding:** Geohash-based with parity checking
- **Checksum:** Each word includes 1-bit parity for error detection
- **Language:** Currently English (en), extensible to other languages
- **Altitude Steps:** Default 3m per level (configurable)

---

## References

- **Repository:** https://codeberg.org/anuna/saywhere
- **RFC Specification:** [RFC-SAYWHERE-001](specs/RFC-SAYWHERE-001.md)
- **Algorithm Design:** [ADR-001](specs/architecture/ADR-001-saywhere-algorithm-design.md)
- **Implementation:** GNU Guile Scheme

---

**Generated:** 2025-10-10
**Version:** 1.0.0
**License:** GPL v3
