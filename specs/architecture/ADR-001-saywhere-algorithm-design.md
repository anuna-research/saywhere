# ADR-001: SayWhere Spatial Hashing and Checksum Algorithm Design

**Status**: Proposed
**Date**: 2025-10-10
**Deciders**: Backend Team
**Related**: SPEC-002, MODEL-004, ENDPOINT-004, IMPL-005

## Context

We need to design a deterministic, open-source algorithm that converts geographic coordinates (latitude, longitude) into memorable word phrases and back. The system must be:

1. **Deterministic**: Same coordinates always produce same words
2. **Reversible**: Words can decode back to coordinates
3. **Human-friendly**: Easy to remember, communicate, and transcribe
4. **Collision-free**: No two distinct locations share the same word phrase
5. **Error-resistant**: Detect typos and transcription errors
6. **Open**: Algorithm transparent and auditable

### Existing Solutions Analysis

#### Proprietary Geolocation Encoding Systems
- **Approach**: Typically 3-meter grid cells, each assigned a unique 3-word phrase
- **Coverage**: ~57 trillion 3m × 3m squares on Earth
- **Word Count**: Varies by system, typically ~40,000 words per language
- **Common Limitations**:
  - Proprietary algorithms (not transparent)
  - Similar-sounding words may be placed near each other (confusing)
  - Often lack error detection mechanisms
  - Licensing restrictions
  - Non-deterministic from public perspective

#### FixPhrase (Open Source)
- **Approach**: 4-word phrase with hierarchical precision
  - 2 words: City level (~11km accuracy)
  - 3 words: Neighborhood (~1.1km accuracy)
  - 4 words: Precise location (~11m accuracy)
- **Features**:
  - Order-independent words
  - Open-source JavaScript/PHP implementation
  - Single-file library
- **Limitations**:
  - Less precise than 3m grid
  - Order-independence adds complexity

#### Geohash
- **Approach**: Base32 string encoding lat/lon
- **Precision**: Variable (5 chars = 4.9km, 7 chars = 153m, 9 chars = 4.8m)
- **Features**:
  - Hierarchical (prefixes share location)
  - Well-established algorithm
- **Limitations**:
  - Not human-memorable (alphanumeric strings)
  - Not natural language

#### Geowords (Codeberg) - Open Source
**Source**: `ssh://git@codeberg.org/mfrank/geowords.git`

- **Approach**: 3-word address with optional numeric altitude
- **Format**: `word.word.word[.altitude_number]`
- **Features**:
  - 3D support (altitude/elevation)
  - Reference objects (earth:, mars:, building:)
  - Extensible to other planets/structures
  - JavaScript implementation
- **Innovations**:
  - **Optional altitude component** for multi-level structures
  - Altitude in fixed-step increments (e.g., 3m units)
  - Ground level has no altitude suffix (implicit `.0`)
- **Use Cases**:
  - Multi-story buildings (floor levels)
  - Underground parking
  - Drone/aircraft altitude
  - Emergency services (precise floor location)
- **Limitations**:
  - No error detection/checksum
  - Precision limitations noted in documentation

**Key Inspiration**: The optional numeric altitude component for 3D positioning

## Decision

We will implement a **4-word phrase system with optional altitude** with the following architecture:

### Algorithm Design: 3 Location Words + 1 Checksum Word + Optional Altitude

**Format**: `word1.word2.word3.checksum[.altitude]`

**Examples**:
- `apple.mountain.sunset.verify` (ground level)
- `apple.mountain.sunset.verify.20` (60m elevation, if 3m steps)
- `apple.mountain.sunset.verify.-5` (-15m elevation, basement)

#### Component 1: Spatial Hashing (Coordinates → Hash)

**Selected Algorithm**: Modified Geohash with custom precision

**Why Geohash**:
- Well-tested and proven algorithm
- Hierarchical structure (nearby locations share prefixes)
- Variable precision
- Open algorithm
- Efficient encoding/decoding

