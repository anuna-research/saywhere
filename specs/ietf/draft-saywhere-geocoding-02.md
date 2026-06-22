---
stand_alone: true
ipr: trust200902
cat: info
submissiontype: independent
docname: draft-saywhere-geocoding-02
title: "SayWhere Geocoding System: Human-Memorable Geographic Coordinates"
abbrev: SayWhere Geocoding
lang: en
kw:
  - geocoding
  - geolocation
  - coordinates
  - geohash
  - BIP-39
date: 2026-06-20
author:
  - name: Hugo O'Connor
    org: Anuna Research Pty Ltd
    email: hugo@anuna.io
    uri: https://codeberg.org/anuna/saywhere
    country: Australia

normative:
  RFC8141:
    title: "Uniform Resource Names (URNs)"
    author:
      - name: P. Saint-Andre
      - name: J. Klensin
    date: 2017-04
    seriesinfo:
      RFC: 8141
    target: https://www.rfc-editor.org/info/rfc8141

informative:
  BIP39:
    title: "BIP 0039: Mnemonic code for generating deterministic keys"
    author:
      - name: Marek Palatinus
      - name: Pavol Rusnak
      - name: Aaron Voisine
      - name: Sean Bowe
    date: 2013-09
    target: https://github.com/bitcoin/bips/blob/master/bip-0039.mediawiki

  GEOHASH:
    title: "Geohash"
    author:
      - name: Gustavo Niemeyer
    date: 2008
    target: https://en.wikipedia.org/wiki/Geohash

  RFC3552:
    title: "Guidelines for Writing RFC Text on Security Considerations"
    author:
      - name: E. Rescorla
      - name: B. Korver
    date: 2003-07
    seriesinfo:
      RFC: 3552
      BCP: 72
    target: https://www.rfc-editor.org/info/rfc3552

  RFC7258:
    title: "Pervasive Monitoring Is an Attack"
    author:
      - name: S. Farrell
      - name: H. Tschofenig
    date: 2014-05
    seriesinfo:
      RFC: 7258
      BCP: 188
    target: https://www.rfc-editor.org/info/rfc7258

  RFC5870:
    title: "A Uniform Resource Identifier for Geographic Locations ('geo' URI)"
    author:
      - name: A. Mayrhofer
      - name: C. Spanring
    date: 2010-06
    seriesinfo:
      RFC: 5870
    target: https://www.rfc-editor.org/info/rfc5870

  RFC7946:
    title: "The GeoJSON Format"
    author:
      - name: H. Butler
      - name: M. Daly
      - name: A. Doyle
      - name: S. Gillies
      - name: S. Hagen
      - name: T. Schaub
    date: 2016-08
    seriesinfo:
      RFC: 7946
    target: https://www.rfc-editor.org/info/rfc7946

  RFC8126:
    title: "Guidelines for Writing an IANA Considerations Section in RFCs"
    author:
      - name: M. Cotton
      - name: B. Leiba
      - name: T. Narten
    date: 2017-06
    seriesinfo:
      RFC: 8126
      BCP: 26
    target: https://www.rfc-editor.org/info/rfc8126

  GEOWORDS:
    title: "GeoWords"
    author:
      - name: mfrank
    target: https://mfrank.codeberg.page/GeoWords

--- abstract

This document specifies SayWhere, an open-source system for encoding geographic coordinates (latitude, longitude, and optional altitude) into human-memorable word phrases and decoding them back to coordinates. The system provides deterministic, reversible encoding with two-layer error detection (per-word parity and optional terminal word-phrase checksum) and supports three-dimensional positioning for multi-level structures. SayWhere introduces hierarchical variable-length phrases with true prefix relationships, enabling precision scaling from regional (1 word) to centimeter-level accuracy (6 words). The system uses the Bitcoin Improvement Proposal 39 (BIP-39) mnemonic wordlist for multilingual support and geohash spatial indexing for efficient location encoding.

--- middle

# Introduction


Geographic coordinates (latitude, longitude) are precise but difficult to communicate verbally or memorize. A typical coordinate pair such as (40.7128, -74.0060) requires exact decimal precision and is prone to transcription errors. SayWhere addresses this by encoding coordinates into memorable word phrases while maintaining precision, determinism, and providing error detection capabilities.

This challenge becomes critical in natural disasters and emergency response scenarios, where communication infrastructure may be compromised and rapid verbal location sharing essential for coordinating rescue operations. Word-based location phrases can be communicated over radio, written on paper, or relayed through human chains without requiring functional GPS devices or internet connectivity.

Traditional postal addresses do not always provide the level of precision desired, assume a built environment, and often require some tacit knowledge of that built environment. Existing proprietary systems use closed algorithms, lack transparency and require a centralized service to resolve word phrases creating a single point of failure which is unacceptable in critical environments. Plus Codes use alphanumeric strings that are harder to communicate verbally. Traditional geohash uses Base32 strings that are not human-memorable. SayWhere provides an open, transparent alternative with hierarchical structure, optional altitude, multi-lingual support, and error detection.

The design goals for SayWhere are:

1. **Deterministic**: Same coordinates always produce identical word phrases
2. **Reversible**: Word phrases can be decoded back to original coordinates
3. **Human-Friendly**: Words are common, easy to spell, and phonetically distinct
4. **Error Detection**: Two-layer validation with per-word parity and optional terminal checksum to validate a word phrase.
5. **3D Support**: Optional altitude component for vertical positioning
6. **Open Standard**: Public domain algorithm based on established prior art with no proprietary restrictions
7. **Hierarchical**: Variable-length phrases (1-6 words) with true prefix relationships

Compared to existing systems:

- **Proprietary word-based systems**: Closed algorithms, fixed-length (typically 3 words), no error detection, no altitude support
- **Plus Codes**: Alphanumeric (not word-based), harder to communicate verbally
- **Geohash**: Base32 strings, not human-memorable
- **SayWhere**: Open source, hierarchical word phrases, 3D support, two-layer error detection (LSB parity + optional terminal checksum), true prefix relationships, hand-verifiable checksums


SayWhere is built upon established open technologies as prior art:

- **Geohash** (Niemeyer, 2008): Spatial indexing system using base-32 strings
- **BIP-39** (Palatinus et al., 2013): Mnemonic wordlist standard with 2,048 words

SayWhere combines geohash spatial indexing with BIP-39 word encoding to create hierarchical variable-length phrases. This differs from fixed-length proprietary systems that use cell-based integer decomposition approaches. The use of geohash as the intermediate representation (rather than proprietary integer encoding) and the hierarchical prefix relationships are key distinguishing features.

# Terminology

## Requirements Language

{::boilerplate bcp14-tagged}

## Core Concepts

Hierarchical Word Phrase:
: Variable-length sequence of words (1-N words) representing location with increasing precision

Prefix Relationship:
: Shorter phrases represent a bounded area that contain all longer phrases with the same prefix

Location Words:
: Words encoding the position of cell within a base32 cell grid (excluding checksum and altitude)

Checksum Word:
: Optional terminal validation word from a distinct 32-word vocabulary for phrase-level error detection

Altitude:
: Optional vertical position, in metres above the WGS-84 ellipsoid ({{RFC5870}})

