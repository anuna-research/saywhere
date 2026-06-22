;;; saywhere/checksum.scm --- Checksum computation for SayWhere phrases
;;; Copyright (C) 2025 SayWhere Contributors
;;;
;;; This program is free software: you can redistribute it and/or modify
;;; it under the terms of the GNU General Public License as published by
;;; the Free Software Foundation, either version 3 of the License, or
;;; (at your option) any later version.

(define-module (saywhere checksum)
  #:use-module (ice-9 format)
  #:use-module (rnrs bytevectors)
  #:use-module (saywhere wordlist)
  #:export (popcount
            compute-word-with-parity
            validate-word-parity
            extract-chunk-from-word-index
            ;; Terminal checksum functions
            compute-terminal-checksum-crc8
            compute-terminal-checksum-simple
            validate-terminal-checksum
            checksum-word?
            get-checksum-word))

;;; Bit manipulation helpers
(define (popcount n)
  "Count the number of 1-bits in an integer (population count)"
  (let loop ((num n) (count 0))
    (if (= num 0)
        count
        (loop (quotient num 2)
              (+ count (modulo num 2))))))

;;; Per-word parity checksum (hierarchical mode)
(define (compute-word-with-parity chunk-value)
  "Encode a 10-bit geohash chunk into an 11-bit word index with parity.

  Args:
    chunk-value: Integer 0-1023 (10 bits of geohash data)

  Returns:
    word-index: Integer 0-2047 (11 bits: 10 data + 1 parity)"
  ;; Calculate even parity bit
  (let ((parity-bit (modulo (popcount chunk-value) 2)))
    ;; Combine: (10-bit data << 1) | 1-bit parity
    (logior (ash chunk-value 1) parity-bit)))

(define (validate-word-parity word-index)
  "Validate the parity checksum of a word.

  Args:
    word-index: Integer 0-2047 from wordlist lookup

  Returns:
    Boolean: #t if parity is valid, #f otherwise"
  ;; Extract parity bit (LSB)
  (let ((stored-parity (logand word-index 1)))
    ;; Extract data bits
    (let ((chunk-value (ash word-index -1)))
      ;; Recalculate expected parity
      (let ((expected-parity (modulo (popcount chunk-value) 2)))
        (= stored-parity expected-parity)))))

(define (extract-chunk-from-word-index word-index)
  "Extract the 10-bit chunk value from an 11-bit word index.

  Args:
    word-index: Integer 0-2047 from wordlist

  Returns:
    chunk-value: Integer 0-1023 (10 bits)"
  (ash word-index -1))

;;; Terminal checksum computation

;; CRC-8 lookup table (CRC-8-CCITT: polynomial 0x07, init 0x00)
(define *crc8-table*
  '#(0 7 14 9 28 27 18 21 56 63 54 49 36 35 42 45
     112 119 126 121 108 107 98 101 72 79 70 65 84 83 90 93
     224 231 238 233 252 251 242 245 216 223 214 209 196 195 202 205
     144 151 158 153 140 139 130 133 168 175 166 161 180 179 186 189
     199 192 201 206 219 220 213 210 255 248 241 246 227 228 237 234
     183 176 185 190 171 172 165 162 143 136 129 134 147 148 157 154
     39 32 41 46 59 60 53 50 31 24 17 22 3 4 13 10
     87 80 89 94 75 76 69 66 111 104 97 102 115 116 125 122
     137 142 135 128 149 146 155 156 177 182 191 184 173 170 163 164
     249 254 247 240 229 226 235 236 193 198 207 200 221 218 211 212
     105 110 103 96 117 114 123 124 81 86 95 88 77 74 67 68
     25 30 23 16 5 2 11 12 33 38 47 40 61 58 51 52
     78 73 64 71 82 85 92 91 118 113 120 127 106 109 100 99
     62 57 48 55 34 37 44 43 6 1 8 15 26 29 20 19
     174 169 160 167 178 181 188 187 150 145 152 159 138 141 132 131
     222 217 208 215 194 197 204 203 230 225 232 239 250 253 244 243))

(define (crc8-update crc byte)
  "Update CRC-8 value with a new byte"
  (let ((index (logxor crc byte)))
    (vector-ref *crc8-table* index)))

(define (crc8-bytes bv)
  "Compute CRC-8 checksum of a bytevector with initial value 0"
  (crc8-bytes-init bv 0))

(define (crc8-bytes-init bv init)
  "Compute CRC-8 checksum of a bytevector with specified initial value"
  (let ((len (bytevector-length bv)))
    (let loop ((i 0) (crc init))
      (if (>= i len)
          crc
          (loop (+ i 1)
                (crc8-update crc (bytevector-u8-ref bv i)))))))

