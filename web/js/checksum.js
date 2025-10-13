/**
 * checksum.js - Per-word parity checksum for SayWhere phrases
 *
 * Implements parity-based error detection for hierarchical encoding.
 * Each word encodes 10 bits of data + 1 parity bit = 11 bits total (0-2047).
 */

/**
 * Count the number of 1-bits in an integer (population count)
 * @param {number} n - Integer to count bits in
 * @returns {number} Number of 1-bits
 */
export function popcount(n) {
  let count = 0;
  while (n > 0) {
    count += n & 1;
    n >>= 1;
  }
  return count;
}

/**
 * Encode a 10-bit geohash chunk into an 11-bit word index with parity
 * @param {number} chunkValue - Integer 0-1023 (10 bits of geohash data)
 * @returns {number} Word index 0-2047 (11 bits: 10 data + 1 parity)
 */
export function computeWordWithParity(chunkValue) {
  // Calculate even parity bit
  const parityBit = popcount(chunkValue) % 2;

  // Combine: (10-bit data << 1) | 1-bit parity
  return (chunkValue << 1) | parityBit;
}

/**
 * Validate the parity checksum of a word index
 * @param {number} wordIndex - Integer 0-2047 from wordlist lookup
 * @returns {boolean} True if parity is valid
 */
export function validateWordParity(wordIndex) {
  // Extract parity bit (LSB)
  const storedParity = wordIndex & 1;

  // Extract data bits (shift right to remove parity)
  const chunkValue = wordIndex >> 1;

  // Recalculate expected parity
  const expectedParity = popcount(chunkValue) % 2;

  return storedParity === expectedParity;
}

/**
 * Extract the 10-bit chunk value from an 11-bit word index
 * @param {number} wordIndex - Integer 0-2047 from wordlist
 * @returns {number} Chunk value 0-1023 (10 bits)
 */
export function extractChunkFromWordIndex(wordIndex) {
  return wordIndex >> 1;
}

// ============================================================
// Terminal Checksum (Optional CRC-8 phrase-level validation)
// ============================================================

/**
 * 32-word checksum vocabulary
 * Disjoint from BIP-39 wordlist for unambiguous detection
 */
const CHECKSUM_32 = [
  "red", "blue", "green", "yellow", "orange", "purple", "pink", "brown",
  "black", "white", "gray", "silver", "gold", "bronze", "cyan", "magenta",
  "cat", "dog", "fox", "bear", "lion", "wolf", "eagle", "hawk",
  "deer", "fish", "frog", "snake", "owl", "crow", "seal", "whale"
];

/**
 * CRC-8 lookup table (CRC-8-CCITT: polynomial 0x07, init 0x00)
 */
const CRC8_TABLE = new Uint8Array([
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
  222, 217, 208, 215, 194, 197, 204, 203, 230, 225, 232, 239, 250, 253, 244, 243
]);

/**
 * Update CRC-8 value with a new byte
 * @param {number} crc - Current CRC value (0-255)
 * @param {number} byte - Byte to process (0-255)
 * @returns {number} Updated CRC value
 */
function crc8Update(crc, byte) {
  return CRC8_TABLE[crc ^ byte];
}

/**
 * Compute CRC-8 checksum over a byte array
 * @param {Uint8Array} bytes - Byte array to checksum
 * @param {number} init - Initial CRC value (default: 255)
 * @returns {number} CRC-8 value (0-255)
 */
function crc8Bytes(bytes, init = 255) {
  let crc = init;
  for (let i = 0; i < bytes.length; i++) {
    crc = crc8Update(crc, bytes[i]);
  }
  return crc;
}

/**
 * Compute CRC-8 terminal checksum for location words
 *
 * This is the PRIMARY checksum algorithm (RECOMMENDED).
 * Uses CRC-8-CCITT (polynomial 0x07) with initial value 0xFF.
 * Computes CRC over 11-bit word indices for optimal uniformity.
 *
 * @param {Array<number>} wordIndices - Array of word indices (0-2047)
 * @returns {number} Checksum index (0-31)
 */
export function computeTerminalChecksumCRC8(wordIndices) {
  // Pack 11-bit indices into bytes
  const numBits = 11 * wordIndices.length;
  const numBytes = Math.ceil(numBits / 8);
  const bytes = new Uint8Array(numBytes);

  // Pack 11-bit values into byte array
  let bitPos = 0;
  for (const idx of wordIndices) {
    // Write 11 bits starting at bitPos
    for (let b = 0; b < 11; b++) {
      const bitVal = (idx >> (10 - b)) & 1;
      const byteIdx = Math.floor((bitPos + b) / 8);
      const bitInByte = (bitPos + b) % 8;
      bytes[byteIdx] |= bitVal << (7 - bitInByte);
    }
    bitPos += 11;
  }

  // Compute CRC-8 and reduce to 0-31
  const crc = crc8Bytes(bytes, 255);
  return crc % 32;
}

/**
 * Get numeric value of a letter (a=1, b=2, ... z=26)
 * @param {string} char - Single character
 * @returns {number} Letter value
 */
function letterValue(char) {
  return char.toLowerCase().charCodeAt(0) - 'a'.charCodeAt(0) + 1;
}

/**
 * Compute simple additive terminal checksum for location words
 *
 * This is the FALLBACK checksum algorithm for manual computation.
 *
 * @param {Array<string>} locationWords - Array of location word strings
 * @returns {number} Checksum index (0-31)
 */
export function computeTerminalChecksumSimple(locationWords) {
  let total = 0;
  for (const word of locationWords) {
    for (const char of word) {
      total += letterValue(char);
    }
  }
  return total % 32;
}

/**
 * Check if a word is from the checksum vocabulary
 * @param {string} word - Word to check
 * @returns {boolean} True if word is a checksum word
 */
export function isChecksumWord(word) {
  return CHECKSUM_32.includes(word.toLowerCase());
}

/**
 * Get checksum word by index
 * @param {number} index - Index (0-31)
 * @returns {string} Checksum word
 * @throws {Error} If index out of range
 */
export function getChecksumWord(index) {
  if (index < 0 || index >= 32) {
    throw new Error(`Checksum index out of range: must be 0-31, got ${index}`);
  }
  return CHECKSUM_32[index];
}

/**
 * Validate terminal checksum using CRC-8
 *
 * @param {Array<number>} wordIndices - Array of location word indices (0-2047)
 * @param {string} providedChecksum - Checksum word from phrase
 * @returns {Object} {valid: boolean, algorithm: 'crc8'|null, expectedWord: string|null}
 */
export function validateTerminalChecksum(wordIndices, providedChecksum) {
  const provided = providedChecksum.toLowerCase();

  // Validate using CRC-8 checksum
  const crc8Index = computeTerminalChecksumCRC8(wordIndices);
  const expectedWord = CHECKSUM_32[crc8Index];

  if (expectedWord === provided) {
    return { valid: true, algorithm: 'crc8', expectedWord };
  }

  // Checksum failed
  return { valid: false, algorithm: null, expectedWord };
}
