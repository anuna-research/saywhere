use crate::error::{Result, SaywhereError};
use crate::wordlist::Wordlist;

/// Count the number of 1-bits in an integer.
pub fn popcount(mut n: u16) -> u16 {
    let mut count = 0;
    while n != 0 {
        count += n & 1;
        n >>= 1;
    }
    count
}

/// Encode a 10-bit geohash chunk into an 11-bit word index with parity.
pub fn compute_word_with_parity(chunk_value: u16) -> u16 {
    let parity_bit = popcount(chunk_value) % 2;
    (chunk_value << 1) | parity_bit
}

/// Validate the parity checksum of a word index.
pub fn validate_word_parity(word_index: u16) -> bool {
    let stored_parity = word_index & 1;
    let chunk_value = word_index >> 1;
    let expected_parity = popcount(chunk_value) % 2;
    stored_parity == expected_parity
}

/// Extract the 10-bit chunk value from an 11-bit word index.
pub fn extract_chunk_from_word_index(word_index: u16) -> u16 {
    word_index >> 1
}

// CRC-8-CCITT lookup table (polynomial 0x07)
const CRC8_TABLE: [u8; 256] = [
    0, 7, 14, 9, 28, 27, 18, 21, 56, 63, 54, 49, 36, 35, 42, 45,
    112, 119, 126, 121, 108, 107, 98, 101, 72, 79, 70, 65, 84, 83, 90, 93,
    224, 231, 238, 233, 252, 251, 242, 245, 216, 223, 214, 209, 196, 195, 202, 205,
    144, 151, 158, 153, 140, 139, 130, 133, 168, 175, 166, 161, 180, 179, 186, 189,
    199, 192, 201, 206, 219, 220, 213, 210, 255, 248, 241, 246, 227, 228, 237, 234,
    183, 176, 185, 190, 171, 172, 165, 162, 143, 136, 129, 134, 147, 148, 157, 154,
    39, 32, 41, 46, 59, 60, 53, 50, 31, 24, 17, 22, 3, 4, 13, 10,
    87, 80, 89, 94, 75, 76, 69, 66, 111, 104, 97, 102, 115, 116, 125, 122,
    137, 142, 135, 128, 149, 146, 155, 156, 177, 182, 191, 184, 173, 170, 163, 164,
    249, 254, 247, 240, 229, 226, 235, 236, 193, 198, 207, 200, 221, 218, 211, 212,
    105, 110, 103, 96, 117, 114, 123, 124, 81, 86, 95, 88, 77, 74, 67, 68,
    25, 30, 23, 16, 5, 2, 11, 12, 33, 38, 47, 40, 61, 58, 51, 52,
    78, 73, 64, 71, 82, 85, 92, 91, 118, 113, 120, 127, 106, 109, 100, 99,
    62, 57, 48, 55, 34, 37, 44, 43, 6, 1, 8, 15, 26, 29, 20, 19,
    174, 169, 160, 167, 178, 181, 188, 187, 150, 145, 152, 159, 138, 141, 132, 131,
    222, 217, 208, 215, 194, 197, 204, 203, 230, 225, 232, 239, 250, 253, 244, 243,
];

fn crc8_update(crc: u8, byte: u8) -> u8 {
    CRC8_TABLE[(crc ^ byte) as usize]
}

fn crc8_bytes(data: &[u8], init: u8) -> u8 {
    data.iter().fold(init, |crc, &byte| crc8_update(crc, byte))
}

/// Compute CRC-8 based terminal checksum for location words.
/// Uses CRC-8-CCITT with initial value 0xFF over 11-bit packed word indices.
/// Returns index 0-31 into CHECKSUM_32 vocabulary.
pub fn compute_terminal_checksum_crc8(location_words: &[&str], wordlist: &Wordlist) -> Result<u8> {
    let indices: Vec<u16> = location_words
        .iter()
        .map(|word| {
            wordlist
                .word_to_index(word)
                .map(|i| i as u16)
                .ok_or_else(|| SaywhereError::WordNotFound(word.to_string()))
        })
        .collect::<Result<_>>()?;

    let num_bits = 11 * indices.len();
    let num_bytes = num_bits.div_ceil(8);
    let mut bytes = vec![0u8; num_bytes];

    for (i, &idx) in indices.iter().enumerate() {
        let bit_pos = i * 11;
        for b in 0..11 {
            let bit_val = (idx >> (10 - b)) & 1;
            let byte_idx = (bit_pos + b) / 8;
            let bit_in_byte = (bit_pos + b) % 8;
            bytes[byte_idx] |= (bit_val as u8) << (7 - bit_in_byte);
        }
    }

    let crc = crc8_bytes(&bytes, 255);
    Ok(crc % 32)
}

