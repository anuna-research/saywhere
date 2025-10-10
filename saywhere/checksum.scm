;;; saywhere/checksum.scm --- Checksum computation for SayWhere phrases
;;; Copyright (C) 2025 SayWhere Contributors
;;;
;;; This program is free software: you can redistribute it and/or modify
;;; it under the terms of the GNU General Public License as published by
;;; the Free Software Foundation, either version 3 of the License, or
;;; (at your option) any later version.

(define-module (saywhere checksum)
  #:use-module (ice-9 format)
  #:use-module (ice-9 binary-ports)
  #:use-module (rnrs bytevectors)
  #:export (compute-checksum
            verify-checksum
            sha256-string))

;;; Simple SHA-256 implementation (placeholder - in production use proper crypto library)
(define (sha256-string str)
  "Simple hash function - placeholder for proper SHA-256"
  ;; This is a simple hash for development - replace with proper SHA-256 in production
  (let ((bytes (string->utf8 str)))
    (let loop ((hash 2166136261) (i 0))
      (if (>= i (bytevector-length bytes))
          hash
          (let ((byte (bytevector-u8-ref bytes i)))
            (loop (logand #xffffffff 
                         (* (logxor hash byte) 16777619))
                  (+ i 1)))))))

;;; Checksum computation
(define (compute-checksum word1 word2 word3 wordlist version altitude-units)
  "Compute checksum word from input words, wordlist, version, and altitude"
  ;; Step 1: Construct input string  
  (let ((input-string (format #f "~a.~a.~a|v~a|alt~a" 
                             word1 word2 word3 version altitude-units)))
    
    ;; Step 2: Compute hash (using simple hash for now)
    (let ((hash-int (sha256-string input-string)))
      
      ;; Step 3: Map to word index
      (let ((checksum-index (modulo hash-int (vector-length wordlist))))
        
        ;; Step 4: Return checksum word
        (vector-ref wordlist checksum-index)))))

;;; Checksum validation
(define (verify-checksum word1 word2 word3 checksum wordlist version altitude-units)
  "Verify that checksum matches expected value"
  (let ((expected (compute-checksum word1 word2 word3 wordlist version altitude-units)))
    (if (string=? checksum expected)
        #t
        (error "Checksum mismatch" 
               (format #f "Expected: ~a, Got: ~a" expected checksum)))))
