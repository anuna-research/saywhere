/**
 * saywhere-encoder.js - SayWhere hierarchical encoding
 *
 * Converts geographic coordinates to hierarchical word phrases.
 * Implements RFC-SAYWHERE-001 Section 5.1 (Hierarchical Encoding).
 */

import { geohashEncode, base32CharToIndex } from '/js/geohash.js';
import { computeWordWithParity, computeTerminalChecksumCRC8, getChecksumWord } from '/js/checksum.js';

/**
 * Convert a 2-character geohash chunk to a word index with parity
 * @param {string} geohash - Full geohash string
 * @param {number} position - Word position (0-indexed)
 * @returns {number} Word index (0-2047)
 */
function geohashChunkToWordIndex(geohash, position) {
  const chunkStart = position * 2;
  const chunkEnd = chunkStart + 2;
  const chunk = geohash.substring(chunkStart, chunkEnd);

  const char1Index = base32CharToIndex(chunk[0]);
  const char2Index = base32CharToIndex(chunk[1]);

  // Convert 2-char chunk to 10-bit value (0-1023)
  const chunkValue = (char1Index * 32) + char2Index;

  // Add parity bit and return 11-bit word index
  return computeWordWithParity(chunkValue);
}

/**
 * Validate input coordinates
 * @param {number} latitude - Latitude (-90 to 90)
 * @param {number} longitude - Longitude (-180 to 180)
 * @throws {Error} If coordinates are out of range
 */
function validateCoordinates(latitude, longitude) {
  if (typeof latitude !== 'number' || typeof longitude !== 'number') {
    throw new Error('Latitude and longitude must be numbers');
  }

  if (latitude < -90 || latitude > 90) {
    throw new Error(`Invalid latitude: must be in range [-90, 90], got ${latitude}`);
  }

  if (longitude < -180 || longitude > 180) {
    throw new Error(`Invalid longitude: must be in range [-180, 180], got ${longitude}`);
  }
}

/**
 * SayWhere Encoder class
 */
export class SayWhereEncoder {
  /**
   * @param {Wordlist} wordlist - Loaded BIP-39 wordlist
   */
  constructor(wordlist) {
    if (!wordlist || typeof wordlist.getWord !== 'function') {
      throw new Error('Invalid wordlist: must be a Wordlist instance');
    }
    this.wordlist = wordlist;
  }

  /**
   * Encode geographic coordinates to hierarchical SayWhere phrases
   *
   * @param {number} latitude - Latitude (-90 to 90)
   * @param {number} longitude - Longitude (-180 to 180)
   * @param {number} maxPrecision - Maximum words (1-6, default: 5)
   * @param {number|null} altitude - Optional altitude in meters (null = ground level)
   * @param {number} altitudeStepSize - Altitude quantization step (default: 3.0m)
   * @param {boolean} includeChecksum - Whether to include terminal checksum word (default: false)
   * @returns {Object} Encoding result
   */
  encode(latitude, longitude, maxPrecision = 5, altitude = null, altitudeStepSize = 3.0, includeChecksum = false) {
    // Step 1: Validate input
    validateCoordinates(latitude, longitude);

    if (maxPrecision < 1 || maxPrecision > 6) {
      throw new Error(`Invalid maxPrecision: must be 1-6, got ${maxPrecision}`);
    }

    // Step 2: Generate full geohash
    const geohashLength = maxPrecision * 2;
    const geohash = geohashEncode(latitude, longitude, geohashLength);

    // Step 3: Build hierarchical phrases
    const phrases = [];
    const wordsList = [];
    const wordIndicesList = [];

    for (let wordCount = 1; wordCount <= maxPrecision; wordCount++) {
      // Generate word indices for this precision level
      const wordIndices = [];
      for (let pos = 0; pos < wordCount; pos++) {
        wordIndices.push(geohashChunkToWordIndex(geohash, pos));
      }

      // Map indices to words
      const words = wordIndices.map(idx => this.wordlist.getWord(idx));

      // Join with dots
      const phrase = words.join('.');

      phrases.push(phrase);
      wordsList.push(words);
      wordIndicesList.push(wordIndices);
    }

    // Step 4: Compute terminal checksum if requested
    let checksumWord = null;
    let phrasesWithChecksum = null;
    if (includeChecksum) {
      // Compute checksum for each precision level (skip 1-word as checksum not needed)
      phrasesWithChecksum = phrases.map((phrase, index) => {
        if (index === 0) {
          // 1-word phrases don't need checksum
          return phrase;
        }
        const wordIndices = wordIndicesList[index];
        const checksumIndex = computeTerminalChecksumCRC8(wordIndices);
        const checksum = getChecksumWord(checksumIndex);
        return `${phrase}.${checksum}`;
      });

      // Get checksum for the target precision
      const targetIndices = wordIndicesList[maxPrecision - 1];
      const checksumIndex = computeTerminalChecksumCRC8(targetIndices);
      checksumWord = getChecksumWord(checksumIndex);
    }

    // Step 5: Handle altitude (optional)
    let altitudeUnits = null;
    if (altitude !== null && altitude !== 0) {
      // Quantize altitude to units
      altitudeUnits = Math.round(altitude / altitudeStepSize);
    }

    // Step 6: Return result
    return {
      phrases,
      phrasesWithChecksum,
      checksumWord,
      geohash,
      altitude: altitude !== null ? altitude : null,
      altitudeUnits,
      altitudeStepSize,
      words: wordsList,
      wordIndices: wordIndicesList,
      coordinates: { latitude, longitude },
      version: this.wordlist.version
    };
  }

  /**
   * Encode to specific precision level (convenience method)
   * @param {number} latitude
   * @param {number} longitude
   * @param {number} precision - Exact word count (1-6)
   * @returns {string} Single phrase
   */
  encodeToPhrase(latitude, longitude, precision = 5) {
    const result = this.encode(latitude, longitude, precision);
    return result.phrases[precision - 1];
  }
}