(define (compute-terminal-checksum-crc8 location-words)
  "Compute CRC-8 based terminal checksum for location words.

  This is the PRIMARY checksum algorithm (RECOMMENDED).
  Uses CRC-8-CCITT (polynomial 0x07) with initial value 0xFF.
  Computes CRC over 11-bit word indices for optimal uniformity.

  Args:
    location-words: List of location word strings (excluding checksum)

  Returns:
    checksum-index: Integer 0-31 (index into CHECKSUM-32 vocabulary)"
  (let* ((wordlist (get-default-wordlist))
         ;; Get word indices (0-2047, 11 bits each)
         (indices (map (lambda (word)
                        (or (wordlist-word->index wordlist word)
                            (error "Word not in wordlist" word)))
                      location-words))
         ;; Pack 11-bit indices into bytes
         (num-bits (* 11 (length indices)))
         (num-bytes (ceiling (/ num-bits 8)))
         (bytes (make-bytevector num-bytes 0)))
    ;; Pack 11-bit values into byte array
    (let loop ((bit-pos 0) (idxs indices))
      (unless (null? idxs)
        (let ((idx (car idxs)))
          ;; Write 11 bits starting at bit-pos
          (do ((b 0 (+ b 1)))
              ((>= b 11))
            (let* ((bit-val (logand (ash idx (- b 10)) 1))
                   (byte-idx (quotient (+ bit-pos b) 8))
                   (bit-in-byte (modulo (+ bit-pos b) 8))
                   (old-byte (bytevector-u8-ref bytes byte-idx)))
              (bytevector-u8-set! bytes byte-idx
                                 (logior old-byte (ash bit-val (- 7 bit-in-byte))))))
          (loop (+ bit-pos 11) (cdr idxs)))))
    ;; Compute CRC-8
    (let ((crc (crc8-bytes-init bytes 255)))
      (modulo crc 32))))

(define (letter-value char)
  "Get numeric value of a letter (a=1, b=2, ... z=26)"
  (- (char->integer (char-downcase char))
     (char->integer #\a)
     -1))

(define (compute-terminal-checksum-simple location-words)
  "Compute simple additive terminal checksum for location words.

  This is the FALLBACK checksum algorithm for manual computation.

  Args:
    location-words: List of location word strings (excluding checksum)

  Returns:
    checksum-index: Integer 0-31 (index into CHECKSUM-32 vocabulary)"
  (let ((total (apply + (map (lambda (word)
                              (apply + (map letter-value (string->list word))))
                            location-words))))
    (modulo total 32)))

;; Terminal checksum vocabulary (32 words). Colors (0-15), Animals (16-31).
;; Chosen to be disjoint from all ten official BIP-39 wordlists under BOTH
;; exact match AND the BIP-39 four-letter identity rule (no checksum word
;; shares its first four letters with any location word), so terminal-checksum
;; auto-detection is unambiguous in every supported language.
(define *checksum-32*
  '#("jade" "amber" "khaki" "teal" "ruby" "mint" "azure" "onyx"
     "saffron" "white" "gray" "slate" "pewter" "lilac" "fawn" "beige"
     "bear" "swan" "emu" "robin" "jay" "lark" "moose" "newt"
     "otter" "owl" "quail" "seal" "gecko" "puffin" "toad" "wren"))

(define (checksum-word? word)
  "Check if a word is from the checksum vocabulary"
  (let loop ((i 0))
    (cond
     ((>= i 32) #f)
     ((string=? word (vector-ref *checksum-32* i)) #t)
     (else (loop (+ i 1))))))

(define (get-checksum-word index)
  "Get checksum word by index (0-31)"
  (if (and (>= index 0) (< index 32))
      (vector-ref *checksum-32* index)
      (error "Checksum index out of range: must be 0-31" index)))

(define (validate-terminal-checksum location-words provided-checksum)
  "Validate terminal checksum, trying CRC-8 first, then simple fallback.

  Args:
    location-words: List of location word strings
    provided-checksum: Checksum word string from phrase

  Returns:
    Symbol indicating validation result:
      'crc8-valid    - CRC-8 checksum is valid
      'simple-valid  - Simple checksum is valid
      'invalid       - Both checksums failed"
  (let ((crc8-index (compute-terminal-checksum-crc8 location-words))
        (simple-index (compute-terminal-checksum-simple location-words)))
    (cond
     ((string=? provided-checksum (vector-ref *checksum-32* crc8-index))
      'crc8-valid)
     ((string=? provided-checksum (vector-ref *checksum-32* simple-index))
      'simple-valid)
     (else
      'invalid))))

