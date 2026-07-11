---
stand_alone: true
v: 3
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
date: 2026-07-10
author:
  - name: Hugo O'Connor
    org: Anuna Research Pty Ltd
    email: hugo@anuna.io
    uri: https://codeberg.org/anuna/saywhere
    country: Australia

normative:
  BIP39:
    title: "BIP 0039: Mnemonic code for generating deterministic keys"
    author:
      - name: Marek Palatinus
      - name: Pavol Rusnak
      - name: Aaron Voisine
      - name: Sean Bowe
    date: 2013-09
    target: https://github.com/bitcoin/bips/blob/c021a5f51ae9d3e71a41eac3dda6dc060fead35d/bip-0039.mediawiki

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

  RFC8179:
    title: "Intellectual Property Rights in IETF Technology"
    author:
      - name: S. Bradner
      - name: J. Contreras
    date: 2017-05
    seriesinfo:
      RFC: 8179
      BCP: 79
    target: https://www.rfc-editor.org/info/rfc8179

  GEOWORDS:
    title: "GeoWords"
    author:
      - name: mfrank
    target: https://mfrank.codeberg.page/GeoWords

--- abstract

This document specifies SayWhere, an open-source system for encoding geographic coordinates (latitude, longitude, and optional altitude) into human-memorable word phrases and decoding those phrases to geohash cell centers and bounds. The system provides deterministic cell encoding with two-layer error detection (per-word parity and optional terminal word-phrase checksum). Optional altitude is carried as a URN suffix for three-dimensional positioning, but it is not encoded in the word phrase. SayWhere introduces hierarchical variable-length phrases with true prefix relationships, enabling precision scaling from regional (1 word) to centimeter-level accuracy (6 words). The system uses the Bitcoin Improvement Proposal 39 (BIP-39) mnemonic wordlist and geohash spatial indexing for efficient location encoding.

--- middle

# Introduction


Geographic coordinates (latitude, longitude) are precise but difficult to communicate verbally or memorize. A typical coordinate pair such as (40.7128, -74.0060) requires exact decimal precision and is prone to transcription errors. SayWhere addresses this by encoding coordinates into memorable word phrases while maintaining precision, determinism, and providing error detection capabilities.

This challenge becomes critical in natural disasters and emergency response scenarios, where communication infrastructure may be compromised and rapid verbal location sharing essential for coordinating rescue operations. Word-based location phrases can be communicated over radio, written on paper, or relayed through human chains without requiring functional GPS devices or internet connectivity.

Traditional postal addresses do not always provide the level of precision desired, assume a built environment, and often require some tacit knowledge of that built environment. Existing proprietary systems use closed algorithms, lack transparency, and require a centralized service to resolve word phrases, creating a single point of failure that is unacceptable in critical environments. Plus Codes use alphanumeric strings that are harder to communicate verbally. Traditional geohash uses Base32 strings that are not human-memorable. SayWhere provides an open, transparent alternative with hierarchical structure, optional altitude, a defined extension path for additional languages, and error detection.

The design goals for SayWhere are:

1. **Deterministic**: Same coordinates always produce identical word phrases at the same precision
2. **Resolvable**: Word phrases decode to deterministic geohash cell centers and bounds; the original input coordinate is contained within those bounds but is not recovered exactly
3. **Human-Friendly**: Words are common, easy to spell, and phonetically distinct
4. **Error Detection**: Two-layer validation with per-word parity and optional terminal checksum to validate a word phrase.
5. **3D Support**: Optional URN altitude component for vertical positioning
6. **Open Standard**: Public domain algorithm based on established prior art with no proprietary restrictions
7. **Hierarchical**: Variable-length phrases (1-6 words) with true prefix relationships

Compared to existing systems:

- **Proprietary word-based systems**: Closed algorithms, fixed-length (typically 3 words), no error detection, no altitude support
- **Plus Codes**: Alphanumeric (not word-based), harder to communicate verbally
- **Geohash**: Base32 strings, not human-memorable
- **SayWhere**: Open source, hierarchical word phrases, optional URN altitude suffix, two-layer error detection for location words (LSB parity + optional terminal checksum), true prefix relationships, hand-verifiable checksums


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
: Optional terminal validation word from one of two disjoint vocabularies (32 CRC-8 words, 31 additive words); which one identifies the checksum method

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

3D URN:
: Includes an altitude suffix for vertical positioning; the altitude suffix is outside the word phrase

# System Architecture

## Encoding Pipeline

The encoding process transforms geographic coordinates into word phrases through the following pipeline:

1. Input validation: Verify latitude `[-90, 90]` and longitude `[-180, 180]`; if a URN altitude suffix is present, verify altitude `[-30000, 30000]`
2. Geohash generation: Convert coordinates to base32 geohash string
3. Chunk processing: Split geohash into 2-character chunks (10 bits each)
4. Parity calculation: Add 1-bit LSB parity to each chunk
5. Word mapping: Map 11-bit values (10 data + 1 parity) to the canonical English BIP-39 wordlist
6. Phrase assembly: Join location words with dots for hierarchical structure
7. Optional: Compute and append a CRC-8 terminal checksum word from the 32-word CRC-8 vocabulary

## Decoding Pipeline

The decoding process reconstructs the geohash cell and returns its center point and bounds:

1. Phrase parsing: Split on dots, validate word format
2. Checksum detection: Identify and separate terminal checksum word (if present)
3. Word lookup: Find each location word in BIP-39 wordlist to get 11-bit index
4. LSB parity validation: Verify 1-bit parity for each location word
5. Terminal checksum validation: If present, validate the location-word checksum
6. Chunk extraction: Extract 10-bit chunk value from each location word
7. Geohash reconstruction: Concatenate chunks to form geohash string
8. Coordinate decoding: Decode geohash to latitude/longitude with bounds

