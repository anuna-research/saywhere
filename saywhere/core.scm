;;; saywhere/core.scm --- Core SayWhere encoding/decoding functionality
;;; Copyright (C) 2025 SayWhere Contributors
;;;
;;; This program is free software: you can redistribute it and/or modify
;;; it under the terms of the GNU General Public License as published by
;;; the Free Software Foundation, either version 3 of the License, or
;;; (at your option) any later version.

(define-module (saywhere core)
  #:use-module (ice-9 binary-ports)
  #:use-module (ice-9 format)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-9)
  #:use-module (srfi srfi-43) ; vector
  #:use-module (saywhere geohash)
  #:use-module (saywhere wordlist)
  #:use-module (saywhere checksum)
  #:export (;; Hierarchical encoding/decoding
            encode-hierarchical
            decode-hierarchical
            ;; Data structures
            decode-result?
            make-decode-result
            decode-result-coordinates
            decode-result-bounds
            decode-result-precision
            coordinates?
            make-coordinates
            coordinates-latitude
            coordinates-longitude
            coordinates-altitude
            bounds?
            make-bounds
            bounds-lat-min
            bounds-lat-max
            bounds-lon-min
            bounds-lon-max
            bounds-alt-min
            bounds-alt-max))

;;; Data structures
(define-record-type <decode-result>
  (make-decode-result coordinates bounds precision wordlist-version)
  decode-result?
  (coordinates decode-result-coordinates)
  (bounds decode-result-bounds)
  (precision decode-result-precision)
  (wordlist-version decode-result-wordlist-version))

(define-record-type <coordinates>
  (make-coordinates latitude longitude altitude)
  coordinates?
  (latitude coordinates-latitude)
  (longitude coordinates-longitude)
  (altitude coordinates-altitude))

(define-record-type <bounds>
  (make-bounds lat-min lat-max lon-min lon-max alt-min alt-max)
  bounds?
  (lat-min bounds-lat-min)
  (lat-max bounds-lat-max)
  (lon-min bounds-lon-min)
  (lon-max bounds-lon-max)
  (alt-min bounds-alt-min)
  (alt-max bounds-alt-max))

;;; Helper functions
(define (validate-coordinates lat lon alt)
  "Validate input coordinates according to RFC"
  (unless (and (>= lat -90.0) (<= lat 90.0))
    (error "Invalid latitude: must be in range [-90, 90]" lat))
  (unless (and (>= lon -180.0) (<= lon 180.0))
    (error "Invalid longitude: must be in range [-180, 180]" lon))
  (unless (and (>= alt -30000) (<= alt 30000))
    (error "Altitude out of range: must be in range [-30000, 30000]" alt)))

;;; ============================================================
;;; HIERARCHICAL ENCODING (RECOMMENDED - Section 5.1)
;;; ============================================================

(define (geohash-chunk-to-word-index geohash position)
  "Convert a 2-character geohash chunk at position to word index with parity.

  Each word encodes 2 geohash characters (10 bits) + 1 parity bit = 11 bits total.
  This provides true prefix preservation for hierarchical phrases.

  Args:
    geohash: Full geohash string
    position: Word position (0-indexed)

  Returns:
    word-index: Integer 0-2047 for BIP-39 wordlist"
  (let* ((chunk-start (* position 2))
         (chunk-end (+ chunk-start 2))
         (chunk (substring geohash chunk-start chunk-end))
         (char1 (string-ref chunk 0))
         (char2 (string-ref chunk 1))
         (char1-index (base32-char->index char1))
         (char2-index (base32-char->index char2)))
    ;; Convert 2-char chunk to 10-bit value (0-1023)
    (let ((chunk-value (+ (* char1-index 32) char2-index)))
      ;; Add parity bit and return 11-bit word index
      (compute-word-with-parity chunk-value))))

