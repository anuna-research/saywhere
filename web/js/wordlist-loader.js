/**
 * wordlist-loader.js - BIP-39 wordlist loader and manager
 *
 * Loads and caches the BIP-39 English wordlist for SayWhere encoding/decoding.
 */

/**
 * Wordlist class - manages word array and bidirectional lookup
 */
export class Wordlist {
  constructor(data) {
    this.version = data.version;
    this.language = data.language;
    this.words = data.words;

    // Build bidirectional lookup maps
    this.wordToIndex = new Map();
    this.indexToWord = new Map();

    this.words.forEach((word, index) => {
      this.wordToIndex.set(word, index);
      this.indexToWord.set(index, word);
    });

    // Validate wordlist size
    if (this.words.length !== 2048) {
      throw new Error(`Invalid wordlist size: expected 2048, got ${this.words.length}`);
    }
  }

  /**
   * Get word by index
   * @param {number} index - Word index (0-2047)
   * @returns {string} Word
   */
  getWord(index) {
    if (index < 0 || index >= 2048) {
      throw new Error(`Word index out of range: ${index}`);
    }
    return this.words[index];
  }

  /**
   * Get index for word
   * @param {string} word - Word to look up
   * @returns {number|null} Index (0-2047) or null if not found
   */
  getIndex(word) {
    const normalized = word.toLowerCase().trim();
    return this.wordToIndex.get(normalized) ?? null;
  }

  /**
   * Check if word exists in wordlist
   * @param {string} word - Word to check
   * @returns {boolean}
   */
  hasWord(word) {
    const normalized = word.toLowerCase().trim();
    return this.wordToIndex.has(normalized);
  }

  /**
   * Get wordlist metadata
   * @returns {Object} {version, language, wordCount}
   */
  getMetadata() {
    return {
      version: this.version,
      language: this.language,
      wordCount: this.words.length
    };
  }
}

/**
 * WordlistLoader - static loader with caching
 */
export class WordlistLoader {
  static cachedWordlist = null;

  /**
   * Load wordlist from URL with caching
   * @param {string} url - URL to wordlist JSON file
   * @returns {Promise<Wordlist>}
   */
  static async load(url = '/data/bip39-english.json') {
    // Return cached wordlist if available
    if (this.cachedWordlist) {
      return this.cachedWordlist;
    }

    try {
      const response = await fetch(url);

      if (!response.ok) {
        throw new Error(`Failed to fetch wordlist: ${response.status} ${response.statusText}`);
      }

      const data = await response.json();

      // Validate JSON structure
      if (!data.words || !Array.isArray(data.words)) {
        throw new Error('Invalid wordlist format: missing words array');
      }

      if (!data.version || !data.language) {
        throw new Error('Invalid wordlist format: missing metadata');
      }

      // Create and cache wordlist
      this.cachedWordlist = new Wordlist(data);
      return this.cachedWordlist;

    } catch (error) {
      console.error('Wordlist loading error:', error);
      throw new Error(`Failed to load wordlist: ${error.message}`);
    }
  }

  /**
   * Clear cached wordlist (useful for testing)
   */
  static clearCache() {
    this.cachedWordlist = null;
  }
}