## Determinism Requirements

Because SayWhere phrases must map deterministically and interoperate bit-for-bit across
independent implementations, the geohash step MUST be fully deterministic. The
following rules are normative:

1. **Bit interleaving:** Longitude is encoded first, then latitude, alternating
   thereafter (longitude on even bit positions, latitude on odd), as in
   {{geohash-appendix}}.
2. **Midpoint comparison:** Each bit is chosen with a strict greater-than test
   against the current interval midpoint. A coordinate lying exactly on a
   midpoint takes the **lower** half (bit value 0). This rule fixes the encoding
   of boundary inputs such as (0, 0), the poles, and the antimeridian.
3. **Interval seeding:** Latitude intervals start at `[-90, 90]` and longitude
   intervals at `[-180, 180]`.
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
2. Optional terminal checksum word validates the location words (with ~3% false-negative rate)

**With Terminal Checksum:**

~~~~
grape.column.hip.hermit         # Validated 3-word phrase
~~~~
Where "hermit" is from the CRC-8 checksum vocabulary and validates "grape.column.hip".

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

**Extensibility (non-normative):** The hierarchical encoding pattern generalizes beyond 6 words as measurement devices and positioning technologies improve: each additional word adds approximately 2 geohash characters of precision while preserving the prefix relationship with shorter phrases. A future revision may raise the conformance ceiling above 6 words; until then, the 1-6 word range defined above is authoritative.

# Wordlist Specification {#wordlist-specification}

## BIP-39 Wordlist (REQUIRED)

SayWhere version 1.0.0 uses the English BIP-39 mnemonic wordlist {{BIP39}} as
its canonical location-word list. This provides significant advantages:

- **Size:** Exactly 2,048 words (11 bits) - perfect for encoding 2 geohash characters (10 bits) + 1 parity bit
- **Battle-tested:** Used by millions in cryptocurrency wallets since 2013
- **Extensible:** BIP-39 publishes official wordlists in 10 languages that future SayWhere revisions can pin by digest
- **Widely distributed:** BIP-39 wordlists are embedded in countless applications and hardware devices worldwide, ensuring availability and consistency
- **Open source:** No licensing restrictions
- **Existing ecosystem:** Libraries available in all major languages

## Canonical Wordlist and Integrity

To guarantee interoperability, implementations MUST use a pinned wordlist
identity rather than a moving repository reference. A wordlist digest is
computed over a single **canonical serialization**, independent of the
container format the wordlist happens to be stored in:

> The canonical serialization of a wordlist is the UTF-8 encoding of each
> word in index order (index 0 first), with every word — including the
> last — terminated by a single line feed octet (0x0A). It contains no
> other octets: no carriage returns, no byte-order mark, no leading or
> trailing whitespace on any line.

The canonical English wordlist for SayWhere version 1.0.0 is the official
BIP-39 `english.txt`, whose published file bytes are exactly this canonical
serialization. Its SHA-256 digest is:

~~~~
2f5eed53a4727b4bf8880d8f3f199efc90e58503646d9ff8eff3a2ed3b24dbda
~~~~

Before encoding or decoding, implementations MUST extract the ordered word
array from whatever container they load (JSON file, plain-text file, or
embedded array), reconstruct the canonical serialization, and verify its
SHA-256 digest against the value published for the wordlist identity in use.
A mismatch MUST be treated as a fatal error. Hashing the container file
directly is NOT a substitute: container formats such as JSON can vary in
whitespace, key order, and metadata without changing the words.

Conformance depends on the canonical wordlist bytes (identified by digest)
and on the geohash algorithm specified in {{geohash-appendix}}, not on any
moving external URL. The {{GEOHASH}} citation is therefore an informative
retrieval pointer, while {{BIP39}} is normative for the canonical English
wordlist bytes; the reference in this document pins a specific repository
commit so the retrieval location is immutable. The canonical `english.txt`
at that same pinned commit is:

~~~~
https://github.com/bitcoin/bips/blob/
  c021a5f51ae9d3e71a41eac3dda6dc060fead35d/bip-0039/english.txt
~~~~

(URL wrapped for formatting; it is a single line.) Its bytes hash to the
digest above. Distributions MAY additionally
publish a digest of a specific container file as a download-integrity aid
(the reference distribution of `bip39-english.json` for SayWhere 1.0.0 has
SHA-256 `fc26476d7c5320c19392f830476f3552d603ec396699312ef85aa0939d49a1f6`),
but such container digests are informative and MUST NOT be used as the
conformance check.

## Requirements

A compliant wordlist MUST satisfy these criteria:

1. **Size:** Exactly 2,048 words (index 0 to 2,047)
2. **Uniqueness:** No duplicate words
3. **Ordering:** Stable ordering (indices never change within a version)
4. **Family-Friendly:** No profanity or offensive terms

The canonical English wordlist additionally satisfies these BIP-39 properties,
which implementations MAY rely on when the language is `en`:

1. **Character Set:** Lowercase ASCII letters `a` through `z` only
2. **Length:** Each word 3-8 characters
3. **Phonetic Distinctness:** First 4 letters uniquely identify each word

Future revisions MAY define additional language wordlists. Those wordlists MUST
be pinned by SHA-256 digest, MUST specify their Unicode normalization form, and
MUST be checked for terminal-checksum disjointness before they are conformant.
The other official BIP-39 wordlists do NOT all share the English properties: the
Spanish and French lists contain words of up to 9 and 10 letters respectively,
several hundred of which carry diacritics; the Japanese, Korean, and Chinese
lists are not Latin-script at all (each Chinese word is a single ideograph). See
{{urn-format}} for how words outside the ASCII range are represented in a URN
when such wordlists are defined by a future revision.

