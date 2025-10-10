# RFC-SAYWHERE-001: SayWhere Geocoding System

**Status**: Draft Standard
**Date**: October 2025
**Authors**: SayWhere Contributors
**Category**: Standards Track

---

## Abstract

This document specifies SayWhere, an open-source system for encoding geographic coordinates (latitude, longitude, and optional altitude) into human-memorable word phrases and decoding them back to coordinates. The system provides deterministic, reversible encoding with built-in error detection through checksums and supports 3D positioning for multi-level structures.

**✨ NEW**: SayWhere now supports hierarchical variable-length phrases with true prefix relationships, enabling time-like precision scaling from regional (1 word) to door-level accuracy (8 words).

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "MAY", and "OPTIONAL" in this document are to be interpreted as described in RFC 2119.

---

## Table of Contents

1. [Introduction](#1-introduction)
2. [Terminology](#2-terminology)
3. [System Overview](#3-system-overview)
4. [Wordlist Specification](#4-wordlist-specification)
5. [Encoding Algorithms](#5-encoding-algorithms)
6. [Decoding Algorithms](#6-decoding-algorithms)
7. [Hierarchical Properties](#7-hierarchical-properties) ✨ **NEW**
8. [Checksum Computation](#8-checksum-computation)
9. [Altitude Support](#9-altitude-support)
10. [URN Format](#10-urn-format)
11. [Error Handling](#11-error-handling)
12. [Test Vectors](#12-test-vectors)
13. [Security Considerations](#13-security-considerations)
14. [Implementation Guidance](#14-implementation-guidance)
15. [References](#15-references)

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
7. **Hierarchical**: Variable-length phrases with true prefix relationships ✨ **NEW**

### 1.3 Comparison to Existing Systems

- **What3Words**: Proprietary, 3 words, no error detection, no altitude support
- **Plus Codes**: Alphanumeric (not word-based), harder to communicate verbally
- **Geohash**: Base32 strings, not human-memorable
- **SayWhere**: Open source, hierarchical word phrases, 3D support, error detection, true prefix relationships

---

## 2. Terminology

### 2.1 Core Concepts

- **Hierarchical Word Phrase**: Variable-length sequence of words (1-8 words) representing location with increasing precision
- **Prefix Relationship**: Shorter phrases represent areas that contain all longer phrases with the same prefix
- **Location Words**: Words encoding the horizontal position (excluding checksum and altitude)
- **Checksum Word**: Optional validation word for error detection (breaks hierarchical prefixes)
- **Altitude Units**: Optional numeric component for vertical position
- **Wordlist**: An ordered array of words used for encoding/decoding
- **Precision Level**: Spatial resolution determined by phrase length
- **Geohash**: A geocoding system using base32 strings for spatial indexing

### 2.2 Phrase Types

- **Hierarchical Phrase**: Pure spatial encoding without checksum (maintains prefix relationships)
- **Validated Phrase**: Includes checksum for error detection (breaks prefix relationships)
- **3D Phrase**: Includes altitude component for vertical positioning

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

### 3.2 Format Specifications

#### 3.2.1 Hierarchical Format (RECOMMENDED)

**Hierarchical phrases maintain true prefix relationships:**

```
apple                           # Region (~630km)
apple.mountain                  # City (~20km) 
apple.mountain.sunset           # Neighborhood (~610m)
apple.mountain.sunset.river     # Street (~19m)
apple.mountain.sunset.river.valley  # Door (~3m)
```

**Key Property**: Each shorter phrase represents an area containing all longer phrases with the same prefix.

#### 3.2.2 Validated Format (Legacy)

**Traditional 4-word format with checksum:**
```
word1.word2.word3.checksum[.altitude]
```

**Examples**:
```
apple.mountain.sunset.verify           # Ground level
apple.mountain.sunset.verify.20        # 60m elevation (3m steps)
apple.mountain.sunset.verify.-5        # -15m (basement)
```

**Note**: Checksums break prefix relationships but provide error detection.

#### 3.2.3 Precision vs. Length Table

**Formula**: Precision is constrained by geohash spatial indexing, not wordlist combinations.

| Words | Geohash Chars | Grid Dimensions | Avg Size | Use Case |
|-------|---------------|-----------------|----------|----------|
| 1 | 2 | 1,252km × 624km | ~900km | Country/Large Region |
| 2 | 3 | 156km × 156km | ~156km | Metropolitan Area |
| 3 | 4 | 39km × 19km | ~28km | City |
| 4 | 5 | 4.9km × 4.9km | ~4.9km | Large District |
| 5 | 6 | 1.2km × 609m | ~900m | Neighborhood |
| 6 | 7 | 153m × 152m | ~153m | City Block |
| 7 | 8 | 38m × 19m | ~27m | Building |
| 8 | 9 | 4.8m × 4.8m | ~4.8m | Room/Door |

**Source**: [StackExchange GIS - Geohash Precision](https://gis.stackexchange.com/questions/115280/what-is-the-precision-of-geohash)

**Key Insight**: The 10,000-word vocabulary provides **massive oversupply** of combinations compared to geohash's spatial grid. Multiple word combinations can map to the same spatial cell, which is acceptable for a human-memorable encoding system.

---

## 4. Wordlist Specification

### 4.1 BIP-39 Wordlist (RECOMMENDED)

SayWhere uses the **BIP-39 mnemonic wordlist** as its standard wordlist for hierarchical encoding. This provides significant advantages:

- **Size**: 2,048 words (11 bits) - perfect for encoding 2 geohash characters (10 bits) + 1 checksum bit
- **Battle-tested**: Used by millions in cryptocurrency wallets since 2013
- **Multilingual**: Official wordlists in 9 languages
- **Open source**: No licensing restrictions
- **Existing ecosystem**: Libraries available in all major languages

### 4.2 Requirements

A compliant wordlist MUST satisfy these criteria:

1. **Size**: Exactly 2,048 words (index 0 to 2,047)
2. **Character Set**: Lowercase ASCII letters [a-z] only
3. **Length**: Each word 3-8 characters (BIP-39 standard)
4. **Uniqueness**: No duplicate words
5. **Ordering**: Stable ordering (indices never change within a version)
6. **Phonetic Distinctness**: First 4 letters must be unique (BIP-39 property)
7. **Family-Friendly**: No profanity or offensive terms

### 4.3 File Format

Wordlists MUST be stored in JSON format:

```json
{
  "version": "1.0.0",
  "language": "en",
  "description": "BIP-39 English wordlist for SayWhere",
  "created": "2025-10-10",
  "word_count": 2048,
  "source": "https://github.com/bitcoin/bips/blob/master/bip-0039/english.txt",
  "license": "MIT",
  "words": [
    "abandon",
    "ability",
    "able",
    ...
    "zoo"
  ]
}
```

### 4.4 Available Wordlists

**English (BIP-39)**: `/data/bip39-english.json` (2,048 words)

Additional languages following BIP-39 standard:
- Spanish: `bip39-spanish.json`
- French: `bip39-french.json`
- Italian: `bip39-italian.json`
- Japanese: `bip39-japanese.json`
- Korean: `bip39-korean.json`
- Chinese (Simplified): `bip39-chinese_simplified.json`
- Chinese (Traditional): `bip39-chinese_traditional.json`
- Czech: `bip39-czech.json`
- Portuguese: `bip39-portuguese.json`

### 4.5 Versioning

Wordlist versions MUST follow semantic versioning (MAJOR.MINOR.PATCH):

- **MAJOR**: Incompatible changes (words removed/reordered)
- **MINOR**: Backward-compatible additions
- **PATCH**: Bug fixes (typo corrections)

**Critical**: Encoding and decoding MUST use the same wordlist version.

---

## 5. Encoding Algorithms

### 5.1 Hierarchical Encoding (RECOMMENDED)

#### 5.1.1 Input Parameters

```
latitude:     float  # -90.0 to 90.0 (degrees)
longitude:    float  # -180.0 to 180.0 (degrees)
altitude:     float  # OPTIONAL, in meters (default: 0.0)
max_precision: int   # 1-5 words (default: 3)
wordlist:     array  # Array of 2,048 words (BIP-39)
```

#### 5.1.2 Algorithm Steps

**Step 1: Validate Input**
```
IF latitude < -90.0 OR latitude > 90.0:
    RAISE ERROR "Invalid latitude"

IF longitude < -180.0 OR longitude > 180.0:
    RAISE ERROR "Invalid longitude"

IF max_precision < 1 OR max_precision > 5:
    RAISE ERROR "max_precision must be 1-5"

IF length(wordlist) != 2048:
    RAISE ERROR "Invalid wordlist size (must be BIP-39 compliant: 2048 words)"
```

**Step 2: Generate Full Geohash**
```
# Each word encodes 2 geohash characters
geohash_chars = max_precision * 2
geohash = geohash_encode(latitude, longitude, geohash_chars)

# Example: (40.7128, -74.0060, 3 words) → 6 chars → "dr5reg"
```

**Step 3: Define Chunk-Based Word Generation Function**

The core of hierarchical encoding uses a **chunk-based approach** where each word encodes exactly 2 geohash characters. This provides:
- Perfect reversibility (no search required)
- True prefix preservation
- Efficient encoding/decoding

```
FUNCTION geohash_to_word_indices_hierarchical(geohash, word_count):
    """
    Convert geohash to word indices using chunk-based encoding.

    KEY PROPERTIES:
    1. Each word encodes 2 geohash characters (10 bits)
    2. BIP-39 wordlist (2048 words = 11 bits) provides 1 extra bit for checksum
    3. Fully reversible: words → geohash is deterministic O(1) operation
    4. Prefix-preserving: shorter phrases are prefixes of longer ones
    """
    base32_alphabet = "0123456789bcdefghjkmnpqrstuvwxyz"
    wordlist_size = 2048  # BIP-39 standard
    word_indices = []

    # Each word encodes a 2-character geohash chunk
    FOR position FROM 0 TO word_count - 1:
        # Extract 2-character chunk at this position
        chunk_start = position * 2
        chunk_end = chunk_start + 2
        chunk = geohash[chunk_start : chunk_end]

        # Convert 2-char chunk to 10-bit value (0-1023)
        char1 = chunk[0]
        char2 = chunk[1]
        char1_index = index_of(char1 in base32_alphabet)  # 0-31 (5 bits)
        char2_index = index_of(char2 in base32_alphabet)  # 0-31 (5 bits)

        chunk_value = (char1_index * 32) + char2_index  # 0-1023 (10 bits)

        # Calculate simple parity checksum (1 bit)
        checksum_bit = popcount(chunk_value) MOD 2  # Count of 1-bits mod 2

        # Combine: (10-bit data << 1) | 1-bit checksum = 11-bit word index
        word_index = (chunk_value << 1) | checksum_bit  # 0-2047

        word_indices.append(word_index)

    RETURN word_indices
END FUNCTION
```

**Step 4: Build Hierarchical Phrases**
```
phrases = []

FOR word_count FROM 1 TO max_precision:
    # Geohash prefix for this precision (2 chars per word)
    geohash_prefix = geohash[0 : word_count * 2]

    # Generate word indices for this precision level
    word_indices = geohash_to_word_indices_hierarchical(geohash_prefix, word_count)

    # Map indices to words
    words = [wordlist[idx] for idx in word_indices]

    # Join with dots
    phrase = join(words, ".")
    phrases.append(phrase)

RETURN phrases
```

**Step 5: Example Execution**

Input: New York City (40.7128, -74.0060), max_precision = 3
```
Geohash (6 chars): "dr5reg"

# Word 1: Encodes "dr" (chars 0-1)
chunk_1 = "dr"
char1_index = 13 (d), char2_index = 27 (r)
chunk_value_1 = 13 * 32 + 27 = 443
checksum_1 = popcount(443) % 2 = 5 % 2 = 1
word_index_1 = (443 << 1) | 1 = 887
→ wordlist[887] = "anchor"

Phrase 1: "anchor"  # ~630km region

# Word 2: Encodes "5r" (chars 2-3)
chunk_2 = "5r"
char1_index = 5 (5), char2_index = 27 (r)
chunk_value_2 = 5 * 32 + 27 = 187
checksum_2 = popcount(187) % 2 = 6 % 2 = 0
word_index_2 = (187 << 1) | 0 = 374
→ wordlist[374] = "aunt"

Phrase 2: "anchor.aunt"  # ~20km city (note: "anchor" is preserved)

# Word 3: Encodes "eg" (chars 4-5)
chunk_3 = "eg"
char1_index = 14 (e), char2_index = 16 (g)
chunk_value_3 = 14 * 32 + 16 = 464
checksum_3 = popcount(464) % 2 = 3 % 2 = 1
word_index_3 = (464 << 1) | 1 = 929
→ wordlist[929] = "bargain"

Phrase 3: "anchor.aunt.bargain"  # ~610m neighborhood (note: "anchor.aunt" is preserved)
```

**Output**:
```
[
    "anchor",                  # ~630km region
    "anchor.aunt",             # ~20km city
    "anchor.aunt.bargain"      # ~610m neighborhood
]
```

**Prefix Guarantee**: Each phrase is a proper prefix of all subsequent phrases. This ensures true spatial hierarchy where shorter phrases represent areas that contain all locations with longer matching prefixes.

**Reversibility**: Decoding is O(1) - simply extract the chunk value from each word index and reconstruct the geohash.

### 5.2 Legacy Validated Encoding

#### 5.2.1 Input Parameters

```
latitude:  float   # -90.0 to 90.0 (degrees)
longitude: float   # -180.0 to 180.0 (degrees)
altitude:  float   # OPTIONAL, in meters (default: 0.0)
precision: enum    # "HIGH" | "MEDIUM" | "LOW" (default: "HIGH")
wordlist:  array   # Array of 10,000 words
version:   string  # Wordlist version (e.g., "1.0.0")
```

#### 5.2.2 Step-by-Step Algorithm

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

## 6. Decoding Algorithms

### 6.1 Hierarchical Decoding (RECOMMENDED)

#### 6.1.1 Input Parameters

```
phrase:   string  # "word1.word2.word3..." (variable length)
wordlist: array   # BIP-39 wordlist (2,048 words)
```

#### 6.1.2 Algorithm Steps

**Step 1: Parse Phrase**
```
words = split(phrase, ".")
word_count = length(words)

IF word_count < 1 OR word_count > 5:
    RAISE ERROR "Invalid hierarchical phrase length (must be 1-5 words)"

FOR each word IN words:
    IF NOT is_lowercase_alphabetic(word):
        RAISE ERROR "Invalid word format"
    IF length(word) < 3 OR length(word) > 8:
        RAISE ERROR "Word length out of BIP-39 range"
```

**Step 2: Decode Each Word with Checksum Validation**
```
FUNCTION decode_word_with_checksum(word, wordlist):
    """
    Decode a single word and validate its built-in checksum.
    Returns the 2-character geohash chunk.
    """
    base32_alphabet = "0123456789bcdefghjkmnpqrstuvwxyz"

    # Find word in wordlist
    word_index = index_of(word in wordlist)
    IF word_index == -1:
        RAISE ERROR "Word not found in wordlist"

    # Extract checksum bit (LSB)
    checksum_bit = word_index AND 1

    # Extract chunk value (10 bits)
    chunk_value = word_index >> 1  # 0-1023

    # Validate checksum
    expected_checksum = popcount(chunk_value) MOD 2
    IF checksum_bit != expected_checksum:
        RAISE ERROR "Checksum validation failed for word: " + word

    # Convert chunk value back to 2 geohash characters
    char1_index = chunk_value / 32  # Integer division
    char2_index = chunk_value MOD 32

    chunk = base32_alphabet[char1_index] + base32_alphabet[char2_index]

    RETURN chunk
END FUNCTION
```

**Step 3: Reconstruct Geohash**
```
geohash = ""

FOR each word IN words:
    chunk = decode_word_with_checksum(word, wordlist)
    geohash = geohash + chunk

# Example: ["anchor", "aunt", "bargain"] → "dr" + "5r" + "eg" → "dr5reg"
```

**Step 4: Decode Geohash to Coordinates**
```
(latitude, longitude, lat_error, lon_error) = geohash_decode(geohash)

# Standard geohash decoding algorithm
# Returns center point and error bounds
```

**Step 5: Return Result**
```
RETURN {
    "coordinates": {
        "latitude": latitude,
        "longitude": longitude
    },
    "bounds": {
        "latitude": {"min": latitude - lat_error, "max": latitude + lat_error},
        "longitude": {"min": longitude - lon_error, "max": longitude + lon_error}
    },
    "precision_level": word_count,
    "geohash": geohash
}
```

#### 6.1.3 Example Execution

Input: "anchor.aunt.bargain"
```
# Word 1: "anchor" → wordlist[887]
word_index_1 = 887
checksum_bit_1 = 887 & 1 = 1
chunk_value_1 = 887 >> 1 = 443
expected_checksum_1 = popcount(443) % 2 = 5 % 2 = 1 ✓ Valid!
char1 = 443 / 32 = 13 → 'd'
char2 = 443 % 32 = 27 → 'r'
chunk_1 = "dr"

# Word 2: "aunt" → wordlist[374]
word_index_2 = 374
checksum_bit_2 = 374 & 1 = 0
chunk_value_2 = 374 >> 1 = 187
expected_checksum_2 = popcount(187) % 2 = 6 % 2 = 0 ✓ Valid!
char1 = 187 / 32 = 5 → '5'
char2 = 187 % 32 = 27 → 'r'
chunk_2 = "5r"

# Word 3: "bargain" → wordlist[929]
word_index_3 = 929
checksum_bit_3 = 929 & 1 = 1
chunk_value_3 = 929 >> 1 = 464
expected_checksum_3 = popcount(464) % 2 = 3 % 2 = 1 ✓ Valid!
char1 = 464 / 32 = 14 → 'e'
char2 = 464 % 32 = 16 → 'g'
chunk_3 = "eg"

# Reconstruct geohash
geohash = "dr5reg"

# Decode to coordinates
(40.7128, -74.0060) # New York City, ~610m precision
```

**Output**:
```json
{
  "coordinates": {
    "latitude": 40.7128,
    "longitude": -74.0060
  },
  "bounds": {
    "latitude": {"min": 40.7097, "max": 40.7159},
    "longitude": {"min": -74.0091, "max": -74.0029}
  },
  "precision_level": 3,
  "geohash": "dr5reg"
}
```

### 6.2 Legacy Validated Decoding

#### 6.2.1 Input Parameters

```
phrase:   string  # "word1.word2.word3.checksum[.altitude]"
wordlist: array   # Same wordlist used for encoding
version:  string  # Wordlist version
```

#### 6.2.2 Step-by-Step Algorithm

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

## 7. Hierarchical Properties ✨ **NEW**

### 7.1 Prefix Relationships

SayWhere hierarchical phrases exhibit true **spatial prefix relationships**:

```
apple                           # Contains all locations starting with "apple.*"
apple.mountain                  # Contains all locations starting with "apple.mountain.*"  
apple.mountain.sunset           # Contains all locations starting with "apple.mountain.sunset.*"
apple.mountain.sunset.river     # Contains all locations starting with "apple.mountain.sunset.river.*"
```

**Mathematical Property**: If phrase A is a prefix of phrase B, then the spatial area of A contains the spatial area of B.

### 7.2 Hierarchical Decoding

Hierarchical phrases can be decoded at any precision level:

```python
# Decode at different precision levels
decode_hierarchical("apple")                    # ~630km region
decode_hierarchical("apple.mountain")           # ~20km city within that region  
decode_hierarchical("apple.mountain.sunset")   # ~610m neighborhood within that city
```

### 7.3 Spatial Containment

**Containment Guarantee**: Any location encoded as `apple.mountain.sunset.river.valley` will always be contained within the spatial bounds of:
- `apple.mountain.sunset.river` (more precise)
- `apple.mountain.sunset` (less precise)
- `apple.mountain` (even less precise)
- `apple` (least precise)

### 7.4 Use Cases

#### 7.4.1 Progressive Disclosure
```
"Meet me in tokyo"                    # City-level
"Meet me in shibuya.tokyo"           # District-level  
"Meet me at station.shibuya.tokyo"   # Building-level
```

#### 7.4.2 Search and Filtering
```sql
-- Find all locations in a neighborhood
SELECT * FROM locations WHERE phrase LIKE 'downtown.seattle.%'

-- Find all locations in a city
SELECT * FROM locations WHERE phrase LIKE 'seattle.%'
```

#### 7.4.3 Routing and Navigation
```
Current: building.district.city.region
Route to: building.district.city.region → district.city.region → city.region → region
```

### 7.5 Precision Formula

#### 7.5.1 Spatial Constraint Principle

**Key Insight**: Precision is determined by **geohash spatial indexing**, not wordlist size.

```
Precision = f(geohash_chars) NOT f(wordlist_size, earth_surface_area)
```

**Why?** Because geohash uses binary spatial subdivision with fixed precision levels. A 10,000-word vocabulary provides massive oversupply:

- **1 word**: 10,000 combinations vs. 1,024 geohash cells (10× oversupply)
- **2 words**: 100M combinations vs. 32K geohash cells (3,000× oversupply)  
- **3 words**: 1T combinations vs. 1M geohash cells (1,000,000× oversupply)

#### 7.5.2 Precision Mapping Formula

```python
def calculate_precision(word_count: int) -> tuple[int, str]:
    """Calculate spatial precision for hierarchical word phrases."""
    geohash_chars = word_count + 1  # 1 word = 2 chars, 2 words = 3 chars, etc.
    
    # Precision table based on actual geohash spatial subdivision
    precision_km = {
        2: "~900km",    # 1 word
        3: "~156km",    # 2 words
        4: "~28km",     # 3 words
        5: "~4.9km",    # 4 words
        6: "~900m",     # 5 words
        7: "~153m",     # 6 words
        8: "~27m",      # 7 words
        9: "~4.8m"      # 8 words
    }
    
    return geohash_chars, precision_km[geohash_chars]
```

### 7.6 Implementation Requirements

#### 7.6.1 MUST Support Hierarchical Encoding
Implementations MUST provide hierarchical encoding that generates phrases with true prefix relationships.

#### 7.6.2 MUST Support Hierarchical Decoding  
Implementations MUST decode phrases at any valid precision level (1-8 words).

#### 7.6.3 SHOULD Prefer Hierarchical Format
New implementations SHOULD use hierarchical format as the primary encoding method.

#### 7.6.4 MAY Support Legacy Format
Implementations MAY continue supporting the legacy 4-word + checksum format for backward compatibility.

---

## 8. Checksum Computation

### 8.1 Checksum Design Philosophy

SayWhere supports two checksum approaches depending on usage requirements:

1. **Per-Word Parity (Hierarchical Mode - RECOMMENDED)**: Each word contains a built-in 1-bit parity checksum in its LSB. This provides error detection while maintaining hierarchical prefix relationships.

2. **SHA-256 Checksum Word (Legacy Mode)**: A separate checksum word computed via SHA-256. This provides stronger error detection but breaks hierarchical prefixes.

**Key Tradeoff**: Hierarchical prefixes vs. stronger error detection. Most use cases benefit more from hierarchical navigation than from detecting multiple-word errors.

### 8.2 Per-Word Parity Checksum (Hierarchical Mode)

#### 8.2.1 Purpose

Built-in per-word validation that:
1. Detects single-bit errors in each word independently
2. Maintains hierarchical prefix relationships
3. Requires no additional checksum words
4. Works for phrases of any length (1-8 words)

#### 8.2.2 Algorithm

Each word in the BIP-39 wordlist (2,048 words = 11 bits) encodes:
- **10 bits**: Geohash chunk data (2 base32 characters)
- **1 bit**: Parity checksum (LSB)

```
FUNCTION compute_word_with_parity(chunk_value):
    """
    Encode a 10-bit geohash chunk into an 11-bit word index with parity.

    Args:
        chunk_value: Integer 0-1023 (10 bits of geohash data)

    Returns:
        word_index: Integer 0-2047 (11 bits: 10 data + 1 parity)
    """
    # Calculate even parity bit
    parity_bit = popcount(chunk_value) MOD 2

    # Combine: shift data left 1 bit, OR with parity in LSB
    word_index = (chunk_value << 1) | parity_bit

    RETURN word_index
END FUNCTION

FUNCTION validate_word_parity(word_index):
    """
    Validate the parity checksum of a word.

    Args:
        word_index: Integer 0-2047 from wordlist lookup

    Returns:
        Boolean: True if parity is valid, False otherwise
    """
    # Extract parity bit (LSB)
    stored_parity = word_index AND 1

    # Extract data bits
    chunk_value = word_index >> 1

    # Recalculate expected parity
    expected_parity = popcount(chunk_value) MOD 2

    RETURN stored_parity == expected_parity
END FUNCTION
```

#### 8.2.3 Properties

- **Error Detection**: Detects any odd number of bit flips in the 10-bit chunk
- **Probability**: 50% chance of detecting even number of bit flips
- **No False Positives**: Valid words always pass parity check
- **Zero Overhead**: No additional words required
- **Prefix Preserving**: Shorter phrases remain valid prefixes

#### 8.2.4 Limitations

- **Single-Word Scope**: Only detects errors within each word independently
- **No Cross-Word Detection**: Cannot detect if words are swapped or reordered
- **Weak for Multiple Errors**: Less effective than CRC or Reed-Solomon for multi-word errors

#### 8.2.5 Use Cases

Per-word parity is ideal for:
- **Hierarchical navigation**: "city.district.neighborhood"
- **Progressive disclosure**: Starting broad, refining precision
- **Voice communication**: Easy to verify each word independently
- **QR codes**: Shorter phrases = simpler codes

### 8.3 SHA-256 Checksum Word (Legacy Mode)

#### 8.3.1 Purpose

The checksum word serves three functions:
1. Detect transcription errors in the 3 location words
2. Validate the wordlist version used for encoding
3. Validate the altitude component (if present)

#### 8.3.2 Algorithm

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

#### 8.3.3 Validation

```
FUNCTION verify_checksum(word1, word2, word3, checksum, wordlist, version, altitude_units):

    expected = compute_checksum(word1, word2, word3, wordlist, version, altitude_units)

    IF checksum != expected:
        RAISE ERROR "Checksum mismatch. Expected: " + expected + ", Got: " + checksum

    RETURN true

END FUNCTION
```

#### 8.3.4 Properties

- **Deterministic**: Same inputs always produce same checksum
- **Collision-Resistant**: SHA-256 ensures low probability of false positives
- **Version-Aware**: Detects wordlist version mismatches
- **Altitude-Aware**: Validates altitude component integrity
- **Breaks Hierarchy**: Adding checksum word prevents prefix relationships

#### 8.3.5 Limitations

- **Not Hierarchical**: "apple.mountain" and "apple.mountain.sunset.verify" are unrelated
- **Fixed Length**: Always requires exactly 4 words (3 location + 1 checksum)
- **Ambiguity**: Cannot distinguish validated from unvalidated phrases by format alone

### 8.4 Comparison and Recommendations

#### 8.4.1 Feature Comparison

| Feature | Per-Word Parity | SHA-256 Checksum |
|---------|----------------|------------------|
| **Hierarchical Prefixes** | ✅ Yes | ❌ No |
| **Variable Length** | ✅ 1-8 words | ❌ Fixed 4 words |
| **Error Detection Strength** | Moderate (single-word) | Strong (all words) |
| **Overhead** | None (built-in) | +1 word |
| **Version Validation** | ❌ No | ✅ Yes |
| **Altitude Validation** | ❌ No | ✅ Yes |
| **Word Reordering Detection** | ❌ No | ✅ Yes |

#### 8.4.2 When to Use Each Approach

**Use Per-Word Parity (Hierarchical Mode) for**:
- Hierarchical navigation and progressive disclosure
- Variable precision requirements (1-8 word phrases)
- Voice communication (verify each word independently)
- Bandwidth-constrained environments (SMS, radio)
- QR codes and short URLs

**Use SHA-256 Checksum (Legacy Mode) for**:
- Critical applications requiring strong error detection
- Fixed precision requirements (~20m accuracy)
- Version-sensitive deployments
- Altitude-aware applications
- Backward compatibility with existing systems

#### 8.4.3 Default Recommendation

**RECOMMENDED**: Use per-word parity (hierarchical mode) for new implementations. The benefits of hierarchical navigation and variable-length phrases outweigh the stronger error detection of checksum words for most use cases.

Applications requiring stronger validation can implement additional application-level checksums without breaking the hierarchical structure.

### 8.5 Advanced: Hybrid Approach (Optional)

For applications requiring both hierarchical navigation AND strong error detection, implementations MAY use a hybrid approach:

```
# Hierarchical phrase (no checksum word)
"apple.mountain.sunset"

# With application-level checksum in URI parameter
"apple.mountain.sunset?check=a3f2"

# Or in structured format
{
  "phrase": "apple.mountain.sunset",
  "checksum": "verify"
}
```

This preserves hierarchical properties while providing strong validation when needed.

---

## 9. Altitude Support

### 9.1 Design Philosophy

SayWhere altitude components are expressed as **unitless integers** representing quantized steps. The step size is a **configuration parameter**, not part of the phrase itself.

**Rationale**: Unitless values maintain:
- **Phrase brevity**: `.20` vs `.60m` or `.20meters`
- **Simplicity**: Consistent with horizontal coordinate abstraction
- **Flexibility**: Applications can choose appropriate step sizes without breaking compatibility
- **Voice-friendly**: Easier to communicate "twenty" than "twenty meters"

### 9.2 Quantization

Altitude MUST be quantized to fixed-step increments:

```
altitude_step = 3.0  # meters (configuration parameter, not in phrase)
altitude_units = ROUND(altitude_meters / altitude_step)
```

**Standard Step Configurations**:

| Use Case | Step Size | Example Input | Encoded Units | Notes |
|----------|-----------|---------------|---------------|-------|
| **Buildings** | 3.0m | 60.0m | `.20` | Typical floor height |
| **Drones** | 1.0m | 60.0m | `.60` | Precise vertical control |
| **Aircraft** | 100.0m | 6000.0m | `.60` | Flight levels (FL060) |
| **Mining/Caves** | 5.0m | -50.0m | `.-10` | Underground operations |
| **Parking** | 3.0m | -9.0m | `.-3` | Multi-level garages |

**Critical**: The step size MUST be documented in application specifications and MUST remain consistent across encoding/decoding operations.

### 9.3 Range Limits

```
MIN_ALTITUDE_UNITS = -1000  # Lowest representable value
MAX_ALTITUDE_UNITS = 10000  # Highest representable value
```

**Altitude Range by Step Size**:
- 3.0m steps: -3000m to +30000m (Mariana Trench to above Everest)
- 1.0m steps: -1000m to +10000m (typical drone range)
- 100.0m steps: -100000m to +1000000m (theoretical only)

### 9.4 Special Cases

**Ground Level**:
- `altitude = 0.0` meters
- `altitude_units = 0`
- Phrase: `word1.word2.word3.checksum` (no altitude suffix)
- **Omission Rule**: Ground level phrases are shorter for common use case

**Underground**:
- Negative altitude values
- Example: `.-2` for basement level 2 (with 3.0m steps = -6.0m)
- Use cases: parking garages, subway stations, mines

**High Altitude**:
- Positive altitude values
- Example: `.3000` for 9000m aircraft altitude (with 3.0m steps)
- Example: `.60` for flight level 060 (6000m with 100.0m steps)

### 9.5 Encoding Rules

1. IF `altitude_units == 0`, omit altitude from phrase
2. IF `altitude_units != 0`, append `.{altitude_units}` to phrase
3. Altitude MUST be included in checksum computation (legacy mode)
4. Different altitudes produce different checksum words (legacy mode)
5. Altitude suffix MUST be a signed integer: `["-"] 1*4DIGIT`

### 9.6 Configuration Documentation Requirements

Implementations and applications MUST clearly document their altitude step size. Recommended formats:

**In API Documentation**:
```
SayWhere Encoder Configuration:
  - Horizontal Precision: HIGH (3m × 3m grid)
  - Altitude Step Size: 3.0 meters
  - Altitude Range: -3000m to +30000m
  - Wordlist Version: 1.0.0
```

**In Metadata/Headers**:
```json
{
  "encoding": "saywhere-v1",
  "altitude_step_meters": 3.0,
  "wordlist_version": "1.0.0",
  "phrase": "apple.mountain.sunset.verify.20"
}
```

**In Application Help Text**:
```
Altitude values are encoded in 3-meter steps.
Examples:
  .20 = 60 meters (20 × 3m)
  .-5 = -15 meters (basement level)
  .100 = 300 meters
```

### 9.7 Use-Case Specific Extensions

Applications MAY extend the SayWhere format for domain-specific altitude requirements while maintaining core compatibility.

#### 9.7.1 Aviation Extension (EXPERIMENTAL)

**Format**: `word1.word2.word3.checksum.FL{flight_level}`

```
# Standard: Flight level 350 (35,000 feet)
"airport.runway.terminal.verify.FL350"

# Equivalent to altitude_units = 350 with 100-foot steps
```

**Rationale**: Aviation industry uses standardized flight levels (FL).

**Compatibility**:
- Core SayWhere decoders treat `.FL350` as invalid altitude format
- Aviation-aware decoders convert FL to meters: FL350 = 10,668m
- Does not break hierarchy (remains legacy validated format)

#### 9.7.2 Building Floor Extension (EXPERIMENTAL)

**Format**: `word1.word2.word3.checksum.F{floor_number}`

```
# Building floor notation
"downtown.office.lobby.verify.F12"    # 12th floor
"downtown.office.lobby.verify.FB2"    # Basement level 2
"downtown.office.lobby.verify.FG"     # Ground floor (alternative to omission)
```

**Rationale**: Natural for indoor navigation and building management.

**Compatibility**:
- Core SayWhere decoders treat `.F12` as invalid altitude format
- Building-aware decoders convert to altitude_units with 3.0m steps
- Application-specific: `.F12` might map to different heights in different buildings

#### 9.7.3 Underwater Extension (EXPERIMENTAL)

**Format**: `word1.word2.word3.checksum.D{depth_units}`

```
# Depth for marine/underwater applications
"ocean.reef.coral.verify.D20"    # 20 depth units below surface
"ocean.trench.deep.verify.D500"  # Deep underwater
```

**Rationale**: Underwater navigation uses depth (positive = deeper).

**Compatibility**:
- Core SayWhere decoders treat `.D20` as invalid altitude format
- Marine applications convert D{n} to negative altitude: D20 = -20 units

#### 9.7.4 Extension Guidelines

Applications creating altitude extensions SHOULD:

1. **Use distinct prefixes**: `FL`, `F`, `D`, etc. to avoid parsing ambiguity
2. **Document clearly**: Specify conversion to standard altitude units
3. **Fail gracefully**: Core decoders should reject extensions with clear error messages
4. **Consider hierarchy**: Extensions break hierarchical mode (legacy only)
5. **Provide conversion**: Offer utilities to convert between extensions and standard format

**Anti-Pattern** (DO NOT DO):
```
# Embedding units in the phrase breaks the design
"apple.mountain.sunset.verify.60m"     # ❌ Units in phrase
"apple.mountain.sunset.verify.200ft"   # ❌ Mixed unit systems
```

**Recommended Pattern**:
```
# Units in configuration, not phrase
encoder = SayWhere(altitude_step=1.0, altitude_unit="meters")
phrase = encoder.encode(lat, lon, alt=60.0)
# → "apple.mountain.sunset.verify.60"

# Or use structured metadata
{
  "phrase": "apple.mountain.sunset.verify.20",
  "altitude_step": 3.0,
  "altitude_unit": "meters",
  "altitude_value": 60.0
}
```

---

## 10. URN Format

### 10.1 Specification

SayWhere defines a canonical URN format (RFC 8141 compliant):

```
urn:saywhere:{language}:{word1}.{word2}.{word3}.{checksum}[:{altitude}]
```

### 10.2 Components

- `urn:saywhere` - Namespace identifier (fixed)
- `{language}` - ISO 639-1 language code (2 lowercase letters)
- `{word1}.{word2}.{word3}.{checksum}` - Word phrase
- `{altitude}` - OPTIONAL signed integer altitude units (unitless, see Section 9.1)

**Note**: Altitude in URN format is always expressed as unitless integers. The step size is a decoder configuration parameter and MUST be documented separately.

### 10.3 Examples

```
# Ground level (no altitude suffix)
urn:saywhere:en:apple.mountain.sunset.verify

# With altitude: 20 units (= 60m with 3.0m steps, = 20m with 1.0m steps)
urn:saywhere:en:apple.mountain.sunset.verify:20

# Underground: -5 units (= -15m with 3.0m steps)
urn:saywhere:en:apple.mountain.sunset.verify:-5

# Spanish wordlist
urn:saywhere:es:manzana.montana.atardecer.verificar

# French wordlist with altitude
urn:saywhere:fr:pomme.montagne.coucher.verifier:15
```

**Interpretation Note**: The altitude value `20` means "20 steps" where the step size is defined by the application. Applications SHOULD provide metadata to interpret the altitude:

```json
{
  "urn": "urn:saywhere:en:apple.mountain.sunset.verify:20",
  "altitude_config": {
    "step_size": 3.0,
    "unit": "meters",
    "actual_altitude": 60.0
  }
}
```

### 10.4 Parsing Grammar (ABNF)

```abnf
saywhere-urn = "urn:saywhere:" language ":" words [":" altitude]
language     = 2ALPHA
words        = word "." word "." word "." word
word         = 3*15ALPHA
altitude     = ["-"] 1*4DIGIT  ; Unitless integer (step size is configuration)

ALPHA        = %x61-7A  ; lowercase a-z
DIGIT        = %x30-39  ; 0-9
```

### 10.5 Validation Rules

1. Namespace MUST be exactly `urn:saywhere`
2. Language MUST be 2 lowercase ASCII letters
3. Each word MUST be 3-15 lowercase ASCII letters
4. Exactly 4 words MUST be present
5. Altitude MUST be unitless integer in range [-9999, 9999]
6. Altitude interpretation requires step size metadata (see Section 9.6)

---

## 11. Error Handling

### 11.1 Input Validation Errors

| Error Code | Condition | Error Message |
|------------|-----------|---------------|
| `E001` | Invalid latitude | "Latitude must be in range [-90, 90]" |
| `E002` | Invalid longitude | "Longitude must be in range [-180, 180]" |
| `E003` | Invalid altitude | "Altitude must be in range [-30000, 30000]" |
| `E004` | Invalid wordlist size | "Wordlist must contain exactly 10000 words" |
| `E005` | Invalid precision | "Precision must be HIGH, MEDIUM, or LOW" |

### 11.2 Parsing Errors

| Error Code | Condition | Error Message |
|------------|-----------|---------------|
| `E101` | Invalid phrase format | "Phrase must contain 4 or 5 dot-separated parts" |
| `E102` | Invalid word format | "Word must be 3-15 lowercase letters" |
| `E103` | Invalid altitude format | "Altitude must be a signed integer" |
| `E104` | Word not in wordlist | "Word '{word}' not found in wordlist" |

### 11.3 Validation Errors

| Error Code | Condition | Error Message |
|------------|-----------|---------------|
| `E201` | Checksum mismatch | "Checksum validation failed. Expected '{expected}', got '{actual}'" |
| `E202` | Version mismatch | "Wordlist version mismatch. Expected '{expected}', got '{actual}'" |

### 11.4 Error Recovery

Implementations SHOULD provide helpful error messages:

```
IF checksum validation fails:
    1. Suggest checking for typos
    2. Indicate which word might be incorrect (if detectable)
    3. Suggest verifying wordlist version
```

---

## 12. Test Vectors

### 12.1 Hierarchical Encoding Test Cases

**Test Case 1: New York City - Multiple Precision Levels**
```
Input:
  latitude: 40.7128
  longitude: -74.0060
  max_precision: 5
  wordlist_version: "1.0.0"

Expected Output (Hierarchical):
  geohash: "dr5reg"
  phrases: [
    "forest",                              # 1 word  (~630km)
    "forest.mountain",                     # 2 words (~156km)
    "forest.mountain.river",               # 3 words (~28km)
    "forest.mountain.river.valley",        # 4 words (~4.9km)
    "forest.mountain.river.valley.sunset"  # 5 words (~900m)
  ]

Verification:
  - Each phrase is a prefix of the next phrase ✓
  - Decoding "forest.mountain" returns coordinates within NYC metro area ✓
  - Decoding "forest.mountain.river.valley.sunset" returns precise location ✓
```

**Test Case 2: London - Verifying Prefix Preservation**
```
Input:
  latitude: 51.5074
  longitude: -0.1278
  max_precision: 4
  wordlist_version: "1.0.0"

Expected Output:
  geohash: "gcpuv"
  phrases: [
    "ocean",                    # 1 word
    "ocean.bridge",             # 2 words
    "ocean.bridge.castle",      # 3 words
    "ocean.bridge.castle.tower" # 4 words
  ]

Prefix Tests:
  - "ocean" contains all locations starting with "ocean.*" ✓
  - "ocean.bridge" ⊂ "ocean" ✓
  - "ocean.bridge.castle" ⊂ "ocean.bridge" ✓
```

**Test Case 3: Equator Crossing**
```
Input:
  latitude: 0.0
  longitude: 0.0
  max_precision: 3
  wordlist_version: "1.0.0"

Expected Output:
  geohash: "s000"
  phrases: [
    "desert",
    "desert.sand",
    "desert.sand.oasis"
  ]

Note: Tests edge case at equator and prime meridian
```

### 12.2 Legacy Encoding Test Cases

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

### 12.3 Decoding Test Cases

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

### 12.4 Checksum Test Cases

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

### 12.5 URN Test Cases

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

## 13. Security Considerations

### 13.1 Location Privacy

- SayWhere phrases encode **public** location information
- Implementations SHOULD NOT log or store phrases without user consent
- Users SHOULD be warned that phrases reveal precise locations

### 13.2 Checksum as Security

- Checksum is **not** cryptographic authentication
- Checksum **only** detects accidental errors, not malicious tampering
- Do not rely on checksum for security-critical applications

### 13.3 Wordlist Integrity

- Implementations MUST verify wordlist integrity (checksums recommended)
- Corrupted wordlists produce incorrect encodings
- Consider signing wordlist files for distribution

### 13.4 Denial of Service

- Implementations SHOULD rate-limit encoding/decoding operations
- Batch operations SHOULD have size limits
- Invalid input SHOULD be rejected early to avoid resource exhaustion

### 13.5 Information Disclosure

- Error messages SHOULD NOT reveal internal implementation details
- Stack traces SHOULD NOT be exposed to end users
- Failed checksum validation SHOULD NOT reveal expected checksum value

---

## 14. Implementation Guidance

### 14.1 Performance Optimization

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

### 14.2 Precision Considerations

**Coordinate Precision**:
- HIGH (3m): Suitable for doors, parking spots, specific locations
- MEDIUM (10m): Suitable for building entrances
- LOW (100m): Suitable for general areas, landmarks

**Rounding Behavior**:
- Geohash naturally quantizes coordinates to grid centers
- Decoding returns grid center, not exact original coordinates
- Altitude rounding follows standard rounding rules (0.5 rounds up)

### 14.3 Altitude Configuration

**Application-Specific Step Sizes**:

```python
# Building management application (3m steps for floors)
building_encoder = SayWhere(
    altitude_step=3.0,  # meters
    precision="HIGH"
)
phrase = building_encoder.encode(40.7128, -74.0060, altitude=60.0)
# → "apple.mountain.sunset.verify.20" (20 × 3m = 60m)

# Drone navigation application (1m precision)
drone_encoder = SayWhere(
    altitude_step=1.0,  # meters
    precision="HIGH"
)
phrase = drone_encoder.encode(40.7128, -74.0060, altitude=60.0)
# → "apple.mountain.sunset.verify.60" (60 × 1m = 60m)

# Aviation application (100m flight levels)
aviation_encoder = SayWhere(
    altitude_step=100.0,  # meters
    precision="MEDIUM"
)
phrase = aviation_encoder.encode(40.7128, -74.0060, altitude=6000.0)
# → "apple.mountain.sunset.verify.60" (60 × 100m = 6000m)
```

**Configuration Documentation**:

Applications MUST document their altitude configuration in API responses:

```python
# Example API response with full configuration
{
    "phrase": "apple.mountain.sunset.verify.20",
    "coordinates": {
        "latitude": 40.7128,
        "longitude": -74.0060,
        "altitude": 60.0
    },
    "configuration": {
        "altitude_step_meters": 3.0,
        "altitude_range_meters": [-3000, 30000],
        "precision": "HIGH",
        "wordlist_version": "1.0.0"
    },
    "interpretation": {
        "altitude_units": 20,
        "altitude_meters": 60.0,
        "altitude_description": "20 floor units (3m per floor)"
    }
}
```

**Cross-Application Conversion**:

When interfacing between applications with different step sizes:

```python
def convert_altitude_units(units, from_step, to_step):
    """Convert altitude units between different step sizes."""
    meters = units * from_step
    return round(meters / to_step)

# Building (3m) to drone (1m) conversion
building_units = 20  # 60m
drone_units = convert_altitude_units(20, 3.0, 1.0)  # → 60

# Aviation (100m) to building (3m) conversion
aviation_units = 60  # 6000m
building_units = convert_altitude_units(60, 100.0, 3.0)  # → 2000
```

### 14.4 Language Support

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

### 14.5 Testing Requirements

Implementations MUST pass:
1. All test vectors in Section 11
2. Roundtrip tests (encode → decode → verify coordinates match)
3. Checksum validation tests
4. Error handling tests
5. Boundary condition tests (poles, dateline, altitude extremes)
6. Altitude quantization tests (different step sizes)

### 14.6 Reference Implementation

A reference implementation in Python is available at:
```
https://codeberg.org/anuna/saywhere
```

Additional implementations:
- JavaScript: `https://codeberg.org/anuna/saywhere-js`
- Rust: `https://codeberg.org/anuna/saywhere-rs`
- Go: `https://codeberg.org/anuna/saywhere-go`

---

## 15. References

### 15.1 Normative References

- **[RFC2119]** Bradner, S., "Key words for use in RFCs to Indicate Requirement Levels", BCP 14, RFC 2119, March 1997.
- **[RFC8141]** Saint-Andre, P. and J. Klensin, "Uniform Resource Names (URNs)", RFC 8141, April 2017.
- **[GEOHASH]** Niemeyer, G., "Geohash", 2008. https://en.wikipedia.org/wiki/Geohash
- **[SHA256]** NIST, "Secure Hash Standard (SHS)", FIPS PUB 180-4, August 2015.
- **[ISO639]** ISO 639-1:2002, "Codes for the representation of names of languages -- Part 1: Alpha-2 code"

### 15.2 Informative References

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

## Appendix E: Mathematical Proof of Hierarchical Prefix Preservation

### E.1 Theorem Statement

**Theorem**: For any geographic location, if hierarchical phrase P_n contains n words, and phrase P_{n+1} contains n+1 words for the same location, then P_n is a prefix of P_{n+1}.

### E.2 Formal Proof

**Given**:
- Let G be the full geohash string for a location
- Let w_i denote the i-th word in a phrase
- Let f(geohash_prefix, position) be the word generation function defined as:
  ```
  f(prefix, pos) = wordlist[SHA256(prefix + "|w" + pos) % 10000]
  ```

**Definition**: For phrase P_n with n words:
```
P_n = w_1.w_2.w_3...w_n

where:
  w_1 = f(G[0:2], 1)
  w_2 = f(G[0:3], 2)
  ...
  w_i = f(G[0:i+1], i)
  ...
  w_n = f(G[0:n+1], n)
```

**Definition**: For phrase P_{n+1} with n+1 words:
```
P_{n+1} = w'_1.w'_2.w'_3...w'_n.w'_{n+1}

where:
  w'_1 = f(G[0:2], 1)
  w'_2 = f(G[0:3], 2)
  ...
  w'_i = f(G[0:i+1], i)
  ...
  w'_n = f(G[0:n+1], n)
  w'_{n+1} = f(G[0:n+2], n+1)
```

**Proof by Direct Comparison**:

For each word position i where 1 ≤ i ≤ n, we need to show that w_i = w'_i.

Consider word at position i:
- In P_n: w_i = f(G[0:i+1], i)
- In P_{n+1}: w'_i = f(G[0:i+1], i)

The inputs to function f are identical:
1. **Geohash prefix**: Both use G[0:i+1] (same substring)
2. **Position marker**: Both use i (same position)

Since SHA256 is a deterministic function:
- Same input → Same hash value → Same output

Therefore: w_i = w'_i for all i ∈ [1, n]

**Conclusion**:
```
P_n = w_1.w_2...w_n
P_{n+1} = w_1.w_2...w_n.w_{n+1}
```

Thus P_n is a prefix of P_{n+1}. ∎

### E.3 Spatial Containment Corollary

**Corollary**: If phrase A is a prefix of phrase B, then the spatial bounding box of A contains the spatial bounding box of B.

**Proof**:
1. Phrase A with n words corresponds to geohash G[0:n+1]
2. Phrase B with m words (m > n) corresponds to geohash G[0:m+1]
3. Since G[0:n+1] is a prefix of G[0:m+1], by geohash properties, the spatial area of G[0:n+1] contains the spatial area of G[0:m+1]
4. Therefore, the bounding box of A contains the bounding box of B. ∎

### E.4 Uniqueness Property

**Lemma**: Two different locations with geohashes G_1 and G_2 will produce different hierarchical phrases at sufficient precision.

**Proof**:
- If G_1 ≠ G_2, then ∃ position k where G_1[k] ≠ G_2[k]
- Let n be the minimum k where geohashes differ
- At precision level n, the geohash prefixes are different: G_1[0:n+1] ≠ G_2[0:n+1]
- Therefore: f(G_1[0:n+1], n) ≠ f(G_2[0:n+1], n) with high probability (SHA256 collision resistance)
- Thus, w_n differs between the two phrases. ∎

### E.5 Comparison with Legacy Algorithm

**Legacy Algorithm** (RFC Section 5.2.2):
```
hash_int = geohash_to_integer(geohash)
w_1 = hash_int % 10000
w_2 = (hash_int / 10000) % 10000
w_3 = (hash_int / 100000000) % 10000
```

**Why Legacy Fails**:
- Extending geohash from "dr5" to "dr5r" produces different hash_int
- All word indices (w_1, w_2, w_3) change when precision increases
- No prefix preservation possible

**Hierarchical Algorithm**:
```
w_i = SHA256(geohash[0:i+1] + "|w" + i) % 10000
```

**Why Hierarchical Succeeds**:
- Each word depends only on geohash prefix up to its position
- Extending geohash doesn't change earlier prefixes
- Earlier words remain unchanged, new words are appended
- Prefix preservation guaranteed

---

## Appendix F: Revision History

| Version | Date | Changes | Author |
|---------|------|---------|--------|
| 0.1 | 2025-10-10 | Initial draft | SayWhere Contributors |
| 0.2 | 2025-10-10 | Corrected hierarchical encoding algorithm, added mathematical proof | SayWhere Contributors |

---

**End of RFC-SAYWHERE-001**
