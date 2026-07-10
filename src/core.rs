use crate::checksum::{
    compute_terminal_checksum_crc8, compute_word_with_parity, expected_checksum_word,
    extract_chunk_from_word_index, is_checksum_word, validate_terminal_checksum,
    validate_word_parity, ChecksumValidation, CHECKSUM_CRC_32,
};
use crate::error::{Result, SaywhereError};
use crate::geohash::{base32_char_to_index, base32_index_to_char, geohash_decode, geohash_encode};
use crate::wordlist::Wordlist;

// Altitude is signed metres above the WGS-84 ellipsoid (spec "Altitude Support").
// There is deliberately no unit/step system: the value on the wire is always metres.
const MIN_ALTITUDE_METRES: f64 = -30000.0;
const MAX_ALTITUDE_METRES: f64 = 30000.0;

#[derive(Debug, Clone, Copy)]
pub struct Coordinates {
    pub latitude: f64,
    pub longitude: f64,
    pub altitude: f64,
}

#[derive(Debug, Clone, Copy)]
pub struct Bounds {
    pub lat_min: f64,
    pub lat_max: f64,
    pub lon_min: f64,
    pub lon_max: f64,
    pub alt_min: f64,
    pub alt_max: f64,
}

/// Result of decoding a SayWhere phrase (spec "Decoding Algorithm").
#[derive(Debug, Clone)]
pub struct DecodeResult {
    pub coordinates: Coordinates,
    pub bounds: Bounds,
    pub precision: usize,
    pub wordlist_version: String,
    /// Whether a terminal checksum was present and valid.
    pub checksum_valid: Option<ChecksumValidation>,
    /// Altitude in metres above the WGS-84 ellipsoid, if the phrase carried one.
    pub altitude_metres: Option<f64>,
}

fn validate_coordinates(lat: f64, lon: f64, alt: f64) -> Result<()> {
    if !(-90.0..=90.0).contains(&lat) {
        return Err(SaywhereError::InvalidLatitude(lat));
    }
    if !(-180.0..=180.0).contains(&lon) {
        return Err(SaywhereError::InvalidLongitude(lon));
    }
    if !(-30000.0..=30000.0).contains(&alt) {
        return Err(SaywhereError::AltitudeOutOfRange(alt));
    }
    Ok(())
}

/// Convert a 2-character geohash chunk at position to word index with parity.
fn geohash_chunk_to_word_index(geohash: &str, position: usize) -> Result<u16> {
    let start = position * 2;
    let chars: Vec<char> = geohash.chars().skip(start).take(2).collect();
    let c1_idx = base32_char_to_index(chars[0])? as u16;
    let c2_idx = base32_char_to_index(chars[1])? as u16;
    let chunk_value = c1_idx * 32 + c2_idx;
    Ok(compute_word_with_parity(chunk_value))
}

/// Encode geographic coordinates to hierarchical SayWhere phrases (Section 5.1).
///
/// Returns a list of phrases with increasing precision:
/// `["word1", "word1.word2", "word1.word2.word3", ...]`
pub fn encode_hierarchical(
    latitude: f64,
    longitude: f64,
    max_precision: usize,
    wordlist: &Wordlist,
) -> Result<Vec<String>> {
    validate_coordinates(latitude, longitude, 0.0)?;

    if !(1..=6).contains(&max_precision) {
        return Err(SaywhereError::InvalidPrecision(max_precision));
    }

    if wordlist.word_count() != 2048 {
        return Err(SaywhereError::InvalidWordlistSize(wordlist.word_count()));
    }

    let geohash = geohash_encode(latitude, longitude, max_precision * 2);

    let mut phrases = Vec::with_capacity(max_precision);
    for word_count in 1..=max_precision {
        let mut words = Vec::with_capacity(word_count);
        for pos in 0..word_count {
            let word_index = geohash_chunk_to_word_index(&geohash, pos)?;
            let word = wordlist
                .index_to_word(word_index as usize)
                .ok_or(SaywhereError::WordNotFound(format!("index {word_index}")))?;
            words.push(word);
        }
        phrases.push(words.join("."));
    }

    Ok(phrases)
}

/// Encode coordinates with terminal checksum appended (spec "Optional Terminal Checksum").
///
/// Returns a single phrase at the given precision with the CRC-8 checksum word appended.
/// Example: `"grape.column.hip.hermit"` (3 location words + 1 checksum word).
pub fn encode_with_checksum(
    latitude: f64,
    longitude: f64,
    num_words: usize,
    wordlist: &Wordlist,
) -> Result<String> {
    let phrases = encode_hierarchical(latitude, longitude, num_words, wordlist)?;
    let location_phrase = &phrases[num_words - 1];
    let location_words: Vec<&str> = location_phrase.split('.').collect();

    let checksum_index = compute_terminal_checksum_crc8(&location_words, wordlist)?;
    let checksum_word = CHECKSUM_CRC_32[checksum_index as usize];

    Ok(format!("{location_phrase}.{checksum_word}"))
}

/// Parse the altitude component of a phrase: signed metres above the WGS-84
/// ellipsoid, with an optional fraction of at most two digits.
///
/// Grammar (spec "Parsing Grammar"): `[ "-" ] 1*5DIGIT [ "." 1*2DIGIT ]`
pub fn parse_altitude_metres(s: &str) -> Result<f64> {
    let invalid = || SaywhereError::InvalidAltitudeFormat(s.to_string());

    let digits = s.strip_prefix('-').unwrap_or(s);
    let (int_part, frac_part) = match digits.split_once('.') {
        Some((i, f)) => (i, Some(f)),
        None => (digits, None),
    };

    let is_digits = |p: &str| !p.is_empty() && p.bytes().all(|b| b.is_ascii_digit());
    if !is_digits(int_part) || int_part.len() > 5 {
        return Err(invalid());
    }
    if let Some(f) = frac_part {
        if !is_digits(f) || f.len() > 2 {
            return Err(invalid());
        }
    }

    let metres: f64 = s.parse().map_err(|_| invalid())?;
    if !(MIN_ALTITUDE_METRES..=MAX_ALTITUDE_METRES).contains(&metres) {
        return Err(SaywhereError::AltitudeOutOfRange(metres));
    }
    Ok(metres)
}

/// Render altitude in canonical form: no leading "+", no trailing ".0", at most
/// two fraction digits (spec "Canonical Form").
pub fn format_altitude_metres(metres: f64) -> Result<String> {
    if !(MIN_ALTITUDE_METRES..=MAX_ALTITUDE_METRES).contains(&metres) {
        return Err(SaywhereError::AltitudeOutOfRange(metres));
    }
    // Round to the two fraction digits the grammar allows, then drop a trailing ".0".
    let rounded = (metres * 100.0).round() / 100.0;
    let mut s = format!("{rounded:.2}");
    while s.ends_with('0') {
        s.pop();
    }
    if s.ends_with('.') {
        s.pop();
    }
    Ok(s)
}