(define* (encode-hierarchical latitude longitude
                            #:key (max-precision 3)
                                  (wordlist (get-default-wordlist))
                                  (version "1.0.0"))
  "Encode geographic coordinates to hierarchical SayWhere phrases.

  This is the RECOMMENDED encoding method (RFC Section 5.1).
  Returns a list of phrases with increasing precision.

  Args:
    latitude: -90.0 to 90.0
    longitude: -180.0 to 180.0
    max-precision: 1-6 words (default: 3)

  Returns:
    List of phrases: [\"word1\", \"word1.word2\", \"word1.word2.word3\", ...]"
  ;; Step 1: Validate input
  (validate-coordinates latitude longitude 0.0)

  (unless (and (>= max-precision 1) (<= max-precision 6))
    (error "max-precision must be 1-6" max-precision))

  (unless (= (vector-length (wordlist-words wordlist)) 2048)
    (error "Invalid wordlist size: must be BIP-39 compliant (2048 words)"))

  ;; Step 2: Generate full geohash
  (let ((geohash-chars (* max-precision 2))
        (geohash (geohash-encode latitude longitude (* max-precision 2))))

    ;; Step 3: Build hierarchical phrases
    (let loop ((word-count 1) (phrases '()))
      (if (> word-count max-precision)
          (reverse phrases)
          (let* ((geohash-prefix (substring geohash 0 (* word-count 2)))
                 ;; Generate word indices for this precision level
                 (word-indices (map (lambda (pos)
                                     (geohash-chunk-to-word-index geohash pos))
                                   (iota word-count)))
                 ;; Map indices to words
                 (words (map (lambda (idx)
                              (vector-ref (wordlist-words wordlist) idx))
                            word-indices))
                 ;; Join with dots
                 (phrase (string-join words ".")))
            (loop (+ word-count 1) (cons phrase phrases)))))))

;;; ============================================================
;;; HIERARCHICAL DECODING (RECOMMENDED - Section 6.1)
;;; ============================================================

(define (word-index-to-geohash-chunk word-index)
  "Decode a word index back to its 2-character geohash chunk.

  Validates parity and extracts the 10-bit chunk value.

  Args:
    word-index: Integer 0-2047 from wordlist

  Returns:
    2-character geohash string"
  ;; Validate parity
  (unless (validate-word-parity word-index)
    (error "Checksum validation failed for word index" word-index))

  ;; Extract chunk value (10 bits)
  (let ((chunk-value (extract-chunk-from-word-index word-index)))
    ;; Convert to 2 base32 characters
    (let ((char1-index (quotient chunk-value 32))
          (char2-index (modulo chunk-value 32)))
      (string (base32-index->char char1-index)
              (base32-index->char char2-index)))))

(define* (decode-hierarchical phrase
                            #:key (wordlist (get-default-wordlist))
                                  (version "1.0.0"))
  "Decode hierarchical SayWhere phrase to geographic coordinates.

  This is the RECOMMENDED decoding method (RFC Section 6.1).
  Supports variable-length phrases (1-6 words).

  Args:
    phrase: \"word1.word2.word3...\" (variable length)

  Returns:
    decode-result with coordinates, bounds, and precision level"
  ;; Step 1: Parse phrase and separate an optional terminal checksum word.
  ;; The checksum vocabulary is disjoint from BIP-39, so a trailing checksum
  ;; word is unambiguous. It MUST be detected and removed BEFORE the 1-6
  ;; location-word count is checked, otherwise a validated 6-word phrase
  ;; (6 location words + 1 checksum = 7 tokens) would be wrongly rejected.
  (let* ((tokens (string-split phrase #\.))
         (has-checksum (and (>= (length tokens) 2)
                            (checksum-word? (last tokens))))
         (provided-checksum (and has-checksum (last tokens)))
         (words (if has-checksum (drop-right tokens 1) tokens)))

    ;; Validate the terminal checksum (if present) against the location words.
    (when has-checksum
      (when (eq? (validate-terminal-checksum words provided-checksum) 'invalid)
        (error "Terminal checksum validation failed" provided-checksum)))

    (let ((word-count (length words)))
      (unless (and (>= word-count 1) (<= word-count 6))
        (error "Invalid hierarchical phrase length: must be 1-6 location words" word-count))

      ;; Step 2: Validate word format
      (for-each (lambda (word)
                  (unless (and (>= (string-length word) 3)
                               (<= (string-length word) 8)
                               (string-every char-set:lower-case word))
                    (error "Invalid word format" word)))
                words)

      ;; Step 3: Decode each word with checksum validation
      (let* ((word-indices (map (lambda (word)
                                 (let ((index (wordlist-word->index wordlist word)))
                                   (unless index
                                     (error "Word not found in wordlist" word))
                                   index))
                               words))
             ;; Step 4: Reconstruct geohash
             (geohash-chunks (map word-index-to-geohash-chunk word-indices))
             (geohash (string-concatenate geohash-chunks)))

        ;; Step 5: Decode geohash to coordinates
        (let ((geohash-result (geohash-decode geohash)))

          ;; Step 6: Return result
          (let ((lat (geohash-decode-result-latitude geohash-result))
                (lon (geohash-decode-result-longitude geohash-result))
                (lat-error (geohash-decode-result-lat-error geohash-result))
                (lon-error (geohash-decode-result-lon-error geohash-result)))

            (make-decode-result
             (make-coordinates lat lon 0.0)
             (make-bounds (- lat lat-error) (+ lat lat-error)
                         (- lon lon-error) (+ lon lon-error)
                         0.0 0.0)
             word-count
             version)))))))
