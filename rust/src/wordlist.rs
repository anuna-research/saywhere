use crate::error::{Result, SaywhereError};
use serde::Deserialize;
use sha2::{Digest, Sha256};
use std::collections::HashMap;
use std::path::Path;

/// SHA-256 of the canonical serialization of the English wordlist pinned by
/// the spec ("Canonical Wordlist and Integrity"): each word in index order,
/// UTF-8, every word terminated by a single LF, no other octets. This is the
/// digest of the official BIP-39 `english.txt` bytes.
pub const CANONICAL_EN_SHA256: &str =
    "2f5eed53a4727b4bf8880d8f3f199efc90e58503646d9ff8eff3a2ed3b24dbda";

/// Compute the SHA-256 hex digest of a wordlist's canonical serialization.
///
/// The serialization is independent of the container the words were loaded
/// from (JSON, plain text, embedded array): the words themselves, joined and
/// terminated by LF. Hashing a container file directly is NOT a substitute.
pub fn canonical_digest(words: &[String]) -> String {
    let mut hasher = Sha256::new();
    for word in words {
        hasher.update(word.as_bytes());
        hasher.update(b"\n");
    }
    format!("{:x}", hasher.finalize())
}

#[derive(Debug, Clone)]
pub struct Wordlist {
    pub version: String,
    pub language: String,
    words: Vec<String>,
    word_index_map: HashMap<String, usize>,
}

#[derive(Deserialize)]
struct WordlistJson {
    words: Vec<String>,
}

impl Wordlist {
    pub fn from_words(words: Vec<String>) -> Result<Self> {
        if words.len() != 2048 {
            return Err(SaywhereError::InvalidWordlistSize(words.len()));
        }

        // Check for duplicates
        let mut seen = HashMap::with_capacity(2048);
        for (i, word) in words.iter().enumerate() {
            if seen.insert(word.clone(), i).is_some() {
                return Err(SaywhereError::DuplicateWords);
            }
        }

        // Validate each word
        for word in &words {
            validate_word(word)?;
        }

        // Verify the canonical-serialization digest (spec MUST): this
        // implementation supports exactly one wordlist identity, en/1.0.0,
        // and a mismatch is fatal.
        let actual = canonical_digest(&words);
        if actual != CANONICAL_EN_SHA256 {
            return Err(SaywhereError::WordlistDigestMismatch {
                expected: CANONICAL_EN_SHA256.to_string(),
                actual,
            });
        }

        let word_index_map = seen;

        Ok(Self {
            version: "1.0.0".to_string(),
            language: "en".to_string(),
            words,
            word_index_map,
        })
    }

    pub fn load<P: AsRef<Path>>(path: P) -> Result<Self> {
        let data = std::fs::read_to_string(path)?;
        let parsed: WordlistJson = serde_json::from_str(&data)?;
        Self::from_words(parsed.words)
    }

    pub fn word_to_index(&self, word: &str) -> Option<usize> {
        self.word_index_map.get(word).copied()
    }

    pub fn index_to_word(&self, index: usize) -> Option<&str> {
        self.words.get(index).map(|s| s.as_str())
    }

    pub fn word_count(&self) -> usize {
        self.words.len()
    }

    pub fn words(&self) -> &[String] {
        &self.words
    }
}

fn validate_word(word: &str) -> Result<()> {
    if word.len() < 3
        || word.len() > 15
        || !word.chars().all(|c| c.is_ascii_lowercase())
    {
        return Err(SaywhereError::InvalidWordFormat(word.to_string()));
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn test_wordlist_path() -> String {
        let manifest_dir = env!("CARGO_MANIFEST_DIR");
        format!("{}/data/bip39-english.json", manifest_dir)
    }

    #[test]
    fn load_bip39_wordlist() {
        let wl = Wordlist::load(test_wordlist_path()).unwrap();
        assert_eq!(wl.word_count(), 2048);
    }

    #[test]
    fn word_to_index_roundtrip() {
        let wl = Wordlist::load(test_wordlist_path()).unwrap();
        for i in 0..2048 {
            let word = wl.index_to_word(i).unwrap();
            let idx = wl.word_to_index(word).unwrap();
            assert_eq!(i, idx);
        }
    }

    #[test]
    fn unknown_word_returns_none() {
        let wl = Wordlist::load(test_wordlist_path()).unwrap();
        assert!(wl.word_to_index("zzzznotaword").is_none());
    }

    #[test]
    fn index_out_of_range_returns_none() {
        let wl = Wordlist::load(test_wordlist_path()).unwrap();
        assert!(wl.index_to_word(9999).is_none());
    }

    #[test]
    fn validate_word_format() {
        assert!(validate_word("abc").is_ok());
        assert!(validate_word("abandon").is_ok());
        assert!(validate_word("ab").is_err()); // too short
        assert!(validate_word("ABC").is_err()); // uppercase
        assert!(validate_word("abc123").is_err()); // digits
    }

    #[test]
    fn reject_wrong_size_wordlist() {
        let words: Vec<String> = (0..100).map(|i| format!("word{:04}", i)).collect();
        assert!(Wordlist::from_words(words).is_err());
    }

    #[test]
    fn canonical_digest_matches_pinned_value() {
        let wl = Wordlist::load(test_wordlist_path()).unwrap();
        assert_eq!(canonical_digest(wl.words()), CANONICAL_EN_SHA256);
    }

    /// One wrong word must be a fatal digest mismatch (spec MUST), even though
    /// the list still has 2048 unique, well-formed words. Swapping two words
    /// (reordering) must fail the same way.
    #[test]
    fn reject_tampered_wordlist() {
        let wl = Wordlist::load(test_wordlist_path()).unwrap();

        let mut altered: Vec<String> = wl.words().to_vec();
        altered[814] = "grapes".to_string(); // still valid format, wrong word
        assert!(matches!(
            Wordlist::from_words(altered),
            Err(SaywhereError::WordlistDigestMismatch { .. })
        ));

        let mut reordered: Vec<String> = wl.words().to_vec();
        reordered.swap(0, 1);
        assert!(matches!(
            Wordlist::from_words(reordered),
            Err(SaywhereError::WordlistDigestMismatch { .. })
        ));
    }
}
