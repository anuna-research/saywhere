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
  #:export (encode-coordinates
            decode-words
            encode-result?
            decode-result?
            make-encode-result
            make-decode-result
            encode-result-phrase
            encode-result-words
            encode-result-coordinates
            encode-result-precision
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
(define-record-type <encode-result>
  (make-encode-result phrase words coordinates precision wordlist-version)
  encode-result?
  (phrase encode-result-phrase)
  (words encode-result-words)
  (coordinates encode-result-coordinates)
  (precision encode-result-precision)
  (wordlist-version encode-result-wordlist-version))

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

;;; Constants
(define *precision-map*
  '(("HIGH" . 9)    ; 3m × 3m grid
    ("MEDIUM" . 8)  ; 10m × 10m grid  
    ("LOW" . 6)))   ; 100m × 100m grid

(define *altitude-step* 3.0) ; meters per altitude unit

;;; Helper functions
(define (validate-coordinates lat lon alt)
  "Validate input coordinates according to RFC"
  (unless (and (>= lat -90.0) (<= lat 90.0))
    (error "Invalid latitude: must be in range [-90, 90]" lat))
  (unless (and (>= lon -180.0) (<= lon 180.0))
    (error "Invalid longitude: must be in range [-180, 180]" lon))
  (unless (and (>= alt -30000) (<= alt 30000))
    (error "Altitude out of range: must be in range [-30000, 30000]" alt)))

(define (quantize-altitude altitude)
  "Quantize altitude to fixed-step increments"
  (if (= altitude 0.0)
      0
      (round (/ altitude *altitude-step*))))

(define (dequantize-altitude altitude-units)
  "Convert altitude units back to meters"
  (* altitude-units *altitude-step*))

(define (hash-integer->word-indices hash-int wordlist-size)
  "Extract 3 word indices from hash integer"
  (let ((index1 (modulo hash-int wordlist-size))
        (index2 (modulo (quotient hash-int wordlist-size) wordlist-size))
        (index3 (modulo (quotient hash-int (* wordlist-size wordlist-size)) wordlist-size)))
    (list index1 index2 index3)))

(define (word-indices->hash-integer indices wordlist-size)
  "Reconstruct hash integer from word indices"
  (let ((index1 (first indices))
        (index2 (second indices))
        (index3 (third indices)))
    (+ index1
       (* index2 wordlist-size)
       (* index3 wordlist-size wordlist-size))))

