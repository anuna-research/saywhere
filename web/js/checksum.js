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