/// Compute the position-weighted additive terminal checksum (hand-calculable).
///
/// Each word's letter sum is multiplied by that word's 1-based position before
/// the sums are added. The position weighting is what makes the checksum
/// order-sensitive: a plain letter sum is unchanged by transposing two words,
/// so every permutation of a phrase would validate.
///
/// The modulus is 31, a prime. Every position weight 1..=6 and every difference
/// between two weights is then invertible mod 31, so a substitution or a
/// transposition always changes the checksum word unless the letter sums shift
/// by a multiple of 31. A power-of-two modulus would not: mod 32, gcd(4, 32) = 4,
/// so a substitution in the fourth word slips through ~12.7% of the time rather
/// than ~3.2%.
///
/// Returns 0..=30, an index into [`CHECKSUM_ADD_31`].
pub fn compute_terminal_checksum_simple(location_words: &[&str]) -> u8 {
    let total: u32 = location_words
        .iter()
        .enumerate()
        .map(|(i, word)| {
            let letter_sum: u32 = word
                .chars()
                .map(|c| (c.to_ascii_lowercase() as u32) - ('a' as u32) + 1)
                .sum();
            (i as u32 + 1) * letter_sum
        })
        .sum();
    (total % 31) as u8
}

/// Terminal checksum vocabularies, 32 words each and mutually disjoint.
///
/// Which vocabulary a checksum word belongs to identifies the method that
/// produced it, so a validator computes exactly one checksum rather than
/// accepting either (which would double the false-negative rate).
///
/// Every word is: exact- and prefix-disjoint from all ten official BIP-39
/// wordlists; at least two phonemes from every English location word (so
/// "gray"/"grape" and "seal"/"sea" cannot arise); spellable from hearing it said
/// aloud; and common in spoken English. See `scripts/checksum_vocab.py` in the
/// reference repository, which mechanically re-checks each of these rules.
pub const CHECKSUM_CRC_32: [&str; 32] = [
    "amber", "ruby", "scarlet", "emerald", "burgundy", "crimson", "lilac", "indigo",
    "penguin", "starling", "walrus", "chipmunk", "platypus", "standard", "statue", "rascal",
    "mustard", "hamlet", "reactor", "shaman", "spectrum", "sonar", "relic", "tactic",
    "pilgrim", "triad", "orchid", "tuxedo", "outpost", "pendant", "hermit", "surplus",
];

/// The hand-computable additive method's vocabulary. 31 words, not 32: the
/// additive checksum reduces modulo the prime 31.
pub const CHECKSUM_ADD_31: [&str; 31] = [
    "chestnut", "hemlock", "sycamore", "poplar", "jasper", "bedrock", "garnet", "mantis",
    "shipyard", "pretzel", "fathom", "stampede", "tantrum", "plankton", "sawdust", "tapestry",
    "stardust", "tempest", "gambit", "octave", "tarmac", "tinder", "poncho", "tremor",
    "helix", "stigma", "remnant", "nutmeg", "anvil", "cadence", "trinket",
];

/// Check if a word is a terminal checksum word of either method.
pub fn is_checksum_word(word: &str) -> bool {
    CHECKSUM_CRC_32.contains(&word) || CHECKSUM_ADD_31.contains(&word)
}

/// Get the CRC-8 checksum word by index (0-31). CRC-8 is the canonical method.
pub fn get_checksum_word(index: u8) -> Result<&'static str> {
    if index < 32 {
        Ok(CHECKSUM_CRC_32[index as usize])
    } else {
        Err(SaywhereError::ChecksumIndexOutOfRange(index))
    }
}

/// Get the additive checksum word by index (0-30).
pub fn get_additive_checksum_word(index: u8) -> Result<&'static str> {
    if index < 31 {
        Ok(CHECKSUM_ADD_31[index as usize])
    } else {
        Err(SaywhereError::ChecksumIndexOutOfRange(index))
    }
}

/// Validation result for terminal checksum.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ChecksumValidation {
    Crc8Valid,
    SimpleValid,
    Invalid,
}

/// Validate a terminal checksum against the method its word identifies.
///
/// The two vocabularies are disjoint, so the checksum word says which algorithm
/// produced it. Exactly one checksum is computed and compared: accepting either
/// method's result would roughly double the residual false-negative rate.
pub fn validate_terminal_checksum(
    location_words: &[&str],
    provided_checksum: &str,
    wordlist: &Wordlist,
) -> Result<ChecksumValidation> {
    if CHECKSUM_CRC_32.contains(&provided_checksum) {
        let expected = compute_terminal_checksum_crc8(location_words, wordlist)?;
        if provided_checksum == CHECKSUM_CRC_32[expected as usize] {
            return Ok(ChecksumValidation::Crc8Valid);
        }
    } else if CHECKSUM_ADD_31.contains(&provided_checksum) {
        let expected = compute_terminal_checksum_simple(location_words);
        if provided_checksum == CHECKSUM_ADD_31[expected as usize] {
            return Ok(ChecksumValidation::SimpleValid);
        }
    }
    Ok(ChecksumValidation::Invalid)
}

