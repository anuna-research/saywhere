# saywhere-rs

Rust implementation of the [SayWhere](https://codeberg.org/anuna/saywhere) open geocoding system. Converts geographic coordinates to memorable word phrases and back, using the [BIP-39](https://github.com/bitcoin/bips/blob/master/bip-0039.mediawiki) English wordlist.

Conforms to the [SayWhere IETF Internet-Draft](https://codeberg.org/anuna/saywhere/src/branch/main/specs/ietf/draft-saywhere-geocoding-01.md) specification.

## How it works

A latitude/longitude pair is encoded as a [geohash](https://en.wikipedia.org/wiki/Geohash), split into 10-bit chunks, and mapped to BIP-39 words with per-word parity bits. The result is a dot-separated phrase like:

```
grape.column.hip
```

Higher precision adds more words. An optional terminal checksum word (from a separate 32-word vocabulary) detects transcription errors:

```
grape.column.hip.toad
```

Altitude can be appended after a colon, in signed metres above the WGS-84 ellipsoid:

```
grape.column.hip.toad:60      # 60 m above the ellipsoid
grape.column.hip.toad:60.5    # sub-metre precision
grape.column.hip.toad:-15     # 15 m below
```

## Usage

```rust
use saywhere::{Wordlist, encode_hierarchical, encode_with_checksum, decode_hierarchical};

let wl = Wordlist::load("data/bip39-english.json").unwrap();

// Encode (precision 1-6, each level adds ~1m resolution)
let phrases = encode_hierarchical(40.7128, -74.0060, 3, &wl).unwrap();
println!("{}", phrases[2]); // 3-word phrase

// Encode with terminal checksum
let phrase = encode_with_checksum(40.7128, -74.0060, 3, &wl).unwrap();
println!("{}", phrase); // e.g. "grape.column.hip.toad"

// Decode
let result = decode_hierarchical(&phrase, &wl).unwrap();
println!("{:.4}, {:.4}", result.coordinates.latitude, result.coordinates.longitude);
```

## Features

- **Hierarchical encoding** — 1 to 6 words, true prefix preservation
- **Per-word parity** — LSB parity bit detects single-bit corruption per word
- **Terminal checksum** — CRC-8-CCITT over packed word indices (with simple additive fallback for hand calculation)
- **Altitude** — optional, signed metres above the WGS-84 ellipsoid (per RFC 5870)
- **Deterministic** — identical output to the [reference Guile implementation](https://codeberg.org/anuna/saywhere)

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