/// Encode a full SayWhere phrase with optional checksum and altitude (spec "URN Format").
///
/// Format: `"word1.word2.word3[.checksum][:altitude]"`, where altitude is signed
/// metres above the WGS-84 ellipsoid.
pub fn encode_full(
    latitude: f64,
    longitude: f64,
    num_words: usize,
    wordlist: &Wordlist,
    checksum: bool,
    altitude_metres: Option<f64>,
) -> Result<String> {
    let mut phrase = if checksum {
        encode_with_checksum(latitude, longitude, num_words, wordlist)?
    } else {
        let phrases = encode_hierarchical(latitude, longitude, num_words, wordlist)?;
        phrases[num_words - 1].clone()
    };

    // Canonical form omits an all-zero altitude rather than writing ":0".
    match altitude_metres {
        Some(metres) if metres != 0.0 => {
            phrase = format!("{phrase}:{}", format_altitude_metres(metres)?);
        }
        _ => {}
    }

    Ok(phrase)
}

/// Decode a word index back to its 2-character geohash chunk.
fn word_index_to_geohash_chunk(word_index: u16) -> Result<String> {
    if !validate_word_parity(word_index) {
        return Err(SaywhereError::ParityCheckFailed(word_index));
    }
    let chunk_value = extract_chunk_from_word_index(word_index);
    let c1_idx = (chunk_value / 32) as u8;
    let c2_idx = (chunk_value % 32) as u8;
    let mut s = String::with_capacity(2);
    s.push(base32_index_to_char(c1_idx));
    s.push(base32_index_to_char(c2_idx));
    Ok(s)
}

/// Decode location words (no checksum detection) to coordinates.
fn decode_location_words(words: &[&str], wordlist: &Wordlist) -> Result<DecodeResult> {
    let word_count = words.len();

    if !(1..=6).contains(&word_count) {
        return Err(SaywhereError::InvalidPhraseLength(word_count));
    }

    // Validate word format
    for word in words {
        if word.len() < 3
            || word.len() > 8
            || !word.chars().all(|c| c.is_ascii_lowercase())
        {
            return Err(SaywhereError::InvalidWordFormat(word.to_string()));
        }
    }

    // Look up word indices
    let word_indices: Vec<u16> = words
        .iter()
        .map(|word| {
            wordlist
                .word_to_index(word)
                .map(|idx| idx as u16)
                .ok_or_else(|| SaywhereError::WordNotFound(word.to_string()))
        })
        .collect::<Result<_>>()?;

    // Reconstruct geohash
    let mut geohash = String::with_capacity(word_count * 2);
    for &idx in &word_indices {
        geohash.push_str(&word_index_to_geohash_chunk(idx)?);
    }

    // Decode geohash
    let gh_result = geohash_decode(&geohash)?;

    Ok(DecodeResult {
        coordinates: Coordinates {
            latitude: gh_result.latitude,
            longitude: gh_result.longitude,
            altitude: 0.0,
        },
        bounds: Bounds {
            lat_min: gh_result.latitude - gh_result.lat_error,
            lat_max: gh_result.latitude + gh_result.lat_error,
            lon_min: gh_result.longitude - gh_result.lon_error,
            lon_max: gh_result.longitude + gh_result.lon_error,
            alt_min: 0.0,
            alt_max: 0.0,
        },
        precision: word_count,
        wordlist_version: "1.0.0".to_string(),
        checksum_valid: None,
        altitude_metres: None,
    })
}

