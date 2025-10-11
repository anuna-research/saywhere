/**
 * geohash.js - Geohash encoding/decoding for SayWhere
 *
 * Implements standard geohash algorithm for converting between
 * geographic coordinates and geohash strings.
 */

const BASE32_ALPHABET = '0123456789bcdefghjkmnpqrstuvwxyz';

/**
 * Convert base32 character to index (0-31)
 */
export function base32CharToIndex(char) {
  return BASE32_ALPHABET.indexOf(char);
}

/**
 * Convert index (0-31) to base32 character
 */
export function base32IndexToChar(index) {
  return BASE32_ALPHABET[index];
}

/**
 * Encode latitude/longitude to geohash string
 * @param {number} latitude - Latitude (-90 to 90)
 * @param {number} longitude - Longitude (-180 to 180)
 * @param {number} precision - Number of characters in geohash (1-12)
 * @returns {string} Geohash string
 */
export function geohashEncode(latitude, longitude, precision) {
  let latMin = -90.0;
  let latMax = 90.0;
  let lonMin = -180.0;
  let lonMax = 180.0;
  let bits = [];
  let isLongitude = true;

  // Generate precision * 5 bits (base32 = 5 bits per char)
  const totalBits = precision * 5;

  for (let i = 0; i < totalBits; i++) {
    if (isLongitude) {
      const mid = (lonMin + lonMax) / 2;
      if (longitude > mid) {
        bits.push(1);
        lonMin = mid;
      } else {
        bits.push(0);
        lonMax = mid;
      }
    } else {
      const mid = (latMin + latMax) / 2;
      if (latitude > mid) {
        bits.push(1);
        latMin = mid;
      } else {
        bits.push(0);
        latMax = mid;
      }
    }
    isLongitude = !isLongitude;
  }

  // Convert bits to base32 string
  let result = '';
  for (let i = 0; i < bits.length; i += 5) {
    const chunk = bits.slice(i, i + 5);
    const value = chunk.reduce((acc, bit) => (acc << 1) | bit, 0);
    result += base32IndexToChar(value);
  }

  return result;
}

/**
 * Decode geohash string to latitude/longitude with error bounds
 * @param {string} geohash - Geohash string
 * @returns {Object} {latitude, longitude, latError, lonError}
 */
export function geohashDecode(geohash) {
  let latMin = -90.0;
  let latMax = 90.0;
  let lonMin = -180.0;
  let lonMax = 180.0;
  let isLongitude = true;

  for (const char of geohash) {
    const index = base32CharToIndex(char);
    if (index === -1) {
      throw new Error(`Invalid geohash character: ${char}`);
    }

    // Convert to 5-bit binary
    for (let mask = 16; mask > 0; mask >>= 1) {
      const bit = (index & mask) ? 1 : 0;

      if (isLongitude) {
        const mid = (lonMin + lonMax) / 2;
        if (bit === 1) {
          lonMin = mid;
        } else {
          lonMax = mid;
        }
      } else {
        const mid = (latMin + latMax) / 2;
        if (bit === 1) {
          latMin = mid;
        } else {
          latMax = mid;
        }
      }
      isLongitude = !isLongitude;
    }
  }

  return {
    latitude: (latMin + latMax) / 2,
    longitude: (lonMin + lonMax) / 2,
    latError: (latMax - latMin) / 2,
    lonError: (lonMax - lonMin) / 2
  };
}

/**
 * Get bounding box for a geohash
 * @param {string} geohash - Geohash string
 * @returns {Object} {north, south, east, west}
 */
export function geohashBounds(geohash) {
  const decoded = geohashDecode(geohash);
  return {
    north: decoded.latitude + decoded.latError,
    south: decoded.latitude - decoded.latError,
    east: decoded.longitude + decoded.lonError,
    west: decoded.longitude - decoded.lonError
  };
}
