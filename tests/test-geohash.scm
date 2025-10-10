;;; tests/test-geohash.scm --- Tests for geohash functionality
;;; Copyright (C) 2025 SayWhere Contributors

(use-modules (srfi srfi-64)  ; testing framework
             (saywhere geohash))

;;; Test suite for geohash functionality
(test-begin "geohash")

;;; Test geohash encoding
(test-group "geohash-encoding"
  (test-equal "encode New York coordinates (precision 9)"
    "dr5regw3p"
    (geohash-encode 40.7128 -74.0060 9))
  
  (test-equal "encode equator/prime meridian"
    "7zzz"
    (geohash-encode 0.0 0.0 4))
  
  (test-equal "encode north pole area"
    "zzz"
    (geohash-encode 89.0 179.0 3))
  
  (test-equal "encode south pole area"  
    "000"
    (geohash-encode -89.0 -179.0 3)))

;;; Test geohash decoding
(test-group "geohash-decoding"
  (test-assert "decode New York geohash"
    (let ((result (geohash-decode "dr5regw3p")))
      (and (geohash-decode-result? result)
           (< (abs (- (geohash-decode-result-latitude result) 40.7128)) 0.001)
           (< (abs (- (geohash-decode-result-longitude result) -74.0060)) 0.001))))
  
  (test-assert "decode equator/prime meridian"
    (let ((result (geohash-decode "7zzz")))
      (and (< (abs (geohash-decode-result-latitude result)) 0.2)
           (< (abs (geohash-decode-result-longitude result)) 0.2))))
  
  (test-error "decode invalid geohash character"
    (geohash-decode "dr5r!gw3p")))

;;; Test geohash-integer conversion  
(test-group "geohash-integer-conversion"
  (test-assert "geohash to integer conversion"
    (let ((geohash "dr5regw3p"))
      (number? (geohash->integer geohash))))
  
  (test-assert "integer to geohash conversion"
    (let ((integer 12345678))
      (string? (integer->geohash integer 9))))
  
  (test-assert "roundtrip geohash-integer-geohash"
    (let* ((original-geohash "dr5regw3p")
           (integer (geohash->integer original-geohash))
           (reconstructed-geohash (integer->geohash integer (string-length original-geohash))))
      (string=? original-geohash reconstructed-geohash)))
  
  (test-equal "zero integer to geohash"
    "000000000"
    (integer->geohash 0 9)))

;;; Test precision and error bounds
(test-group "precision-and-bounds"
  (test-assert "longer geohash has smaller error bounds"
    (let ((result-short (geohash-decode "dr5"))
          (result-long (geohash-decode "dr5regw3p")))
      (and (> (geohash-decode-result-lat-error result-short)
              (geohash-decode-result-lat-error result-long))
           (> (geohash-decode-result-lon-error result-short)
              (geohash-decode-result-lon-error result-long)))))
  
  (test-assert "error bounds are positive"
    (let ((result (geohash-decode "dr5regw3p")))
      (and (> (geohash-decode-result-lat-error result) 0)
           (> (geohash-decode-result-lon-error result) 0)))))

;;; Test edge cases
(test-group "edge-cases"
  (test-assert "encode/decode at international date line"
    (let* ((lat 0.0) (lon 180.0)
           (geohash (geohash-encode lat lon 6))
           (result (geohash-decode geohash)))
      (and (< (abs (- (geohash-decode-result-latitude result) lat)) 1.0)
           (< (abs (- (geohash-decode-result-longitude result) lon)) 1.0))))
  
  (test-assert "encode/decode at poles"
    (let* ((lat 90.0) (lon 0.0)
           (geohash (geohash-encode lat lon 6))
           (result (geohash-decode geohash)))
      (< (abs (- (geohash-decode-result-latitude result) lat)) 1.0))))

(test-end "geohash")
