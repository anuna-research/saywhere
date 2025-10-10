;;; saywhere/geohash.scm --- Geohash encoding/decoding implementation
;;; Copyright (C) 2025 SayWhere Contributors  
;;;
;;; This program is free software: you can redistribute it and/or modify
;;; it under the terms of the GNU General Public License as published by
;;; the Free Software Foundation, either version 3 of the License, or
;;; (at your option) any later version.

(define-module (saywhere geohash)
  #:use-module (srfi srfi-9)
  #:use-module (srfi srfi-1)
  #:use-module (ice-9 format)
  #:export (geohash-encode
            geohash-decode
            geohash->integer
            integer->geohash
            geohash-decode-result?
            make-geohash-decode-result
            geohash-decode-result-latitude
            geohash-decode-result-longitude
            geohash-decode-result-lat-error
            geohash-decode-result-lon-error
            *base32-alphabet*
            base32-char->index
            base32-index->char))

;;; Data structures
(define-record-type <geohash-decode-result>
  (make-geohash-decode-result latitude longitude lat-error lon-error)
  geohash-decode-result?
  (latitude geohash-decode-result-latitude)
  (longitude geohash-decode-result-longitude)
  (lat-error geohash-decode-result-lat-error)
  (lon-error geohash-decode-result-lon-error))

;;; Constants
(define *base32-alphabet* "0123456789bcdefghjkmnpqrstuvwxyz")

;;; Helper functions
(define (char->base32-index char)
  "Convert base32 character to its index"
  (string-index *base32-alphabet* char))

(define (base32-char->index char)
  "Convert base32 character to its index (public API)"
  (string-index *base32-alphabet* char))

(define (base32-index->char index)
  "Convert base32 index to character"
  (string-ref *base32-alphabet* index))

(define (decimal->binary-bits value bit-count)
  "Convert decimal value to list of binary bits"
  (let loop ((val value) (bits '()) (count bit-count))
    (if (= count 0)
        bits
        (loop (quotient val 2) 
              (cons (modulo val 2) bits)
              (- count 1)))))

(define (binary-bits->decimal bits)
  "Convert list of binary bits to decimal value"
  (fold (lambda (bit acc) (+ (* acc 2) bit)) 0 bits))

;;; Geohash encoding
(define (geohash-encode latitude longitude precision)
  "Encode latitude/longitude to geohash string of given precision"
  (let ((lat-min -90.0) (lat-max 90.0)
        (lon-min -180.0) (lon-max 180.0)
        (bits '())
        (is-longitude #t))
    
    ;; Generate precision * 5 bits (base32 = 5 bits per char)
    (let loop ((remaining-bits (* precision 5)))
      (when (> remaining-bits 0)
        (if is-longitude
            (let ((mid (/ (+ lon-min lon-max) 2)))
              (if (> longitude mid)
                  (begin
                    (set! bits (cons 1 bits))
                    (set! lon-min mid))
                  (begin
                    (set! bits (cons 0 bits))
                    (set! lon-max mid))))
            (let ((mid (/ (+ lat-min lat-max) 2)))
              (if (> latitude mid)
                  (begin
                    (set! bits (cons 1 bits))
                    (set! lat-min mid))
                  (begin
                    (set! bits (cons 0 bits))
                    (set! lat-max mid)))))
        (set! is-longitude (not is-longitude))
        (loop (- remaining-bits 1))))
    
    ;; Convert bits to base32 string
    (let ((reversed-bits (reverse bits)))
      (let loop ((remaining-bits reversed-bits) (result ""))
        (if (< (length remaining-bits) 5)
            result
            (let ((chunk (take remaining-bits 5)))
              (let ((value (binary-bits->decimal chunk)))
                (loop (drop remaining-bits 5)
                      (string-append result 
                                   (string (base32-index->char value)))))))))))

;;; Geohash decoding
(define (geohash-decode geohash)
  "Decode geohash string to latitude/longitude with error bounds"
  (let ((lat-min -90.0) (lat-max 90.0)
        (lon-min -180.0) (lon-max 180.0)
        (is-longitude #t))
    
    ;; Process each character in geohash
    (string-for-each
     (lambda (char)
       (let ((value (char->base32-index char)))
         (unless value
           (error "Invalid geohash character" char))
         
         ;; Convert to 5-bit binary representation
         (let ((bits (decimal->binary-bits value 5)))
           ;; Process each bit
           (for-each
            (lambda (bit)
              (if is-longitude
                  (let ((mid (/ (+ lon-min lon-max) 2)))
                    (if (= bit 1)
                        (set! lon-min mid)
                        (set! lon-max mid)))
                  (let ((mid (/ (+ lat-min lat-max) 2)))
                    (if (= bit 1)
                        (set! lat-min mid)
                        (set! lat-max mid))))
              (set! is-longitude (not is-longitude)))
            bits))))
     geohash)
    
    ;; Return center point and error bounds
    (let ((latitude (/ (+ lat-min lat-max) 2))
          (longitude (/ (+ lon-min lon-max) 2))
          (lat-error (/ (- lat-max lat-min) 2))
          (lon-error (/ (- lon-max lon-min) 2)))
      (make-geohash-decode-result latitude longitude lat-error lon-error))))

;;; Geohash <-> Integer conversion
(define (geohash->integer geohash)
  "Convert geohash string to integer"
  (let loop ((chars (string->list geohash)) (result 0))
    (if (null? chars)
        result
        (let ((char-index (char->base32-index (car chars))))
          (unless char-index
            (error "Invalid geohash character" (car chars)))
          (loop (cdr chars) (+ (* result 32) char-index))))))

(define (integer->geohash integer geohash-length)
  "Convert integer to geohash string of specified length"
  (if (= integer 0)
      (make-string geohash-length #\0)
      (let loop ((temp integer) (result ""))
        (if (= temp 0)
            ;; Pad to correct length with '0' if needed
            (let ((padding-length (- geohash-length (string-length result))))
              (if (> padding-length 0)
                  (string-append (make-string padding-length #\0) result)
                  result))
            (let ((char-index (modulo temp 32)))
              (loop (quotient temp 32)
                    (string-append (string (base32-index->char char-index)) 
                                 result)))))))
