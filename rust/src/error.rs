use thiserror::Error;

#[derive(Debug, Error)]
pub enum SaywhereError {
    #[error("invalid latitude {0}: must be in range [-90, 90]")]
    InvalidLatitude(f64),

    #[error("invalid longitude {0}: must be in range [-180, 180]")]
    InvalidLongitude(f64),

    #[error("altitude out of range {0}: must be in range [-30000, 30000]")]
    AltitudeOutOfRange(f64),

    #[error("invalid precision {0}: must be 1-6")]
    InvalidPrecision(usize),

    #[error("invalid geohash character: {0}")]
    InvalidGeohashChar(char),

    #[error("word not found in wordlist: {0}")]
    WordNotFound(String),

    #[error("invalid word format: {0}")]
    InvalidWordFormat(String),

    #[error("parity check failed for word index {0}")]
    ParityCheckFailed(u16),

    #[error("invalid phrase length {0}: must be 1-6 words")]
    InvalidPhraseLength(usize),

    #[error("wordlist must contain exactly 2048 words, got {0}")]
    InvalidWordlistSize(usize),

    #[error("wordlist contains duplicate words")]
    DuplicateWords,

    #[error(
        "wordlist digest mismatch: canonical serialization hashes to {actual}, expected {expected}"
    )]
    WordlistDigestMismatch { expected: String, actual: String },

    #[error("checksum index out of range: {0}")]
    ChecksumIndexOutOfRange(u8),

    #[error("terminal checksum validation failed: expected {expected}, got {provided}")]
    TerminalChecksumFailed {
        expected: String,
        provided: String,
    },

    #[error("invalid altitude format: {0}")]
    InvalidAltitudeFormat(String),

    #[error("IO error: {0}")]
    Io(#[from] std::io::Error),

    #[error("JSON error: {0}")]
    Json(#[from] serde_json::Error),
}

pub type Result<T> = std::result::Result<T, SaywhereError>;
