;;; saywhere/checksum.scm --- Checksum computation for SayWhere phrases
;;; Copyright (C) 2025 SayWhere Contributors
;;;
;;; This program is free software: you can redistribute it and/or modify
;;; it under the terms of the GNU General Public License as published by
;;; the Free Software Foundation, either version 3 of the License, or
;;; (at your option) any later version.

(define-module (saywhere checksum)
  #:use-module (ice-9 format)
  #:export (popcount
            compute-word-with-parity
            validate-word-parity
            extract-chunk-from-word-index))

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

