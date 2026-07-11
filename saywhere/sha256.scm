;;; saywhere/sha256.scm --- Pure-Scheme SHA-256 (FIPS 180-4)
;;; Copyright (C) 2025 SayWhere Contributors
;;;
;;; This program is free software: you can redistribute it and/or modify
;;; it under the terms of the GNU General Public License as published by
;;; the Free Software Foundation, either version 3 of the License, or
;;; (at your option) any later version.
;;;
;;; Self-contained SHA-256 so the wordlist digest check (spec "Canonical
;;; Wordlist and Integrity") needs no external library. Verified against
;;; the FIPS 180-4 test vectors in tests/test-wordlist.scm.

(define-module (saywhere sha256)
  #:use-module (rnrs bytevectors)
  #:use-module (ice-9 format)
  #:export (sha256-hex))

;; First 32 bits of the fractional parts of the cube roots of the first
;; 64 primes (FIPS 180-4 section 4.2.2).
(define *k*
  #(#x428a2f98 #x71374491 #xb5c0fbcf #xe9b5dba5 #x3956c25b #x59f111f1 #x923f82a4 #xab1c5ed5
    #xd807aa98 #x12835b01 #x243185be #x550c7dc3 #x72be5d74 #x80deb1fe #x9bdc06a7 #xc19bf174
    #xe49b69c1 #xefbe4786 #x0fc19dc6 #x240ca1cc #x2de92c6f #x4a7484aa #x5cb0a9dc #x76f988da
    #x983e5152 #xa831c66d #xb00327c8 #xbf597fc7 #xc6e00bf3 #xd5a79147 #x06ca6351 #x14292967
    #x27b70a85 #x2e1b2138 #x4d2c6dfc #x53380d13 #x650a7354 #x766a0abb #x81c2c92e #x92722c85
    #xa2bfe8a1 #xa81a664b #xc24b8b70 #xc76c51a3 #xd192e819 #xd6990624 #xf40e3585 #x106aa070
    #x19a4c116 #x1e376c08 #x2748774c #x34b0bcb5 #x391c0cb3 #x4ed8aa4a #x5b9cca4f #x682e6ff3
    #x748f82ee #x78a5636f #x84c87814 #x8cc70208 #x90befffa #xa4506ceb #xbef9a3f7 #xc67178f2))

(define (u32 x) (logand x #xFFFFFFFF))
(define (rotr x n) (u32 (logior (ash x (- n)) (ash x (- 32 n)))))
(define (shr x n) (ash x (- n)))

(define (pad-message bv)
  "Append the 0x80 byte, zero padding, and the 64-bit big-endian bit length."
  (let* ((len (bytevector-length bv))
         (rem (modulo (+ len 1) 64))
         (zeros (modulo (- 56 rem) 64))
         (total (+ len 1 zeros 8))
         (out (make-bytevector total 0)))
    (bytevector-copy! bv 0 out 0 len)
    (bytevector-u8-set! out len #x80)
    (bytevector-u64-set! out (- total 8) (* 8 len) (endianness big))
    out))

(define (sha256-bytes bv)
  "SHA-256 of bytevector BV, returned as a 32-byte bytevector."
  (let ((msg (pad-message bv))
        (h (list->vector '(#x6a09e667 #xbb67ae85 #x3c6ef372 #xa54ff53a
                           #x510e527f #x9b05688c #x1f83d9ab #x5be0cd19)))
        (w (make-vector 64 0)))
    (let block-loop ((offset 0))
      (when (< offset (bytevector-length msg))
        ;; Message schedule
        (do ((t 0 (+ t 1))) ((= t 16))
          (vector-set! w t (bytevector-u32-ref msg (+ offset (* t 4))
                                               (endianness big))))
        (do ((t 16 (+ t 1))) ((= t 64))
          (let ((s0 (let ((x (vector-ref w (- t 15))))
                      (logxor (rotr x 7) (rotr x 18) (shr x 3))))
                (s1 (let ((x (vector-ref w (- t 2))))
                      (logxor (rotr x 17) (rotr x 19) (shr x 10)))))
            (vector-set! w t (u32 (+ (vector-ref w (- t 16)) s0
                                     (vector-ref w (- t 7)) s1)))))
        ;; Compression
        (let loop ((t 0)
                   (a (vector-ref h 0)) (b (vector-ref h 1))
                   (c (vector-ref h 2)) (d (vector-ref h 3))
                   (e (vector-ref h 4)) (f (vector-ref h 5))
                   (g (vector-ref h 6)) (hh (vector-ref h 7)))
          (if (= t 64)
              (begin
                (vector-set! h 0 (u32 (+ (vector-ref h 0) a)))
                (vector-set! h 1 (u32 (+ (vector-ref h 1) b)))
                (vector-set! h 2 (u32 (+ (vector-ref h 2) c)))
                (vector-set! h 3 (u32 (+ (vector-ref h 3) d)))
                (vector-set! h 4 (u32 (+ (vector-ref h 4) e)))
                (vector-set! h 5 (u32 (+ (vector-ref h 5) f)))
                (vector-set! h 6 (u32 (+ (vector-ref h 6) g)))
                (vector-set! h 7 (u32 (+ (vector-ref h 7) hh))))
              (let* ((bsig1 (logxor (rotr e 6) (rotr e 11) (rotr e 25)))
                     (ch (logxor (logand e f) (logand (u32 (lognot e)) g)))
                     (t1 (u32 (+ hh bsig1 ch (vector-ref *k* t) (vector-ref w t))))
                     (bsig0 (logxor (rotr a 2) (rotr a 13) (rotr a 22)))
                     (maj (logxor (logand a b) (logand a c) (logand b c)))
                     (t2 (u32 (+ bsig0 maj))))
                (loop (+ t 1)
                      (u32 (+ t1 t2)) a b c
                      (u32 (+ d t1)) e f g))))
        (block-loop (+ offset 64))))
    (let ((digest (make-bytevector 32)))
      (do ((i 0 (+ i 1))) ((= i 8) digest)
        (bytevector-u32-set! digest (* i 4) (vector-ref h i)
                             (endianness big))))))

(define (sha256-hex bv)
  "SHA-256 of bytevector BV as a lowercase hex string."
  (let ((digest (sha256-bytes bv)))
    (string-concatenate
     (map (lambda (i) (format #f "~2,'0x" (bytevector-u8-ref digest i)))
          (iota 32)))))