Wordlist:
: An ordered array of words used for encoding/decoding (BIP-39 standard)

Precision Level:
: Spatial resolution determined by phrase length

Geohash:
: A geocoding system using base32 strings for spatial indexing

## Phrase Types

Hierarchical Phrase:
: Pure spatial encoding without terminal checksum (maintains prefix relationships)

Validated Phrase:
: Includes terminal checksum word for phrase-level error detection

3D Phrase:
: Includes altitude component for vertical positioning

# System Architecture

## Encoding Pipeline

The encoding process transforms geographic coordinates into word phrases through the following pipeline:

1. Input validation: Verify latitude [-90, 90], longitude [-180, 180], altitude [-30000, 30000]
2. Geohash generation: Convert coordinates to base32 geohash string
3. Chunk processing: Split geohash into 2-character chunks (10 bits each)
4. Parity calculation: Add 1-bit LSB parity to each chunk
5. Word mapping: Map 11-bit values (10 data + 1 parity) to BIP-39 wordlist
6. Phrase assembly: Join location words with dots for hierarchical structure
7. Optional: Compute and append CRC-8 terminal checksum word from 32-word vocabulary

## Decoding Pipeline

The decoding process reverses the encoding to recover coordinates:

1. Phrase parsing: Split on dots, validate word format
2. Checksum detection: Identify and separate terminal checksum word (if present)
3. Word lookup: Find each location word in BIP-39 wordlist to get 11-bit index
4. LSB parity validation: Verify 1-bit parity for each location word
5. Terminal checksum validation: If present, validate phrase-level checksum
6. Chunk extraction: Extract 10-bit chunk value from each location word
7. Geohash reconstruction: Concatenate chunks to form geohash string
8. Coordinate decoding: Decode geohash to latitude/longitude with bounds

## Determinism Requirements

Because SayWhere phrases must round-trip and interoperate bit-for-bit across
independent implementations, the geohash step MUST be fully deterministic. The
following rules are normative:

1. **Bit interleaving:** Longitude is encoded first, then latitude, alternating
   thereafter (longitude on even bit positions, latitude on odd), as in
   {{geohash-appendix}}.
2. **Midpoint comparison:** Each bit is chosen with a strict greater-than test
   against the current interval midpoint. A coordinate lying exactly on a
   midpoint takes the **lower** half (bit value 0). This rule fixes the encoding
   of boundary inputs such as (0, 0), the poles, and the antimeridian.
3. **Interval seeding:** Latitude intervals start at [-90, 90] and longitude
   intervals at [-180, 180].
4. **No rounding before quantization:** Implementations MUST operate on the input
   coordinates directly; they MUST NOT pre-round latitude or longitude before
   geohashing.

Boundary test vectors that exercise these rules are given in
{{appendix-test-vectors}}.

## Format Specifications

### Hierarchical Format

Hierarchical phrases maintain true prefix relationships:

~~~~
grape                                  # Region (~900km)
grape.column                           # City (~28km)
grape.column.hip                       # Neighborhood (~900m)
grape.column.hip.thought               # Street (~27m)
grape.column.hip.thought.pull          # Door (~90cm)
grape.column.hip.thought.pull.wave     # Sub-meter (~2.7cm)
~~~~

**Key Property:** Each shorter phrase represents an area containing all longer phrases with the same prefix.

**Error Detection:** Two independent layers:
1. Each location word contains a built-in LSB parity bit for single-word error detection
2. Optional terminal checksum word validates the entire phrase (with ~3% False Negative)

**With Terminal Checksum:**
~~~~
grape.column.hip.toad           # Validated 3-word phrase
~~~~
Where "toad" is from the 32-word checksum vocabulary and validates "grape.column.hip".

### Precision vs. Length Table

Precision is constrained by geohash spatial indexing:

