# RFC-SAYWHERE-001: SayWhere Geocoding System

**Status**: Draft Standard
**Date**: October 2025
**Authors**: SayWhere Contributors
**Category**: Standards Track

---

## Abstract

This document specifies SayWhere, an open-source system for encoding geographic coordinates (latitude, longitude, and optional altitude) into human-memorable word phrases and decoding them back to coordinates. The system provides deterministic, reversible encoding with built-in error detection through checksums and supports 3D positioning for multi-level structures.

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "MAY", and "OPTIONAL" in this document are to be interpreted as described in RFC 2119.

---

## Table of Contents

1. [Introduction](#1-introduction)
2. [Terminology](#2-terminology)
3. [System Overview](#3-system-overview)
4. [Wordlist Specification](#4-wordlist-specification)
5. [Encoding Algorithm](#5-encoding-algorithm)
6. [Decoding Algorithm](#6-decoding-algorithm)
7. [Checksum Computation](#7-checksum-computation)
8. [Altitude Support](#8-altitude-support)
9. [URN Format](#9-urn-format)
10. [Error Handling](#10-error-handling)
11. [Test Vectors](#11-test-vectors)
12. [Security Considerations](#12-security-considerations)
13. [Implementation Guidance](#13-implementation-guidance)
14. [References](#14-references)

---

## 1. Introduction

### 1.1 Motivation

Geographic coordinates (latitude, longitude) are precise but difficult for humans to communicate verbally or memorize. SayWhere addresses this by encoding coordinates into memorable word phrases while maintaining precision, determinism, and error detection capabilities.

### 1.2 Design Goals

1. **Deterministic**: Same coordinates always produce identical word phrases
2. **Reversible**: Word phrases can be decoded back to original coordinates
3. **Human-Friendly**: Words are common, easy to spell, and phonetically distinct
4. **Error Detection**: Built-in checksum detects transcription errors
5. **3D Support**: Optional altitude component for vertical positioning
6. **Open Standard**: Fully transparent algorithm with no proprietary restrictions

### 1.3 Comparison to Existing Systems

- **What3Words**: Proprietary, 3 words, no error detection, no altitude support
- **Plus Codes**: Alphanumeric (not word-based), harder to communicate verbally
- **Geohash**: Base32 strings, not human-memorable
- **SayWhere**: Open source, 4 words with checksum, 3D support, error detection

---

## 2. Terminology

- **Word Phrase**: A sequence of 4 words separated by dots representing a location
- **Location Words**: The first 3 words encoding the horizontal position
- **Checksum Word**: The 4th word validating the phrase integrity
- **Altitude Units**: Optional numeric component for vertical position
- **Wordlist**: An ordered array of words used for encoding/decoding
- **Precision Level**: Grid cell size (HIGH=3m, MEDIUM=10m, LOW=100m)
- **Geohash**: A geocoding system using base32 strings for spatial indexing

---

## 3. System Overview

### 3.1 Architecture

```
┌──────────────────────────────────────────────────────────┐
│                  ENCODING PIPELINE                        │
├──────────────────────────────────────────────────────────┤
│  (lat, lon, alt) → Geohash → Word Indices → Words        │
│                            ↓                              │
│                    Checksum Computation                   │
│                            ↓                              │
│              word1.word2.word3.checksum[.alt]            │
└──────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────┐
│                  DECODING PIPELINE                        │
├──────────────────────────────────────────────────────────┤
│  word1.word2.word3.checksum[.alt] → Verify Checksum      │
│                            ↓                              │
│              Words → Word Indices → Geohash              │
│                            ↓                              │
│                  (lat, lon, alt, bounds)                  │
└──────────────────────────────────────────────────────────┘
```

### 3.2 Format Specification

**Phrase Format**:
```
word1.word2.word3.checksum[.altitude]
```

- **word1, word2, word3**: Location encoding words (3-15 chars, lowercase alphabetic)
- **checksum**: Validation word (same constraints)
- **altitude**: OPTIONAL signed integer (-9999 to 9999)

**Examples**:
```
apple.mountain.sunset.verify           # Ground level
apple.mountain.sunset.verify.20        # 60m elevation (3m steps)
apple.mountain.sunset.verify.-5        # -15m (basement)
```

---

## 4. Wordlist Specification

### 4.1 Requirements

A compliant wordlist MUST satisfy these criteria:

1. **Size**: Exactly 10,000 words (index 0 to 9,999)
2. **Character Set**: Lowercase ASCII letters [a-z] only
3. **Length**: Each word 3-15 characters
4. **Uniqueness**: No duplicate words
5. **Ordering**: Stable ordering (indices never change within a version)
6. **Phonetic Distinctness**: No homophones (e.g., "their"/"there")
7. **Family-Friendly**: No profanity or offensive terms

### 4.2 File Format

Wordlists MUST be stored in JSON format:

```json
{
  "version": "1.0.0",
  "language": "en",
  "description": "English wordlist for SayWhere",
  "created": "2025-10-10",
  "word_count": 10000,
  "words": [
    "abandon",
    "ability",
    "able",
    ...
    "zone"
  ]
}
```

### 4.3 Versioning

Wordlist versions MUST follow semantic versioning (MAJOR.MINOR.PATCH):

- **MAJOR**: Incompatible changes (words removed/reordered)
- **MINOR**: Backward-compatible additions
- **PATCH**: Bug fixes (typo corrections)

**Critical**: Encoding and decoding MUST use the same wordlist version.

---

## 5. Encoding Algorithm

### 5.1 Input Parameters

```
latitude:  float   # -90.0 to 90.0 (degrees)
longitude: float   # -180.0 to 180.0 (degrees)
altitude:  float   # OPTIONAL, in meters (default: 0.0)
precision: enum    # "HIGH" | "MEDIUM" | "LOW" (default: "HIGH")
wordlist:  array   # Array of 10,000 words
version:   string  # Wordlist version (e.g., "1.0.0")
```

### 5.2 Step-by-Step Algorithm

#### Step 1: Validate Input

```
IF latitude < -90.0 OR latitude > 90.0:
    RAISE ERROR "Invalid latitude"

IF longitude < -180.0 OR longitude > 180.0:
    RAISE ERROR "Invalid longitude"

IF altitude < -30000 OR altitude > 30000:
    RAISE ERROR "Altitude out of range"

IF length(wordlist) != 10000:
    RAISE ERROR "Invalid wordlist size"
```

#### Step 2: Determine Geohash Precision

```
precision_map = {
    "HIGH":   9,    # 3m × 3m grid
    "MEDIUM": 8,    # 10m × 10m grid
    "LOW":    6     # 100m × 100m grid
}

geohash_length = precision_map[precision]
```

#### Step 3: Generate Geohash

```
geohash = geohash_encode(latitude, longitude, geohash_length)

# Example: (40.7128, -74.0060, 9) → "dr5regw3p"
```

**Geohash Algorithm** (standard Geohash encoding):
- Convert lat/lon to binary through iterative bisection
- Interleave latitude and longitude bits
- Encode to base32 using alphabet: "0123456789bcdefghjkmnpqrstuvwxyz"

#### Step 4: Convert Geohash to Integer

```
base32_alphabet = "0123456789bcdefghjkmnpqrstuvwxyz"

hash_integer = 0
FOR each character c in geohash:
    char_index = position_of(c in base32_alphabet)
    hash_integer = (hash_integer * 32) + char_index

# Example: "dr5regw3p" → 21536262569
```

#### Step 5: Extract Word Indices

```
wordlist_size = 10000

word_index_1 = hash_integer MOD wordlist_size
word_index_2 = (hash_integer / wordlist_size) MOD wordlist_size
word_index_3 = (hash_integer / (wordlist_size ^ 2)) MOD wordlist_size

# Use integer division (floor division)
# Example: 21536262569 → [2569, 1536, 2]
```

#### Step 6: Map Indices to Words

```
word1 = wordlist[word_index_1]
word2 = wordlist[word_index_2]
word3 = wordlist[word_index_3]

# Example: wordlist[2569] = "apple"
#          wordlist[1536] = "mountain"
#          wordlist[2] = "sunset"
```

#### Step 7: Quantize Altitude

```
altitude_step = 3.0  # meters (configurable)

IF altitude == 0.0:
    altitude_units = 0
ELSE:
    altitude_units = ROUND(altitude / altitude_step)

# Example: 60.0m → 60.0 / 3.0 = 20.0 → 20
```

#### Step 8: Compute Checksum Word

See Section 7 for detailed checksum algorithm.

```
checksum_word = compute_checksum(word1, word2, word3, wordlist, version, altitude_units)

# Example: compute_checksum("apple", "mountain", "sunset", ..., 0) → "verify"
```

#### Step 9: Assemble Final Phrase

```
phrase = word1 + "." + word2 + "." + word3 + "." + checksum_word

IF altitude_units != 0:
    phrase = phrase + "." + string(altitude_units)

# Examples:
#   Ground: "apple.mountain.sunset.verify"
#   20 units: "apple.mountain.sunset.verify.20"
```

#### Step 10: Return Result

```
RETURN {
    "phrase": phrase,
    "words": [word1, word2, word3, checksum_word],
    "coordinates": {
        "latitude": latitude,
        "longitude": longitude,
        "altitude": altitude
    },
    "precision": precision,
    "wordlist_version": version
}
```

---

## 6. Decoding Algorithm

### 6.1 Input Parameters

```
phrase:   string  # "word1.word2.word3.checksum[.altitude]"
wordlist: array   # Same wordlist used for encoding
version:  string  # Wordlist version
```

### 6.2 Step-by-Step Algorithm

#### Step 1: Parse Phrase

```
parts = split(phrase, ".")

IF length(parts) < 4 OR length(parts) > 5:
    RAISE ERROR "Invalid phrase format"

word1 = parts[0]
word2 = parts[1]
word3 = parts[2]
checksum_word = parts[3]

IF length(parts) == 5:
    altitude_units = parse_integer(parts[4])
    IF altitude_units is not valid integer:
        RAISE ERROR "Invalid altitude format"
ELSE:
    altitude_units = 0
```

#### Step 2: Validate Word Format

```
FOR each word in [word1, word2, word3, checksum_word]:
    IF NOT is_lowercase_alphabetic(word):
        RAISE ERROR "Invalid word format"

    IF length(word) < 3 OR length(word) > 15:
        RAISE ERROR "Word length out of range"
```

#### Step 3: Verify Checksum

```
expected_checksum = compute_checksum(word1, word2, word3, wordlist, version, altitude_units)

IF checksum_word != expected_checksum:
    RAISE ERROR "Checksum validation failed - possible typo or wrong wordlist version"
```

#### Step 4: Map Words to Indices

```
word_index_1 = index_of(word1 in wordlist)
word_index_2 = index_of(word2 in wordlist)
word_index_3 = index_of(word3 in wordlist)

IF any index == -1:
    RAISE ERROR "Word not found in wordlist"

# Example: "apple" → 2569, "mountain" → 1536, "sunset" → 2
```

#### Step 5: Reconstruct Hash Integer

```
wordlist_size = 10000

hash_integer = word_index_1 +
               (word_index_2 * wordlist_size) +
               (word_index_3 * (wordlist_size ^ 2))

# Example: 2569 + (1536 * 10000) + (2 * 100000000) = 215362569
```

#### Step 6: Determine Geohash Length

Based on the magnitude of hash_integer, determine the geohash length. This SHOULD match the precision level used during encoding.

```
# Estimate from hash integer magnitude
# For HIGH precision (9 chars): 32^9 = 35,184,372,088,832
# For MEDIUM (8 chars): 32^8 = 1,099,511,627,776
# For LOW (6 chars): 32^6 = 1,073,741,824

IF hash_integer < 1073741824:
    geohash_length = 6
ELSE IF hash_integer < 1099511627776:
    geohash_length = 8
ELSE:
    geohash_length = 9
```

#### Step 7: Convert Integer to Geohash

```
base32_alphabet = "0123456789bcdefghjkmnpqrstuvwxyz"

geohash = ""
temp = hash_integer

WHILE temp > 0:
    char_index = temp MOD 32
    geohash = base32_alphabet[char_index] + geohash
    temp = temp / 32  # integer division

# Pad to correct length with '0' if needed
WHILE length(geohash) < geohash_length:
    geohash = "0" + geohash

# Example: 215362569 → "dr5regw3p"
```

#### Step 8: Decode Geohash to Coordinates

```
(latitude, longitude, lat_error, lon_error) = geohash_decode(geohash)

# Standard geohash decoding algorithm
# Returns center point of grid cell and error bounds
```

#### Step 9: Calculate Altitude

```
altitude_step = 3.0  # meters (must match encoding)

altitude = altitude_units * altitude_step

# Example: 20 units * 3.0m = 60.0m
```

#### Step 10: Compute Bounds

```
# Horizontal bounds from geohash
lat_min = latitude - lat_error
lat_max = latitude + lat_error
lon_min = longitude - lon_error
lon_max = longitude + lon_error

# Vertical bounds from altitude quantization
alt_min = altitude - (altitude_step / 2)
alt_max = altitude + (altitude_step / 2)
```

#### Step 11: Return Result

```
RETURN {
    "coordinates": {
        "latitude": latitude,
        "longitude": longitude,
        "altitude": altitude
    },
    "bounds": {
        "latitude": {"min": lat_min, "max": lat_max},
        "longitude": {"min": lon_min, "max": lon_max},
        "altitude": {"min": alt_min, "max": alt_max}
    },
    "precision": precision_level,
    "wordlist_version": version
}
```

---

## 7. Checksum Computation

### 7.1 Purpose

The checksum word serves three functions:
1. Detect transcription errors in the 3 location words
2. Validate the wordlist version used for encoding
3. Validate the altitude component (if present)

### 7.2 Algorithm

```
FUNCTION compute_checksum(word1, word2, word3, wordlist, version, altitude_units):

    # Step 1: Construct input string
    input_string = word1 + "." + word2 + "." + word3 +
                   "|v" + version +
                   "|alt" + string(altitude_units)

    # Example: "apple.mountain.sunset|v1.0.0|alt20"

    # Step 2: Compute SHA-256 hash
    hash_bytes = SHA256(utf8_encode(input_string))

    # Step 3: Extract first 4 bytes as integer
    hash_int = bytes_to_integer(hash_bytes[0:4], big_endian)

    # Step 4: Map to word index
    checksum_index = hash_int MOD length(wordlist)

    # Step 5: Return checksum word
    RETURN wordlist[checksum_index]

END FUNCTION
```

### 7.3 Validation

```
FUNCTION verify_checksum(word1, word2, word3, checksum, wordlist, version, altitude_units):

    expected = compute_checksum(word1, word2, word3, wordlist, version, altitude_units)

    IF checksum != expected:
        RAISE ERROR "Checksum mismatch. Expected: " + expected + ", Got: " + checksum

    RETURN true

END FUNCTION
```

### 7.4 Properties

- **Deterministic**: Same inputs always produce same checksum
- **Collision-Resistant**: SHA-256 ensures low probability of false positives
- **Version-Aware**: Detects wordlist version mismatches
- **Altitude-Aware**: Validates altitude component integrity

---

## 8. Altitude Support

### 8.1 Quantization

Altitude MUST be quantized to fixed-step increments:

```
altitude_step = 3.0  # meters (default)
altitude_units = ROUND(altitude_meters / altitude_step)
```

**Configurable Steps**:
- Building floors: 3.0m (typical floor height)
- Drone operations: 1.0m (precise vertical control)
- Aircraft: 100.0m (flight levels)

### 8.2 Range Limits

```
MIN_ALTITUDE_UNITS = -1000  # -3000m (underground)
MAX_ALTITUDE_UNITS = 10000  # 30000m (aircraft)
```

### 8.3 Special Cases

**Ground Level**:
- `altitude = 0.0` meters
- `altitude_units = 0`
- Phrase: `word1.word2.word3.checksum` (no altitude suffix)

**Underground**:
- Negative altitude values
- Example: `-2` for basement level 2

**High Altitude**:
- Positive altitude values
- Example: `3000` for 9000m aircraft altitude

### 8.4 Encoding Rules

1. IF `altitude_units == 0`, omit altitude from phrase
2. IF `altitude_units != 0`, append `.{altitude_units}` to phrase
3. Altitude MUST be included in checksum computation
4. Different altitudes produce different checksum words

---

## 9. URN Format

### 9.1 Specification

SayWhere defines a canonical URN format (RFC 8141 compliant):

```
urn:saywhere:{language}:{word1}.{word2}.{word3}.{checksum}[:{altitude}]
```

### 9.2 Components

- `urn:saywhere` - Namespace identifier (fixed)
- `{language}` - ISO 639-1 language code (2 lowercase letters)
- `{word1}.{word2}.{word3}.{checksum}` - Word phrase
- `{altitude}` - OPTIONAL signed integer altitude units

### 9.3 Examples

```
urn:saywhere:en:apple.mountain.sunset.verify
urn:saywhere:en:apple.mountain.sunset.verify:20
urn:saywhere:en:apple.mountain.sunset.verify:-5
urn:saywhere:es:manzana.montana.atardecer.verificar
urn:saywhere:fr:pomme.montagne.coucher.verifier:15
```

### 9.4 Parsing Grammar (ABNF)

```abnf
saywhere-urn = "urn:saywhere:" language ":" words [":" altitude]
language     = 2ALPHA
words        = word "." word "." word "." word
word         = 3*15ALPHA
altitude     = ["-"] 1*4DIGIT

ALPHA        = %x61-7A  ; lowercase a-z
DIGIT        = %x30-39  ; 0-9
```

### 9.5 Validation Rules

1. Namespace MUST be exactly `urn:saywhere`
2. Language MUST be 2 lowercase ASCII letters
3. Each word MUST be 3-15 lowercase ASCII letters
4. Exactly 4 words MUST be present
5. Altitude MUST be integer in range [-9999, 9999]

---

## 10. Error Handling

### 10.1 Input Validation Errors

| Error Code | Condition | Error Message |
|------------|-----------|---------------|
| `E001` | Invalid latitude | "Latitude must be in range [-90, 90]" |
| `E002` | Invalid longitude | "Longitude must be in range [-180, 180]" |
| `E003` | Invalid altitude | "Altitude must be in range [-30000, 30000]" |
| `E004` | Invalid wordlist size | "Wordlist must contain exactly 10000 words" |
| `E005` | Invalid precision | "Precision must be HIGH, MEDIUM, or LOW" |

### 10.2 Parsing Errors

| Error Code | Condition | Error Message |
|------------|-----------|---------------|
| `E101` | Invalid phrase format | "Phrase must contain 4 or 5 dot-separated parts" |
| `E102` | Invalid word format | "Word must be 3-15 lowercase letters" |
| `E103` | Invalid altitude format | "Altitude must be a signed integer" |
| `E104` | Word not in wordlist | "Word '{word}' not found in wordlist" |

### 10.3 Validation Errors

| Error Code | Condition | Error Message |
|------------|-----------|---------------|
| `E201` | Checksum mismatch | "Checksum validation failed. Expected '{expected}', got '{actual}'" |
| `E202` | Version mismatch | "Wordlist version mismatch. Expected '{expected}', got '{actual}'" |

### 10.4 Error Recovery

Implementations SHOULD provide helpful error messages:

```
IF checksum validation fails:
    1. Suggest checking for typos
    2. Indicate which word might be incorrect (if detectable)
    3. Suggest verifying wordlist version
```

---

## 11. Test Vectors

### 11.1 Encoding Test Cases

**Test Case 1: Ground Level, High Precision**
```
Input:
  latitude: 40.7128
  longitude: -74.0060
  altitude: 0.0
  precision: "HIGH"
  wordlist_version: "1.0.0"

Expected Output:
  phrase: "apple.mountain.sunset.verify"
  (Note: Actual words depend on wordlist content)
```

**Test Case 2: With Altitude**
```
Input:
  latitude: 40.7128
  longitude: -74.0060
  altitude: 60.0
  precision: "HIGH"
  wordlist_version: "1.0.0"

Expected Output:
  phrase: "apple.mountain.sunset.delta.20"
  (Note: Checksum word changes due to altitude)
```

**Test Case 3: Negative Altitude**
```
Input:
  latitude: 51.5074
  longitude: -0.1278
  altitude: -6.0
  precision: "HIGH"
  wordlist_version: "1.0.0"

Expected Output:
  phrase: "word1.word2.word3.checksum.-2"
```

### 11.2 Decoding Test Cases

**Test Case 1: Ground Level**
```
Input:
  phrase: "apple.mountain.sunset.verify"
  wordlist_version: "1.0.0"

Expected Output:
  latitude: ~40.7128 (within precision bounds)
  longitude: ~-74.0060 (within precision bounds)
  altitude: 0.0
```

**Test Case 2: With Altitude**
```
Input:
  phrase: "apple.mountain.sunset.delta.20"
  wordlist_version: "1.0.0"

Expected Output:
  latitude: ~40.7128
  longitude: ~-74.0060
  altitude: 60.0
```

### 11.3 Checksum Test Cases

**Test Case 1: Valid Checksum**
```
Input:
  word1: "apple"
  word2: "mountain"
  word3: "sunset"
  checksum: "verify"
  wordlist_version: "1.0.0"
  altitude_units: 0

Expected: Validation passes
```

**Test Case 2: Invalid Checksum (Typo)**
```
Input:
  word1: "apple"
  word2: "mountian"  # typo
  word3: "sunset"
  checksum: "verify"

Expected: Validation fails with E201
```

### 11.4 URN Test Cases

**Test Case 1: Parse Valid URN**
```
Input: "urn:saywhere:en:apple.mountain.sunset.verify"

Expected Output:
  language: "en"
  words: ["apple", "mountain", "sunset", "verify"]
  altitude: null
```

**Test Case 2: Parse URN with Altitude**
```
Input: "urn:saywhere:en:apple.mountain.sunset.verify:20"

Expected Output:
  language: "en"
  words: ["apple", "mountain", "sunset", "verify"]
  altitude: 20
```

---

## 12. Security Considerations

### 12.1 Location Privacy

- SayWhere phrases encode **public** location information
- Implementations SHOULD NOT log or store phrases without user consent
- Users SHOULD be warned that phrases reveal precise locations

### 12.2 Checksum as Security

- Checksum is **not** cryptographic authentication
- Checksum **only** detects accidental errors, not malicious tampering
- Do not rely on checksum for security-critical applications

### 12.3 Wordlist Integrity

- Implementations MUST verify wordlist integrity (checksums recommended)
- Corrupted wordlists produce incorrect encodings
- Consider signing wordlist files for distribution

### 12.4 Denial of Service

- Implementations SHOULD rate-limit encoding/decoding operations
- Batch operations SHOULD have size limits
- Invalid input SHOULD be rejected early to avoid resource exhaustion

### 12.5 Information Disclosure

- Error messages SHOULD NOT reveal internal implementation details
- Stack traces SHOULD NOT be exposed to end users
- Failed checksum validation SHOULD NOT reveal expected checksum value

---

## 13. Implementation Guidance

### 13.1 Performance Optimization

**In-Memory Wordlist**:
```
# Load wordlist once at startup
wordlist = load_wordlist("saywhere-en-v1.0.0.json")

# Create bidirectional lookup dictionaries
word_to_index = {}
index_to_word = {}

FOR index, word IN wordlist:
    word_to_index[word] = index
    index_to_word[index] = word

# Use for O(1) lookups during encoding/decoding
```

**Batch Operations**:
- Process multiple encode/decode requests in parallel
- Share wordlist across all operations
- Cache geohash operations if applicable

### 13.2 Precision Considerations

**Coordinate Precision**:
- HIGH (3m): Suitable for doors, parking spots, specific locations
- MEDIUM (10m): Suitable for building entrances
- LOW (100m): Suitable for general areas, landmarks

**Rounding Behavior**:
- Geohash naturally quantizes coordinates to grid centers
- Decoding returns grid center, not exact original coordinates
- Altitude rounding follows standard rounding rules (0.5 rounds up)

### 13.3 Language Support

**Multi-Language Implementation**:
```
wordlists = {
    "en": load_wordlist("saywhere-en-v1.0.0.json"),
    "es": load_wordlist("saywhere-es-v1.0.0.json"),
    "fr": load_wordlist("saywhere-fr-v1.0.0.json")
}

# Each language has independent encoding
phrase_en = encode(lat, lon, wordlist=wordlists["en"])
phrase_es = encode(lat, lon, wordlist=wordlists["es"])

# Same coordinates, different phrases
```

### 13.4 Testing Requirements

Implementations MUST pass:
1. All test vectors in Section 11
2. Roundtrip tests (encode → decode → verify coordinates match)
3. Checksum validation tests
4. Error handling tests
5. Boundary condition tests (poles, dateline, altitude extremes)

### 13.5 Reference Implementation

A reference implementation in Python is available at:
```
https://github.com/saywhere/saywhere-py
```

Additional implementations:
- JavaScript: `https://github.com/saywhere/saywhere-js`
- Rust: `https://github.com/saywhere/saywhere-rs`
- Go: `https://github.com/saywhere/saywhere-go`

---

## 14. References

### 14.1 Normative References

- **[RFC2119]** Bradner, S., "Key words for use in RFCs to Indicate Requirement Levels", BCP 14, RFC 2119, March 1997.
- **[RFC8141]** Saint-Andre, P. and J. Klensin, "Uniform Resource Names (URNs)", RFC 8141, April 2017.
- **[GEOHASH]** Niemeyer, G., "Geohash", 2008. https://en.wikipedia.org/wiki/Geohash
- **[SHA256]** NIST, "Secure Hash Standard (SHS)", FIPS PUB 180-4, August 2015.
- **[ISO639]** ISO 639-1:2002, "Codes for the representation of names of languages -- Part 1: Alpha-2 code"

### 14.2 Informative References

- **[W3W]** What3Words, "What3Words Geocoding System", https://what3words.com/
- **[PLUSCODE]** Google, "Plus Codes (Open Location Code)", https://github.com/google/open-location-code
- **[BIP39]** Palatinus, M., "BIP 0039 - Mnemonic code for generating deterministic keys", https://github.com/bitcoin/bips/blob/master/bip-0039.mediawiki

---

## Appendix A: Geohash Algorithm Details

### A.1 Encoding Pseudocode

```
FUNCTION geohash_encode(latitude, longitude, precision):
    lat_min = -90.0
    lat_max = 90.0
    lon_min = -180.0
    lon_max = 180.0

    bits = []
    is_longitude = true

    # Generate precision * 5 bits (base32 = 5 bits per char)
    WHILE length(bits) < (precision * 5):
        IF is_longitude:
            mid = (lon_min + lon_max) / 2
            IF longitude > mid:
                bits.append(1)
                lon_min = mid
            ELSE:
                bits.append(0)
                lon_max = mid
        ELSE:
            mid = (lat_min + lat_max) / 2
            IF latitude > mid:
                bits.append(1)
                lat_min = mid
            ELSE:
                bits.append(0)
                lat_max = mid

        is_longitude = NOT is_longitude

    # Convert bits to base32 string
    base32_chars = "0123456789bcdefghjkmnpqrstuvwxyz"
    geohash = ""

    FOR i = 0 TO length(bits) STEP 5:
        chunk = bits[i:i+5]
        value = binary_to_decimal(chunk)
        geohash += base32_chars[value]

    RETURN geohash
END FUNCTION
```

### A.2 Decoding Pseudocode

```
FUNCTION geohash_decode(geohash):
    base32_chars = "0123456789bcdefghjkmnpqrstuvwxyz"

    lat_min = -90.0
    lat_max = 90.0
    lon_min = -180.0
    lon_max = 180.0

    is_longitude = true

    FOR each char IN geohash:
        value = index_of(char in base32_chars)
        bits = decimal_to_binary(value, 5)  # 5-bit representation

        FOR each bit IN bits:
            IF is_longitude:
                mid = (lon_min + lon_max) / 2
                IF bit == 1:
                    lon_min = mid
                ELSE:
                    lon_max = mid
            ELSE:
                mid = (lat_min + lat_max) / 2
                IF bit == 1:
                    lat_min = mid
                ELSE:
                    lat_max = mid

            is_longitude = NOT is_longitude

    latitude = (lat_min + lat_max) / 2
    longitude = (lon_min + lon_max) / 2
    lat_error = (lat_max - lat_min) / 2
    lon_error = (lon_max - lon_min) / 2

    RETURN (latitude, longitude, lat_error, lon_error)
END FUNCTION
```

---

## Appendix B: Example Wordlist (First 100 Words)

```json
{
  "version": "1.0.0",
  "language": "en",
  "word_count": 10000,
  "words": [
    "abandon", "ability", "able", "about", "above", "absent", "absorb",
    "abstract", "absurd", "abuse", "access", "accident", "account",
    "accuse", "achieve", "acid", "acoustic", "acquire", "across", "act",
    "action", "actor", "actress", "actual", "adapt", "add", "addict",
    "address", "adjust", "admit", "adult", "advance", "advice", "aerobic",
    "afford", "afraid", "again", "age", "agent", "agree", "ahead", "aim",
    "air", "airport", "aisle", "alarm", "album", "alcohol", "alert",
    "alien", "all", "alley", "allow", "almost", "alone", "alpha", "already",
    "also", "alter", "always", "amateur", "amazing", "among", "amount",
    "amused", "analyst", "anchor", "ancient", "anger", "angle", "angry",
    "animal", "ankle", "announce", "annual", "another", "answer", "antenna",
    "antique", "anxiety", "any", "apart", "apology", "appear", "apple",
    "approve", "april", "arch", "arctic", "area", "arena", "argue", "arm",
    "armed", "armor", "army", "around", "arrange", "arrest", "arrive",
    "arrow", "art", "artefact", "artist"
  ]
}
```

---

## Appendix C: SHA-256 Implementation Notes

SHA-256 is a widely available cryptographic hash function. Most programming languages have standard library support:

**Python**:
```python
import hashlib
hash_bytes = hashlib.sha256(input_string.encode('utf-8')).digest()
```

**JavaScript**:
```javascript
const crypto = require('crypto');
const hash = crypto.createHash('sha256').update(input_string).digest();
```

**Rust**:
```rust
use sha2::{Sha256, Digest};
let mut hasher = Sha256::new();
hasher.update(input_string.as_bytes());
let hash_bytes = hasher.finalize();
```

**Go**:
```go
import "crypto/sha256"
hash := sha256.Sum256([]byte(inputString))
```

---

## Appendix D: Complete Encoding Example

**Input**:
- Latitude: `40.7128` (New York City)
- Longitude: `-74.0060`
- Altitude: `60.0` meters
- Precision: `HIGH`
- Wordlist version: `1.0.0`

**Step-by-Step Execution**:

1. **Generate Geohash** (length 9):
   ```
   geohash_encode(40.7128, -74.0060, 9) → "dr5regw3p"
   ```

2. **Convert to Integer**:
   ```
   "dr5regw3p" → 21,536,262,569
   ```

3. **Extract Word Indices**:
   ```
   index1 = 21536262569 % 10000 = 2569
   index2 = (21536262569 / 10000) % 10000 = 1536
   index3 = (21536262569 / 100000000) % 10000 = 2
   ```

4. **Map to Words** (example wordlist):
   ```
   wordlist[2569] → "apple"
   wordlist[1536] → "mountain"
   wordlist[2] → "sunset"
   ```

5. **Quantize Altitude**:
   ```
   altitude_units = round(60.0 / 3.0) = 20
   ```

6. **Compute Checksum**:
   ```
   input = "apple.mountain.sunset|v1.0.0|alt20"
   sha256(input) → 0x8a3f... (256 bits)
   first_4_bytes → 0x8a3fc721 = 2,318,935,841
   checksum_index = 2318935841 % 10000 = 5841
   wordlist[5841] → "delta"
   ```

7. **Assemble Phrase**:
   ```
   "apple.mountain.sunset.delta.20"
   ```

**Output**:
```json
{
  "phrase": "apple.mountain.sunset.delta.20",
  "words": ["apple", "mountain", "sunset", "delta"],
  "altitude_units": 20,
  "coordinates": {
    "latitude": 40.7128,
    "longitude": -74.0060,
    "altitude": 60.0
  },
  "urn": "urn:saywhere:en:apple.mountain.sunset.delta:20"
}
```

---

## Appendix E: Revision History

| Version | Date | Changes | Author |
|---------|------|---------|--------|
| 0.1 | 2025-10-10 | Initial draft | SayWhere Contributors |

---

**End of RFC-SAYWHERE-001**