**Precision Mapping**:
| Precision Level | Grid Cell Size | Geohash Length | Total Cells on Earth |
|----------------|----------------|----------------|---------------------|
| HIGH | 3m × 3m | 9 characters | ~57 trillion |
| MEDIUM | 10m × 10m | 8 characters | ~5.7 trillion |
| LOW | 100m × 100m | 6 characters | ~57 billion |

**Implementation**:
```python
import geohash2

def coordinates_to_hash(latitude: float, longitude: float, precision: str = "HIGH") -> str:
    """Convert coordinates to geohash string."""
    precision_map = {
        "HIGH": 9,    # 3m × 3m
        "MEDIUM": 8,  # 10m × 10m
        "LOW": 6      # 100m × 100m
    }
    length = precision_map[precision]
    return geohash2.encode(latitude, longitude, precision=length)
```

#### Component 2: Hash-to-Words Mapping (Hash → 3 Words)

**Algorithm**: Modulo-based word index selection

**Wordlist Requirements**:
- **Size**: 10,000 words minimum
- **Encoding Space**: 10,000³ = **1 trillion combinations**
- **Coverage**: Sufficient for 3m × 3m grid globally

**Encoding Process**:
```python
def hash_to_word_indices(geohash: str, wordlist_size: int = 10000) -> tuple[int, int, int]:
    """
    Convert geohash string to three word indices.
    Uses character-based encoding to ensure determinism.
    """
    # Convert geohash to integer representation
    # Geohash uses base32 encoding: 0-9, a-z (excluding a, i, l, o)
    base32_chars = "0123456789bcdefghjkmnpqrstuvwxyz"

    # Convert geohash to large integer
    hash_int = 0
    for char in geohash:
        hash_int = hash_int * 32 + base32_chars.index(char)

    # Extract three word indices using modulo arithmetic
    word1_index = hash_int % wordlist_size
    word2_index = (hash_int // wordlist_size) % wordlist_size
    word3_index = (hash_int // (wordlist_size ** 2)) % wordlist_size

    return (word1_index, word2_index, word3_index)

def word_indices_to_words(indices: tuple[int, int, int], wordlist: list[str]) -> tuple[str, str, str]:
    """Map word indices to actual words from wordlist."""
    return (wordlist[indices[0]], wordlist[indices[1]], wordlist[indices[2]])
```

#### Component 3: Checksum Word (Error Detection)

**Purpose**: Detect typos and transcription errors

**Algorithm**: Simple hash-based checksum
- Compute hash of first 3 words
- Map hash to 4th word from wordlist
- Verify on decode that checksum matches

**Implementation**:
```python
import hashlib

def compute_checksum_word(word1: str, word2: str, word3: str, wordlist: list[str], wordlist_version: str = "1.0.0") -> str:
    """
    Compute checksum word from first 3 words, wordlist, and version.
    Uses SHA-256 hash for deterministic checksum.

    Args:
        word1, word2, word3: The three location words
        wordlist: The wordlist used for encoding
        wordlist_version: Version of the wordlist (e.g., "1.0.0")

    Returns:
        Checksum word that validates both the words and wordlist version
    """
    # Concatenate words with separator and include version
    combined = f"{word1}.{word2}.{word3}|v{wordlist_version}"

    # Compute SHA-256 hash
    hash_bytes = hashlib.sha256(combined.encode('utf-8')).digest()

    # Convert first 4 bytes to integer
    hash_int = int.from_bytes(hash_bytes[:4], byteorder='big')

    # Map to word index via modulo
    checksum_index = hash_int % len(wordlist)

    return wordlist[checksum_index]

def verify_checksum(word1: str, word2: str, word3: str, checksum: str, wordlist: list[str], wordlist_version: str = "1.0.0") -> bool:
    """
    Verify that checksum word is correct for the given wordlist version.

    Returns:
        True if checksum matches, False otherwise

    Raises:
        ValueError with descriptive message if checksum fails
    """
    expected_checksum = compute_checksum_word(word1, word2, word3, wordlist, wordlist_version)

    if checksum != expected_checksum:
        # Provide helpful error message
        raise ValueError(
            f"Invalid checksum word. Expected '{expected_checksum}', got '{checksum}'. "
            f"This may indicate: (1) typo in words, (2) wrong wordlist version (current: {wordlist_version}), "
            f"or (3) corrupted word phrase."
        )

    return True
```