/// The checksum word a phrase would carry if validation fails, for diagnostics.
pub fn expected_checksum_word(
    location_words: &[&str],
    provided_checksum: &str,
    wordlist: &Wordlist,
) -> Result<&'static str> {
    if CHECKSUM_ADD_31.contains(&provided_checksum) {
        get_additive_checksum_word(compute_terminal_checksum_simple(location_words))
    } else {
        get_checksum_word(compute_terminal_checksum_crc8(location_words, wordlist)?)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn popcount_works() {
        assert_eq!(popcount(0), 0);
        assert_eq!(popcount(1), 1);
        assert_eq!(popcount(0b1010), 2);
        assert_eq!(popcount(0b1111), 4);
        assert_eq!(popcount(1023), 10); // all 10 bits set
    }

    #[test]
    fn parity_roundtrip() {
        for chunk in 0..1024u16 {
            let word_index = compute_word_with_parity(chunk);
            assert!(word_index < 2048);
            assert!(validate_word_parity(word_index));
            assert_eq!(extract_chunk_from_word_index(word_index), chunk);
        }
    }

    #[test]
    fn checksum_vocabulary() {
        assert_eq!(CHECKSUM_CRC_32.len(), 32);
        // 31, not 32: the additive checksum reduces modulo the prime 31.
        assert_eq!(CHECKSUM_ADD_31.len(), 31);
        assert_eq!(CHECKSUM_CRC_32[0], "amber");
        assert_eq!(CHECKSUM_CRC_32[30], "hermit");
        assert_eq!(CHECKSUM_ADD_31[23], "tremor");
        assert!(is_checksum_word("hermit"));
        assert!(is_checksum_word("tremor"));
        // "tadpole" was dropped when the modulus became 31.
        assert!(!is_checksum_word("tadpole"));
        assert!(!is_checksum_word("hello"));
        // A BIP-39 location word is never a checksum word.
        assert!(!is_checksum_word("grape"));
    }

    /// The word identifies the method, so the vocabularies must not overlap.
    #[test]
    fn checksum_vocabularies_are_disjoint() {
        for w in &CHECKSUM_CRC_32 {
            assert!(!CHECKSUM_ADD_31.contains(w), "'{w}' is in both vocabularies");
        }
    }

    #[test]
    fn get_checksum_word_works() {
        assert_eq!(get_checksum_word(0).unwrap(), "amber");
        assert_eq!(get_checksum_word(31).unwrap(), "surplus");
        assert!(get_checksum_word(32).is_err());
        assert_eq!(get_additive_checksum_word(0).unwrap(), "chestnut");
        assert_eq!(get_additive_checksum_word(30).unwrap(), "trinket");
        assert!(get_additive_checksum_word(31).is_err());
    }

    #[test]
    fn checksum_vocabulary_disjoint_from_bip39() {
        let manifest_dir = env!("CARGO_MANIFEST_DIR");
        let wl = crate::wordlist::Wordlist::load(
            format!("{manifest_dir}/data/bip39-english.json"),
        )
        .unwrap();
        for word in CHECKSUM_CRC_32.iter().chain(CHECKSUM_ADD_31.iter()) {
            assert!(
                wl.word_to_index(word).is_none(),
                "checksum word '{word}' must NOT appear in BIP-39 wordlist"
            );
        }
    }

    /// A checksum word must not be one or two trailing letters away from a
    /// location word: "crow"/"crowd" and "seal"/BIP-39 "sea" are one slip apart.
    /// SayWhere never truncates words, so BIP-39's four-letter identity rule is
    /// deliberately NOT applied here; this prefix rule is what it stood in for.
    #[test]
    fn checksum_vocabulary_is_prefix_disjoint_from_bip39() {
        let manifest_dir = env!("CARGO_MANIFEST_DIR");
        let wl = crate::wordlist::Wordlist::load(
            format!("{manifest_dir}/data/bip39-english.json"),
        )
        .unwrap();
        for cw in CHECKSUM_CRC_32.iter().chain(CHECKSUM_ADD_31.iter()) {
            for lw in wl.words() {
                if lw.len().abs_diff(cw.len()) > 2 {
                    continue;
                }
                assert!(
                    !(lw.starts_with(cw) || cw.starts_with(lw.as_str())),
                    "checksum word '{cw}' is within two letters of BIP-39 '{lw}'"
                );
            }
        }
    }

    #[test]
    fn checksum_vocabulary_has_no_duplicates() {
        let mut all: Vec<&str> = CHECKSUM_CRC_32.iter().chain(CHECKSUM_ADD_31.iter()).copied().collect();
        all.sort_unstable();
        all.windows(2).for_each(|w| assert_ne!(w[0], w[1], "duplicate checksum word {}", w[0]));
    }

    /// Worked examples from the spec ("Optional Terminal Checksum" > Examples).
    #[test]
    fn spec_worked_examples() {
        let manifest_dir = env!("CARGO_MANIFEST_DIR");
        let wl = crate::wordlist::Wordlist::load(
            format!("{manifest_dir}/data/bip39-english.json"),
        )
        .unwrap();

        // Example 1: NYC. CRC-8 = 0x1E, 0x1E % 32 = 30 -> "hermit"
        let nyc = ["grape", "column", "hip"];
        assert_eq!(compute_terminal_checksum_crc8(&nyc, &wl).unwrap(), 30);
        assert_eq!(CHECKSUM_CRC_32[30], "hermit");
        // Additive: 1x47 + 2x78 + 3x33 = 302, 302 % 31 = 23 -> "tremor"
        assert_eq!(compute_terminal_checksum_simple(&nyc), 23);
        assert_eq!(CHECKSUM_ADD_31[23], "tremor");

        // Example 2: London. CRC-8 = 0x84, 0x84 % 32 = 4 -> "burgundy"
        let london = ["kit", "puzzle"];
        assert_eq!(compute_terminal_checksum_crc8(&london, &wl).unwrap(), 4);
        assert_eq!(CHECKSUM_CRC_32[4], "burgundy");

        // Error-detection vectors from the spec.
        assert_eq!(
            CHECKSUM_CRC_32[compute_terminal_checksum_crc8(&["grape", "color", "hip"], &wl).unwrap() as usize],
            "burgundy"
        );
        assert_eq!(
            CHECKSUM_CRC_32[compute_terminal_checksum_crc8(&["grape", "hip"], &wl).unwrap() as usize],
            "triad"
        );
    }

    /// The whole point of position weighting: a plain letter sum is unchanged by
    /// transposing two words, so every permutation of a phrase would validate.
    #[test]
    fn additive_checksum_detects_transposition() {
        let base = compute_terminal_checksum_simple(&["grape", "column", "hip"]);
        assert_eq!(CHECKSUM_ADD_31[base as usize], "tremor");
        for permuted in [["grape", "hip", "column"], ["hip", "column", "grape"]] {
            assert_ne!(
                compute_terminal_checksum_simple(&permuted),
                base,
                "transposition {permuted:?} must not produce the same checksum"
            );
        }
        // Spec vectors for those permutations.
        assert_eq!(
            CHECKSUM_ADD_31[compute_terminal_checksum_simple(&["grape", "hip", "column"]) as usize],
            "garnet"
        );
        assert_eq!(
            CHECKSUM_ADD_31[compute_terminal_checksum_simple(&["hip", "column", "grape"]) as usize],
            "tarmac"
        );
    }

    /// The ~1-in-31 residual false negative, pinned deliberately. The letter sums
    /// of "column" and "grape" differ by exactly 31, so swapping words 1 and 2
    /// shifts the index by (1-2)*31 = 0 mod 31 and the corruption survives.
    /// A terminal checksum reduces the chance of accepting a corrupted phrase;
    /// it does not eliminate it.
    #[test]
    fn additive_checksum_has_a_known_residual_false_negative() {
        let good = compute_terminal_checksum_simple(&["grape", "column", "hip"]);
        let bad = compute_terminal_checksum_simple(&["column", "grape", "hip"]);
        assert_eq!(good, bad, "this collision is expected and documented in the spec");
        assert_eq!(CHECKSUM_ADD_31[bad as usize], "tremor");
    }

    /// Every position weight and every weight difference must be invertible mod 31,
    /// which is what makes detection uniform across positions and error classes.
    /// This fails for any power-of-two modulus.
    #[test]
    fn additive_modulus_is_coprime_to_all_weights_and_differences() {
        fn gcd(a: u32, b: u32) -> u32 { if b == 0 { a } else { gcd(b, a % b) } }
        const M: u32 = 31;
        assert_eq!(CHECKSUM_ADD_31.len() as u32, M);
        for i in 1..=6u32 {
            assert_eq!(gcd(i, M), 1, "weight {i} shares a factor with {M}");
            for j in (i + 1)..=6u32 {
                assert_eq!(gcd(j - i, M), 1, "weight difference {} shares a factor with {M}", j - i);
            }
        }
    }

    #[test]
    fn simple_checksum_deterministic() {
        let words: &[&str] = &["grape", "column", "hip"];
        let c1 = compute_terminal_checksum_simple(words);
        let c2 = compute_terminal_checksum_simple(words);
        assert_eq!(c1, c2);
        assert!(c1 < 32);
    }
}
