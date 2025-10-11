/**
 * saywhere-decoder.js - SayWhere hierarchical decoding
 *
 * Converts hierarchical word phrases back to geographic coordinates.
 * Implements RFC-SAYWHERE-001 Section 6.1 (Hierarchical Decoding).
 */

import { geohashDecode, geohashBounds, base32IndexToChar } from './geohash.js';
import { validateWordParity, extractChunkFromWordIndex } from './checksum.js';

/**
 * Validation errors
 */
export class ValidationError extends Error {
  constructor(message, word = null) {
    super(message);
    this.name = 'ValidationError';
    this.word = word;
  }
}

export class ChecksumError extends Error {
  constructor(message, word = null) {
    super(message);
    this.name = 'ChecksumError';
    this.word = word;
  }
}

export class WordNotFoundError extends Error {
  constructor(message, word = null) {
    super(message);
    this.name = 'WordNotFoundError';
    this.word = word;
  }
}

/**
 * Convert a word index back to its 2-character geohash chunk
 * @param {number} wordIndex - Word index (0-2047)
 * @returns {string} 2-character geohash chunk
 * @throws {ChecksumError} If parity validation fails
 */
function wordIndexToGeohashChunk(wordIndex) {
  // Validate parity
  if (!validateWordParity(wordIndex)) {
    throw new ChecksumError(`Parity validation failed for word index ${wordIndex}`);
  }

  // Extract chunk value (10 bits)
  const chunkValue = extractChunkFromWordIndex(wordIndex);

  // Convert to 2 base32 characters
  const char1Index = Math.floor(chunkValue / 32);
  const char2Index = chunkValue % 32;

  return base32IndexToChar(char1Index) + base32IndexToChar(char2Index);
}

/**
 * SayWhere Decoder class
 */
export class SayWhereDecoder {
  /**
   * @param {Wordlist} wordlist - Loaded BIP-39 wordlist
   */
  constructor(wordlist) {
    if (!wordlist || typeof wordlist.getIndex !== 'function') {
      throw new Error('Invalid wordlist: must be a Wordlist instance');
    }
    this.wordlist = wordlist;
  }

  /**
   * Validate a single word
   * @param {string} word - Word to validate
   * @returns {Object} {valid: boolean, error: string|null, index: number|null}
   */
  validateWord(word) {
    // Check format
    const normalized = word.toLowerCase().trim();

    if (normalized.length < 3 || normalized.length > 8) {
      return {
        valid: false,
        error: `Word must be 3-8 characters, got ${normalized.length}`,
        index: null
      };
    }

    if (!/^[a-z]+$/.test(normalized)) {
      return {
        valid: false,
        error: 'Word must contain only lowercase letters',
        index: null
      };
    }

    // Check if word exists in wordlist
    const index = this.wordlist.getIndex(normalized);
    if (index === null) {
      return {
        valid: false,
        error: 'Word not found in wordlist',
        index: null
      };
    }

    // Check parity
    if (!validateWordParity(index)) {
      return {
        valid: false,
        error: 'Checksum validation failed (possible typo)',
        index
      };
    }

    return {
      valid: true,
      error: null,
      index
    };
  }

  /**
   * Decode hierarchical SayWhere phrase to geographic coordinates
   *
   * @param {string} phrase - Dot-separated words (e.g., "word1.word2.word3")
   * @param {number|null} altitude - Optional altitude from URL parameter
   * @param {number} altitudeStepSize - Altitude step size for converting units
   * @returns {Object} Decoding result
   * @throws {ValidationError} If phrase format is invalid
   * @throws {WordNotFoundError} If word not in wordlist
   * @throws {ChecksumError} If parity validation fails
   */
  decode(phrase, altitude = null, altitudeStepSize = 3.0) {
    // Step 1: Parse phrase
    const normalized = phrase.toLowerCase().trim();
    const words = normalized.split('.');

    const wordCount = words.length;
    if (wordCount < 1 || wordCount > 6) {
      throw new ValidationError(
        `Invalid phrase length: must be 1-6 words, got ${wordCount}`
      );
    }

    // Step 2: Validate and decode each word
    const wordIndices = [];

    for (const word of words) {
      const validation = this.validateWord(word);

      if (!validation.valid) {
        if (validation.error.includes('not found')) {
          throw new WordNotFoundError(validation.error, word);
        } else if (validation.error.includes('Checksum')) {
          throw new ChecksumError(validation.error, word);
        } else {
          throw new ValidationError(validation.error, word);
        }
      }

      wordIndices.push(validation.index);
    }

    // Step 3: Reconstruct geohash
    const geohashChunks = wordIndices.map(wordIndexToGeohashChunk);
    const geohash = geohashChunks.join('');

    // Step 4: Decode geohash to coordinates
    const decoded = geohashDecode(geohash);
    const bounds = geohashBounds(geohash);

    // Step 5: Calculate altitude from units
    let decodedAltitude = null;
    if (altitude !== null && altitude !== 0) {
      decodedAltitude = altitude; // Already in meters from URL
    }

    // Step 6: Return result
    return {
      coordinates: {
        latitude: decoded.latitude,
        longitude: decoded.longitude,
        altitude: decodedAltitude
      },
      bounds: {
        north: bounds.north,
        south: bounds.south,
        east: bounds.east,
        west: bounds.west
      },
      geohash,
      precisionLevel: wordCount,
      altitude: decodedAltitude,
      version: this.wordlist.version
    };
  }

  /**
   * Validate phrase without full decoding (fast validation)
   * @param {string} phrase - Phrase to validate
   * @returns {Object} {valid: boolean, errors: Array<{word, error}>}
   */
  validatePhrase(phrase) {
    const normalized = phrase.toLowerCase().trim();
    const words = normalized.split('.');

    if (words.length < 1 || words.length > 6) {
      return {
        valid: false,
        errors: [{
          word: null,
          error: `Invalid phrase length: must be 1-6 words, got ${words.length}`
        }]
      };
    }

    const errors = [];
    for (const word of words) {
      const validation = this.validateWord(word);
      if (!validation.valid) {
        errors.push({
          word,
          error: validation.error
        });
      }
    }

    return {
      valid: errors.length === 0,
      errors
    };
  }
}