## File Format

The reference distribution stores wordlists in a JSON container:

~~~~json
{
  "version": "1.0.0",
  "language": "en",
  "description": "BIP-39 English wordlist for SayWhere",
  "created": "2025-10-10",
  "word_count": 2048,
  "source": "bitcoin/bips @ c021a5f5, bip-0039/english.txt",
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

The container format and its metadata members (`description`, `created`,
`source`, `license`) are informative provenance for human readers.
Implementations MAY use any storage format; conformance is determined solely
by the digest of the canonical serialization extracted from the container
(see "Canonical Wordlist and Integrity"), never by container bytes or
metadata.

## Other BIP-39 Wordlists (Non-Normative)

BIP-39 provides wordlists in the following languages. They are listed here to
explain the extension path, but only English is normative in SayWhere version
1.0.0:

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

## Wordlist Identity and Versioning

Because location words are indexed directly, a SayWhere wordlist is immutable
once published. Any insertion, removal, reordering, or spelling change changes
the coordinates represented by existing phrases. Implementations MUST identify a
wordlist by its language tag, version string, and SHA-256 digest, and MUST reject
a wordlist whose digest does not match the version in use.

The version string is an identifier for an immutable artifact; it does not imply
semantic-version compatibility. A future revision that defines another wordlist
MUST allocate a new version identifier and publish the corresponding digest.

Because a SayWhere URN carries only the language tag ({{urn-format}}), each
language tag used in URNs is **permanently bound to exactly one wordlist
digest**. This document binds `en` to the digest given in "Canonical Wordlist
and Integrity", irrevocably. A future
revision that needs a different wordlist for the same natural language MUST
allocate a distinguishable new tag (for example a BCP 47 variant subtag); it
MUST NOT rebind an already-assigned tag. Under this rule the language tag alone
suffices to identify the wordlist, and existing URNs can never become ambiguous.

**Critical:** Encoding and decoding MUST use the same wordlist identity
(language tag, version, and digest).

# Encoding Algorithm

## Hierarchical Encoding

### Input Parameters

~~~~
latitude:     float  # -90.0 to 90.0 (degrees)
longitude:    float  # -180.0 to 180.0 (degrees)
max_precision: int   # 1-6 words (default: 3)
wordlist:     array  # Canonical English BIP-39 array of 2,048 words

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
    3. Lossless at the geohash level:
       words → geohash is deterministic O(1)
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
wordlist: array   # Canonical English BIP-39 wordlist (2,048 words)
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
# CHECKSUM_ALL = CHECKSUM_CRC_32 union CHECKSUM_ADD_31.
checksum_word = NULL
IF length(tokens) >= 2 AND tokens[last] IN CHECKSUM_ALL:
    checksum_word = tokens[last]
    words = tokens[0 : length(tokens) - 1]   # location words only
ELSE:
    words = tokens

word_count = length(words)

# The 1-6 limit applies to LOCATION words (checksum already removed).
IF word_count < 1 OR word_count > 6:
    RAISE ERROR "Bad phrase length: must be 1-6 location words"

# Fast-path format check. The bounds shown are those of the English
# wordlist; future wordlists use the bounds of the wordlist in use.
# The authoritative check is wordlist membership (Step 2).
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
"Meet me in tokyo.shibuya"            # District-level
"Meet me at tokyo.shibuya.station"    # Building-level
~~~~

(The place names are illustrative of the coarse-to-fine word order; actual
phrases consist of wordlist words, e.g. "grape", "grape.column",
"grape.column.hip".)

### Search and Filtering

~~~~sql
-- Find all locations in a neighborhood
SELECT * FROM locations WHERE phrase LIKE 'seattle.downtown.%'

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
- **Even Bit Flips:** Does not detect exact even-bit-flip corruptions in the 11-bit word index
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

An optional terminal checksum word MAY be appended to any phrase to provide phrase-level error detection for transmission errors in the location words. The terminal checksum:

1. Uses vocabularies disjoint from the location wordlist (auto-detectable)
2. Validates the location words (word substitution, omission, transposition)
3. Provides near-uniform distribution for optimal error detection
4. Complements per-word LSB parity for two-layer error detection
5. Identifies, by the word itself, which of the two checksum methods produced it

### Checksum Wordlists

A terminal checksum word is drawn from one of **two** disjoint vocabularies.
Which vocabulary the word belongs to identifies the method that produced it, so
a validator always knows which checksum to compute. Together they form the
63-word checksum vocabulary, written `CHECKSUM_ALL` below.

The two vocabularies differ in size because the methods reduce modulo different
numbers: CRC-8 selects one of 32 words (`crc MOD 32`), the additive method one
of 31 (`total MOD 31`). The prime modulus is required for the additive method's
error detection to be uniform; see "Effective strength" below.

`CHECKSUM_CRC_32` — used by the canonical CRC-8 method:

~~~~
# indices 0-15
amber, ruby, scarlet, emerald, burgundy, crimson, lilac, indigo,
penguin, starling, walrus, chipmunk, platypus, standard, statue, rascal

# indices 16-31
mustard, hamlet, reactor, shaman, spectrum, sonar, relic, tactic,
pilgrim, triad, orchid, tuxedo, outpost, pendant, hermit, surplus
~~~~

`CHECKSUM_ADD_31` — used by the hand-computable additive method (31 words):

~~~~
# indices 0-15
chestnut, hemlock, sycamore, poplar, jasper, bedrock, garnet,
mantis, shipyard, pretzel, fathom, stampede, tantrum, plankton,
sawdust, tapestry

# indices 16-30
stardust, tempest, gambit, octave, tarmac, tinder, poncho, tremor,
helix, stigma, remnant, nutmeg, anvil, cadence, trinket
~~~~

Every one of these 63 words satisfies the selection criteria below, which are
mechanically checked; see "Vocabulary Selection".

**Language independence:** Both checksum vocabularies are the **same 63 English
words above for every wordlist defined by this document or a future revision**.
This keeps the checksum auto-detection rule simple and uniform across languages.
A localized checksum vocabulary is NOT defined by this document.

### Vocabulary Selection

Auto-detection (Step 1 of decoding) relies on the final token being a location
word XOR a checksum word, and method detection relies on a checksum word
belonging to exactly one of the two vocabularies. A checksum word that is
confusable with a location word therefore does not merely corrupt a checksum: it
changes whether the phrase is read as having a checksum at all.

"Confusable" has three independent meanings, and each MUST be checked separately.

**Written (normative).** A checksum word MUST NOT equal any location word in any
supported wordlist, nor equal any word in the other checksum vocabulary. It MUST
NOT be obtainable from a location word, or that word from it, by adding or
removing up to two letters at the end. (Without this, "crow" and "crowd", or
"seal" and BIP-39 "sea", are one slip apart.)

**Spoken (normative).** A checksum word MUST be at least two phonemes distant
from every location word in the wordlist in use, and from every other checksum
word, measured as edit distance over the word's phoneme sequence ignoring
stress. It MUST have two or three syllables. (Without this, "stork" and "story",
or "gray" and the location word "grape", differ by a single phoneme over a noisy
channel. Note that a prefix rule does not catch these, and the phoneme rule does
not catch "crow"/"crowd"; both rules are required.)

**Spellable and familiar (recommended).** A word that cannot be spelled from
hearing it said aloud, or that a speaker does not know, is unusable in the field
whatever its formal properties. Checksum words therefore SHOULD be 4-8 letters
with no doubled letter, no letter group whose sound does not determine its
spelling (`ph`, `ps`, `gn`, `kn`, `wr`, `qu`, `eu`, `oi`, `gh`, `ough`), at most
one silent letter, and at most one unstressed reduced vowel — an unstressed
schwa can be written a, e, i, o or u, so "alabaster" cannot be spelled from
sound. They SHOULD occur at least 0.5 times per million words of spoken English.

Notably, this document does NOT require the checksum vocabulary to satisfy
BIP-39's "first four letters identify a word" rule. That rule exists to support
truncated entry; SayWhere never truncates a word, and its decoder performs an
exact wordlist lookup. Applied across the six Latin-script wordlists the rule
rejects Romance cognates (`cobalt`, `magenta`, `crimson`, `emerald`) that are
neither a written nor a spoken hazard, exhausting the usable vocabulary for no
benefit. The written and spoken rules above target the two real hazards directly.

The 63 words in this document have been verified against the canonical English
wordlist and, to support future extension, against the other nine official
BIP-39 wordlists (Spanish, French, Italian, Czech, Portuguese, Japanese, Korean,
Chinese Simplified, and Chinese Traditional): exact and prefix disjointness
against all ten, and the phoneme rule against English, for which a pronouncing
dictionary is available. An implementation that adds support for any other
location wordlist MUST re-verify the written rule against it, SHOULD re-verify
the spoken rule where a pronouncing dictionary exists, and MUST NOT use terminal
checksums with a wordlist that violates the written rule until the checksum
vocabularies are amended to restore disjointness.

The reference implementation ships `scripts/checksum_vocab.py`, which downloads
the wordlists and the CMU Pronouncing Dictionary and checks each rule; its
`verify` subcommand reproduces the result above.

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

    RETURN CHECKSUM_CRC_32[checksum_index]
END FUNCTION
~~~~

The CRC-8 lookup table (256 bytes) is provided in the reference implementation.

**Effective strength:** The full 8-bit CRC-8 is computed for good mixing, but
only the low 5 bits are retained (`crc MOD 32`) so the result selects one of the
32 CRC checksum words. The terminal checksum therefore provides **5 effective
bits**, i.e. a 1-in-32 (~3.1%) residual false-negative rate, not full 8-bit
strength. Because the checksum word identifies its own method, a validator
computes exactly one checksum; the residual rate is 1/32 and not 2/32. This is
an error-detection mechanism, not an integrity or authentication mechanism (see
{{security-considerations}}).

**Properties:**

- **Distribution:** Near-uniform across the 32 words (sampled chi-square statistics over 32 bins fall well below the ~44.3 rejection threshold at 31 degrees of freedom; the exact value varies by sample)
- **Residual error rate:** ~1 in 32 (~3.1%) undetected for random corruption, measured consistently across substitution, transposition and omission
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
  Checksum: CHECKSUM_CRC_32[30] = "hermit"

Result: "grape.column.hip.hermit"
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
  Checksum: CHECKSUM_CRC_32[4] = "burgundy"

Result: "kit.puzzle.burgundy"
~~~~

### Encoding with Terminal Checksum

To create a validated phrase:

~~~~
FUNCTION encode_with_checksum(latitude, longitude, num_words):
    # Standard hierarchical encoding
    location_words = encode_location(latitude, longitude, num_words)

    # Compute terminal checksum (CRC-8 is canonical; emits a
    # CHECKSUM_CRC_32 word)
    checksum_word = compute_terminal_checksum_crc8(location_words)

    # Append checksum
    RETURN location_words + [checksum_word]
END FUNCTION
~~~~

The terminal checksum is computed over location words only. It does not include
the language tag, `urn:saywhere` prefix, separators, or any altitude suffix. A
URN altitude value can therefore be changed without invalidating the terminal
checksum. Applications that need integrity protection for altitude, language, or
other URN components MUST provide an external integrity mechanism such as an
authenticated message, signature, or MAC (see {{security-considerations}}).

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

    # Check if last word is from either checksum vocabulary
    IF last_word IN CHECKSUM_ALL:
        # Treat as checksum
        location_words = words[0 : LENGTH(words) - 1]
        provided_checksum = last_word

        # The vocabulary the word belongs to identifies the method.
        # The two are disjoint, so exactly one branch applies.
        IF provided_checksum IN CHECKSUM_CRC_32:
            expected_checksum =
                compute_terminal_checksum_crc8(location_words)
        ELSE:
            expected_checksum =
                compute_terminal_checksum_additive(location_words)
        END IF

        # Validate against that method only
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

**Detection Rate**: The 5-bit checksum provides ~97% detection of transmission errors (1/32 false-negative rate). This holds because the checksum word identifies its own method, so exactly one checksum is computed and compared.

### Two-Layer Error Detection

Terminal checksum and per-word LSB parity work together:

| Layer | Scope | Detects | When Checked |
|-------|-------|---------|--------------|
| LSB Parity | Per-word | Bit corruption in individual words | During word decode |
| Terminal Checksum | Whole phrase | Wrong word, order, omissions | After all words decoded |

**Example: Error caught by terminal checksum**

~~~~
Sent: "grape.column.hip.hermit"
Received: "grape.color.hip.hermit" (column → color)

# LSB parity passes (both valid BIP-39 words)
# Terminal checksum fails:
expected = crc8_checksum(["grape", "color", "hip"]) -> "burgundy"
received = "hermit"
# Error detected! ✗ ("burgundy" != "hermit")
~~~~

### Two Checksum Methods (canonical vs. manual)

A terminal checksum word MAY be produced by either of two methods:

1. **CRC-8 (canonical, RECOMMENDED):** the algorithm above. It requires the
   wordlist, to map each location word to its 11-bit index. Encoders with a
   computer SHOULD use it. It emits a word from `CHECKSUM_CRC_32`.
2. **Additive (manual):** the hand-computable method on the field card below. It
   needs only the letters of the location words, not the wordlist, so it can be
   applied by a person relaying a phrase without a device. It emits a word from
   `CHECKSUM_ADD_31`. Note that a phrase generated on a device carries a CRC-8
   word, which cannot be checked by hand; the additive method is for phrases a
   person composed or relayed without one.

The two methods generally select different checksum words for the same location.
Because the two vocabularies are disjoint, **the checksum word identifies the
method that produced it**: a validator determines the method from the word and
computes only that checksum. A phrase is valid if and only if the supplied word
equals the result of its own method.

A validator MUST NOT accept a checksum word merely because it matches the *other*
method's result — that cannot occur, since the vocabularies are disjoint — and
MUST NOT compute both and accept either. Doing so would double the residual
false-negative rate from 1/32 to approximately 2/32.

### Field Verification (manual additive checksum)

The additive checksum multiplies each location word's letter-sum by that word's
1-based position, sums the results, and reduces modulo **31**. The position
weighting makes the checksum sensitive to word order: without it, a sum of
letters is unchanged by transposing two words, and every permutation of a phrase
would validate.

~~~~
SAYWHERE ADDITIVE CHECKSUM CARD

STEP 1: Letter values
        a=1  b=2  c=3  d=4  e=5  f=6  g=7  h=8  i=9
        j=10 k=11 l=12 m=13 n=14 o=15 p=16 q=17 r=18
        s=19 t=20 u=21 v=22 w=23 x=24 y=25 z=26
STEP 2: For each LOCATION word, add the values of all its letters;
        you may subtract 31 whenever a sum reaches 31 to keep it small
STEP 3: Multiply each word-sum by its position (1st=1, 2nd=2 ...)
STEP 4: Add the products, subtracting 31 whenever the total
        reaches 31 or more
STEP 5: The remainder (0-30) is the checksum index; look it up

   0 chestnut  8 shipyard 16 stardust 24 helix
   1 hemlock   9 pretzel  17 tempest  25 stigma
   2 sycamore 10 fathom   18 gambit   26 remnant
   3 poplar   11 stampede 19 octave   27 nutmeg
   4 jasper   12 tantrum  20 tarmac   28 anvil
   5 bedrock  13 plankton 21 tinder   29 cadence
   6 garnet   14 sawdust  22 poncho   30 trinket
   7 mantis   15 tapestry 23 tremor
~~~~

Subtracting 31 may be done at any point without changing the result, because
every operation is modular. Reducing each word-sum as it is built (Step 2)
keeps word-sums below 31, products at or below 180, and running totals below 211,
so the computation never requires long division — only addition and repeated
subtraction of 31. The worked example below uses unreduced sums; the reduced
route (grape 47→16, column 78→16, hip 33→2, giving 1x16 + 2x16 + 3x2 = 54 →
23) reaches the same index.

**Worked example ("grape.column.hip"):**

~~~~
grape  : g7 + r18 + a1 + p16 + e5            = 47   x1 =  47
column : c3 + o15 + l12 + u21 + m13 + n14    = 78   x2 = 156
hip    : h8 + i9 + p16                       = 33   x3 =  99
total  = 47 + 156 + 99                              = 302
index  = 302 MOD 31                                 =  23  -> "tremor"
~~~~

So the same location may be written `grape.column.hip.hermit` (CRC-8) or
`grape.column.hip.tremor` (additive). A validator seeing "hermit" knows to
compute the CRC-8; seeing "tremor" it knows to compute the additive checksum.

**Order sensitivity.** Transposing two location words changes the total, because
each word is weighted by its position:

~~~~
grape.hip.column : 1x47 + 2x33 + 3x78 = 347  MOD 31 =  6 -> "garnet"
hip.column.grape : 1x33 + 2x78 + 3x47 = 330  MOD 31 = 20 -> "tarmac"
~~~~

Neither equals "tremor", so both transpositions are detected.

**Effective strength.** The additive checksum selects one of 31 words, so it
provides log2(31) = 4.95 effective bits and a residual false-negative rate of
1/31 (~3.2%). That rate is uniform across substitution, transposition and
omission, and across every word position, because **31 is prime**: a substitution
in word *i* shifts the index by `i * delta MOD 31`, and a transposition of words
*i* and *j* shifts it by `(i - j) * delta MOD 31`. With a prime modulus every
weight `1..6` and every difference `i - j` is invertible, so a non-zero change to
the letter sums always changes the checksum word unless `delta` is itself a
multiple of 31.

A power-of-two modulus does not have this property and MUST NOT be used. Modulo
32, `gcd(4, 32) = 4`, so a substitution in the fourth word is undetected whenever
its letter sum shifts by a multiple of 8 — a false-negative rate of ~12.7% at
that position rather than ~3.2%. Choosing all-odd weights repairs substitution
but makes every weight difference even, moving the same hole onto transposition.
Only a modulus coprime to all weights and their differences removes it.

Encoders with a device SHOULD nonetheless prefer CRC-8: it mixes the full
11-bit word indices rather than their letter sums, costs the generator nothing,
and gives 1/32 rather than 1/31.

**Residual false negatives are real.** ~3.2% of corruptions survive the check.
For this specific phrase, `column.grape.hip` is one of them: the letter sums of
"column" and "grape" differ by exactly 31, so swapping the first two words shifts
the index by `(1 - 2) * 31 = -31`, which is 0 modulo 31, and the corrupted phrase
still checksums to "tremor". A terminal checksum reduces the chance of accepting
a corrupted phrase; it does not eliminate it. See {{security-considerations}}.

### Use Cases

**Emergency Response**

~~~~
Hiker (over radio): "My location is grape column hip hermit"
Dispatcher: *validates checksum*
System: ✓ Checksum valid - location confirmed
Dispatcher: "Coordinates confirmed, dispatching rescue team"
~~~~

**Error Detection**

~~~~
Sent: "grape.column.hip.hermit"
Received: "grape.hip.hermit" (word dropped)

System calculates:
  Expected: compute_terminal_checksum_crc8(["grape", "hip"]) → "triad"
  Received: "hermit"
  ✗ Mismatch - transmission error detected

Response: "Please repeat location, checksum error detected"
~~~~

# Altitude Support {#altitude-support}

## Representation

The OPTIONAL altitude component records vertical position carried in the URN
form (it is NOT encoded into the word phrase and is NOT covered by the terminal
checksum). It is expressed in **metres above
the WGS-84 ellipsoid**, following the convention of the `geo` URI scheme
{{RFC5870}} and GeoJSON {{RFC7946}}, both of which fix altitude to metres on the
WGS-84 datum. Using a single, universally understood unit keeps a SayWhere URN
self-describing and deterministically resolvable, and keeps it consistent with
the `geo:` URIs SayWhere applications already emit.

The value is a signed decimal number with an OPTIONAL fractional part of up to
two digits for sub-metre precision:

~~~~
urn:saywhere:en:grape.column.hip.hermit:60    # 60 m above the ellipsoid
urn:saywhere:en:grape.column.hip.hermit:60.5  # 60.5 m
urn:saywhere:en:grape.column.hip.hermit:-15   # 15 m below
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

The altitude value MUST lie within `[-30000, +30000]` metres (matching the input
validation in the reference implementation). Values outside this range MUST be
rejected.

## Canonical Form {#altitude-canonical}

The parsing grammar in {{urn-format}} accepts several spellings of the same
numeric value (`60`, `060`, `60.0`, `60.00`). Exactly one of them is
canonical. A canonical altitude value:

1. has no leading `+`;
2. has no leading zeros in the integer part (the integer part is either `0`
   or begins with a nonzero digit);
3. has a fractional part only if it is nonzero, with no trailing zeros
   (`60.5`, not `60.50` or `60.0`);
4. is never negative zero (`-0` and `-0.0` MUST NOT be produced); and
5. for the value zero, SHOULD be omitted entirely rather than written as
   `:0`; if written, the canonical spelling is `0`.

Producers MUST emit the canonical form. Consumers MUST accept any altitude
matching the grammar, MUST interpret it numerically, and MUST reduce it to
canonical form before any lexical comparison of URNs
(see "Rules for Lexical Equivalence" in the IANA registration): non-canonical
spellings denote the same location but are not lexically equivalent strings.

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

SayWhere defines a canonical URN format ({{RFC8141}} compliant):

~~~~
urn:saywhere:{lang}:{word1}.{word2}...{wordN}[.{checksum}][:{altitude}]
~~~~

## Components

- `urn:saywhere` - Namespace identifier (fixed)
- `{lang}` - Language tag (BCP 47). For SayWhere version 1.0.0, the only
  conformant value is `en`, identifying the pinned English wordlist in
  {{wordlist-specification}}. Each tag is permanently bound to exactly one
  wordlist digest (see "Wordlist Identity and Versioning"), so the tag alone
  identifies the wordlist. Future revisions MAY define additional language
  tags, including script subtags where needed (for example, to distinguish
  Simplified from Traditional Chinese).
- `{word1}.{word2}.…` - One to six BIP-39 location words
- `{checksum}` - OPTIONAL terminal checksum word, from the 63-word checksum
  vocabulary (32 CRC-8 words or 31 additive words; see {{checksum-computation}})
- `{altitude}` - OPTIONAL signed altitude in metres above the WGS-84 ellipsoid
  (with an OPTIONAL two-digit fraction), per {{RFC5870}}. See
  {{altitude-support}}.

The terminal checksum, when present, MUST be from the 63-word checksum
vocabulary, which is disjoint from every supported location wordlist. This is
what lets a parser decide whether the final word of a phrase is a location
word or the terminal checksum.

The terminal checksum covers only `{word1}.{word2}.…{wordN}`. It does not cover
`{lang}` or `{altitude}`.

## Non-ASCII Location Words

URN syntax ({{RFC8141}}) permits only a subset of ASCII. The English wordlist
defined by this version is written literally because all location words consist
only of `a-z`; a conformant SayWhere 1.0.0 URN therefore contains no
percent-encoded triplets. For future revisions that define wordlists containing
characters outside `a-z` (accented Latin words or non-Latin scripts), the
following procedures apply, so that lexical comparison never has to decode
percent-encoding:

**Generation.** Normalize the word to Unicode Normalization Form C (NFC),
encode it as UTF-8, and percent-encode every octet outside `a-z` using
uppercase hexadecimal digits. BIP-39 publishes some wordlists in decomposed
form (NFKD); the NFC step is applied to the published word before encoding.

**Consumption.** Percent-decode the word, interpret the octets as UTF-8,
normalize to NFC, and look the result up in the wordlist (comparing against
the NFC form of each published word). A word that is not valid UTF-8 after
decoding, or not found in the wordlist after normalization, is invalid.

Because every generator normalizes to NFC before encoding, a given word has
exactly one conformant percent-encoded spelling, and URN equivalence can be
determined on the encoded strings alone (see "Rules for Lexical Equivalence"
in the IANA registration, following Section 3.1 of {{RFC8141}}).

## Examples

~~~~
# Without terminal checksum
urn:saywhere:en:grape.column.hip

# With terminal checksum
urn:saywhere:en:grape.column.hip.hermit

# With altitude: 60 metres above the WGS-84 ellipsoid
urn:saywhere:en:grape.column.hip.hermit:60

# Sub-metre precision: 60.5 metres
urn:saywhere:en:grape.column.hip.hermit:60.5

# Underground: 15 metres below the ellipsoid
urn:saywhere:en:grape.column.hip.hermit:-15

# Future non-English wordlists can use NFC + percent-encoded UTF-8
# once their wordlist identity is defined by a revision
# of this document.
~~~~

The checksum vocabularies are language-independent (the same 63 English words).
A future non-English phrase that carries a terminal checksum therefore appends
one of those same English words; it is NOT translated. Localized checksum
examples are omitted here because they require the corresponding wordlist
identity to be pinned and verified for disjointness (see "Optional Terminal
Checksum").

## Parsing Grammar (ABNF)

~~~~abnf
saywhere-urn = "urn:saywhere:" language ":" phrase [":" altitude]

; language: extensible BCP 47 subset. This version defines only "en".
language     = 2lower [ "-" 4lower ]

; phrase: 1 to 6 location words, optional trailing checksum word
phrase       = location *5( "." location ) [ "." checksum ]
location     = 1*24wchar          ; a word from the language wordlist
checksum     = 4*8lower           ; a terminal checksum word

; non-ASCII wordlist characters are NFC-normalized UTF-8,
; percent-encoded per RFC 8141
wchar        = lower / pct-encoded
pct-encoded  = "%" HEXDIG HEXDIG

; altitude: signed metres above the WGS-84 ellipsoid (RFC 5870).
; Value MUST be within [-30000, 30000].
altitude     = [ "-" ] 1*5DIGIT [ "." 1*2DIGIT ]

lower        = %x61-7A             ; lowercase a-z
DIGIT        = %x30-39             ; 0-9
HEXDIG       = DIGIT / %x41-46 / %x61-66   ; 0-9, A-F, a-f
~~~~

The grammar deliberately cannot distinguish `location` from `checksum`
syntactically (every `checksum` also matches the `location` production). The
distinction is **semantic**: a `checksum` is a member of the 63-word checksum
vocabulary, which is disjoint from every supported BIP-39 wordlist. A parser
therefore treats a trailing word as the terminal checksum if and only if it
belongs to that vocabulary. For the English wordlist every location word also
matches the narrower production `3*8lower`. The
`altitude` value is signed metres above the WGS-84 ellipsoid (see
{{altitude-support}}) and MUST be within `[-30000, 30000]`; values outside that
range MUST be rejected. URN comparison follows the lexical equivalence rules of
the IANA registration: unencoded letters compare case-insensitively (the
canonical form is lowercase) and percent-encoded triplets compare with
uppercase hexadecimal digits, without decoding.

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
- **Limited Entropy**: Terminal checksum provides only about 5 bits (32 CRC-8 values or 31 additive values), giving a ~3% false negative rate

The terminal checksum is designed for **error detection** (communication
integrity), not **security** (adversarial protection). It covers only the
location words, so it does not detect corruption or tampering of the URN
language tag or altitude suffix.

Applications requiring authenticated location assertions should implement additional cryptographic signatures or message authentication codes.

## Wordlist Integrity

Implementations depend on wordlist consistency for correct operation:

- **Verification Required**: Implementations MUST verify wordlist integrity using cryptographic checksums (SHA-256 or better recommended)
- **Corruption Impact**: Corrupted or modified wordlists produce incorrect encodings that may place users in unintended or dangerous locations
- **Supply Chain Security**: Consider signing wordlist files for distribution and verifying signatures before use
- **Identity Control**: Implementations should verify the wordlist language tag, version, and digest match the expected identity for the encoding/decoding operation

A compromised wordlist could enable man-in-the-middle attacks where locations are systematically mistranslated.

## Resource Exhaustion

Implementations should protect against resource exhaustion:

- **Rate Limiting**: Implementations SHOULD rate-limit encoding/decoding operations, particularly in network-facing services
- **Batch Size Limits**: Batch operations SHOULD enforce maximum size limits to prevent memory exhaustion
- **Early Validation**: Invalid input SHOULD be rejected early in processing to avoid expensive computation

# Intellectual Property Considerations

The authors are aware of proprietary word-based geocoding systems, including
methods patented by What3Words Limited (for example WO2014170646A1, priority
2013-04-19, and related national patents). This section is an informational
disclosure in the spirit of {{RFC8179}}. It is not legal advice and makes no
assertion about the validity, scope, or applicability of any third-party
right.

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
qualified patent counsel. Per {{RFC8179}}, the IETF takes no position on the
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
: 2026-07-10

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
: SayWhere identifiers are deterministic names for geohash cells, not unique names for arbitrary real-valued coordinates. At a given precision, all coordinates that quantize to the same geohash cell produce the same location words. The identifying tuple is the wordlist identity, geohash cell, OPTIONAL terminal checksum form, and OPTIONAL altitude suffix.

Identifier persistence considerations:
: SayWhere URNs remain valid and decodable as long as the corresponding wordlist identity (language tag, version, and digest) is available. Published wordlists are immutable artifacts.

Process of identifier assignment:
: SayWhere URNs are not centrally assigned. Any party can generate a valid SayWhere URN by applying the deterministic encoding algorithm specified in this document to geographic coordinates at a selected precision.

Process for identifier resolution:
: SayWhere URNs are decoded to geohash cell centers and bounds using the deterministic decoding algorithm specified in {{decoding-algorithm}} of this document. Resolution requires access to the appropriate wordlist identity.

Rules for Lexical Equivalence:
: Two SayWhere URNs are lexically equivalent if and only if they are octet-identical after (1) converting all unencoded ASCII letters in the URN to lowercase, (2) converting the hexadecimal digits of any percent-encoded triplets to uppercase, and (3) reducing the OPTIONAL altitude field to its canonical form ({{altitude-canonical}}). Percent-encoded triplets are not decoded during comparison, consistent with Section 3.1 of {{RFC8141}}; this is unambiguous because generators normalize words to NFC before percent-encoding ({{urn-format}}), so each word has exactly one conformant encoded spelling. URNs conforming to this version (language `en`) contain no percent-encoded triplets.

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
2. Roundtrip tests (encode → decode → verify the original coordinates are contained within the decoded bounds)
3. Per-word LSB parity validation tests
4. Terminal checksum validation tests (detection and validation)
5. Error handling tests (both parity and checksum errors)
6. Boundary condition tests (poles, dateline, altitude extremes)
7. Altitude syntax and canonicalization tests (metres, including sub-metre and negative values; terminal checksums do not cover altitude)
8. Checksum error detection tests (substitution, omission, transposition)

## Reference Implementation

A reference implementation in Scheme (Guile) is available for testing and validation purposes. This implementation is provided as an example and is not required for conformance:

- Repository: <https://codeberg.org/anuna/saywhere>
- License: GNU GPL v3

Implementations in other programming languages that pass the test vectors in {{appendix-test-vectors}} are considered conformant.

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
  - Decoding "grape.column" returns a cell covering the NYC metro area ✓
  - Decoding "grape.column.hip" returns a cell whose bounds
    contain the input coordinate ✓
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
    Checksum: "hermit"

  Full phrase: "grape.column.hip.hermit"

Validation:
  - Decoding detects "hermit" is from CHECKSUM_CRC_32 ✓
  - Computes CRC-8 checksum for ["grape", "column", "hip"] → "hermit" ✓
  - Checksum validates, returns cell center and bounds with
    checksum_valid=true ✓

Error Detection Test:
  Corrupted: "grape.color.hip.hermit" (column->color)
  Expected CRC-8 for ["grape","color","hip"] -> "burgundy" != "hermit"
  Validation fails, error detected ✓
~~~~

### Test Case 5: Additive (manual) Terminal Checksum

~~~~
Input:
  location_phrase: "grape.column.hip"
  method: additive

  Checksum calculation (position-weighted additive, modulo 31):
    Letter sums:  grape=47, column=78, hip=33
    Weighted:     1x47 + 2x78 + 3x33 = 302
    Checksum index: 302 % 31 = 23
    Checksum: CHECKSUM_ADD_31[23] = "tremor"

  Full phrase: "grape.column.hip.tremor"

Validation:
  - "tremor" is in CHECKSUM_ADD_31, not CHECKSUM_CRC_32 ✓
  - Therefore the additive checksum is computed, not the CRC-8 ✓
  - Additive checksum for ["grape","column","hip"] -> "tremor" ✓

Transposition Test (the case plain letter-summing cannot detect):
  Corrupted: "grape.hip.column.tremor"
  Expected additive: 1x47 + 2x33 + 3x78 = 347, 347 % 31 = 6 -> "garnet"
  "garnet" != "tremor", error detected ✓

  Corrupted: "hip.column.grape.tremor"
  Expected additive: 1x33 + 2x78 + 3x47 = 330, 330 % 31 = 20 -> "tarmac"
  "tarmac" != "tremor", error detected ✓

Residual False Negative (the ~1-in-31 case, shown deliberately):
  Corrupted: "column.grape.hip.tremor"
  Expected additive: 1x78 + 2x47 + 3x33 = 271, 271 % 31 = 23 -> "tremor"
  "tremor" == "tremor", error NOT detected
  (sum("column") - sum("grape") = 31, so the index shifts by 0 mod 31)

Method Independence:
  The same location with a CRC-8 checksum is "grape.column.hip.hermit".
  Both phrases are valid; the trailing word selects the method.
~~~~

### Test Case 6: Boundary Coordinates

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