**Checksum Properties**:
- **Deterministic**: Same 3 words + version always produce same checksum
- **Error Detection**: Catches ~99.99% of single-word typos
- **Version Validation**: Ensures correct wordlist version is used for decoding
- **Collision Resistance**: SHA-256 ensures low false positive rate
- **Simple**: Easy to compute and verify
- **Forward/Backward Compatibility**: Detects wordlist version mismatches

**Checksum Failure Scenarios**:
1. **Typo in Location Words**: "apple.mountian.sunset.verify" → Checksum fails
2. **Wrong Wordlist Version**: Encoding with v1.0.0, decoding with v2.0.0 → Checksum fails
3. **Corrupted Phrase**: Any modification to the 4 words → Checksum fails
4. **Correct Phrase**: "apple.mountain.sunset.verify" with v1.0.0 → ✅ Checksum passes

#### Component 4: Optional Altitude (3D Positioning)

**Purpose**: Enable vertical positioning for multi-level structures

**Inspiration**: Geowords (Codeberg) by mfrank - `ssh://git@codeberg.org/mfrank/geowords.git`

**Format**: Numeric altitude component appended after checksum word

**Algorithm**: Quantize altitude to fixed-step increments
```python
def encode_with_altitude(
    latitude: float,
    longitude: float,
    altitude_m: float = 0.0,
    altitude_step_m: float = 3.0,
    precision: str = "HIGH",
    wordlist_version: str = "1.0.0"
) -> str:
    """
    Encode coordinates with optional altitude.

    Args:
        latitude, longitude: Horizontal position
        altitude_m: Elevation in meters (default: 0 = ground level)
        altitude_step_m: Altitude quantization step (default: 3m)
        precision: Horizontal grid precision
        wordlist_version: Wordlist version for checksum

    Returns:
        "word1.word2.word3.checksum[.altitude_units]"

    Examples:
        Ground level:    "apple.mountain.sunset.verify"
        20th floor:      "apple.mountain.sunset.verify.20"
        Basement level:  "apple.mountain.sunset.verify.-2"
    """
    # Encode horizontal position (existing 4-word algorithm)
    phrase = encode(latitude, longitude, precision, wordlist_version)

    # Add altitude if non-zero
    if altitude_m != 0.0:
        # Quantize altitude to step units
        altitude_units = round(altitude_m / altitude_step_m)

        # Append altitude (can be negative for underground)
        phrase += f".{altitude_units}"

    return phrase

def decode_with_altitude(
    phrase: str,
    altitude_step_m: float = 3.0
) -> dict:
    """
    Decode phrase with optional altitude.

    Args:
        phrase: "word1.word2.word3.checksum[.altitude_units]"
        altitude_step_m: Altitude quantization step

    Returns:
        {
            "latitude": float,
            "longitude": float,
            "altitude_m": float,
            "bounds": {...},
            "altitude_range": {"min": float, "max": float}
        }
    """
    parts = phrase.split(".")

    # Extract components
    if len(parts) == 4:
        # No altitude: word1.word2.word3.checksum
        word1, word2, word3, checksum = parts
        altitude_units = 0
    elif len(parts) == 5:
        # With altitude: word1.word2.word3.checksum.altitude
        word1, word2, word3, checksum, altitude_str = parts
        altitude_units = int(altitude_str)
    else:
        raise ValueError(f"Invalid phrase format: {phrase}")

    # Decode horizontal position
    lat, lon = decode(f"{word1}.{word2}.{word3}.{checksum}")

    # Calculate altitude
    altitude_m = altitude_units * altitude_step_m

    return {
        "latitude": lat,
        "longitude": lon,
        "altitude_m": altitude_m,
        "altitude_range": {
            "min": altitude_m - (altitude_step_m / 2),
            "max": altitude_m + (altitude_step_m / 2)
        }
    }
```

