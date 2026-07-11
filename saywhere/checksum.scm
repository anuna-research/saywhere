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
            crc-checksum-word?
            additive-checksum-word?
            get-checksum-word
            get-additive-checksum-word))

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
    checksum-index: Integer 0-31 (index into CHECKSUM-CRC-32 vocabulary)"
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
  "Compute the position-weighted additive terminal checksum.

  This is the hand-computable algorithm on the field card. Each word's letter
  sum is multiplied by that word's 1-based position before the sums are added.
  The position weighting is what makes the checksum order-sensitive: a plain
  letter sum is unchanged by transposing two words, so every permutation of a
  phrase would validate.

  Args:
    location-words: List of location word strings (excluding checksum)

  The modulus is 31, a prime. Every position weight 1..6 and every difference
  between two weights is then invertible modulo 31, so a substitution or a
  transposition always changes the checksum word unless the letter sums happen
  to shift by a multiple of 31. A power-of-two modulus would not do this:
  modulo 32, gcd(4,32)=4, and a substitution in the fourth word would go
  undetected roughly 12.7% of the time instead of 3.2%.

  Returns:
    checksum-index: Integer 0-30 (index into CHECKSUM-ADD-31 vocabulary)"
  (let loop ((ws location-words) (position 1) (total 0))
    (if (null? ws)
        (modulo total 31)
        (let ((word-sum (apply + (map letter-value (string->list (car ws))))))
          (loop (cdr ws) (+ position 1) (+ total (* position word-sum)))))))

;; Terminal checksum vocabularies (32 CRC-8 words, 31 additive words; disjoint).
;;
;; Which vocabulary a checksum word belongs to identifies the method that
;; produced it, so a validator computes exactly one checksum rather than
;; accepting either (which would double the false-negative rate).
;;
;; Every word is: exact- and prefix-disjoint from all ten official BIP-39
;; wordlists; at least two phonemes from every English location word (so
;; "gray"/"grape" and "seal"/"sea" cannot arise); spellable from hearing it
;; said aloud; and common in spoken English. See scripts/checksum_vocab.py,
;; which mechanically re-checks each of these rules.
(define *checksum-crc-32*
  '#("amber" "ruby" "scarlet" "emerald" "burgundy" "crimson" "lilac" "indigo"
     "penguin" "starling" "walrus" "chipmunk" "platypus" "standard" "statue" "rascal"
     "mustard" "hamlet" "reactor" "shaman" "spectrum" "sonar" "relic" "tactic"
     "pilgrim" "triad" "orchid" "tuxedo" "outpost" "pendant" "hermit" "surplus"))

;; 31 words, not 32: the additive method reduces modulo the prime 31.
(define *checksum-add-31*
  '#("chestnut" "hemlock" "sycamore" "poplar" "jasper" "bedrock" "garnet" "mantis"
     "shipyard" "pretzel" "fathom" "stampede" "tantrum" "plankton" "sawdust" "tapestry"
     "stardust" "tempest" "gambit" "octave" "tarmac" "tinder" "poncho" "tremor"
     "helix" "stigma" "remnant" "nutmeg" "anvil" "cadence" "trinket"))

(define (vocabulary-member? word vocab)
  (let ((n (vector-length vocab)))
    (let loop ((i 0))
      (cond
       ((>= i n) #f)
       ((string=? word (vector-ref vocab i)) #t)
       (else (loop (+ i 1)))))))

(define (crc-checksum-word? word)
  "Check if a word is from the CRC-8 checksum vocabulary"
  (vocabulary-member? word *checksum-crc-32*))

(define (additive-checksum-word? word)
  "Check if a word is from the additive checksum vocabulary"
  (vocabulary-member? word *checksum-add-31*))

(define (checksum-word? word)
  "Check if a word is a terminal checksum word of either method"
  (or (crc-checksum-word? word) (additive-checksum-word? word)))

(define (get-checksum-word index)
  "Get the CRC-8 checksum word by index (0-31). CRC-8 is the canonical method."
  (if (and (>= index 0) (< index 32))
      (vector-ref *checksum-crc-32* index)
      (error "Checksum index out of range: must be 0-31" index)))

(define (get-additive-checksum-word index)
  "Get the additive checksum word by index (0-30)"
  (if (and (>= index 0) (< index 31))
      (vector-ref *checksum-add-31* index)
      (error "Additive checksum index out of range: must be 0-30" index)))

(define (validate-terminal-checksum location-words provided-checksum)
  "Validate a terminal checksum against the method its word identifies.

  The two vocabularies are disjoint, so the checksum word says which algorithm
  produced it. Exactly one checksum is computed and compared.

  Args:
    location-words: List of location word strings
    provided-checksum: Checksum word string from phrase

  Returns:
    Symbol indicating validation result:
      'crc8-valid    - word is from CHECKSUM-CRC-32 and the CRC-8 matches
      'simple-valid  - word is from CHECKSUM-ADD-31 and the additive matches
      'invalid       - the checksum for that method does not match"
  (cond
   ((crc-checksum-word? provided-checksum)
    (if (string=? provided-checksum
                  (get-checksum-word (compute-terminal-checksum-crc8 location-words)))
        'crc8-valid
        'invalid))
   ((additive-checksum-word? provided-checksum)
    (if (string=? provided-checksum
                  (get-additive-checksum-word
                   (compute-terminal-checksum-simple location-words)))
        'simple-valid
        'invalid))
   (else 'invalid)))