/// Decode hierarchical SayWhere phrase with checksum detection (spec "Decoding Algorithm").
///
/// Automatically detects and validates terminal checksum words from the CHECKSUM-32
/// vocabulary. If the last word is a checksum word, it is separated from the location
/// words and validated. Returns an error if a checksum word is present but invalid.
///
/// Also handles the optional altitude component after a colon, in signed metres
/// above the WGS-84 ellipsoid: `"word1.word2.word3.checksum:altitude"`
pub fn decode_hierarchical(
    phrase: &str,
    wordlist: &Wordlist,
) -> Result<DecodeResult> {
    // Split off the optional altitude component: signed metres above the ellipsoid.
    let (word_phrase, altitude_metres) = match phrase.rfind(':') {
        Some(colon_pos) => (
            &phrase[..colon_pos],
            Some(parse_altitude_metres(&phrase[colon_pos + 1..])?),
        ),
        None => (phrase, None),
    };

    let tokens: Vec<&str> = word_phrase.split('.').collect();

    // Detect and strip an optional terminal checksum word. CHECKSUM-32 is disjoint
    // from BIP-39, so a trailing checksum word is never a location word and this
    // test is unambiguous.
    //
    // The checksum MUST be removed before the location-word count is validated,
    // otherwise a fully-validated 6-word phrase (6 location words + 1 checksum
    // word = 7 tokens) would be wrongly rejected as too long.
    let (checksum_word, words) = match tokens.split_last() {
        Some((last, rest)) if !rest.is_empty() && is_checksum_word(last) => (Some(*last), rest),
        _ => (None, tokens.as_slice()),
    };

    if !(1..=6).contains(&words.len()) {
        return Err(SaywhereError::InvalidPhraseLength(words.len()));
    }

    // A checksum word that is present but does not validate is an error: the
    // phrase was corrupted in transit. It is never reinterpreted as a location word.
    let checksum_valid = match checksum_word {
        Some(provided) => match validate_terminal_checksum(words, provided, wordlist)? {
            validation @ (ChecksumValidation::Crc8Valid | ChecksumValidation::SimpleValid) => {
                Some(validation)
            }
            ChecksumValidation::Invalid => {
                return Err(SaywhereError::TerminalChecksumFailed {
                    expected: expected_checksum_word(words, provided, wordlist)?.to_string(),
                    provided: provided.to_string(),
                });
            }
        },
        None => None,
    };

    let mut result = decode_location_words(words, wordlist)?;
    result.checksum_valid = checksum_valid;
    result.altitude_metres = altitude_metres;
    if let Some(metres) = altitude_metres {
        result.coordinates.altitude = metres;
    }
    Ok(result)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn load_wordlist() -> Wordlist {
        let manifest_dir = env!("CARGO_MANIFEST_DIR");
        Wordlist::load(format!("{}/data/bip39-english.json", manifest_dir)).unwrap()
    }

    // === Coordinate validation ===

    #[test]
    fn invalid_latitude_high() {
        let wl = load_wordlist();
        assert!(encode_hierarchical(91.0, 0.0, 3, &wl).is_err());
    }

    #[test]
    fn invalid_latitude_low() {
        let wl = load_wordlist();
        assert!(encode_hierarchical(-91.0, 0.0, 3, &wl).is_err());
    }

    #[test]
    fn invalid_longitude_high() {
        let wl = load_wordlist();
        assert!(encode_hierarchical(0.0, 181.0, 3, &wl).is_err());
    }

    #[test]
    fn invalid_longitude_low() {
        let wl = load_wordlist();
        assert!(encode_hierarchical(0.0, -181.0, 3, &wl).is_err());
    }

    #[test]
    fn invalid_precision_high() {
        let wl = load_wordlist();
        assert!(encode_hierarchical(40.7128, -74.0060, 7, &wl).is_err());
    }

    #[test]
    fn invalid_precision_low() {
        let wl = load_wordlist();
        assert!(encode_hierarchical(40.7128, -74.0060, 0, &wl).is_err());
    }

    // === Encoding tests ===

    #[test]
    fn encode_nyc_precision_1() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 1, &wl).unwrap();
        assert_eq!(phrases.len(), 1);
        assert!(!phrases[0].contains('.'));
    }

    #[test]
    fn encode_nyc_precision_2() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 2, &wl).unwrap();
        assert_eq!(phrases.len(), 2);
        assert_eq!(phrases[1].split('.').count(), 2);
    }

    #[test]
    fn encode_nyc_precision_3() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 3, &wl).unwrap();
        assert_eq!(phrases.len(), 3);
        assert_eq!(phrases[2].split('.').count(), 3);
    }

    #[test]
    fn encode_nyc_precision_4() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 4, &wl).unwrap();
        assert_eq!(phrases.len(), 4);
        assert_eq!(phrases[3].split('.').count(), 4);
    }

    #[test]
    fn encode_nyc_precision_5() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 5, &wl).unwrap();
        assert_eq!(phrases.len(), 5);
        assert_eq!(phrases[4].split('.').count(), 5);
    }

    #[test]
    fn encode_tokyo() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(35.6762, 139.6503, 3, &wl).unwrap();
        assert_eq!(phrases.len(), 3);
    }

    #[test]
    fn encode_sydney() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(-33.8688, 151.2093, 3, &wl).unwrap();
        assert_eq!(phrases.len(), 3);
    }

    #[test]
    fn encode_london() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(51.5074, -0.1278, 3, &wl).unwrap();
        assert_eq!(phrases.len(), 3);
    }

    #[test]
    fn encode_null_island() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(0.0, 0.0, 3, &wl).unwrap();
        assert_eq!(phrases.len(), 3);
    }

    #[test]
    fn encode_north_pole() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(90.0, 0.0, 3, &wl).unwrap();
        assert_eq!(phrases.len(), 3);
    }

    #[test]
    fn encode_south_pole() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(-90.0, 0.0, 3, &wl).unwrap();
        assert_eq!(phrases.len(), 3);
    }

    #[test]
    fn encode_prime_meridian() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(51.4778, 0.0, 3, &wl).unwrap();
        assert_eq!(phrases.len(), 3);
    }

    #[test]
    fn encode_date_line() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(0.0, 180.0, 3, &wl).unwrap();
        assert_eq!(phrases.len(), 3);
    }

    // === Decoding tests ===

    #[test]
    fn decode_nyc_precision_1() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 1, &wl).unwrap();
        let result = decode_hierarchical(&phrases[0], &wl).unwrap();
        let lat = result.coordinates.latitude;
        let lon = result.coordinates.longitude;
        assert!(lat >= 38.0 && lat <= 44.0);
        assert!(lon >= -80.0 && lon <= -68.0);
        assert!(result.checksum_valid.is_none());
    }

    #[test]
    fn decode_nyc_precision_3() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 3, &wl).unwrap();
        let result = decode_hierarchical(&phrases[2], &wl).unwrap();
        let lat = result.coordinates.latitude;
        let lon = result.coordinates.longitude;
        assert!(lat >= 40.70 && lat <= 40.72);
        assert!(lon >= -74.02 && lon <= -73.99);
    }

    #[test]
    fn decode_tokyo_precision_3() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(35.6762, 139.6503, 3, &wl).unwrap();
        let result = decode_hierarchical(&phrases[2], &wl).unwrap();
        let lat = result.coordinates.latitude;
        let lon = result.coordinates.longitude;
        assert!(lat >= 35.66 && lat <= 35.69);
        assert!(lon >= 139.63 && lon <= 139.67);
    }

    #[test]
    fn decode_sydney_precision_3() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(-33.8688, 151.2093, 3, &wl).unwrap();
        let result = decode_hierarchical(&phrases[2], &wl).unwrap();
        let lat = result.coordinates.latitude;
        let lon = result.coordinates.longitude;
        assert!(lat >= -33.88 && lat <= -33.85);
        assert!(lon >= 151.19 && lon <= 151.23);
    }

    #[test]
    fn decode_invalid_phrase() {
        let wl = load_wordlist();
        assert!(decode_hierarchical("not-a-valid-phrase-format", &wl).is_err());
    }

    #[test]
    fn decode_too_many_words() {
        let wl = load_wordlist();
        assert!(decode_hierarchical("word1.word2.word3.word4.word5.word6.word7", &wl).is_err());
    }

    // === Roundtrip tests ===

    #[test]
    fn nyc_roundtrip_precision_1() {
        let wl = load_wordlist();
        let orig_lat = 40.7128;
        let orig_lon = -74.0060;
        let phrases = encode_hierarchical(orig_lat, orig_lon, 1, &wl).unwrap();
        let result = decode_hierarchical(&phrases[0], &wl).unwrap();
        let lat_error = (result.bounds.lat_max - result.bounds.lat_min) / 2.0;
        let lon_error = (result.bounds.lon_max - result.bounds.lon_min) / 2.0;
        assert!((result.coordinates.latitude - orig_lat).abs() <= lat_error);
        assert!((result.coordinates.longitude - orig_lon).abs() <= lon_error);
        assert!(lat_error < 4.0);
        assert!(lon_error < 7.0);
    }

    #[test]
    fn nyc_roundtrip_precision_3() {
        let wl = load_wordlist();
        let orig_lat = 40.7128;
        let orig_lon = -74.0060;
        let phrases = encode_hierarchical(orig_lat, orig_lon, 3, &wl).unwrap();
        let result = decode_hierarchical(&phrases[2], &wl).unwrap();
        let lat_error = (result.bounds.lat_max - result.bounds.lat_min) / 2.0;
        let lon_error = (result.bounds.lon_max - result.bounds.lon_min) / 2.0;
        assert!((result.coordinates.latitude - orig_lat).abs() <= lat_error);
        assert!((result.coordinates.longitude - orig_lon).abs() <= lon_error);
        assert!(lat_error < 0.01);
        assert!(lon_error < 0.01);
    }

    #[test]
    fn nyc_roundtrip_precision_5() {
        let wl = load_wordlist();
        let orig_lat = 40.7128;
        let orig_lon = -74.0060;
        let phrases = encode_hierarchical(orig_lat, orig_lon, 5, &wl).unwrap();
        let result = decode_hierarchical(&phrases[4], &wl).unwrap();
        let lat_error = (result.bounds.lat_max - result.bounds.lat_min) / 2.0;
        let lon_error = (result.bounds.lon_max - result.bounds.lon_min) / 2.0;
        assert!((result.coordinates.latitude - orig_lat).abs() <= lat_error);
        assert!((result.coordinates.longitude - orig_lon).abs() <= lon_error);
        assert!(lat_error < 0.0001);
        assert!(lon_error < 0.0001);
    }

    #[test]
    fn tokyo_roundtrip_precision_3() {
        let wl = load_wordlist();
        let orig_lat = 35.6762;
        let orig_lon = 139.6503;
        let phrases = encode_hierarchical(orig_lat, orig_lon, 3, &wl).unwrap();
        let result = decode_hierarchical(&phrases[2], &wl).unwrap();
        let lat_error = (result.bounds.lat_max - result.bounds.lat_min) / 2.0;
        assert!((result.coordinates.latitude - orig_lat).abs() <= lat_error);
    }

    #[test]
    fn sydney_roundtrip_precision_3() {
        let wl = load_wordlist();
        let orig_lat = -33.8688;
        let orig_lon = 151.2093;
        let phrases = encode_hierarchical(orig_lat, orig_lon, 3, &wl).unwrap();
        let result = decode_hierarchical(&phrases[2], &wl).unwrap();
        let lat_error = (result.bounds.lat_max - result.bounds.lat_min) / 2.0;
        assert!((result.coordinates.latitude - orig_lat).abs() <= lat_error);
    }

    #[test]
    fn null_island_roundtrip_precision_3() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(0.0, 0.0, 3, &wl).unwrap();
        let result = decode_hierarchical(&phrases[2], &wl).unwrap();
        let lat_error = (result.bounds.lat_max - result.bounds.lat_min) / 2.0;
        assert!((result.coordinates.latitude - 0.0).abs() <= lat_error);
    }

    // === Hierarchical prefix preservation ===

    #[test]
    fn nyc_phrases_share_prefix() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 5, &wl).unwrap();
        assert_eq!(phrases.len(), 5);
        for i in 0..4 {
            assert!(
                phrases[i + 1].starts_with(&phrases[i]),
                "phrase[{}] '{}' should be prefix of phrase[{}] '{}'",
                i, phrases[i], i + 1, phrases[i + 1]
            );
        }
    }

    #[test]
    fn shorter_phrase_bounds_contain_longer() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 3, &wl).unwrap();
        let result2 = decode_hierarchical(&phrases[1], &wl).unwrap();
        let result3 = decode_hierarchical(&phrases[2], &wl).unwrap();
        let lat3 = result3.coordinates.latitude;
        let lon3 = result3.coordinates.longitude;
        assert!(lat3 >= result2.bounds.lat_min && lat3 <= result2.bounds.lat_max);
        assert!(lon3 >= result2.bounds.lon_min && lon3 <= result2.bounds.lon_max);
    }

    // === Terminal checksum tests ===

    #[test]
    fn encode_nyc_with_checksum() {
        let wl = load_wordlist();
        // Spec Example 1: grape.column.hip -> checksum "hermit"
        let phrase = encode_with_checksum(40.7128, -74.0060, 3, &wl).unwrap();
        assert_eq!(phrase, "grape.column.hip.hermit");
    }

    #[test]
    fn encode_london_2word_with_checksum() {
        let wl = load_wordlist();
        // Spec Example 2: kit.puzzle -> checksum "burgundy"
        let phrase = encode_with_checksum(51.5074, -0.1278, 2, &wl).unwrap();
        assert_eq!(phrase, "kit.puzzle.burgundy");
    }

    #[test]
    fn decode_with_valid_checksum() {
        let wl = load_wordlist();
        let result = decode_hierarchical("grape.column.hip.hermit", &wl).unwrap();
        assert_eq!(result.precision, 3);
        assert_eq!(result.checksum_valid, Some(ChecksumValidation::Crc8Valid));
        assert!(result.coordinates.latitude >= 40.70 && result.coordinates.latitude <= 40.72);
        assert!(result.coordinates.longitude >= -74.02 && result.coordinates.longitude <= -73.99);
    }

    #[test]
    fn decode_trailing_bip39_word_is_a_location_word() {
        let wl = load_wordlist();
        // "whale" is a BIP-39 word and (by the disjointness rule) is therefore not
        // in CHECKSUM-32. It must be read as a fourth location word, not a checksum.
        let r = decode_hierarchical("grape.column.hip.whale", &wl).unwrap();
        assert_eq!(r.precision, 4);
        assert!(r.checksum_valid.is_none());
    }

    #[test]
    fn decode_with_wrong_checksum_is_an_error() {
        let wl = load_wordlist();
        // "amber" is a CRC checksum word, but the wrong one for grape.column.hip
        // ("hermit"). A present-but-invalid checksum means the phrase was corrupted:
        // it must be rejected, never silently reinterpreted as a location word.
        let err = decode_hierarchical("grape.column.hip.amber", &wl).unwrap_err();
        match err {
            SaywhereError::TerminalChecksumFailed { expected, provided } => {
                assert_eq!(expected, "hermit");
                assert_eq!(provided, "amber");
            }
            other => panic!("expected TerminalChecksumFailed, got {other:?}"),
        }
    }

    /// The trailing word's vocabulary selects the method. "tremor" is the
    /// additive checksum for grape.column.hip; "hermit" is the CRC-8 one. Both
    /// phrases are valid, and each is validated against its own method only.
    #[test]
    fn decode_selects_method_from_checksum_word() {
        let wl = load_wordlist();

        let crc = decode_hierarchical("grape.column.hip.hermit", &wl).unwrap();
        assert_eq!(crc.checksum_valid, Some(ChecksumValidation::Crc8Valid));

        let add = decode_hierarchical("grape.column.hip.tremor", &wl).unwrap();
        assert_eq!(add.checksum_valid, Some(ChecksumValidation::SimpleValid));

        // Same location either way.
        assert_eq!(crc.precision, add.precision);
        assert_eq!(crc.coordinates.latitude, add.coordinates.latitude);
        assert_eq!(crc.coordinates.longitude, add.coordinates.longitude);
    }

    /// A transposed phrase carrying an additive checksum must be rejected. Under
    /// a plain letter sum it would validate, because the sum is order-invariant.
    #[test]
    fn decode_rejects_transposed_additive_phrase() {
        let wl = load_wordlist();
        let err = decode_hierarchical("grape.hip.column.tremor", &wl).unwrap_err();
        assert!(matches!(err, SaywhereError::TerminalChecksumFailed { .. }));
    }

    /// The reported expectation comes from the method the supplied word selected,
    /// not from the canonical CRC-8.
    #[test]
    fn decode_wrong_additive_checksum_reports_additive_expectation() {
        let wl = load_wordlist();
        let err = decode_hierarchical("grape.column.hip.chestnut", &wl).unwrap_err();
        match err {
            SaywhereError::TerminalChecksumFailed { expected, provided } => {
                assert_eq!(expected, "tremor");
                assert_eq!(provided, "chestnut");
            }
            other => panic!("expected TerminalChecksumFailed, got {other:?}"),
        }
    }

    #[test]
    fn decode_six_location_words_plus_checksum() {
        let wl = load_wordlist();
        // 7 tokens total. The checksum must be stripped before the 1-6 length
        // check, or a fully-validated 6-word phrase is wrongly rejected.
        let phrase = encode_with_checksum(40.7128, -74.0060, 6, &wl).unwrap();
        assert_eq!(phrase.split('.').count(), 7);
        let r = decode_hierarchical(&phrase, &wl).unwrap();
        assert_eq!(r.precision, 6);
        assert_eq!(r.checksum_valid, Some(ChecksumValidation::Crc8Valid));
    }

    #[test]
    fn decode_seven_location_words_is_too_long() {
        let wl = load_wordlist();
        let phrase = "grape.column.hip.thought.pull.wave.grape";
        assert!(matches!(
            decode_hierarchical(phrase, &wl),
            Err(SaywhereError::InvalidPhraseLength(7))
        ));
    }

    #[test]
    fn decode_without_checksum_no_validation() {
        let wl = load_wordlist();
        let result = decode_hierarchical("grape.column.hip", &wl).unwrap();
        assert!(result.checksum_valid.is_none());
    }

    #[test]
    fn checksum_roundtrip_encode_decode() {
        let wl = load_wordlist();
        let phrase = encode_with_checksum(35.6762, 139.6503, 3, &wl).unwrap();
        let result = decode_hierarchical(&phrase, &wl).unwrap();
        assert_eq!(result.precision, 3);
        assert_eq!(result.checksum_valid, Some(ChecksumValidation::Crc8Valid));
        assert!(result.coordinates.latitude >= 35.66 && result.coordinates.latitude <= 35.69);
    }

    #[test]
    fn checksum_roundtrip_many_cities() {
        let wl = load_wordlist();
        let locations = [
            (40.7128, -74.0060),   // NYC
            (51.5074, -0.1278),    // London
            (-33.8688, 151.2093),  // Sydney
            (48.8566, 2.3522),     // Paris
            (0.0, 0.0),           // Null Island
            (90.0, 0.0),          // North Pole
            (-90.0, 0.0),         // South Pole
        ];
        for (lat, lon) in locations {
            let phrase = encode_with_checksum(lat, lon, 3, &wl).unwrap();
            let result = decode_hierarchical(&phrase, &wl).unwrap();
            assert_eq!(result.checksum_valid, Some(ChecksumValidation::Crc8Valid),
                "checksum failed for ({lat}, {lon}): {phrase}");
            assert_eq!(result.precision, 3);
        }
    }

    // === Altitude tests: signed metres above the WGS-84 ellipsoid ===

    #[test]
    fn altitude_parses_metres_not_units() {
        // ":60" is 60 metres, not 60 units of some step size.
        assert_eq!(parse_altitude_metres("60").unwrap(), 60.0);
        assert_eq!(parse_altitude_metres("-15").unwrap(), -15.0);
        assert_eq!(parse_altitude_metres("60.5").unwrap(), 60.5);
        assert_eq!(parse_altitude_metres("0").unwrap(), 0.0);
    }

    #[test]
    fn altitude_rejects_malformed_and_out_of_range() {
        // More than two fraction digits is outside the grammar.
        assert!(matches!(
            parse_altitude_metres("60.555"),
            Err(SaywhereError::InvalidAltitudeFormat(_))
        ));
        assert!(parse_altitude_metres("").is_err());
        assert!(parse_altitude_metres("abc").is_err());
        assert!(parse_altitude_metres("+60").is_err());
        assert!(parse_altitude_metres("6.").is_err());
        // 1*5DIGIT caps the integer part at five digits.
        assert!(parse_altitude_metres("123456").is_err());
        // Range is [-30000, 30000] metres.
        assert!(matches!(
            parse_altitude_metres("30001"),
            Err(SaywhereError::AltitudeOutOfRange(_))
        ));
        assert!(parse_altitude_metres("30000").is_ok());
        assert!(parse_altitude_metres("-30000").is_ok());
    }

    #[test]
    fn altitude_canonical_form() {
        // No trailing ".0", no leading "+", at most two fraction digits.
        assert_eq!(format_altitude_metres(60.0).unwrap(), "60");
        assert_eq!(format_altitude_metres(100.0).unwrap(), "100");
        assert_eq!(format_altitude_metres(60.5).unwrap(), "60.5");
        assert_eq!(format_altitude_metres(60.25).unwrap(), "60.25");
        assert_eq!(format_altitude_metres(-15.0).unwrap(), "-15");
        assert_eq!(format_altitude_metres(0.0).unwrap(), "0");
        assert!(format_altitude_metres(40000.0).is_err());
    }

    #[test]
    fn altitude_roundtrip_is_exact() {
        // Metres survive the round trip exactly; the old step model rounded.
        for m in [60.0, 60.5, -15.0, 1829.0, -50.0, 0.25] {
            let s = format_altitude_metres(m).unwrap();
            assert_eq!(parse_altitude_metres(&s).unwrap(), m, "roundtrip {m}");
        }
    }

    #[test]
    fn encode_full_with_checksum_and_altitude() {
        let wl = load_wordlist();
        let phrase = encode_full(40.7128, -74.0060, 3, &wl, true, Some(60.0)).unwrap();
        assert_eq!(phrase, "grape.column.hip.hermit:60");
    }

    #[test]
    fn encode_full_without_checksum_with_altitude() {
        let wl = load_wordlist();
        let phrase = encode_full(40.7128, -74.0060, 3, &wl, false, Some(60.0)).unwrap();
        assert_eq!(phrase, "grape.column.hip:60");
    }

    #[test]
    fn encode_full_negative_altitude() {
        let wl = load_wordlist();
        let phrase = encode_full(40.7128, -74.0060, 3, &wl, true, Some(-15.0)).unwrap();
        assert_eq!(phrase, "grape.column.hip.hermit:-15");
    }

    #[test]
    fn encode_full_fractional_altitude() {
        let wl = load_wordlist();
        let phrase = encode_full(40.7128, -74.0060, 3, &wl, true, Some(60.5)).unwrap();
        assert_eq!(phrase, "grape.column.hip.hermit:60.5");
    }

    #[test]
    fn encode_full_omits_zero_altitude() {
        let wl = load_wordlist();
        // Canonical form omits an all-zero altitude rather than writing ":0".
        let phrase = encode_full(40.7128, -74.0060, 3, &wl, true, Some(0.0)).unwrap();
        assert_eq!(phrase, "grape.column.hip.hermit");
    }

    #[test]
    fn decode_with_checksum_and_altitude() {
        let wl = load_wordlist();
        let result = decode_hierarchical("grape.column.hip.hermit:60", &wl).unwrap();
        assert_eq!(result.precision, 3);
        assert_eq!(result.checksum_valid, Some(ChecksumValidation::Crc8Valid));
        assert_eq!(result.altitude_metres, Some(60.0));
        assert!((result.coordinates.altitude - 60.0).abs() < 0.01);
    }

    #[test]
    fn decode_with_negative_altitude() {
        let wl = load_wordlist();
        let result = decode_hierarchical("grape.column.hip.hermit:-15", &wl).unwrap();
        assert_eq!(result.altitude_metres, Some(-15.0));
        assert!((result.coordinates.altitude - (-15.0)).abs() < 0.01);
    }

    #[test]
    fn decode_without_checksum_with_altitude() {
        let wl = load_wordlist();
        let result = decode_hierarchical("grape.column.hip:60", &wl).unwrap();
        assert_eq!(result.precision, 3);
        assert!(result.checksum_valid.is_none());
        assert_eq!(result.altitude_metres, Some(60.0));
        assert!((result.coordinates.altitude - 60.0).abs() < 0.01);
    }

    #[test]
    fn full_roundtrip_with_checksum_and_altitude() {
        let wl = load_wordlist();
        let phrase = encode_full(40.7128, -74.0060, 3, &wl, true, Some(60.0)).unwrap();
        let result = decode_hierarchical(&phrase, &wl).unwrap();
        assert_eq!(result.checksum_valid, Some(ChecksumValidation::Crc8Valid));
        assert_eq!(result.altitude_metres, Some(60.0));
        assert!(result.coordinates.latitude >= 40.70 && result.coordinates.latitude <= 40.72);
        assert!((result.coordinates.altitude - 60.0).abs() < 0.01);
    }

    // === URN examples: precision levels NYC ===

    #[test]
    fn nyc_precision_1_phrase() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 1, &wl).unwrap();
        assert_eq!(phrases[0], "grape");
    }

    #[test]
    fn nyc_precision_2_phrase() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 2, &wl).unwrap();
        assert_eq!(phrases[1], "grape.column");
    }

    #[test]
    fn nyc_precision_3_phrase() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 3, &wl).unwrap();
        assert_eq!(phrases[2], "grape.column.hip");
    }

    #[test]
    fn nyc_precision_4_phrase() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 4, &wl).unwrap();
        assert_eq!(phrases[3], "grape.column.hip.thought");
    }

    #[test]
    fn nyc_precision_5_phrase() {
        let wl = load_wordlist();
        let phrases = encode_hierarchical(40.7128, -74.0060, 5, &wl).unwrap();
        assert_eq!(phrases[4], "grape.column.hip.thought.pull");
    }

    // === URN examples: major world cities ===

    #[test]
    fn city_new_york() {
        let wl = load_wordlist();
        let p = encode_hierarchical(40.7128, -74.0060, 3, &wl).unwrap();
        assert_eq!(p[2], "grape.column.hip");
    }

    #[test]
    fn city_new_york_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("grape.column.hip", &wl).unwrap();
        assert!(r.coordinates.latitude >= 40.71 && r.coordinates.latitude <= 40.72);
        assert!(r.coordinates.longitude >= -74.02 && r.coordinates.longitude <= -73.99);
    }

    #[test]
    fn city_tokyo() {
        let wl = load_wordlist();
        let p = encode_hierarchical(35.6762, 139.6503, 3, &wl).unwrap();
        assert_eq!(p[2], "unfair.defy.garden");
    }

    #[test]
    fn city_tokyo_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("unfair.defy.garden", &wl).unwrap();
        assert!(r.coordinates.latitude >= 35.66 && r.coordinates.latitude <= 35.69);
        assert!(r.coordinates.longitude >= 139.63 && r.coordinates.longitude <= 139.67);
    }

    #[test]
    fn city_london() {
        let wl = load_wordlist();
        let p = encode_hierarchical(51.5074, -0.1278, 3, &wl).unwrap();
        assert_eq!(p[2], "kit.puzzle.marine");
    }

    #[test]
    fn city_london_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("kit.puzzle.marine", &wl).unwrap();
        assert!(r.coordinates.latitude >= 51.49 && r.coordinates.latitude <= 51.52);
        assert!(r.coordinates.longitude >= -0.14 && r.coordinates.longitude <= -0.11);
    }

    #[test]
    fn city_sydney() {
        let wl = load_wordlist();
        let p = encode_hierarchical(-33.8688, 151.2093, 3, &wl).unwrap();
        assert_eq!(p[2], "rhythm.leg.bean");
    }

    #[test]
    fn city_sydney_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("rhythm.leg.bean", &wl).unwrap();
        assert!(r.coordinates.latitude >= -33.88 && r.coordinates.latitude <= -33.85);
        assert!(r.coordinates.longitude >= 151.19 && r.coordinates.longitude <= 151.23);
    }

    #[test]
    fn city_paris() {
        let wl = load_wordlist();
        let p = encode_hierarchical(48.8566, 2.3522, 3, &wl).unwrap();
        assert_eq!(p[2], "south.example.tennis");
    }

    #[test]
    fn city_paris_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("south.example.tennis", &wl).unwrap();
        assert!(r.coordinates.latitude >= 48.84 && r.coordinates.latitude <= 48.87);
        assert!(r.coordinates.longitude >= 2.34 && r.coordinates.longitude <= 2.37);
    }

    #[test]
    fn city_rio() {
        let wl = load_wordlist();
        let p = encode_hierarchical(-22.9068, -43.1729, 3, &wl).unwrap();
        assert_eq!(p[2], "defense.fresh.example");
    }

    #[test]
    fn city_rio_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("defense.fresh.example", &wl).unwrap();
        assert!(r.coordinates.latitude >= -22.92 && r.coordinates.latitude <= -22.89);
        assert!(r.coordinates.longitude >= -43.19 && r.coordinates.longitude <= -43.15);
    }

    #[test]
    fn city_mumbai() {
        let wl = load_wordlist();
        let p = encode_hierarchical(19.0760, 72.8777, 3, &wl).unwrap();
        assert_eq!(p[2], "slender.direct.gaze");
    }

    #[test]
    fn city_mumbai_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("slender.direct.gaze", &wl).unwrap();
        assert!(r.coordinates.latitude >= 19.06 && r.coordinates.latitude <= 19.09);
        assert!(r.coordinates.longitude >= 72.86 && r.coordinates.longitude <= 72.90);
    }

    #[test]
    fn city_dubai() {
        let wl = load_wordlist();
        let p = encode_hierarchical(25.2048, 55.2708, 3, &wl).unwrap();
        assert_eq!(p[2], "slot.saddle.bulk");
    }

    #[test]
    fn city_dubai_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("slot.saddle.bulk", &wl).unwrap();
        assert!(r.coordinates.latitude >= 25.19 && r.coordinates.latitude <= 25.22);
        assert!(r.coordinates.longitude >= 55.25 && r.coordinates.longitude <= 55.29);
    }

    #[test]
    fn city_moscow() {
        let wl = load_wordlist();
        let p = encode_hierarchical(55.7558, 37.6173, 3, &wl).unwrap();
        assert_eq!(p[2], "spot.ivory.agree");
    }

    #[test]
    fn city_moscow_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("spot.ivory.agree", &wl).unwrap();
        assert!(r.coordinates.latitude >= 55.74 && r.coordinates.latitude <= 55.77);
        assert!(r.coordinates.longitude >= 37.60 && r.coordinates.longitude <= 37.64);
    }

    #[test]
    fn city_beijing() {
        let wl = load_wordlist();
        let p = encode_hierarchical(39.9042, 116.4074, 3, &wl).unwrap();
        assert_eq!(p[2], "trash.catalog.action");
    }

    #[test]
    fn city_beijing_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("trash.catalog.action", &wl).unwrap();
        assert!(r.coordinates.latitude >= 39.89 && r.coordinates.latitude <= 39.92);
        assert!(r.coordinates.longitude >= 116.39 && r.coordinates.longitude <= 116.43);
    }

    // === URN examples: famous landmarks ===

    #[test]
    fn landmark_eiffel_tower() {
        let wl = load_wordlist();
        let p = encode_hierarchical(48.8584, 2.2945, 3, &wl).unwrap();
        assert_eq!(p[2], "south.example.steel");
    }

    #[test]
    fn landmark_eiffel_tower_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("south.example.steel", &wl).unwrap();
        assert!(r.coordinates.latitude >= 48.84 && r.coordinates.latitude <= 48.87);
        assert!(r.coordinates.longitude >= 2.28 && r.coordinates.longitude <= 2.31);
    }

    #[test]
    fn landmark_statue_of_liberty() {
        let wl = load_wordlist();
        let p = encode_hierarchical(40.6892, -74.0445, 3, &wl).unwrap();
        assert_eq!(p[2], "grape.column.diary");
    }

    #[test]
    fn landmark_statue_of_liberty_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("grape.column.diary", &wl).unwrap();
        assert!(r.coordinates.latitude >= 40.67 && r.coordinates.latitude <= 40.70);
        assert!(r.coordinates.longitude >= -74.06 && r.coordinates.longitude <= -74.03);
    }

    #[test]
    fn landmark_great_pyramid() {
        let wl = load_wordlist();
        let p = encode_hierarchical(29.9792, 31.1342, 3, &wl).unwrap();
        assert_eq!(p[2], "shoe.rain.school");
    }

    #[test]
    fn landmark_great_pyramid_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("shoe.rain.school", &wl).unwrap();
        assert!(r.coordinates.latitude >= 29.96 && r.coordinates.latitude <= 29.99);
        assert!(r.coordinates.longitude >= 31.11 && r.coordinates.longitude <= 31.15);
    }

    #[test]
    fn landmark_machu_picchu() {
        let wl = load_wordlist();
        let p = encode_hierarchical(-13.1631, -72.5450, 3, &wl).unwrap();
        assert_eq!(p[2], "crunch.shaft.matter");
    }

    #[test]
    fn landmark_machu_picchu_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("crunch.shaft.matter", &wl).unwrap();
        assert!(r.coordinates.latitude >= -13.18 && r.coordinates.latitude <= -13.15);
        assert!(r.coordinates.longitude >= -72.56 && r.coordinates.longitude <= -72.53);
    }

    #[test]
    fn landmark_sydney_opera_house() {
        let wl = load_wordlist();
        let p = encode_hierarchical(-33.8568, 151.2153, 3, &wl).unwrap();
        assert_eq!(p[2], "rhythm.leg.bird");
    }

    #[test]
    fn landmark_sydney_opera_house_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("rhythm.leg.bird", &wl).unwrap();
        assert!(r.coordinates.latitude >= -33.87 && r.coordinates.latitude <= -33.84);
        assert!(r.coordinates.longitude >= 151.20 && r.coordinates.longitude <= 151.23);
    }

    #[test]
    fn landmark_taj_mahal() {
        let wl = load_wordlist();
        let p = encode_hierarchical(27.1751, 78.0421, 3, &wl).unwrap();
        assert_eq!(p[2], "soda.whale.type");
    }

    #[test]
    fn landmark_taj_mahal_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("soda.whale.type", &wl).unwrap();
        assert!(r.coordinates.latitude >= 27.16 && r.coordinates.latitude <= 27.19);
        assert!(r.coordinates.longitude >= 78.03 && r.coordinates.longitude <= 78.06);
    }

    // === Geographic edge cases ===

    #[test]
    fn edge_null_island() {
        let wl = load_wordlist();
        let p = encode_hierarchical(0.0, 0.0, 3, &wl).unwrap();
        assert_eq!(p[2], "divert.zone.zone");
    }

    #[test]
    fn edge_null_island_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("divert.zone.zone", &wl).unwrap();
        assert!(r.coordinates.latitude >= -0.01 && r.coordinates.latitude <= 0.01);
        assert!(r.coordinates.longitude >= -0.01 && r.coordinates.longitude <= 0.01);
    }

    #[test]
    fn edge_north_pole() {
        let wl = load_wordlist();
        let p = encode_hierarchical(90.0, 0.0, 3, &wl).unwrap();
        assert_eq!(p[2], "lend.zone.zone");
    }

    #[test]
    fn edge_north_pole_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("lend.zone.zone", &wl).unwrap();
        assert!(r.coordinates.latitude >= 89.98 && r.coordinates.latitude <= 90.01);
    }

    #[test]
    fn edge_south_pole() {
        let wl = load_wordlist();
        let p = encode_hierarchical(-90.0, 0.0, 3, &wl).unwrap();
        assert_eq!(p[2], "clever.primary.primary");
    }

    #[test]
    fn edge_south_pole_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("clever.primary.primary", &wl).unwrap();
        assert!(r.coordinates.latitude >= -90.01 && r.coordinates.latitude <= -89.98);
    }

    #[test]
    fn edge_prime_meridian() {
        let wl = load_wordlist();
        let p = encode_hierarchical(51.4778, 0.0, 3, &wl).unwrap();
        assert_eq!(p[2], "kit.purse.winner");
    }

    #[test]
    fn edge_prime_meridian_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("kit.purse.winner", &wl).unwrap();
        assert!(r.coordinates.latitude >= 51.46 && r.coordinates.latitude <= 51.49);
        assert!(r.coordinates.longitude >= -0.02 && r.coordinates.longitude <= 0.02);
    }

    #[test]
    fn edge_international_date_line() {
        let wl = load_wordlist();
        let p = encode_hierarchical(0.0, 180.0, 3, &wl).unwrap();
        assert_eq!(p[2], "say.zone.zone");
    }

    #[test]
    fn edge_international_date_line_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("say.zone.zone", &wl).unwrap();
        assert!(r.coordinates.latitude >= -0.01 && r.coordinates.latitude <= 0.01);
        assert!(r.coordinates.longitude >= 179.98 && r.coordinates.longitude <= 180.01);
    }

    #[test]
    fn edge_equator_antimeridian() {
        let wl = load_wordlist();
        let p = encode_hierarchical(0.0, -180.0, 3, &wl).unwrap();
        assert_eq!(p[2], "best.fever.fever");
    }

    #[test]
    fn edge_equator_antimeridian_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("best.fever.fever", &wl).unwrap();
        assert!(r.coordinates.latitude >= -0.01 && r.coordinates.latitude <= 0.01);
        assert!(r.coordinates.longitude >= -180.01 && r.coordinates.longitude <= -179.98);
    }

    // === Extreme locations ===

    #[test]
    fn extreme_death_valley() {
        let wl = load_wordlist();
        let p = encode_hierarchical(36.5323, -116.9325, 3, &wl).unwrap();
        assert_eq!(p[2], "ethics.obey.junior");
    }

    #[test]
    fn extreme_death_valley_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("ethics.obey.junior", &wl).unwrap();
        assert!(r.coordinates.latitude >= 36.52 && r.coordinates.latitude <= 36.55);
        assert!(r.coordinates.longitude >= -116.95 && r.coordinates.longitude <= -116.92);
    }

    #[test]
    fn extreme_everest_base_camp() {
        let wl = load_wordlist();
        let p = encode_hierarchical(28.0026, 86.8528, 3, &wl).unwrap();
        assert_eq!(p[2], "soldier.that.axis");
    }

    #[test]
    fn extreme_everest_base_camp_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("soldier.that.axis", &wl).unwrap();
        assert!(r.coordinates.latitude >= 27.99 && r.coordinates.latitude <= 28.02);
        assert!(r.coordinates.longitude >= 86.84 && r.coordinates.longitude <= 86.87);
    }

    #[test]
    fn extreme_mariana_trench() {
        let wl = load_wordlist();
        let p = encode_hierarchical(11.3733, 142.5917, 3, &wl).unwrap();
        assert_eq!(p[2], "truck.master.shy");
    }

    #[test]
    fn extreme_mariana_trench_roundtrip() {
        let wl = load_wordlist();
        let r = decode_hierarchical("truck.master.shy", &wl).unwrap();
        assert!(r.coordinates.latitude >= 11.36 && r.coordinates.latitude <= 11.39);
        assert!(r.coordinates.longitude >= 142.58 && r.coordinates.longitude <= 142.61);
    }

    // === Precision accuracy validation ===

    #[test]
    fn precision_1_larger_bounds_than_2() {
        let wl = load_wordlist();
        let p1 = encode_hierarchical(40.7128, -74.0060, 1, &wl).unwrap();
        let p2 = encode_hierarchical(40.7128, -74.0060, 2, &wl).unwrap();
        let r1 = decode_hierarchical(&p1[0], &wl).unwrap();
        let r2 = decode_hierarchical(&p2[1], &wl).unwrap();
        let e1 = r1.bounds.lat_max - r1.bounds.lat_min;
        let e2 = r2.bounds.lat_max - r2.bounds.lat_min;
        assert!(e1 > e2);
    }

    #[test]
    fn precision_3_larger_bounds_than_4() {
        let wl = load_wordlist();
        let p = encode_hierarchical(40.7128, -74.0060, 4, &wl).unwrap();
        let r3 = decode_hierarchical(&p[2], &wl).unwrap();
        let r4 = decode_hierarchical(&p[3], &wl).unwrap();
        let e3 = r3.bounds.lat_max - r3.bounds.lat_min;
        let e4 = r4.bounds.lat_max - r4.bounds.lat_min;
        assert!(e3 > e4);
    }

    #[test]
    fn all_precision_levels_contain_original() {
        let wl = load_wordlist();
        let orig_lat = 40.7128;
        let orig_lon = -74.0060;
        let phrases = encode_hierarchical(orig_lat, orig_lon, 5, &wl).unwrap();
        for phrase in &phrases {
            let result = decode_hierarchical(phrase, &wl).unwrap();
            let lat_error = (result.bounds.lat_max - result.bounds.lat_min) / 2.0;
            let lon_error = (result.bounds.lon_max - result.bounds.lon_min) / 2.0;
            assert!((result.coordinates.latitude - orig_lat).abs() <= lat_error);
            assert!((result.coordinates.longitude - orig_lon).abs() <= lon_error);
        }
    }
}
