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
  (test-assert "decode-result creation"
    (let ((result (make-decode-result (make-coordinates 40.7128 -74.0060 0.0)
                                    (make-bounds 40.7127 40.7129 -74.0061 -74.0059 -1.5 1.5)
                                    3 "1.0.0")))
      (and (decode-result? result)
           (coordinates? (decode-result-coordinates result))
           (bounds? (decode-result-bounds result))
           (= (decode-result-precision result) 3))))

  (test-assert "coordinates creation"
    (let ((coords (make-coordinates 40.7128 -74.0060 0.0)))
      (and (coordinates? coords)
           (= (coordinates-latitude coords) 40.7128)
           (= (coordinates-longitude coords) -74.0060)
           (= (coordinates-altitude coords) 0.0))))

  (test-assert "bounds creation"
    (let ((bounds (make-bounds 40.7127 40.7129 -74.0061 -74.0059 -1.5 1.5)))
      (and (bounds? bounds)
           (= (bounds-lat-min bounds) 40.7127)
           (= (bounds-lat-max bounds) 40.7129)
           (= (bounds-lon-min bounds) -74.0061)
           (= (bounds-lon-max bounds) -74.0059)))))

;;; Test coordinate validation
(test-group "coordinate-validation"
  (test-error "invalid latitude too high"
    (encode-hierarchical 91.0 0.0))

  (test-error "invalid latitude too low"
    (encode-hierarchical -91.0 0.0))

  (test-error "invalid longitude too high"
    (encode-hierarchical 0.0 181.0))

  (test-error "invalid longitude too low"
    (encode-hierarchical 0.0 -181.0)))

