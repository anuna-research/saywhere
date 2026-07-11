# saywhere-rs

Rust implementation of the SayWhere open geocoding system. Converts geographic coordinates to memorable word phrases and back, using the [BIP-39](https://github.com/bitcoin/bips/blob/master/bip-0039.mediawiki) English wordlist.

Conforms to the [SayWhere IETF Internet-Draft](../specs/ietf/draft-saywhere-geocoding-02.md) specification.

## How it works

A latitude/longitude pair is encoded as a [geohash](https://en.wikipedia.org/wiki/Geohash), split into 10-bit chunks, and mapped to BIP-39 words with per-word parity bits. The result is a dot-separated phrase like:

```
grape.column.hip
```

Higher precision adds more words. An optional terminal checksum word detects transcription errors. It is drawn from one of two disjoint vocabularies (63 words total, disjoint from BIP-39), and which vocabulary it belongs to identifies the method that produced it — CRC-8 (canonical) or the hand-computable additive method — so a validator computes exactly one checksum:

```
grape.column.hip.hermit       # CRC-8 (device-generated)
grape.column.hip.tremor       # additive (hand-computed)
```

Altitude can be appended after a colon, in signed metres above the WGS-84 ellipsoid:

```
grape.column.hip.hermit:60    # 60 m above the ellipsoid
grape.column.hip.hermit:60.5  # sub-metre precision
grape.column.hip.hermit:-15   # 15 m below
```

## Usage

```rust
use saywhere::{Wordlist, encode_hierarchical, encode_with_checksum, decode_hierarchical};

let wl = Wordlist::load("data/bip39-english.json").unwrap();

// Encode (precision 1-6 words, ~900m cell at 3 words)
let phrases = encode_hierarchical(40.7128, -74.0060, 3, &wl).unwrap();
println!("{}", phrases[2]); // "grape.column.hip"

// Encode with terminal checksum (CRC-8)
let phrase = encode_with_checksum(40.7128, -74.0060, 3, &wl).unwrap();
println!("{}", phrase); // "grape.column.hip.hermit"

// Decode
let result = decode_hierarchical(&phrase, &wl).unwrap();
println!("{:.4}, {:.4}", result.coordinates.latitude, result.coordinates.longitude);
```

## Features

- **Hierarchical encoding** — 1 to 6 words, true prefix preservation
- **Per-word parity** — LSB parity bit detects single-bit corruption per word
- **Terminal checksum** — CRC-8-CCITT over packed word indices, plus a distinct hand-computable additive method; the checksum word identifies its own method and exactly one is validated
- **Wordlist integrity** — the wordlist's canonical SHA-256 digest is verified before use, as the specification requires
- **Altitude** — optional, signed metres above the WGS-84 ellipsoid (per RFC 5870)
- **Deterministic** — identical output to the [reference Guile implementation](../saywhere/), checked by the `equivalence` and `checksum_equiv` binaries

## Precision levels

| Words | Geohash chars | Approximate cell size |
|-------|---------------|----------------------|
| 1     | 2             | ~1250 km × 625 km   |
| 2     | 4             | ~39 km × 20 km      |
| 3     | 6             | ~1.2 km × 0.6 km    |
| 4     | 8             | ~38 m × 19 m        |
| 5     | 10            | ~1.2 m × 0.6 m      |
| 6     | 12            | ~37 mm × 19 mm      |

## Building

```sh
cargo build
cargo test
```

## License

GPL-3.0-or-later
