use crate::error::{Result, SaywhereError};

const BASE32_ALPHABET: &[u8] = b"0123456789bcdefghjkmnpqrstuvwxyz";

/// Lookup table: ASCII byte -> base32 index (255 = invalid)
const BASE32_DECODE: [u8; 128] = {
    let mut table = [255u8; 128];
    let mut i = 0;
    while i < BASE32_ALPHABET.len() {
        table[BASE32_ALPHABET[i] as usize] = i as u8;
        i += 1;
    }
    table
};

pub fn base32_char_to_index(c: char) -> Result<u8> {
    let b = c as u32;
    if b < 128 {
        let idx = BASE32_DECODE[b as usize];
        if idx != 255 {
            return Ok(idx);
        }
    }
    Err(SaywhereError::InvalidGeohashChar(c))
}

pub fn base32_index_to_char(index: u8) -> char {
    BASE32_ALPHABET[index as usize] as char
}

#[derive(Debug, Clone, Copy)]
pub struct GeohashDecodeResult {
    pub latitude: f64,
    pub longitude: f64,
    pub lat_error: f64,
    pub lon_error: f64,
}

/// Encode latitude/longitude to geohash string of given precision.
pub fn geohash_encode(latitude: f64, longitude: f64, precision: usize) -> String {
    let mut lat_min = -90.0_f64;
    let mut lat_max = 90.0_f64;
    let mut lon_min = -180.0_f64;
    let mut lon_max = 180.0_f64;
    let mut is_longitude = true;

    let total_bits = precision * 5;
    let mut bits = Vec::with_capacity(total_bits);

    for _ in 0..total_bits {
        if is_longitude {
            let mid = (lon_min + lon_max) / 2.0;
            if longitude > mid {
                bits.push(1u8);
                lon_min = mid;
            } else {
                bits.push(0u8);
                lon_max = mid;
            }
        } else {
            let mid = (lat_min + lat_max) / 2.0;
            if latitude > mid {
                bits.push(1u8);
                lat_min = mid;
            } else {
                bits.push(0u8);
                lat_max = mid;
            }
        }
        is_longitude = !is_longitude;
    }

    let mut result = String::with_capacity(precision);
    for chunk in bits.chunks(5) {
        let value = chunk.iter().fold(0u8, |acc, &b| acc * 2 + b);
        result.push(base32_index_to_char(value));
    }
    result
}

/// Decode geohash string to latitude/longitude with error bounds.
pub fn geohash_decode(geohash: &str) -> Result<GeohashDecodeResult> {
    let mut lat_min = -90.0_f64;
    let mut lat_max = 90.0_f64;
    let mut lon_min = -180.0_f64;
    let mut lon_max = 180.0_f64;
    let mut is_longitude = true;

    for c in geohash.chars() {
        let value = base32_char_to_index(c)?;

        for i in (0..5).rev() {
            let bit = (value >> i) & 1;
            if is_longitude {
                let mid = (lon_min + lon_max) / 2.0;
                if bit == 1 {
                    lon_min = mid;
                } else {
                    lon_max = mid;
                }
            } else {
                let mid = (lat_min + lat_max) / 2.0;
                if bit == 1 {
                    lat_min = mid;
                } else {
                    lat_max = mid;
                }
            }
            is_longitude = !is_longitude;
        }
    }

    Ok(GeohashDecodeResult {
        latitude: (lat_min + lat_max) / 2.0,
        longitude: (lon_min + lon_max) / 2.0,
        lat_error: (lat_max - lat_min) / 2.0,
        lon_error: (lon_max - lon_min) / 2.0,
    })
}

/// Convert geohash string to integer.
pub fn geohash_to_integer(geohash: &str) -> Result<u64> {
    let mut result = 0u64;
    for c in geohash.chars() {
        let idx = base32_char_to_index(c)?;
        result = result * 32 + idx as u64;
    }
    Ok(result)
}

/// Convert integer to geohash string of specified length.
pub fn integer_to_geohash(mut integer: u64, length: usize) -> String {
    if integer == 0 {
        return "0".repeat(length);
    }
    let mut result = Vec::with_capacity(length);
    while integer > 0 {
        let idx = (integer % 32) as u8;
        result.push(base32_index_to_char(idx));
        integer /= 32;
    }
    while result.len() < length {
        result.push('0');
    }
    result.reverse();
    result.into_iter().collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn encode_new_york() {
        assert_eq!(geohash_encode(40.7128, -74.0060, 9), "dr5regw3p");
    }

    #[test]
    fn encode_equator_prime_meridian() {
        assert_eq!(geohash_encode(0.0, 0.0, 4), "7zzz");
    }

    #[test]
    fn encode_north_pole_area() {
        assert_eq!(geohash_encode(89.0, 179.0, 3), "zzz");
    }

    #[test]
    fn encode_south_pole_area() {
        assert_eq!(geohash_encode(-89.0, -179.0, 3), "000");
    }

    #[test]
    fn decode_new_york() {
        let result = geohash_decode("dr5regw3p").unwrap();
        assert!((result.latitude - 40.7128).abs() < 0.001);
        assert!((result.longitude - (-74.0060)).abs() < 0.001);
    }

    #[test]
    fn decode_equator_prime_meridian() {
        let result = geohash_decode("7zzz").unwrap();
        assert!(result.latitude.abs() < 0.2);
        assert!(result.longitude.abs() < 0.2);
    }

    #[test]
    fn decode_invalid_char() {
        assert!(geohash_decode("dr5r!gw3p").is_err());
    }

    #[test]
    fn geohash_to_integer_works() {
        let gh = "dr5regw3p";
        assert!(geohash_to_integer(gh).is_ok());
    }

    #[test]
    fn integer_to_geohash_works() {
        let s = integer_to_geohash(12345678, 9);
        assert_eq!(s.len(), 9);
    }

    #[test]
    fn roundtrip_geohash_integer() {
        let original = "dr5regw3p";
        let integer = geohash_to_integer(original).unwrap();
        let reconstructed = integer_to_geohash(integer, original.len());
        assert_eq!(original, reconstructed);
    }

    #[test]
    fn zero_integer_to_geohash() {
        assert_eq!(integer_to_geohash(0, 9), "000000000");
    }

    #[test]
    fn longer_geohash_smaller_error() {
        let short = geohash_decode("dr5").unwrap();
        let long = geohash_decode("dr5regw3p").unwrap();
        assert!(short.lat_error > long.lat_error);
        assert!(short.lon_error > long.lon_error);
    }

    #[test]
    fn error_bounds_positive() {
        let result = geohash_decode("dr5regw3p").unwrap();
        assert!(result.lat_error > 0.0);
        assert!(result.lon_error > 0.0);
    }

    #[test]
    fn encode_decode_date_line() {
        let gh = geohash_encode(0.0, 180.0, 6);
        let result = geohash_decode(&gh).unwrap();
        assert!((result.latitude - 0.0).abs() < 1.0);
        assert!((result.longitude - 180.0).abs() < 1.0);
    }

    #[test]
    fn encode_decode_poles() {
        let gh = geohash_encode(90.0, 0.0, 6);
        let result = geohash_decode(&gh).unwrap();
        assert!((result.latitude - 90.0).abs() < 1.0);
    }
}