;;; Main encoding function
(define* (encode-coordinates latitude longitude 
                           #:key (altitude 0.0) 
                                 (precision "HIGH")
                                 (wordlist (get-default-wordlist))
                                 (version "1.0.0"))
  "Encode geographic coordinates to SayWhere phrase"
  ;; Step 1: Validate input
  (validate-coordinates latitude longitude altitude)
  
  (unless (assoc precision *precision-map*)
    (error "Invalid precision level" precision))
  
  (unless (>= (vector-length (wordlist-words wordlist)) 1000)
    (error "Invalid wordlist size: must contain at least 1000 words"))
  
  ;; Step 2: Determine geohash length
  (let ((geohash-length (assoc-ref *precision-map* precision)))
    
    ;; Step 3: Generate geohash
    (let ((geohash (geohash-encode latitude longitude geohash-length)))
      
      ;; Step 4: Convert geohash to integer
      (let ((hash-integer (geohash->integer geohash)))
        
        ;; Step 5: Extract word indices
        (let ((wordlist-size (vector-length (wordlist-words wordlist)))
              (word-indices (hash-integer->word-indices hash-integer (vector-length (wordlist-words wordlist)))))
          
          ;; Step 6: Map indices to words
          (let ((word1 (vector-ref (wordlist-words wordlist) (first word-indices)))
                (word2 (vector-ref (wordlist-words wordlist) (second word-indices)))
                (word3 (vector-ref (wordlist-words wordlist) (third word-indices))))
            
            ;; Step 7: Quantize altitude
            (let ((altitude-units (quantize-altitude altitude)))
              
              ;; Step 8: Compute checksum word
              (let ((checksum-word (compute-checksum word1 word2 word3 
                                                   (wordlist-words wordlist) 
                                                   version altitude-units)))
                
                ;; Step 9: Assemble final phrase
                (let ((phrase (if (= altitude-units 0)
                                 (format #f "~a.~a.~a.~a" word1 word2 word3 checksum-word)
                                 (format #f "~a.~a.~a.~a.~a" word1 word2 word3 checksum-word altitude-units))))
                  
                  ;; Step 10: Return result
                  (make-encode-result phrase
                                    (list word1 word2 word3 checksum-word)
                                    (make-coordinates latitude longitude altitude)
                                    precision
                                    version))))))))))

;;; Main decoding function  
(define* (decode-words phrase 
                      #:key (wordlist (get-default-wordlist))
                            (version "1.0.0"))
  "Decode SayWhere phrase to geographic coordinates"
  ;; Step 1: Parse phrase
  (let ((parts (string-split phrase #\.)))
    
    (unless (or (= (length parts) 4) (= (length parts) 5))
      (error "Invalid phrase format: must contain 4 or 5 dot-separated parts" phrase))
    
    (let ((word1 (first parts))
          (word2 (second parts))
          (word3 (third parts))
          (checksum-word (fourth parts))
          (altitude-units (if (= (length parts) 5)
                             (string->number (fifth parts))
                             0)))
      
      ;; Step 2: Validate word format
      (for-each (lambda (word)
                  (unless (and (>= (string-length word) 3)
                               (<= (string-length word) 15)
                               (string-every char-set:lower-case word))
                    (error "Invalid word format" word)))
                (list word1 word2 word3 checksum-word))
      
      ;; Step 3: Verify checksum
      (let ((expected-checksum (compute-checksum word1 word2 word3 
                                                (wordlist-words wordlist)
                                                version altitude-units)))
        (unless (string=? checksum-word expected-checksum)
          (error "Checksum validation failed" checksum-word expected-checksum)))
      
      ;; Step 4: Map words to indices
      (let ((word-indices (map (lambda (word)
                                (let ((index (wordlist-word->index wordlist word)))
                                  (if index 
                                      index
                                      (error "Word not found in wordlist" word))))
                              (list word1 word2 word3))))
        
        ;; Step 5: Reconstruct hash integer
        (let ((wordlist-size (vector-length (wordlist-words wordlist)))
              (hash-integer (word-indices->hash-integer word-indices (vector-length (wordlist-words wordlist)))))
          
          ;; Step 6: Determine geohash length from hash magnitude
          (let ((geohash-length (cond
                                 ((< hash-integer (expt 32 6)) 6)
                                 ((< hash-integer (expt 32 8)) 8) 
                                 (else 9))))
            
            ;; Step 7: Convert integer to geohash
            (let ((geohash (integer->geohash hash-integer geohash-length)))
              
              ;; Step 8: Decode geohash to coordinates
              (let ((geohash-result (geohash-decode geohash)))
                
                ;; Step 9: Calculate altitude
                (let ((altitude (dequantize-altitude altitude-units)))
                  
                  ;; Step 10: Compute bounds
                  (let ((lat-error (geohash-decode-result-lat-error geohash-result))
                        (lon-error (geohash-decode-result-lon-error geohash-result))
                        (lat (geohash-decode-result-latitude geohash-result))
                        (lon (geohash-decode-result-longitude geohash-result)))
                    
                    (let ((bounds (make-bounds (- lat lat-error) (+ lat lat-error)
                                             (- lon lon-error) (+ lon lon-error)
                                             (- altitude (/ *altitude-step* 2))
                                             (+ altitude (/ *altitude-step* 2)))))
                      
                      ;; Step 11: Return result
                      (make-decode-result (make-coordinates lat lon altitude)
                      bounds
                      (cond
                      ((= geohash-length 9) "HIGH")
                      ((= geohash-length 8) "MEDIUM")
                      (else "LOW"))
                      version))))))))))))
