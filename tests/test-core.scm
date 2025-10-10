;;; tests/test-core.scm --- Tests for SayWhere core functionality
;;; Copyright (C) 2025 SayWhere Contributors

(use-modules (srfi srfi-64)  ; testing framework
             (saywhere core)
             (saywhere wordlist)
             (saywhere geohash))

;;; Test suite for core SayWhere functionality
(test-begin "saywhere-core")

;;; Test data structures
(test-group "data-structures"
  (test-assert "encode-result creation"
    (let ((result (make-encode-result "apple.mountain.sunset.verify"
                                    '("apple" "mountain" "sunset" "verify")
                                    (make-coordinates 40.7128 -74.0060 0.0)
                                    "HIGH"
                                    "1.0.0")))
      (and (encode-result? result)
           (string=? (encode-result-phrase result) "apple.mountain.sunset.verify")
           (equal? (encode-result-words result) '("apple" "mountain" "sunset" "verify"))
           (string=? (encode-result-precision result) "HIGH"))))
  
  (test-assert "decode-result creation"
    (let ((result (make-decode-result (make-coordinates 40.7128 -74.0060 0.0)
                                    (make-bounds 40.7127 40.7129 -74.0061 -74.0059 -1.5 1.5)
                                    "HIGH" "1.0.0")))
      (and (decode-result? result)
           (coordinates? (decode-result-coordinates result))
           (bounds? (decode-result-bounds result))
           (string=? (decode-result-precision result) "HIGH")))))

;;; Test coordinate validation
(test-group "coordinate-validation"
  (test-error "invalid latitude too high"
    (encode-coordinates 91.0 0.0))
  
  (test-error "invalid latitude too low"  
    (encode-coordinates -91.0 0.0))
  
  (test-error "invalid longitude too high"
    (encode-coordinates 0.0 181.0))
  
  (test-error "invalid longitude too low"
    (encode-coordinates 0.0 -181.0))
  
  (test-error "invalid altitude too high"
    (encode-coordinates 0.0 0.0 #:altitude 30001))
  
  (test-error "invalid altitude too low"
    (encode-coordinates 0.0 0.0 #:altitude -30001)))

;;; Test precision levels
(test-group "precision-levels"
  (test-error "invalid precision level"
    (encode-coordinates 40.7128 -74.0060 #:precision "ULTRA")))

;;; Test encoding (will need mock wordlist for full testing)
(test-group "encoding-basic"
  ;; These tests will be implemented after wordlist is available
  (test-skip "encode coordinates - high precision")
  (test-skip "encode coordinates - medium precision") 
  (test-skip "encode coordinates - low precision")
  (test-skip "encode coordinates with altitude"))

;;; Test decoding
(test-group "decoding-basic"
  ;; These tests will be implemented after wordlist is available
  (test-skip "decode phrase - ground level")
  (test-skip "decode phrase - with altitude")
  (test-skip "decode phrase - invalid format")
  (test-skip "decode phrase - checksum mismatch"))

;;; Test roundtrip operations
(test-group "roundtrip"
  ;; These tests will be implemented after wordlist is available  
  (test-skip "encode-decode roundtrip - high precision")
  (test-skip "encode-decode roundtrip - with altitude"))

(test-end "saywhere-core")