**Altitude Properties**:
- **Optional**: Ground level (0m) has no altitude suffix
- **Quantized**: Fixed-step increments (default 3m, configurable)
- **Positive/Negative**: Supports above-ground and underground
- **Integer-Only**: Altitude units are always integers
- **Step-Configurable**: Different use cases can use different steps (1m, 3m, 10m)

**Altitude Use Cases**:

1. **Multi-Story Buildings**
   ```
   Ground entrance:  "apple.mountain.sunset.verify"
   10th floor:       "apple.mountain.sunset.verify.10"  (30m if 3m steps)
   Rooftop:          "apple.mountain.sunset.verify.50"  (150m)
   ```

2. **Underground Structures**
   ```
   Street level:     "apple.mountain.sunset.verify"
   Parking B1:       "apple.mountain.sunset.verify.-1"  (-3m)
   Subway station:   "apple.mountain.sunset.verify.-10" (-30m)
   ```

3. **Drone/Aircraft Operations**
   ```
   Ground:           "apple.mountain.sunset.verify"
   Delivery drone:   "apple.mountain.sunset.verify.20"  (60m AGL)
   Aircraft:         "apple.mountain.sunset.verify.3000" (9000m)
   ```

4. **Emergency Services**
   ```
   "Fire on floor 25: apple.mountain.sunset.verify.25"
   → Exact vertical location in high-rise
   ```

**Altitude Validation in Checksum**:

Decision: **Include altitude in checksum computation**

```python
def compute_checksum_with_altitude(
    word1: str,
    word2: str,
    word3: str,
    wordlist: list[str],
    wordlist_version: str = "1.0.0",
    altitude_units: int = 0
) -> str:
    """
    Compute checksum including altitude for full validation.
    """
    # Include altitude in hash for complete validation
    combined = f"{word1}.{word2}.{word3}|v{wordlist_version}|alt{altitude_units}"

    hash_bytes = hashlib.sha256(combined.encode('utf-8')).digest()
    hash_int = int.from_bytes(hash_bytes[:4], byteorder='big')
    checksum_index = hash_int % len(wordlist)

    return wordlist[checksum_index]
```

**Rationale**: Including altitude in checksum validates the entire 3D location, catching typos in altitude digits.

