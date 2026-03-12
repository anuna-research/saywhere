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

/// Compute simple additive terminal checksum (hand-calculable fallback).
pub fn compute_terminal_checksum_simple(location_words: &[&str]) -> u8 {
    let total: u32 = location_words
        .iter()
        .map(|word| {
            word.chars()
                .map(|c| (c.to_ascii_lowercase() as u32) - ('a' as u32) + 1)
                .sum::<u32>()
        })
        .sum();
    (total % 32) as u8
}

/// The 32-word checksum vocabulary.
/// All words are distinct from BIP-39 (per spec Section 5.3).
/// Colors (0-15), Animals (16-31).
pub const CHECKSUM_32: [&str; 32] = [
    "red", "amber", "khaki", "teal", "cyan", "purple", "maroon", "scarlet",
    "crimson", "white", "gray", "slate", "mauve", "lilac", "magenta", "beige",
    "bear", "crow", "emu", "heron", "jay", "lark", "moose", "newt",
    "orca", "owl", "quail", "seal", "squid", "stork", "toad", "wren",
];

/// Check if a word is from the checksum vocabulary.
pub fn is_checksum_word(word: &str) -> bool {
    CHECKSUM_32.contains(&word)
}

/// Get checksum word by index (0-31).
pub fn get_checksum_word(index: u8) -> Result<&'static str> {
    if index < 32 {
        Ok(CHECKSUM_32[index as usize])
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

/// Validate terminal checksum, trying CRC-8 first, then simple fallback.
pub fn validate_terminal_checksum(
    location_words: &[&str],
    provided_checksum: &str,
    wordlist: &Wordlist,
) -> Result<ChecksumValidation> {
    let crc8_index = compute_terminal_checksum_crc8(location_words, wordlist)?;
    let simple_index = compute_terminal_checksum_simple(location_words);

    if provided_checksum == CHECKSUM_32[crc8_index as usize] {
        Ok(ChecksumValidation::Crc8Valid)
    } else if provided_checksum == CHECKSUM_32[simple_index as usize] {
        Ok(ChecksumValidation::SimpleValid)
    } else {
        Ok(ChecksumValidation::Invalid)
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
        assert_eq!(CHECKSUM_32.len(), 32);
        assert_eq!(CHECKSUM_32[0], "red");
        assert_eq!(CHECKSUM_32[31], "wren");
        assert!(is_checksum_word("red"));
        assert!(is_checksum_word("wren"));
        assert!(!is_checksum_word("hello"));
    }

    #[test]
    fn get_checksum_word_works() {
        assert_eq!(get_checksum_word(0).unwrap(), "red");
        assert_eq!(get_checksum_word(31).unwrap(), "wren");
        assert!(get_checksum_word(32).is_err());
    }

    #[test]
    fn checksum_vocabulary_disjoint_from_bip39() {
        let manifest_dir = env!("CARGO_MANIFEST_DIR");
        let wl = crate::wordlist::Wordlist::load(
            format!("{manifest_dir}/data/bip39-english.json"),
        )
        .unwrap();
        for word in &CHECKSUM_32 {
            assert!(
                wl.word_to_index(word).is_none(),
                "CHECKSUM-32 word '{}' must NOT appear in BIP-39 wordlist",
                word
            );
        }
    }

    #[test]
    fn simple_checksum_deterministic() {
        let words = &["grape", "column", "hip"];
        let c1 = compute_terminal_checksum_simple(words);
        let c2 = compute_terminal_checksum_simple(words);
        assert_eq!(c1, c2);
        assert!(c1 < 32);
    }
}