| Words | Geohash Chars | Grid Dimensions | Avg Size | Use Case |
|-------|---------------|-----------------|----------|----------|
| 1 | 2 | 1,252km × 624km | ~900km | Country/Large Region |
| 2 | 4 | 39.1km × 19.5km | ~28km | City |
| 3 | 6 | 1.2km × 609m | ~900m | Neighborhood |
| 4 | 8 | 38.2m × 19m | ~27m | Building |
| 5 | 10 | 1.2m × 59.5cm | ~90cm | Room/Precise Position |
| 6 | 12 | 3.7cm × 1.9cm | ~2.7cm | Sub-Meter Precision |
| 7 | 14 | 1.2mm × 0.6mm | ~0.85mm | Millimeter Precision (future) |
| 8 | 16 | 37μm × 19μm | ~27μm | Micron-Level Precision (future) |
{: #precision-table title="Precision Mapping for Hierarchical Phrases"}

**Conformance range:** Phrases of 1 to 6 location words are normative in this
specification. Encoders MUST NOT emit more than 6 location words and decoders
conforming to this version MUST reject phrases with more than 6 location words,
matching the reference implementation. Rows 7 and 8 above are **non-normative**
and shown only to illustrate how the encoding generalizes; they are reserved for
a future revision.

**Key Insight:** The 2,048-word BIP-39 vocabulary provides sufficient combinations for encoding geohash data. Each word encodes 2 geohash characters (10 bits) plus 1 parity bit, utilizing the full 11-bit address space.

**Extensibility (non-normative):** The hierarchical encoding pattern generalizes beyond 6 words as measurement devices and positioning technologies improve: each additional word adds approximately 2 geohash characters of precision while preserving the prefix relationship with shorter phrases. A future revision MAY raise the conformance ceiling above 6 words; until then, the 1-6 word range defined above is authoritative.

# Wordlist Specification

## BIP-39 Wordlist (REQUIRED)

SayWhere uses the BIP-39 mnemonic wordlist {{BIP39}} as its standard wordlist. This provides significant advantages:

- **Size:** Exactly 2,048 words (11 bits) - perfect for encoding 2 geohash characters (10 bits) + 1 parity bit
- **Battle-tested:** Used by millions in cryptocurrency wallets since 2013
- **Multilingual:** Official wordlists in 9 languages
- **Widely distributed:** BIP-39 wordlists are embedded in countless applications and hardware devices worldwide, ensuring availability and consistency
- **Open source:** No licensing restrictions
- **Existing ecosystem:** Libraries available in all major languages

## Canonical Wordlist and Integrity

To guarantee interoperability, implementations MUST use a pinned wordlist
version rather than a moving repository reference. The canonical English
wordlist for SayWhere version 1.0.0 is the official BIP-39 `english.txt`,
which has the SHA-256 digest:

~~~~
2f5eed53a4727b4bf8880d8f3f199efc90e58503646d9ff8eff3a2ed3b24dbda
~~~~

Implementations MUST verify the SHA-256 digest of the loaded wordlist against
the value published for the wordlist version in use before encoding or decoding.
A mismatch MUST be treated as a fatal error. Conformance depends on these exact
wordlist bytes (identified by digest) and on the geohash algorithm specified in
{{geohash-appendix}}, not on any external URL; the {{BIP39}} and {{GEOHASH}}
citations are therefore informative retrieval pointers, and this document is
self-contained for implementation. Distributions of the JSON wordlist
file SHOULD carry their own published digest; the reference distribution of
`bip39-english.json` (SayWhere 1.0.0) has SHA-256
`fc26476d7c5320c19392f830476f3552d603ec396699312ef85aa0939d49a1f6`.

## Requirements

A compliant wordlist MUST satisfy these criteria:

1. **Size:** Exactly 2,048 words (index 0 to 2,047)
2. **Character Set:** Lowercase ASCII letters [a-z] only
3. **Length:** Each word 3-8 characters (BIP-39 standard)
4. **Uniqueness:** No duplicate words
5. **Ordering:** Stable ordering (indices never change within a version)
6. **Phonetic Distinctness:** First 4 letters must be unique (BIP-39 property)
7. **Family-Friendly:** No profanity or offensive terms

## File Format

Wordlists MUST be stored in JSON format:

~~~~json
{
  "version": "1.0.0",
  "language": "en",
  "description": "BIP-39 English wordlist for SayWhere",
  "created": "2025-10-10",
  "word_count": 2048,
  "source": "https://github.com/bitcoin/bips/tree/master/bip-0039",
  "license": "MIT",
  "words": [
    "abandon",
    "ability",
    "able",
    "...",
    "zoo"
  ]
}
~~~~

## Available Wordlists

BIP-39 provides wordlists in the following languages:

- English
- Spanish
- French
- Italian
- Japanese
- Korean
- Chinese (Simplified)
- Chinese (Traditional)
- Czech
- Portuguese

## Versioning

Wordlist versions MUST follow semantic versioning (MAJOR.MINOR.PATCH):

- **MAJOR:** Incompatible changes (words removed/reordered)
- **MINOR:** Backward-compatible additions
- **PATCH:** Bug fixes (typo corrections)

**Critical:** Encoding and decoding MUST use the same wordlist version.

# Encoding Algorithm

## Hierarchical Encoding

### Input Parameters

~~~~
latitude:     float  # -90.0 to 90.0 (degrees)
longitude:    float  # -180.0 to 180.0 (degrees)
max_precision: int   # 1-6 words (default: 3)
wordlist:     array  # Array of 2,048 words (BIP-39)

# Note: altitude is NOT encoded into the word phrase. It is carried as
# a separate OPTIONAL field of the URN form (Section "URN Format"),
# in metres by default; see Section "Altitude Support".
~~~~

### Algorithm Steps

**Step 1: Validate Input**

~~~~
IF latitude < -90.0 OR latitude > 90.0:
    RAISE ERROR "Invalid latitude"

IF longitude < -180.0 OR longitude > 180.0:
    RAISE ERROR "Invalid longitude"

IF max_precision < 1 OR max_precision > 6:
    RAISE ERROR "max_precision must be 1-6"

IF length(wordlist) != 2048:
    RAISE ERROR "Invalid wordlist size"
~~~~

**Step 2: Generate Full Geohash**

~~~~
# Each word encodes 2 geohash characters
geohash_chars = max_precision * 2
geohash = geohash_encode(latitude, longitude, geohash_chars)

# Example: (40.7128, -74.0060, 3 words) → 6 chars → "dr5reg"
~~~~

**Step 3: Chunk-Based Word Generation**

~~~~
FUNCTION geohash_to_word_indices_hierarchical(geohash, word_count):
    """
    Convert geohash to word indices using chunk-based encoding.

    KEY PROPERTIES:
    1. Each word encodes 2 geohash characters (10 bits)
    2. BIP-39 wordlist (2048 = 11 bits) gives 1 spare bit for parity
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
        char1_index = index_of(char1 in base32_alphabet)  # 0-31
        char2_index = index_of(char2 in base32_alphabet)  # 0-31

        chunk_value = (char1_index * 32) + char2_index  # 0-1023

        # Calculate simple parity checksum (1 bit)
        checksum_bit = popcount(chunk_value) MOD 2  # parity

        # Combine: (data << 1) | parity = 11-bit index
        word_index = (chunk_value << 1) | checksum_bit  # 0-2047

        word_indices.append(word_index)

    RETURN word_indices
END FUNCTION
~~~~

**Step 4: Build Hierarchical Phrases**

~~~~
phrases = []

FOR word_count FROM 1 TO max_precision:
    # Geohash prefix for this precision (2 chars per word)
    geohash_prefix = geohash[0 : word_count * 2]

    # Generate word indices for this precision level
    word_indices = geohash_to_word_indices_hierarchical(
        geohash_prefix, word_count)

    # Map indices to words
    words = [wordlist[idx] for idx in word_indices]

    # Join with dots
    phrase = join(words, ".")
    phrases.append(phrase)

RETURN phrases
~~~~

### Example Execution

Input: New York City (40.7128, -74.0060), max_precision = 3

~~~~
Geohash (6 chars): "dr5reg"

# Word 1: Encodes "dr" (chars 0-1)
chunk_1 = "dr"
char1_index = 12 (d), char2_index = 23 (r)
chunk_value_1 = 12 * 32 + 23 = 407
checksum_1 = popcount(407) % 2 = 6 % 2 = 0
word_index_1 = (407 << 1) | 0 = 814
→ wordlist[814] = "grape"

Phrase 1: "grape"  # ~900km region

# Word 2: Encodes "5r" (chars 2-3)
chunk_2 = "5r"
char1_index = 5 (5), char2_index = 23 (r)
chunk_value_2 = 5 * 32 + 23 = 183
checksum_2 = popcount(183) % 2 = 6 % 2 = 0
word_index_2 = (183 << 1) | 0 = 366
→ wordlist[366] = "column"

Phrase 2: "grape.column"  # ~28km city

# Word 3: Encodes "eg" (chars 4-5)
chunk_3 = "eg"
char1_index = 13 (e), char2_index = 15 (g)
chunk_value_3 = 13 * 32 + 15 = 431
checksum_3 = popcount(431) % 2 = 7 % 2 = 1
word_index_3 = (431 << 1) | 1 = 863
→ wordlist[863] = "hip"

Phrase 3: "grape.column.hip"  # ~900m neighborhood

Output:
[
    "grape",                  # ~900km region
    "grape.column",           # ~28km city
    "grape.column.hip"        # ~900m neighborhood
]
~~~~

**Prefix Guarantee:** Each phrase is a proper prefix of all subsequent phrases. This ensures true spatial hierarchy where shorter phrases represent areas that contain all locations with longer matching prefixes.

# Decoding Algorithm {#decoding-algorithm}

## Hierarchical Decoding (RECOMMENDED)

### Input Parameters

~~~~
phrase:   string  # "word1.word2.word3..." (variable length)
wordlist: array   # BIP-39 wordlist (2,048 words)
~~~~

### Algorithm Steps

**Step 1: Parse Phrase and Separate Terminal Checksum**

The terminal checksum (if present) MUST be detected and removed **before** the
location-word count is validated. Otherwise a fully-validated 6-word phrase
(6 location words + 1 checksum word = 7 tokens) would be wrongly rejected.

~~~~
tokens = split(phrase, ".")

# Detect and strip an optional terminal checksum word. Checksum words
# are disjoint from BIP-39, so this trailing-word test is unambiguous.
checksum_word = NULL
IF length(tokens) >= 2 AND tokens[last] IN CHECKSUM_32:
    checksum_word = tokens[last]
    words = tokens[0 : length(tokens) - 1]   # location words only
ELSE:
    words = tokens

word_count = length(words)

# The 1-6 limit applies to LOCATION words (checksum already removed).
IF word_count < 1 OR word_count > 6:
    RAISE ERROR "Bad phrase length: must be 1-6 location words"

FOR each word IN words:
    IF NOT is_lowercase_alphabetic(word):
        RAISE ERROR "Invalid word format"
    IF length(word) < 3 OR length(word) > 8:
        RAISE ERROR "Word length out of BIP-39 range"
~~~~

**Step 2: Decode Each Word with Checksum Validation**

~~~~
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
~~~~

**Step 3: Reconstruct Geohash**

~~~~
geohash = ""

FOR each word IN words:
    chunk = decode_word_with_checksum(word, wordlist)
    geohash = geohash + chunk

# Example: ["grape", "column", "hip"] → "dr" + "5r" + "eg" → "dr5reg"
~~~~

**Step 4: Decode Geohash to Coordinates**

~~~~
(latitude, longitude, lat_error, lon_error) = geohash_decode(geohash)

# Standard geohash decoding algorithm
# Returns center point and error bounds
~~~~

**Step 5: Return Result**

~~~~
RETURN {
    "coordinates": {
        "latitude": latitude,
        "longitude": longitude
    },
    "bounds": {
        "latitude":  {"min": lat - lat_err, "max": lat + lat_err},
        "longitude": {"min": lon - lon_err, "max": lon + lon_err}
    },
    "precision_level": word_count,
    "geohash": geohash
}
~~~~

# Hierarchical Properties

## Prefix Relationships

SayWhere hierarchical phrases exhibit true spatial prefix relationships:

~~~~
grape                     # contains all "grape.*"
grape.column              # contains all "grape.column.*"
grape.column.hip          # contains all "grape.column.hip.*"
grape.column.hip.thought  # contains all "grape.column.hip.thought.*"
~~~~

**Mathematical Property:** If phrase A is a prefix of phrase B, then the spatial area of A contains the spatial area of B.

## Spatial Containment

**Containment Guarantee:** Any location encoded as "grape.column.hip.thought.pull" will always be contained within the spatial bounds of:

- "grape.column.hip.thought" (more precise)
- "grape.column.hip" (less precise)
- "grape.column" (even less precise)
- "grape" (least precise)

## Use Cases

### Progressive Disclosure

~~~~
"Meet me in tokyo"                    # City-level
"Meet me in shibuya.tokyo"           # District-level
"Meet me at station.shibuya.tokyo"   # Building-level
~~~~

### Search and Filtering

~~~~sql
-- Find all locations in a neighborhood
SELECT * FROM locations WHERE phrase LIKE 'downtown.seattle.%'

-- Find all locations in a city
SELECT * FROM locations WHERE phrase LIKE 'seattle.%'
~~~~

# Checksum Computation {#checksum-computation}

## Design Philosophy

SayWhere uses per-word parity checksums for error detection. Each word contains a built-in 1-bit parity checksum in its LSB. This provides error detection while maintaining hierarchical prefix relationships.

## Per-Word Parity Checksum

### Purpose

Built-in per-word validation that:

1. Detects single-bit errors in each word independently
2. Maintains hierarchical prefix relationships
3. Requires no additional checksum words
4. Works for phrases of any length (1-6 words)

### Algorithm

Each word in the BIP-39 wordlist (2,048 words = 11 bits) encodes:

- **10 bits:** Geohash chunk data (2 base32 characters)
- **1 bit:** Parity checksum (LSB)

~~~~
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
~~~~

### Properties

- **Error Detection:** Detects any odd number of bit flips in the 11-bit word index
- **Probability:** 50% chance of detecting an even number of bit flips
- **No False Positives:** Valid words always pass parity check
- **Zero Overhead:** No additional words required
- **Prefix Preserving:** Shorter phrases remain valid prefixes

**Realistic error model:** Because parity is the LSB of the index, exactly half
of the 2,048 BIP-39 words (1,024 of them) are valid SayWhere location words for
any given chunk; the other half fail parity. Consequently, if one location word
is replaced by an unrelated but valid BIP-39 word (the typical verbal or
transcription error, e.g. "grape" misheard as "grace"), per-word parity detects
it only about 50% of the time. Per-word parity is therefore a cheap first
filter, not a substitute for the terminal checksum. Substitution, omission, and
transposition errors are the job of the optional terminal checksum
(see "Optional Terminal Checksum").

## Optional Terminal Checksum

### Purpose

An optional terminal checksum word MAY be appended to any phrase to provide phrase-level error detection for transmission errors. The terminal checksum:

1. Uses a distinct 32-word vocabulary (auto-detectable)
2. Validates the entire phrase (word substitution, omission, transposition)
3. Provides near-uniform distribution for optimal error detection
4. Complements per-word LSB parity for two-layer error detection

### Checksum Wordlist

The terminal checksum uses a 32-word vocabulary distinct from the BIP-39 location wordlist:

~~~~
# Colors (indices 0-15)
jade, amber, khaki, teal, ruby, mint, azure, onyx,
saffron, white, gray, slate, pewter, lilac, fawn, beige

# Animals (indices 16-31)
bear, swan, emu, robin, jay, lark, moose, newt,
otter, owl, quail, seal, gecko, puffin, toad, wren
~~~~

These words are:
- **Distinct**: Never overlap with the BIP-39 location words
- **Memorable**: Colors and animals are universally understood
- **Phonetically clear**: Easy to communicate verbally over radio/phone

**Language independence:** The terminal checksum vocabulary is the **same 32
English words above regardless of the location-word language**. This keeps the
checksum auto-detection rule simple and uniform across languages, and is what
the reference implementation does (a single `CHECKSUM_32` table). A localized
checksum vocabulary is NOT defined by this document.

**Disjointness requirement (normative):** Auto-detection (Step 1 of decoding)
relies on the final token being a location word XOR a checksum word. The
checksum vocabulary therefore MUST be disjoint from every supported BIP-39
location wordlist under BOTH of the following rules:

1. **Exact match:** no checksum word equals any location word.
2. **BIP-39 four-letter identity:** BIP-39 identifies a word by its first four
   letters, so no checksum word may share its first four letters with any
   location word. (Without this rule, "crow" and "crowd", or "stork" and
   "story", are indistinguishable to a BIP-39 decoder.)

The 32-word vocabulary in this document has been verified to satisfy both rules
against all ten official BIP-39 wordlists (English, Spanish, French, Italian,
Czech, Portuguese, Japanese, Korean, Chinese Simplified, and Chinese
Traditional); the four-letter rule is applied to the six Latin-script lists,
and exact disjointness to all ten. An implementation that adds support for any
other location wordlist MUST re-verify both rules against it and MUST NOT use
terminal checksums with a wordlist that violates either, until the checksum
vocabulary is amended to restore disjointness.

### CRC-8 Algorithm

For systems with computational capability (phones, computers, calculators), use CRC-8 for optimal error detection:

~~~~
FUNCTION compute_terminal_checksum_crc8(location_words, wordlist):
    """
    Compute CRC-8 based terminal checksum.
    Provides uniform distribution across all 32 checksum words.

    Uses CRC-8-CCITT: polynomial 0x07, initial value 0xFF.
    Computes CRC over 11-bit word indices for optimal uniformity.
    """
    # Step 1: Get word indices from wordlist
    indices = []
    FOR word IN location_words:
        index = FIND_INDEX(word IN wordlist)  # 0-2047 (11 bits)
        indices.APPEND(index)
    END FOR

    # Step 2: Pack 11-bit indices into byte array
    num_bits = LENGTH(indices) * 11
    num_bytes = CEILING(num_bits / 8)
    bytes = ALLOCATE_BYTES(num_bytes)

    bit_position = 0
    FOR index IN indices:
        # Write 11 bits of index into byte array
        FOR bit FROM 0 TO 10:
            bit_value = (index >> (10 - bit)) AND 1
            byte_index = bit_position / 8  # Integer division
            bit_in_byte = bit_position MOD 8
            bytes[byte_index] |= (bit_value << (7 - bit_in_byte))
            bit_position = bit_position + 1
        END FOR
    END FOR

    # Step 3: Compute CRC-8 using lookup table
    crc = 0xFF  # Initial value
    FOR byte IN bytes:
        index = crc XOR byte
        crc = CRC8_TABLE[index]
    END FOR

    # Step 4: Map to checksum word
    checksum_index = crc MOD 32

    RETURN CHECKSUM_32[checksum_index]
END FUNCTION
~~~~

The CRC-8 lookup table (256 bytes) is provided in the reference implementation.

**Effective strength:** The full 8-bit CRC-8 is computed for good mixing, but
only the low 5 bits are retained (`crc MOD 32`) so the result selects one of the
32 checksum words. The terminal checksum therefore provides **5 effective bits**,
i.e. a 1-in-32 (~3.1%) residual false-negative rate, not full 8-bit strength.
This is an error-detection mechanism, not an integrity or authentication
mechanism (see {{security-considerations}}).

**Properties:**
- **Distribution:** Near-uniform across the 32 words (sampled chi-square statistics over 32 bins fall well below the ~44.3 rejection threshold at 31 degrees of freedom; the exact value varies by sample)
- **Residual error rate:** ~1 in 32 (~3.1%) undetected for random corruption
- **Computation:** Fast with a 256-entry lookup table (~1 operation per byte)
- **Implementation:** Available in all programming languages

**Key Insight:** Computing the CRC over the 11-bit word indices rather than over the phrase string eliminates structural biases from dots and letter frequencies, giving a near-uniform spread of the 5 retained bits across the 32 checksum words.

### Examples

**Example 1: New York City**
~~~~
Location: "grape.column.hip"

CRC-8 Calculation:
  Word indices: [814, 366, 863]
  Bit length:   3 words x 11 bits = 33 bits -> 5 bytes
  Packed bytes: [0x65, 0xC5, 0xB9, 0xAF, 0x80]
  CRC-8 (polynomial 0x07, init 0xFF): 0x1E
  Checksum index: 0x1E % 32 = 30
  Checksum: CHECKSUM_32[30] = "toad"

Result: "grape.column.hip.toad"
~~~~

**Example 2: London**
~~~~
Location: "kit.puzzle"

CRC-8 Calculation:
  Word indices: [983, 1399]
  Bit length:   2 words x 11 bits = 22 bits -> 3 bytes
  Packed bytes: [0x7A, 0xF5, 0xDC]
  CRC-8 (polynomial 0x07, init 0xFF): 0x84
  Checksum index: 0x84 % 32 = 4
  Checksum: CHECKSUM_32[4] = "ruby"

Result: "kit.puzzle.ruby"
~~~~

### Encoding with Terminal Checksum

To create a validated phrase:

~~~~
FUNCTION encode_with_checksum(latitude, longitude, num_words):
    # Standard hierarchical encoding
    location_words = encode_location(latitude, longitude, num_words)

    # Compute terminal checksum
    checksum_word = compute_terminal_checksum(location_words)

    # Append checksum
    RETURN location_words + [checksum_word]
END FUNCTION
~~~~

### Decoding with Checksum Detection

Decoders MUST automatically detect and validate terminal checksums:

~~~~
FUNCTION decode_with_checksum_detection(phrase):
    words = SPLIT(phrase, ".")

    IF LENGTH(words) < 2:
        # No checksum possible
        RETURN decode_location(words), checksum_valid=FALSE
    END IF

    last_word = words[LENGTH(words) - 1]

    # Check if last word is from checksum vocabulary
    IF last_word IN CHECKSUM_32:
        # Treat as checksum
        location_words = words[0 : LENGTH(words) - 1]
        provided_checksum = last_word

        # Compute expected checksum
        expected_checksum = compute_terminal_checksum(location_words)

        # Validate
        IF provided_checksum == expected_checksum:
            coordinates = decode_location(location_words)
            RETURN coordinates, checksum_valid=TRUE
        ELSE:
            RAISE ERROR "Terminal checksum validation failed"
        END IF
    ELSE:
        # All words are location words
        coordinates = decode_location(words)
        RETURN coordinates, checksum_valid=FALSE
    END IF
END FUNCTION
~~~~

### Error Detection Capabilities

The terminal checksum detects:

- **Word substitution**: "grape" misheard as "grace"
- **Word omission**: "grape.column.hip" → "grape.hip"
- **Word transposition**: "grape.column" → "column.grape"
- **Word addition**: Unintended extra words

**Detection Rate**: 5-bit checksum provides ~97% detection of transmission errors (1/32 false negative rate).

### Two-Layer Error Detection

Terminal checksum and per-word LSB parity work together:

| Layer | Scope | Detects | When Checked |
|-------|-------|---------|--------------|
| LSB Parity | Per-word | Bit corruption in individual words | During word decode |
| Terminal Checksum | Whole phrase | Wrong word, order, omissions | After all words decoded |

**Example: Error caught by terminal checksum**
~~~~
Sent: "grape.column.hip.toad"
Received: "grape.color.hip.toad" (column → color)

# LSB parity passes (both valid BIP-39 words)
# Terminal checksum fails:
expected = crc8_checksum(["grape", "color", "hip"]) -> "ruby"
received = "toad"
# Error detected! ✗ ("ruby" != "toad")
~~~~

### Two Checksum Methods (canonical vs. manual)

A terminal checksum word MAY be produced by either of two methods:

1. **CRC-8 (canonical, RECOMMENDED):** the algorithm above. Encoders with a
   computer or calculator SHOULD use it.
2. **Additive (manual fallback):** the hand-computable method on the field card
   below, for use without a device.

The two methods generally select **different** checksum words for the same
location, so a conformant **validator MUST accept either** — it computes both the
CRC-8 and the additive checksum for the received location words and treats the
phrase as valid if the supplied checksum word equals **either** result. This
matches the reference `validate-terminal-checksum`, which returns `crc8-valid`,
`simple-valid`, or `invalid`. The generator's choice of method does not need to
be signaled in the phrase.

### Field Verification (manual additive checksum)

The additive checksum sums the letter values of every letter in every location
word, modulo 32. It is hand-computable with the printed reference card below and
matches the reference `compute-terminal-checksum-simple`.

~~~~
SAYWHERE ADDITIVE CHECKSUM CARD

STEP 1: Letter values
        a=1  b=2  c=3  d=4  e=5  f=6  g=7  h=8  i=9
        j=10 k=11 l=12 m=13 n=14 o=15 p=16 q=17 r=18
        s=19 t=20 u=21 v=22 w=23 x=24 y=25 z=26
STEP 2: For each LOCATION word, add the values of all its letters
STEP 3: Add those word-sums together
STEP 4: Divide the total by 32
STEP 5: The remainder (0-31) is the checksum index; look it up

   0 jade      8 saffron  16 bear    24 otter
   1 amber     9 white    17 swan    25 owl
   2 khaki    10 gray     18 emu     26 quail
   3 teal     11 slate    19 robin   27 seal
   4 ruby     12 pewter   20 jay     28 gecko
   5 mint     13 lilac    21 lark    29 puffin
   6 azure    14 fawn     22 moose   30 toad
   7 onyx     15 beige    23 newt    31 wren
~~~~

**Worked example ("grape.column.hip"):**

~~~~
grape  : g7 + r18 + a1 + p16 + e5            = 47
column : c3 + o15 + l12 + u21 + m13 + n14    = 78
hip    : h8 + i9 + p16                       = 33
total  = 47 + 78 + 33                        = 158
index  = 158 MOD 32                          = 30  -> "toad"
~~~~

(For this particular location the additive and CRC-8 methods happen to agree on
"toad"; in general they differ, which is why validators accept either.)

### Use Cases

**Emergency Response**
~~~~
Hiker (over radio): "My location is grape column hip toad"
Dispatcher: *validates checksum*
System: ✓ Checksum valid - location confirmed
Dispatcher: "Coordinates confirmed, dispatching rescue team"
~~~~

**Error Detection**
~~~~
Sent: "grape.column.hip.toad"
Received: "grape.hip.toad" (word dropped)

System calculates:
  Expected: compute_terminal_checksum_crc8(["grape", "hip"]) → "owl"
  Received: "toad"
  ✗ Mismatch - transmission error detected

Response: "Please repeat location, checksum error detected"
~~~~

# Altitude Support {#altitude-support}

## Representation

The OPTIONAL altitude component records vertical position carried in the URN
form (it is NOT encoded into the word phrase). It is expressed in **metres above
the WGS-84 ellipsoid**, following the convention of the `geo` URI scheme
{{RFC5870}} and GeoJSON {{RFC7946}}, both of which fix altitude to metres on the
WGS-84 datum. Using a single, universally understood unit keeps a SayWhere URN
self-describing and deterministically resolvable, and keeps it consistent with
the `geo:` URIs SayWhere applications already emit.

The value is a signed decimal number with an OPTIONAL fractional part of up to
two digits for sub-metre precision:

~~~~
urn:saywhere:en:grape.column.hip.toad:60      # 60 m above the ellipsoid
urn:saywhere:en:grape.column.hip.toad:60.5    # 60.5 m
urn:saywhere:en:grape.column.hip.toad:-15     # 15 m below
~~~~

This document deliberately defines no alternative altitude units. The geo
ecosystem ({{RFC5870}}, {{RFC7946}}) standardised on metres precisely to avoid
the ambiguity and lossy conversions that a multi-unit identifier would
introduce; SayWhere follows that choice. Applications needing other units (e.g.
feet or flight levels for aviation) convert at their boundary and present them in
their own UI, but the value on the wire is always metres.

## Vertical Datum

Altitude is height above the **WGS-84 ellipsoid**, consistent with the GPS and
geohash horizontal frame and with {{RFC5870}}. Applications that operate in
mean-sea-level / geoid heights MUST convert to and from ellipsoidal height at
their boundary; the value on the wire is always ellipsoidal height.

## Range

The altitude value MUST lie within [-30000, +30000] metres (matching the input
validation in the reference implementation). Values outside this range MUST be
rejected.

## Canonical Form

A metre value is written without a leading "+" and without a trailing ".0"; an
all-zero altitude SHOULD be omitted rather than written as `:0`.

## Application Quantization (non-normative)

Applications MAY quantize altitude for their own display or storage — a building
app to floor heights, an aircraft app to flight levels — but such rounding is an
application concern applied to the metre value and is NOT baked into the
identifier:

| Use case      | Application view | Wire value (metres) |
|---------------|------------------|---------------------|
| Buildings     | ~floor 20        | `:60`               |
| Drones        | 60 m             | `:60`               |
| Aircraft      | ~FL060           | `:1829`             |
| Mining/caves  | -50 m            | `:-50`              |
{: #altitude-steps title="Application Quantization Examples (non-normative)"}

# URN Format {#urn-format}

## Specification

SayWhere defines a canonical URN format ({{!RFC8141}} compliant):

~~~~
urn:saywhere:{lang}:{word1}.{word2}...{wordN}[.{checksum}][:{altitude}]
~~~~

## Components

- `urn:saywhere` - Namespace identifier (fixed)
- `{language}` - Language tag (BCP 47): a 2-letter ISO 639-1 code, optionally
  with a script subtag for languages that need it, e.g. `en`, `es`, `fr`, `it`,
  `ja`, `ko`, `cs`, `pt`, `zh-hans`, `zh-hant`. A bare ISO 639-1 code cannot
  distinguish Simplified from Traditional Chinese, so the script subtag is
  REQUIRED for those.
- `{word1}.{word2}.…` - One to six BIP-39 location words
- `{checksum}` - OPTIONAL terminal checksum word (from the 32-word vocabulary)
- `{altitude}` - OPTIONAL signed altitude in metres above the WGS-84 ellipsoid
  (with an OPTIONAL two-digit fraction), per {{RFC5870}}. See
  {{altitude-support}}.

The terminal checksum, when present, MUST be from the 32-word checksum
vocabulary, which is disjoint from the location wordlist. This is what lets a
parser decide whether the final word of a phrase is a location word or the
terminal checksum.

## Examples

~~~~
# Without terminal checksum
urn:saywhere:en:grape.column.hip

# With terminal checksum
urn:saywhere:en:grape.column.hip.toad

# With altitude: 60 metres above the WGS-84 ellipsoid
urn:saywhere:en:grape.column.hip.toad:60

# Sub-metre precision: 60.5 metres
urn:saywhere:en:grape.column.hip.toad:60.5

# Underground: 15 metres below the ellipsoid
urn:saywhere:en:grape.column.hip.toad:-15

# Spanish location words (no checksum)
urn:saywhere:es:manzana.montana.atardecer

# French location words (no checksum) with altitude 15 m
urn:saywhere:fr:pomme.montagne.coucher:15
~~~~

The checksum vocabulary is language-independent (the 32 English color/animal
words). A non-English phrase that carries a terminal checksum therefore appends
one of those same English words; it is NOT translated. Localized checksum
examples are omitted here because they require the corresponding BIP-39 language
wordlist to compute and to verify disjointness (see "Optional Terminal
Checksum").

## Parsing Grammar (ABNF)

~~~~abnf
saywhere-urn = "urn:saywhere:" language ":" phrase [":" altitude]

; language: ISO 639-1, optional script subtag, e.g. en, es, zh-hans
language     = 2lower [ "-" 4lower ]

; phrase: 1 to 6 location words, optional trailing checksum word
phrase       = location *5( "." location ) [ "." checksum ]
location     = 3*8lower            ; a BIP-39 word
checksum     = 3*8lower            ; a terminal checksum word

; altitude: signed metres above the WGS-84 ellipsoid (RFC 5870).
; Value MUST be within [-30000, 30000].
altitude     = [ "-" ] 1*5DIGIT [ "." 1*2DIGIT ]

lower        = %x61-7A             ; lowercase a-z
DIGIT        = %x30-39             ; 0-9
~~~~

The grammar deliberately cannot distinguish `location` from `checksum`
syntactically (both are 3-8 lowercase letters). The distinction is **semantic**:
a `checksum` is a member of the 32-word checksum vocabulary, which is disjoint
from every supported BIP-39 wordlist. A parser therefore treats a trailing word
as the terminal checksum if and only if it belongs to that vocabulary. The
`altitude` value is signed metres above the WGS-84 ellipsoid (see
{{altitude-support}}) and MUST be within [-30000, 30000]; values outside that
range MUST be rejected. URN comparison is case-insensitive per the IANA
registration; the canonical form is lowercase.

# Security Considerations {#security-considerations}

This section follows the guidelines in {{RFC3552}} for security considerations in protocol specifications.

## Privacy and Location Disclosure

SayWhere phrases encode precise geographic locations and can reveal sensitive information about individuals' whereabouts. Privacy considerations include:

- **Data Minimization**: Implementations SHOULD NOT log or store phrases without explicit user consent
- **User Awareness**: Users SHOULD be warned that phrases reveal precise physical locations that persist over time
- **Sharing Controls**: Applications SHOULD implement access controls before transmitting or displaying location phrases
- **Hierarchical Disclosure**: Applications can leverage hierarchical phrases to enable progressive disclosure, sharing only the precision level necessary for the use case
- **Pervasive Monitoring**: Per {{RFC7258}}, implementations should consider that location data transmission may be subject to pervasive monitoring attacks

Location phrases shared in public forums, radio communications, or other non-confidential channels should be considered public information accessible to any party.

## Checksums Are Not Security

SayWhere provides two layers of error detection (per-word LSB parity and optional terminal checksum), but neither provides security:

- **No Authentication**: Checksums do NOT provide cryptographic authentication or integrity protection
- **Accidental Errors Only**: Checksums ONLY detect accidental transmission/transcription errors, not deliberate tampering
- **Not Security Critical**: Do not rely on checksums for security-critical applications requiring authenticated location data
- **Malicious Modification**: An attacker can easily generate valid phrases with correct checksums for arbitrary locations
- **Limited Entropy**: Terminal checksum uses only 5 bits (32 values), providing ~3% false negative rate

The terminal checksum is designed for **error detection** (communication integrity), not **security** (adversarial protection).

Applications requiring authenticated location assertions should implement additional cryptographic signatures or message authentication codes.

## Wordlist Integrity

Implementations depend on wordlist consistency for correct operation:

- **Verification Required**: Implementations MUST verify wordlist integrity using cryptographic checksums (SHA-256 or better recommended)
- **Corruption Impact**: Corrupted or modified wordlists produce incorrect encodings that may place users in unintended or dangerous locations
- **Supply Chain Security**: Consider signing wordlist files for distribution and verifying signatures before use
- **Version Control**: Implementations should verify the wordlist version matches the expected version for the encoding/decoding operation

A compromised wordlist could enable man-in-the-middle attacks where locations are systematically mistranslated.

## Resource Exhaustion

Implementations should protect against resource exhaustion:

- **Rate Limiting**: Implementations SHOULD rate-limit encoding/decoding operations, particularly in network-facing services
- **Batch Size Limits**: Batch operations SHOULD enforce maximum size limits to prevent memory exhaustion
- **Early Validation**: Invalid input SHOULD be rejected early in processing to avoid expensive computation

## Intellectual Property Considerations

The authors are aware of proprietary word-based geocoding systems, including
methods patented by What3Words Limited (for example WO2014170646A1, priority
2013-04-19, and related national patents). This section is an informational
disclosure under RFC 8179. It is not legal advice and makes no assertion about
the validity, scope, or applicability of any third-party right.

SayWhere is built on prior art that predates those filings -- geohash spatial
indexing (Niemeyer, 2008) -- combined with the openly published BIP-39 wordlist
(2013). Its encoding pipeline (coordinates -> geohash string -> independent
2-character chunks -> words) differs from the cell-grid / single-integer /
shuffle methods described in the known patents, most visibly in that SayWhere is
hierarchical and variable-length (1-6 words, prefix-preserving) rather than
fixed-length with deliberate spatial dispersion:

| Element of known claims | In SayWhere? | SayWhere's approach |
|-------------------------|--------------|---------------------|
| Cell-grid calculation | No | Standard geohash (2008) |
| Single integer value n | No | Geohash string (spatial index) |
| Shuffling / linear congruence | No | Direct chunk encoding |
| Fixed N-word output | No | Variable 1-6 words |
| Non-hierarchical dispersion | No | Hierarchical, prefix-preserving |

This document also serves as a **defensive publication** of that combination
(geohash indexing + BIP-39 encoding + hierarchical variable-length phrases with
prefix preservation + per-word parity and an optional terminal checksum). The
reference implementation is released under the GNU GPL v3.

Implementers deploying SayWhere commercially in jurisdictions where word-based
geocoding patents exist SHOULD obtain their own freedom-to-operate analysis from
qualified patent counsel. Per RFC 8179, the IETF takes no position on the
validity or applicability of any claimed intellectual property right.

# IANA Considerations

This section follows the guidelines in {{RFC8126}} for IANA considerations sections.

This document requests the registration of the "saywhere" URN namespace in the "Uniform Resource Names (URN) Namespaces" registry, in accordance with the procedures defined in {{RFC8141}}.


Per {{RFC8141}} Section 6, the following registration template is provided:

Namespace Identifier:
: saywhere

Version:
: 1

Date:
: 2026-06-20

Declared registrant:
: SayWhere Contributors
: Anuna Research Pty Ltd
: Email: contact@saywhere.org
: URI: https://codeberg.org/anuna/saywhere

Declaration of syntactic structure:
: See {{urn-format}} of this document

Relevant ancillary documentation:
: This document serves as the specification for the saywhere URN namespace

Identifier uniqueness considerations:
: Uniqueness is guaranteed by the deterministic encoding algorithm specified in this document. Each combination of geographic coordinate (latitude, longitude), wordlist language, and OPTIONAL altitude field produces a unique URN at a given precision.

Identifier persistence considerations:
: SayWhere URNs remain valid and decodable as long as the corresponding wordlist version is available. Wordlists follow semantic versioning and are maintained in public repositories for long-term availability.

Process of identifier assignment:
: SayWhere URNs are not centrally assigned. Any party can generate a valid SayWhere URN by applying the deterministic encoding algorithm specified in this document to geographic coordinates.

Process for identifier resolution:
: SayWhere URNs are decoded to geographic coordinates using the deterministic decoding algorithm specified in {{decoding-algorithm}} of this document. Resolution requires access to the appropriate wordlist version.

Rules for Lexical Equivalence:
: Two SayWhere URNs are lexically equivalent if and only if they are identical after Unicode normalization (NFC) and case normalization (lowercase). The comparison is case-insensitive and performed on Unicode-normalized strings.

Conformance with URN Syntax:
: SayWhere URNs conform to the URN syntax specified in {{RFC8141}}. The syntax is formally defined using ABNF in {{urn-format}} of this document.

Validation mechanism:
: Validation consists of: (1) syntax validation per the ABNF grammar, (2) verification that each location word exists in the specified language wordlist, (3) validation of per-word LSB parity checksums, and (4) if present, validation of the terminal checksum word as specified in {{checksum-computation}}.

Scope:
: Global

This document defines no other IANA registries. In particular, altitude uses
metres on the WGS-84 datum per {{RFC5870}}, so no units registry is required.

# Implementation Guidance

## Performance Optimization

**In-Memory Wordlist:**

~~~~
# Load wordlist(s) once at startup
wordlist = load_wordlist("saywhere-en-v1.0.0.json")

# Create bidirectional lookup dictionaries
word_to_index = {}
index_to_word = {}

FOR index, word IN wordlist:
    word_to_index[word] = index
    index_to_word[index] = word

# Use for O(1) lookups during encoding/decoding
~~~~

## Testing Requirements

Implementations MUST pass:

1. All test vectors in {{appendix-test-vectors}}
2. Roundtrip tests (encode → decode → verify coordinates match)
3. Per-word LSB parity validation tests
4. Terminal checksum validation tests (detection and validation)
5. Error handling tests (both parity and checksum errors)
6. Boundary condition tests (poles, dateline, altitude extremes)
7. Altitude round-trip tests (metres, including sub-metre and negative values)
8. Checksum error detection tests (substitution, omission, transposition)

## Reference Implementation

A reference implementation in Scheme (Guile) is available for testing and validation purposes. This implementation is provided as an example and is not required for conformance:

- Repository: <https://codeberg.org/anuna/saywhere>
- License: GNU GPL v3

Implementations in other languages that pass the test vectors in {{appendix-test-vectors}} are considered conformant.

## Web Application Demo

An interactive web application is available for exploring SayWhere encoding and decoding:

- Demo: <https://saywhere.org/grape/column/hip>

In the demo's URL path, `/` separates words purely as a routing convenience; the
canonical phrase separator in this specification is the dot (`.`), e.g.
`grape.column.hip`.

The demo allows users to:

- Visualize hierarchical phrase resolution on an interactive map
- Encode coordinates to word phrases
- Decode word phrases to geographic locations
- Explore the spatial containment relationships between different precision levels
- Test error detection capabilities

--- back

# Geohash Algorithm Details {#geohash-appendix}

## Encoding Pseudocode

~~~~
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
~~~~

# Test Vectors {#appendix-test-vectors}

## Hierarchical Encoding Test Cases

### Test Case 1: New York City

~~~~
Input:
  latitude: 40.7128
  longitude: -74.0060
  max_precision: 3
  wordlist_version: "1.0.0"

Expected Output (Hierarchical):
  geohash: "dr5reg"
  phrases: [
    "grape",
    "grape.column",
    "grape.column.hip"
  ]

Verification:
  - Each phrase is a prefix of the next phrase ✓
  - Decoding "grape.column" returns coordinates within NYC metro area ✓
  - Decoding "grape.column.hip" returns precise location ✓
~~~~

### Test Case 2: London

~~~~
Input:
  latitude: 51.5074
  longitude: -0.1278
  max_precision: 4
  wordlist_version: "1.0.0"

Expected Output:
  geohash: "gcpvj0du"
  phrases: [
    "kit",
    "kit.puzzle",
    "kit.puzzle.marine",
    "kit.puzzle.marine.grit"
  ]

Prefix Tests:
  - "kit" contains all locations starting with "kit.*" ✓
  - "kit.puzzle" ⊂ "kit" ✓
  - "kit.puzzle.marine" ⊂ "kit.puzzle" ✓
~~~~

### Test Case 3: Equator Crossing

~~~~
Input:
  latitude: 0.0
  longitude: 0.0
  max_precision: 3
  wordlist_version: "1.0.0"

Expected Output:
  geohash: "7zzzzz"
  phrases: [
    "divert",
    "divert.zone",
    "divert.zone.zone"
  ]

Note: Tests edge case at equator and prime meridian
~~~~

### Test Case 4: With Terminal Checksum

~~~~
Input:
  latitude: 40.7128
  longitude: -74.0060
  num_words: 3
  include_checksum: true

Expected Output:
  location_phrase: "grape.column.hip"

  Checksum calculation (CRC-8):
    Word indices: [814, 366, 863]
    Bit length:   3 x 11 = 33 bits -> 5 bytes
    Packed bytes: [0x65, 0xC5, 0xB9, 0xAF, 0x80]
    CRC-8 (polynomial 0x07, init 0xFF): 0x1E
    Checksum index: 0x1E % 32 = 30
    Checksum: "toad"

  Full phrase: "grape.column.hip.toad"

Validation:
  - Decoding detects "toad" is from checksum vocabulary ✓
  - Computes CRC-8 checksum for ["grape", "column", "hip"] → "toad" ✓
  - Checksum validates, returns coordinates with checksum_valid=true ✓

Error Detection Test:
  Corrupted: "grape.color.hip.toad" (column->color)
  Expected CRC-8 for ["grape","color","hip"] -> "ruby" != "toad"
  Validation fails, error detected ✓
~~~~

### Test Case 5: Boundary Coordinates

These vectors pin the geohash tie-break rule (strict greater-than, on-midpoint
to the lower half) from {{geohash-appendix}}. All are precision 3 (6 geohash
characters). Generated from the reference implementation.

~~~~
(  0.0,    0.0)  geohash "7zzzzz"  ->  divert.zone.zone
(-90.0,    0.0)  geohash "5bpbpb"  ->  clever.primary.primary
( 90.0,    0.0)  geohash "gzzzzz"  ->  lend.zone.zone
(  0.0,  180.0)  geohash "rzzzzz"  ->  say.zone.zone
(  0.0, -180.0)  geohash "2pbpbp"  ->  best.fever.fever
~~~~

# Acknowledgments
{:numbered="false"}

The SayWhere system uses the geohash algorithm {{GEOHASH}} created by Gustavo Niemeyer and the BIP-39 wordlist {{BIP39}} developed by the Bitcoin community. The altitude component was inspired by the GeoWords {{GEOWORDS}} implementation by mfrank. We thank these contributors for their foundational work.

Special thanks to the open-source community for feedback and testing of the SayWhere implementation.