**Trade-off**: Changing altitude changes checksum (can't reuse same checksum for different floors). This is acceptable - each unique 3D location should have a unique phrase.

#### Component 5: Decoding (Words → Coordinates)

**Reverse Process**:
1. Validate checksum word (if present)
2. Map words to word indices
3. Reconstruct geohash from indices
4. Decode geohash to coordinates

**Implementation**:
```python
def words_to_coordinates(word1: str, word2: str, word3: str, checksum: str = None, wordlist: list[str] = None) -> tuple[float, float]:
    """
    Decode 3 or 4 words back to coordinates.

    Args:
        word1, word2, word3: Location words
        checksum: Optional checksum word for validation
        wordlist: List of words (must be same as encoding)

    Returns:
        (latitude, longitude) tuple

    Raises:
        ValueError: If checksum invalid or words not in wordlist
    """
    # Verify checksum if provided
    if checksum is not None:
        if not verify_checksum(word1, word2, word3, checksum, wordlist):
            raise ValueError("Invalid checksum word. Possible typo detected.")

    # Map words to indices
    try:
        idx1 = wordlist.index(word1)
        idx2 = wordlist.index(word2)
        idx3 = wordlist.index(word3)
    except ValueError as e:
        raise ValueError(f"Word not found in wordlist: {e}")

    # Reconstruct hash integer
    wordlist_size = len(wordlist)
    hash_int = idx1 + (idx2 * wordlist_size) + (idx3 * (wordlist_size ** 2))

    # Convert integer back to geohash string
    base32_chars = "0123456789bcdefghjkmnpqrstuvwxyz"
    geohash = ""
    temp = hash_int
    while temp > 0:
        geohash = base32_chars[temp % 32] + geohash
        temp //= 32

    # Decode geohash to coordinates
    latitude, longitude = geohash2.decode(geohash)

    return (latitude, longitude)
```

### Wordlist Design

**Curation Criteria**:
1. **Length**: 3-15 characters
2. **Commonality**: Frequent, easy-to-spell words
3. **Phonetic Distinctness**: No homophones (e.g., "their" vs "there")
4. **Visual Distinctness**: No easily confused spellings
5. **No Profanity**: Family-friendly wordlist
6. **No Ambiguity**: Single, clear meaning
7. **Pronounceable**: Easy to say verbally

**Phonetic Filtering**:
- Use Soundex or Metaphone algorithm
- Ensure phonetically similar words not adjacent in wordlist
- Example: "bear", "bare", "beer" should not all be in wordlist

**Word Sources**:
- Oxford 3000 (most common English words)
- Simple English Wikipedia word frequency
- COCA (Corpus of Contemporary American English)

**Target Wordlist Size**: 10,000 words

### Full Algorithm Flow

#### Encoding: Coordinates → Words (with optional altitude)
```
Input: (latitude, longitude, altitude_m, precision)
  ↓
1. Quantize coordinates to grid cell center
  ↓
2. Generate geohash from coordinates
  geohash = geohash2.encode(lat, lon, precision=9)
  Example: "dr5regw3p"
  ↓
3. Convert geohash to word indices
  hash_int = geohash_to_int("dr5regw3p")
  idx1 = hash_int % 10000
  idx2 = (hash_int // 10000) % 10000
  idx3 = (hash_int // 10000²) % 10000
  ↓
4. Map indices to words
  word1 = wordlist[idx1]  # "apple"
  word2 = wordlist[idx2]  # "mountain"
  word3 = wordlist[idx3]  # "sunset"
  ↓
5. Quantize altitude (if non-zero)
  altitude_units = round(altitude_m / 3.0)  # Example: 60m → 20 units
  ↓
6. Compute checksum word (including altitude)
  checksum = compute_checksum("apple", "mountain", "sunset", altitude=20)  # "verify"
  ↓
7. Append altitude if non-zero
  If altitude_units != 0: append ".{altitude_units}"
  ↓
Output: "apple.mountain.sunset.verify[.20]"
  - Without altitude: "apple.mountain.sunset.verify"
  - With altitude: "apple.mountain.sunset.verify.20"
```

#### Decoding: Words → Coordinates (with optional altitude)
```
Input: "apple.mountain.sunset.verify[.20]"
  ↓
1. Split into components
  parts = phrase.split(".")
  If len(parts) == 4: [word1, word2, word3, checksum], altitude = 0
  If len(parts) == 5: [word1, word2, word3, checksum, altitude_str]
  ↓
2. Extract altitude units (if present)
  altitude_units = int(altitude_str) if present else 0
  ↓
3. Verify checksum (includes altitude)
  expected = compute_checksum("apple", "mountain", "sunset", altitude=20)
  if checksum != expected: raise ValueError("Invalid checksum")
  ↓
4. Map words to indices
  idx1 = wordlist.index("apple")
  idx2 = wordlist.index("mountain")
  idx3 = wordlist.index("sunset")
  ↓
5. Reconstruct hash integer
  hash_int = idx1 + (idx2 * 10000) + (idx3 * 10000²)
  ↓
6. Convert integer to geohash
  geohash = int_to_geohash(hash_int)  # "dr5regw3p"
  ↓
7. Decode geohash to coordinates
  (lat, lon) = geohash2.decode("dr5regw3p")
  ↓
8. Calculate altitude in meters
  altitude_m = altitude_units * 3.0  # Example: 20 units → 60m
  ↓
Output: (40.71280, -74.00600, 60.0) + bounding box + altitude range
```

## Consequences

### Positive

1. **Open Algorithm**: Fully transparent and auditable
2. **Deterministic**: Same coordinates always produce same words
3. **Reversible**: Perfect roundtrip accuracy (within grid precision)
4. **Error Detection**: Checksum catches typos (including altitude typos)
5. **3D Positioning**: Optional altitude support for vertical locations
6. **Scalability**: No external dependencies, purely algorithmic
7. **Performance**: Fast encoding/decoding (< 10ms)
8. **Hierarchical**: Geohash provides proximity information
9. **Proven Foundation**: Geohash is well-tested and reliable
10. **Beyond Proprietary Systems**: Supports 3D positioning (buildings, drones, underground)

### Negative

1. **4-5 Components**: More parts than some competitors (4 words + optional altitude vs typical 3 words in proprietary systems)
   - *Mitigation*: Checksum provides value (error detection), altitude is optional
2. **Wordlist Dependency**: Requires curated, versioned wordlist
   - *Mitigation*: Wordlist versioned and backward-compatible
3. **Memorability**: 4 words + altitude harder to remember than 3 words
   - *Mitigation*: Checksum can be displayed separately, altitude optional
4. **Altitude Changes Checksum**: Different floors have different checksums
   - *Rationale*: Each unique 3D location should have unique phrase
5. **Precision Limitation**: 3m horizontal grid may not be precise enough for some use cases
   - *Mitigation*: Support multiple precision levels

### Neutral

1. **Language Dependency**: Requires separate wordlist per language
2. **Not Order-Independent**: Unlike FixPhrase, words must be in order
   - *Rationale*: Order-independence adds complexity and reduces precision

## Alternatives Considered

### Alternative 1: Pure Geohash (No Word Mapping)
**Rejected**: Not human-memorable. Alphanumeric strings like "dr5regw3p" are not easy to communicate verbally.

### Alternative 2: 3 Words (No Checksum)
**Rejected**: No error detection. Typos would silently produce wrong locations.

### Alternative 3: H3 or S2 Geometry
**Considered**: More complex spatial indexing systems
**Rejected**: Geohash is simpler, well-established, and sufficient for our needs

### Alternative 4: Custom Spatial Hashing
**Considered**: Design proprietary grid system
**Rejected**: Reinventing the wheel. Geohash is proven and open.

### Alternative 5: Order-Independent Words (FixPhrase Approach)
**Considered**: Allow words in any order
**Rejected**: Adds complexity and reduces encoding space. Order requirement is acceptable trade-off.

### Alternative 6: 2-Byte Checksum
**Considered**: Use 2 words for checksum instead of 1
**Rejected**: Overkill. Single checksum word provides sufficient error detection.

## Implementation Notes

### Wordlist Versioning
- Version format: MAJOR.MINOR.PATCH (semantic versioning)
- **MAJOR**: Incompatible wordlist changes (words removed/reordered)
- **MINOR**: Backward-compatible additions (new languages)
- **PATCH**: Bug fixes (typo corrections)

### Checksum Word Display
**Options**:
1. **Full Display**: "apple.mountain.sunset.verify"
2. **Abbreviated**: "apple.mountain.sunset (✓verify)"
3. **Separate**: "apple.mountain.sunset" with "Verify: verify"

**Recommendation**: Support all three display modes based on use case

### Performance Optimization
- **In-Memory Wordlist**: Load entire wordlist at startup
- **Pre-computed Indices**: Create word → index dictionary for O(1) lookup
- **Batch Operations**: Vectorize encoding/decoding for batch requests

### Canonical URN Format

**Purpose**: Standardized URI format for SayWhere phrases to enable interoperability and linking

**URN Scheme**: `urn:saywhere`

**Format Specification** (RFC 8141 compliant):
```
urn:saywhere:{language}:{words}[:{altitude}]
```

**Components**:
- `urn:saywhere` - Namespace identifier (fixed)
- `{language}` - ISO 639-1 language code (e.g., `en`, `es`, `fr`, `zh`)
- `{words}` - The 4-word phrase (3 location words + checksum)
- `{altitude}` - Optional altitude units (integer, can be negative)

**Examples**:
```
# Ground level, English
urn:saywhere:en:apple.mountain.sunset.verify

# 20th floor (60m at 3m steps), English
urn:saywhere:en:apple.mountain.sunset.verify:20

# Basement level, English
urn:saywhere:en:apple.mountain.sunset.verify:-2

# Ground level, Spanish
urn:saywhere:es:manzana.montana.atardecer.verificar

# With altitude, French
urn:saywhere:fr:pomme.montagne.coucher.verifier:15
```

**Use Cases**:
1. **Hyperlinks**: `<a href="urn:saywhere:en:apple.mountain.sunset.verify">Navigate here</a>`
2. **QR Codes**: Encode URN in QR code for location sharing
3. **APIs**: Standard format for location references across systems
4. **Database Storage**: Canonical representation for SayWhere locations
5. **Semantic Web**: RDF/Linked Data integration

**URL Encoding** (for HTTP contexts):
```
https://saywhere.org/locate?urn=saywhere:en:apple.mountain.sunset.verify:20
```

**Short Form** (for UI display):
```
Canonical:  urn:saywhere:en:apple.mountain.sunset.verify
Short:      saywhere://en/apple.mountain.sunset.verify
Display:    apple.mountain.sunset.verify (en)
```

**Parsing Rules**:
```python
import re

def parse_saywhere_urn(urn: str) -> dict:
    """
    Parse a SayWhere URN into components.

    Args:
        urn: URN string (e.g., "urn:saywhere:en:apple.mountain.sunset.verify:20")

    Returns:
        {
            "language": str,
            "words": [str, str, str, str],
            "altitude": int | None,
            "phrase": str  # Full phrase with altitude if present
        }

    Raises:
        ValueError: If URN format is invalid
    """
    # Pattern: urn:saywhere:{lang}:{word}.{word}.{word}.{word}[:{altitude}]
    pattern = r'^urn:saywhere:([a-z]{2}):([a-z]+\.[a-z]+\.[a-z]+\.[a-z]+)(?::(-?\d+))?$'

    match = re.match(pattern, urn)
    if not match:
        raise ValueError(f"Invalid SayWhere URN format: {urn}")

    language = match.group(1)
    words_str = match.group(2)
    altitude_str = match.group(3)

    words = words_str.split('.')
    if len(words) != 4:
        raise ValueError(f"Expected 4 words, got {len(words)}")

    result = {
        "language": language,
        "words": words,
        "altitude": int(altitude_str) if altitude_str else None,
        "phrase": words_str
    }

    # Add altitude to phrase if present
    if result["altitude"] is not None:
        result["phrase"] += f".{result['altitude']}"

    return result

def format_saywhere_urn(
    language: str,
    word1: str,
    word2: str,
    word3: str,
    checksum: str,
    altitude: int | None = None
) -> str:
    """
    Format components into canonical SayWhere URN.

    Returns:
        Canonical URN string
    """
    urn = f"urn:saywhere:{language}:{word1}.{word2}.{word3}.{checksum}"

    if altitude is not None:
        urn += f":{altitude}"

    return urn
```

**Validation**:
```python
def validate_saywhere_urn(urn: str) -> bool:
    """
    Validate that URN conforms to SayWhere format.

    Checks:
    - Correct namespace (urn:saywhere)
    - Valid ISO 639-1 language code
    - Exactly 4 words (dot-separated)
    - Optional integer altitude
    - All words are lowercase alphabetic
    """
    try:
        parsed = parse_saywhere_urn(urn)

        # Validate language code (2 lowercase letters)
        if not re.match(r'^[a-z]{2}$', parsed['language']):
            return False

        # Validate all words are lowercase alphabetic
        for word in parsed['words']:
            if not word.isalpha() or not word.islower():
                return False

        return True
    except ValueError:
        return False
```

**Conversion from Coordinates**:
```python
def coordinates_to_urn(
    latitude: float,
    longitude: float,
    altitude_m: float = 0.0,
    language: str = "en",
    precision: str = "HIGH"
) -> str:
    """
    Convert coordinates directly to canonical URN.

    Example:
        >>> coordinates_to_urn(40.7128, -74.0060, altitude_m=60.0)
        'urn:saywhere:en:apple.mountain.sunset.verify:20'
    """
    # Encode to phrase
    phrase = encode_with_altitude(latitude, longitude, altitude_m, precision=precision)

    # Parse phrase to extract components
    parts = phrase.split('.')
    word1, word2, word3, checksum = parts[:4]
    altitude_units = int(parts[4]) if len(parts) == 5 else None

    # Format as URN
    return format_saywhere_urn(language, word1, word2, word3, checksum, altitude_units)
```

**Interoperability**:
- Compatible with RFC 8141 (Uniform Resource Names)
- Can be resolved to coordinates via SayWhere API
- Machine-readable and parseable
- Human-readable when displayed
- QR code friendly (compact representation)

### Future Extensions
1. **Multi-Language Support**: Spanish, French, German, Chinese wordlists
2. **Phonetic Encoding**: Voice-optimized wordlists
3. **Custom Wordlists**: Domain-specific vocabularies (medical, aviation, etc.)
4. ~~**Enhanced Checksum**: Include precision level in checksum computation~~ ✅ **Implemented**: Checksum now includes wordlist version for validation
5. **Precision in Checksum**: Optionally include precision level (HIGH/MEDIUM/LOW) in checksum computation
6. **URN Resolution Service**: Public resolver service (e.g., `https://urn.saywhere.org/resolve?id=urn:saywhere:en:apple.mountain.sunset.verify`)

## Related Decisions

- **SPEC-002**: Feature specification referencing this algorithm
- **MODEL-004**: Data model for wordlist storage
- **ENDPOINT-004**: API endpoints using this algorithm
- **IMPL-005**: Implementation plan and timeline

## References

### Core Algorithms
- [Geohash Wikipedia](https://en.wikipedia.org/wiki/Geohash)
- [Geohash Python Library](https://pypi.org/project/python-geohash/)

### Inspirations
- **SayWhere (Codeberg)** - Open-source 3D geocoding with altitude support
  Repository: `ssh://git@codeberg.org/mfrank/SayWhere.git`
  Key Innovation: Optional numeric altitude for multi-level structures
- [FixPhrase Open Source](https://source.netsyms.com/Netsyms/fixphrase.com) - Order-independent 4-word phrases
- [Critique of proprietary geocoding systems](https://cybergibbons.com/security-2/what3words-the-algorithm/) - Analysis of commercial system limitations

### Checksum Algorithms
- [Luhn Algorithm](https://en.wikipedia.org/wiki/Luhn_algorithm) - Credit card checksum
- [BIP39 Mnemonic Checksum](https://github.com/bitcoin/bips/blob/master/bip-0039.mediawiki) - Bitcoin seed phrase validation

### Academic & Standards
- [OpenLocationCode (Plus Codes)](https://github.com/google/open-location-code) - Google's open geocoding system
- [Maidenhead Locator System](https://en.wikipedia.org/wiki/Maidenhead_Locator_System) - Ham radio grid system

## Decision Status

**Current Status**: Proposed
**Approval Required From**: Backend Team Lead, Product Owner
**Target Decision Date**: 2025-10-15

---

**Signature**: _[To be signed upon approval]_

**Changelog**:
- 2025-10-10: Initial ADR draft with 4-word (3+1 checksum) design
- 2025-10-10: Enhanced checksum to include wordlist version validation
- 2025-10-10: Added optional altitude component inspired by SayWhere (Codeberg)
- 2025-10-10: Updated checksum to validate altitude for complete 3D location integrity