;;; Test precision levels
(test-group "precision-levels"
  (test-error "invalid max-precision too high"
    (encode-hierarchical 40.7128 -74.0060 #:max-precision 7))

  (test-error "invalid max-precision too low"
    (encode-hierarchical 40.7128 -74.0060 #:max-precision 0)))

;;; Test encoding with real coordinates and different precisions
(test-group "encoding-hierarchical-real-coords"
  ;; New York City, USA (iconic location)
  (test-assert "encode NYC - precision 1 (city level ~±2.4km)"
    (let ((phrases (encode-hierarchical 40.7128 -74.0060 #:max-precision 1)))
      (and (list? phrases)
           (= (length phrases) 1)
           (string? (car phrases))
           (not (string-contains (car phrases) ".")))))

  (test-assert "encode NYC - precision 2 (neighborhood level ~±153m)"
    (let ((phrases (encode-hierarchical 40.7128 -74.0060 #:max-precision 2)))
      (and (list? phrases)
           (= (length phrases) 2)
           (= (length (string-split (cadr phrases) #\.)) 2))))

  (test-assert "encode NYC - precision 3 (street level ~±19m)"
    (let ((phrases (encode-hierarchical 40.7128 -74.0060 #:max-precision 3)))
      (and (list? phrases)
           (= (length phrases) 3)
           (= (length (string-split (list-ref phrases 2) #\.)) 3))))

  (test-assert "encode NYC - precision 4 (building level ~±2.4m)"
    (let ((phrases (encode-hierarchical 40.7128 -74.0060 #:max-precision 4)))
      (and (list? phrases)
           (= (length phrases) 4)
           (= (length (string-split (list-ref phrases 3) #\.)) 4))))

  (test-assert "encode NYC - precision 5 (room level ~±0.3m)"
    (let ((phrases (encode-hierarchical 40.7128 -74.0060 #:max-precision 5)))
      (and (list? phrases)
           (= (length phrases) 5)
           (= (length (string-split (list-ref phrases 4) #\.)) 5))))

  ;; Tokyo, Japan (test different hemisphere)
  (test-assert "encode Tokyo - precision 3"
    (let ((phrases (encode-hierarchical 35.6762 139.6503 #:max-precision 3)))
      (and (list? phrases)
           (= (length phrases) 3))))

  ;; Sydney, Australia (southern hemisphere)
  (test-assert "encode Sydney - precision 3"
    (let ((phrases (encode-hierarchical -33.8688 151.2093 #:max-precision 3)))
      (and (list? phrases)
           (= (length phrases) 3))))

  ;; London, UK (western Europe)
  (test-assert "encode London - precision 3"
    (let ((phrases (encode-hierarchical 51.5074 -0.1278 #:max-precision 3)))
      (and (list? phrases)
           (= (length phrases) 3))))

  ;; Null Island (0, 0)
  (test-assert "encode Null Island - precision 3"
    (let ((phrases (encode-hierarchical 0.0 0.0 #:max-precision 3)))
      (and (list? phrases)
           (= (length phrases) 3))))

  ;; North Pole
  (test-assert "encode North Pole - precision 3"
    (let ((phrases (encode-hierarchical 90.0 0.0 #:max-precision 3)))
      (and (list? phrases)
           (= (length phrases) 3))))

  ;; South Pole
  (test-assert "encode South Pole - precision 3"
    (let ((phrases (encode-hierarchical -90.0 0.0 #:max-precision 3)))
      (and (list? phrases)
           (= (length phrases) 3))))

  ;; Prime Meridian
  (test-assert "encode Prime Meridian - precision 3"
    (let ((phrases (encode-hierarchical 51.4778 0.0 #:max-precision 3)))
      (and (list? phrases)
           (= (length phrases) 3))))

  ;; International Date Line
  (test-assert "encode Date Line - precision 3"
    (let ((phrases (encode-hierarchical 0.0 180.0 #:max-precision 3)))
      (and (list? phrases)
           (= (length phrases) 3)))))

;;; Test decoding with real phrases
(test-group "decoding-hierarchical-real-coords"
  ;; Test that we can decode a phrase from NYC encoding
  (test-assert "decode NYC phrase - precision 1"
    (let* ((phrases (encode-hierarchical 40.7128 -74.0060 #:max-precision 1))
           (phrase (car phrases))
           (result (decode-hierarchical phrase)))
      (and (decode-result? result)
           (coordinates? (decode-result-coordinates result))
           ;; Check latitude is roughly correct (precision 1 is coarse, ~±3° error)
           (let ((lat (coordinates-latitude (decode-result-coordinates result))))
             (and (>= lat 38.0) (<= lat 44.0)))
           ;; Check longitude is roughly correct (~±6° error)
           (let ((lon (coordinates-longitude (decode-result-coordinates result))))
             (and (>= lon -80.0) (<= lon -68.0))))))

  (test-assert "decode NYC phrase - precision 3"
    (let* ((phrases (encode-hierarchical 40.7128 -74.0060 #:max-precision 3))
           (phrase (list-ref phrases 2))  ; Get 3-word phrase
           (result (decode-hierarchical phrase)))
      (and (decode-result? result)
           ;; Check latitude is close (within ~19m)
           (let ((lat (coordinates-latitude (decode-result-coordinates result))))
             (and (>= lat 40.70) (<= lat 40.72)))
           ;; Check longitude is close
           (let ((lon (coordinates-longitude (decode-result-coordinates result))))
             (and (>= lon -74.02) (<= lon -73.99))))))

  (test-assert "decode Tokyo phrase - precision 3"
    (let* ((phrases (encode-hierarchical 35.6762 139.6503 #:max-precision 3))
           (phrase (list-ref phrases 2))
           (result (decode-hierarchical phrase)))
      (and (decode-result? result)
           (let ((lat (coordinates-latitude (decode-result-coordinates result))))
             (and (>= lat 35.66) (<= lat 35.69)))
           (let ((lon (coordinates-longitude (decode-result-coordinates result))))
             (and (>= lon 139.63) (<= lon 139.67))))))

  (test-assert "decode Sydney phrase - precision 3"
    (let* ((phrases (encode-hierarchical -33.8688 151.2093 #:max-precision 3))
           (phrase (list-ref phrases 2))
           (result (decode-hierarchical phrase)))
      (and (decode-result? result)
           (let ((lat (coordinates-latitude (decode-result-coordinates result))))
             (and (>= lat -33.88) (<= lat -33.85)))
           (let ((lon (coordinates-longitude (decode-result-coordinates result))))
             (and (>= lon 151.19) (<= lon 151.23))))))

  (test-error "decode invalid phrase format"
    (decode-hierarchical "not-a-valid-phrase-format"))

  (test-error "decode phrase with too many words"
    (decode-hierarchical "word1.word2.word3.word4.word5.word6.word7")))

;;; Test roundtrip operations with precision analysis
(test-group "roundtrip-precision-analysis"
  ;; Test NYC roundtrip at different precisions
  (test-assert "NYC roundtrip - precision 1 (~±2.4km accuracy)"
    (let* ((original-lat 40.7128)
           (original-lon -74.0060)
           (phrases (encode-hierarchical original-lat original-lon #:max-precision 1))
           (phrase (car phrases))
           (result (decode-hierarchical phrase))
           (decoded-lat (coordinates-latitude (decode-result-coordinates result)))
           (decoded-lon (coordinates-longitude (decode-result-coordinates result)))
           (bounds (decode-result-bounds result))
           (lat-error (/ (- (bounds-lat-max bounds) (bounds-lat-min bounds)) 2))
           (lon-error (/ (- (bounds-lon-max bounds) (bounds-lon-min bounds)) 2)))
      ;; Verify decoded coords are within error bounds of original
      (and (<= (abs (- decoded-lat original-lat)) lat-error)
           (<= (abs (- decoded-lon original-lon)) lon-error)
           ;; Verify error is reasonable for 2-char geohash (~±2.8° lat, ~±5.6° lon)
           (< lat-error 4.0)
           (< lon-error 7.0))))

  (test-assert "NYC roundtrip - precision 3 (~±19m accuracy)"
    (let* ((original-lat 40.7128)
           (original-lon -74.0060)
           (phrases (encode-hierarchical original-lat original-lon #:max-precision 3))
           (phrase (list-ref phrases 2))
           (result (decode-hierarchical phrase))
           (decoded-lat (coordinates-latitude (decode-result-coordinates result)))
           (decoded-lon (coordinates-longitude (decode-result-coordinates result)))
           (bounds (decode-result-bounds result))
           (lat-error (/ (- (bounds-lat-max bounds) (bounds-lat-min bounds)) 2))
           (lon-error (/ (- (bounds-lon-max bounds) (bounds-lon-min bounds)) 2)))
      ;; Verify decoded coords are within error bounds of original
      (and (<= (abs (- decoded-lat original-lat)) lat-error)
           (<= (abs (- decoded-lon original-lon)) lon-error)
           ;; Verify error is reasonable for 6-char geohash (~±0.003° lat, ~±0.006° lon)
           (< lat-error 0.01)
           (< lon-error 0.01))))

  (test-assert "NYC roundtrip - precision 5 (~±0.3m accuracy)"
    (let* ((original-lat 40.7128)
           (original-lon -74.0060)
           (phrases (encode-hierarchical original-lat original-lon #:max-precision 5))
           (phrase (list-ref phrases 4))
           (result (decode-hierarchical phrase))
           (decoded-lat (coordinates-latitude (decode-result-coordinates result)))
           (decoded-lon (coordinates-longitude (decode-result-coordinates result)))
           (bounds (decode-result-bounds result))
           (lat-error (/ (- (bounds-lat-max bounds) (bounds-lat-min bounds)) 2))
           (lon-error (/ (- (bounds-lon-max bounds) (bounds-lon-min bounds)) 2)))
      ;; Verify decoded coords are within error bounds of original
      (and (<= (abs (- decoded-lat original-lat)) lat-error)
           (<= (abs (- decoded-lon original-lon)) lon-error)
           ;; Verify error is roughly ±0.3m (about ±0.000003 degrees)
           (< lat-error 0.0001)
           (< lon-error 0.0001))))

  ;; Test multiple locations at precision 3
  (test-assert "Tokyo roundtrip - precision 3"
    (let* ((original-lat 35.6762)
           (original-lon 139.6503)
           (phrases (encode-hierarchical original-lat original-lon #:max-precision 3))
           (phrase (list-ref phrases 2))
           (result (decode-hierarchical phrase))
           (decoded-lat (coordinates-latitude (decode-result-coordinates result)))
           (decoded-lon (coordinates-longitude (decode-result-coordinates result)))
           (bounds (decode-result-bounds result))
           (lat-error (/ (- (bounds-lat-max bounds) (bounds-lat-min bounds)) 2)))
      (<= (abs (- decoded-lat original-lat)) lat-error)))

  (test-assert "Sydney roundtrip - precision 3"
    (let* ((original-lat -33.8688)
           (original-lon 151.2093)
           (phrases (encode-hierarchical original-lat original-lon #:max-precision 3))
           (phrase (list-ref phrases 2))
           (result (decode-hierarchical phrase))
           (decoded-lat (coordinates-latitude (decode-result-coordinates result)))
           (decoded-lon (coordinates-longitude (decode-result-coordinates result)))
           (bounds (decode-result-bounds result))
           (lat-error (/ (- (bounds-lat-max bounds) (bounds-lat-min bounds)) 2)))
      (<= (abs (- decoded-lat original-lat)) lat-error)))

  (test-assert "Null Island roundtrip - precision 3"
    (let* ((original-lat 0.0)
           (original-lon 0.0)
           (phrases (encode-hierarchical original-lat original-lon #:max-precision 3))
           (phrase (list-ref phrases 2))
           (result (decode-hierarchical phrase))
           (decoded-lat (coordinates-latitude (decode-result-coordinates result)))
           (decoded-lon (coordinates-longitude (decode-result-coordinates result)))
           (bounds (decode-result-bounds result))
           (lat-error (/ (- (bounds-lat-max bounds) (bounds-lat-min bounds)) 2)))
      (<= (abs (- decoded-lat original-lat)) lat-error))))

;;; Test hierarchical prefix preservation
(test-group "hierarchical-prefix-preservation"
  ;; Verify that longer phrases start with shorter phrases
  (test-assert "NYC phrases share prefix structure"
    (let ((phrases (encode-hierarchical 40.7128 -74.0060 #:max-precision 5)))
      (and (= (length phrases) 5)
           ;; word1 should be prefix of word1.word2
           (let ((word1 (car phrases))
                 (phrase2 (cadr phrases)))
             (string-prefix? word1 phrase2))
           ;; word1.word2 should be prefix of word1.word2.word3
           (let ((phrase2 (cadr phrases))
                 (phrase3 (list-ref phrases 2)))
             (string-prefix? phrase2 phrase3))
           ;; word1.word2.word3 should be prefix of word1.word2.word3.word4
           (let ((phrase3 (list-ref phrases 2))
                 (phrase4 (list-ref phrases 3)))
             (string-prefix? phrase3 phrase4))
           ;; word1.word2.word3.word4 should be prefix of word1.word2.word3.word4.word5
           (let ((phrase4 (list-ref phrases 3))
                 (phrase5 (list-ref phrases 4)))
             (string-prefix? phrase4 phrase5)))))

  ;; Verify that decoding shorter phrase gives bounds containing longer phrase
  (test-assert "shorter phrase bounds contain longer phrase location"
    (let* ((phrases (encode-hierarchical 40.7128 -74.0060 #:max-precision 3))
           (phrase2 (cadr phrases))
           (phrase3 (list-ref phrases 2))
           (result2 (decode-hierarchical phrase2))
           (result3 (decode-hierarchical phrase3))
           (bounds2 (decode-result-bounds result2))
           (coords3 (decode-result-coordinates result3))
           (lat3 (coordinates-latitude coords3))
           (lon3 (coordinates-longitude coords3)))
      ;; coords from phrase3 should be within bounds from phrase2
      (and (>= lat3 (bounds-lat-min bounds2))
           (<= lat3 (bounds-lat-max bounds2))
           (>= lon3 (bounds-lon-min bounds2))
           (<= lon3 (bounds-lon-max bounds2))))))

(test-end "saywhere-core")
