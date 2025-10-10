;;; tests/test-urn-examples.scm --- Tests for real-world SayWhere URN examples
;;; Copyright (C) 2025 SayWhere Contributors
;;;
;;; This test suite validates the URN examples documented in SAYWHERE_URN_EXAMPLES.md
;;; Each test encodes coordinates, verifies the expected phrase, and validates roundtrip.

(use-modules (srfi srfi-1)   ; list operations (every)
             (srfi srfi-64)  ; testing framework
             (saywhere core)
             (saywhere wordlist))

;;; Test suite for URN examples
(test-begin "saywhere-urn-examples")

;;; ============================================================
;;; PRECISION LEVELS (New York City)
;;; ============================================================

(test-group "precision-levels-nyc"
  (let ((lat 40.7128) (lon -74.0060))

    (test-equal "NYC precision 1 - city/region level"
      "grape"
      (let ((phrases (encode-hierarchical lat lon #:max-precision 1)))
        (car phrases)))

    (test-equal "NYC precision 2 - neighborhood level"
      "grape.column"
      (let ((phrases (encode-hierarchical lat lon #:max-precision 2)))
        (cadr phrases)))

    (test-equal "NYC precision 3 - street/block level"
      "grape.column.hip"
      (let ((phrases (encode-hierarchical lat lon #:max-precision 3)))
        (list-ref phrases 2)))

    (test-equal "NYC precision 4 - building level"
      "grape.column.hip.thought"
      (let ((phrases (encode-hierarchical lat lon #:max-precision 4)))
        (list-ref phrases 3)))

    (test-equal "NYC precision 5 - room level"
      "grape.column.hip.thought.pull"
      (let ((phrases (encode-hierarchical lat lon #:max-precision 5)))
        (list-ref phrases 4)))

    ;; Verify hierarchical prefix preservation
    (test-assert "NYC phrases preserve hierarchical prefix"
      (let ((phrases (encode-hierarchical lat lon #:max-precision 5)))
        (and (string-prefix? (list-ref phrases 0) (list-ref phrases 1))
             (string-prefix? (list-ref phrases 1) (list-ref phrases 2))
             (string-prefix? (list-ref phrases 2) (list-ref phrases 3))
             (string-prefix? (list-ref phrases 3) (list-ref phrases 4)))))))

;;; ============================================================
;;; MAJOR WORLD CITIES
;;; ============================================================

(test-group "major-world-cities"
  ;; Test both encoding and decoding for each city

  (test-equal "New York City, USA"
    "grape.column.hip"
    (let ((phrases (encode-hierarchical 40.7128 -74.0060 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "New York City roundtrip"
    (let* ((result (decode-hierarchical "grape.column.hip"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 40.71) (<= lat 40.72)
           (>= lon -74.02) (<= lon -73.99))))

  (test-equal "Tokyo, Japan"
    "unfair.defy.garden"
    (let ((phrases (encode-hierarchical 35.6762 139.6503 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Tokyo roundtrip"
    (let* ((result (decode-hierarchical "unfair.defy.garden"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 35.66) (<= lat 35.69)
           (>= lon 139.63) (<= lon 139.67))))

  (test-equal "London, UK"
    "kit.puzzle.marine"
    (let ((phrases (encode-hierarchical 51.5074 -0.1278 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "London roundtrip"
    (let* ((result (decode-hierarchical "kit.puzzle.marine"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 51.49) (<= lat 51.52)
           (>= lon -0.14) (<= lon -0.11))))

  (test-equal "Sydney, Australia"
    "rhythm.leg.bean"
    (let ((phrases (encode-hierarchical -33.8688 151.2093 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Sydney roundtrip"
    (let* ((result (decode-hierarchical "rhythm.leg.bean"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat -33.88) (<= lat -33.85)
           (>= lon 151.19) (<= lon 151.23))))

  (test-equal "Paris, France"
    "south.example.tennis"
    (let ((phrases (encode-hierarchical 48.8566 2.3522 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Paris roundtrip"
    (let* ((result (decode-hierarchical "south.example.tennis"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 48.84) (<= lat 48.87)
           (>= lon 2.34) (<= lon 2.37))))

  (test-equal "Rio de Janeiro, Brazil"
    "defense.fresh.example"
    (let ((phrases (encode-hierarchical -22.9068 -43.1729 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Rio roundtrip"
    (let* ((result (decode-hierarchical "defense.fresh.example"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat -22.92) (<= lat -22.89)
           (>= lon -43.19) (<= lon -43.15))))

  (test-equal "Mumbai, India"
    "slender.direct.gaze"
    (let ((phrases (encode-hierarchical 19.0760 72.8777 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Mumbai roundtrip"
    (let* ((result (decode-hierarchical "slender.direct.gaze"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 19.06) (<= lat 19.09)
           (>= lon 72.86) (<= lon 72.90))))

  (test-equal "Dubai, UAE"
    "slot.saddle.bulk"
    (let ((phrases (encode-hierarchical 25.2048 55.2708 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Dubai roundtrip"
    (let* ((result (decode-hierarchical "slot.saddle.bulk"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 25.19) (<= lat 25.22)
           (>= lon 55.25) (<= lon 55.29))))

  (test-equal "Moscow, Russia"
    "spot.ivory.agree"
    (let ((phrases (encode-hierarchical 55.7558 37.6173 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Moscow roundtrip"
    (let* ((result (decode-hierarchical "spot.ivory.agree"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 55.74) (<= lat 55.77)
           (>= lon 37.60) (<= lon 37.64))))

  (test-equal "Beijing, China"
    "trash.catalog.action"
    (let ((phrases (encode-hierarchical 39.9042 116.4074 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Beijing roundtrip"
    (let* ((result (decode-hierarchical "trash.catalog.action"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 39.89) (<= lat 39.92)
           (>= lon 116.39) (<= lon 116.43)))))

;;; ============================================================
;;; FAMOUS LANDMARKS
;;; ============================================================

(test-group "famous-landmarks"

  (test-equal "Eiffel Tower, Paris"
    "south.example.steel"
    (let ((phrases (encode-hierarchical 48.8584 2.2945 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Eiffel Tower roundtrip"
    (let* ((result (decode-hierarchical "south.example.steel"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 48.84) (<= lat 48.87)
           (>= lon 2.28) (<= lon 2.31))))

  (test-equal "Statue of Liberty, NYC"
    "grape.column.diary"
    (let ((phrases (encode-hierarchical 40.6892 -74.0445 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Statue of Liberty roundtrip"
    (let* ((result (decode-hierarchical "grape.column.diary"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 40.67) (<= lat 40.70)
           (>= lon -74.06) (<= lon -74.03))))

  (test-equal "Great Pyramid of Giza, Egypt"
    "shoe.rain.school"
    (let ((phrases (encode-hierarchical 29.9792 31.1342 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Great Pyramid roundtrip"
    (let* ((result (decode-hierarchical "shoe.rain.school"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 29.96) (<= lat 29.99)
           (>= lon 31.11) (<= lon 31.15))))

  (test-equal "Machu Picchu, Peru"
    "crunch.shaft.matter"
    (let ((phrases (encode-hierarchical -13.1631 -72.5450 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Machu Picchu roundtrip"
    (let* ((result (decode-hierarchical "crunch.shaft.matter"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat -13.18) (<= lat -13.15)
           (>= lon -72.56) (<= lon -72.53))))

  (test-equal "Sydney Opera House, Australia"
    "rhythm.leg.bird"
    (let ((phrases (encode-hierarchical -33.8568 151.2153 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Sydney Opera House roundtrip"
    (let* ((result (decode-hierarchical "rhythm.leg.bird"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat -33.87) (<= lat -33.84)
           (>= lon 151.20) (<= lon 151.23))))

  (test-equal "Taj Mahal, India"
    "soda.whale.type"
    (let ((phrases (encode-hierarchical 27.1751 78.0421 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Taj Mahal roundtrip"
    (let* ((result (decode-hierarchical "soda.whale.type"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 27.16) (<= lat 27.19)
           (>= lon 78.03) (<= lon 78.06)))))

;;; ============================================================
;;; GEOGRAPHIC EDGE CASES
;;; ============================================================

(test-group "geographic-edge-cases"

  (test-equal "Null Island (0°, 0°)"
    "divert.zone.zone"
    (let ((phrases (encode-hierarchical 0.0 0.0 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Null Island roundtrip"
    (let* ((result (decode-hierarchical "divert.zone.zone"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat -0.01) (<= lat 0.01)
           (>= lon -0.01) (<= lon 0.01))))

  (test-equal "North Pole (90°N)"
    "lend.zone.zone"
    (let ((phrases (encode-hierarchical 90.0 0.0 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "North Pole roundtrip"
    (let* ((result (decode-hierarchical "lend.zone.zone"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords)))
      (and (>= lat 89.98) (<= lat 90.01))))

  (test-equal "South Pole (90°S)"
    "clever.primary.primary"
    (let ((phrases (encode-hierarchical -90.0 0.0 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "South Pole roundtrip"
    (let* ((result (decode-hierarchical "clever.primary.primary"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords)))
      (and (>= lat -90.01) (<= lat -89.98))))

  (test-equal "Prime Meridian (Greenwich)"
    "kit.purse.winner"
    (let ((phrases (encode-hierarchical 51.4778 0.0 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Prime Meridian roundtrip"
    (let* ((result (decode-hierarchical "kit.purse.winner"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 51.46) (<= lat 51.49)
           (>= lon -0.02) (<= lon 0.02))))

  (test-equal "International Date Line (0°, 180°E)"
    "say.zone.zone"
    (let ((phrases (encode-hierarchical 0.0 180.0 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "International Date Line roundtrip"
    (let* ((result (decode-hierarchical "say.zone.zone"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat -0.01) (<= lat 0.01)
           (>= lon 179.98) (<= lon 180.01))))

  (test-equal "Equator at Antimeridian (0°, 180°W)"
    "best.fever.fever"
    (let ((phrases (encode-hierarchical 0.0 -180.0 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Equator at Antimeridian roundtrip"
    (let* ((result (decode-hierarchical "best.fever.fever"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat -0.01) (<= lat 0.01)
           (>= lon -180.01) (<= lon -179.98)))))

;;; ============================================================
;;; EXTREME LOCATIONS
;;; ============================================================

(test-group "extreme-locations"

  (test-equal "Death Valley, USA (lowest point in North America)"
    "ethics.obey.junior"
    (let ((phrases (encode-hierarchical 36.5323 -116.9325 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Death Valley roundtrip"
    (let* ((result (decode-hierarchical "ethics.obey.junior"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 36.52) (<= lat 36.55)
           (>= lon -116.95) (<= lon -116.92))))

  (test-equal "Mt. Everest Base Camp"
    "soldier.that.axis"
    (let ((phrases (encode-hierarchical 28.0026 86.8528 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Mt. Everest Base Camp roundtrip"
    (let* ((result (decode-hierarchical "soldier.that.axis"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 27.99) (<= lat 28.02)
           (>= lon 86.84) (<= lon 86.87))))

  (test-equal "Mariana Trench (surface position)"
    "truck.master.shy"
    (let ((phrases (encode-hierarchical 11.3733 142.5917 #:max-precision 3)))
      (list-ref phrases 2)))

  (test-assert "Mariana Trench roundtrip"
    (let* ((result (decode-hierarchical "truck.master.shy"))
           (coords (decode-result-coordinates result))
           (lat (coordinates-latitude coords))
           (lon (coordinates-longitude coords)))
      (and (>= lat 11.36) (<= lat 11.39)
           (>= lon 142.58) (<= lon 142.61)))))

;;; ============================================================
;;; PRECISION COMPARISON TESTS
;;; ============================================================

(test-group "precision-accuracy-validation"
  ;; Verify that higher precision provides better accuracy

  (test-assert "Precision 1 has larger bounds than precision 2"
    (let* ((phrases1 (encode-hierarchical 40.7128 -74.0060 #:max-precision 1))
           (phrases2 (encode-hierarchical 40.7128 -74.0060 #:max-precision 2))
           (result1 (decode-hierarchical (car phrases1)))
           (result2 (decode-hierarchical (cadr phrases2)))
           (bounds1 (decode-result-bounds result1))
           (bounds2 (decode-result-bounds result2))
           (error1 (- (bounds-lat-max bounds1) (bounds-lat-min bounds1)))
           (error2 (- (bounds-lat-max bounds2) (bounds-lat-min bounds2))))
      (> error1 error2)))

  (test-assert "Precision 3 has larger bounds than precision 4"
    (let* ((phrases (encode-hierarchical 40.7128 -74.0060 #:max-precision 4))
           (result3 (decode-hierarchical (list-ref phrases 2)))
           (result4 (decode-hierarchical (list-ref phrases 3)))
           (bounds3 (decode-result-bounds result3))
           (bounds4 (decode-result-bounds result4))
           (error3 (- (bounds-lat-max bounds3) (bounds-lat-min bounds3)))
           (error4 (- (bounds-lat-max bounds4) (bounds-lat-min bounds4))))
      (> error3 error4)))

  (test-assert "All precision levels contain original coordinates"
    (let* ((orig-lat 40.7128)
           (orig-lon -74.0060)
           (phrases (encode-hierarchical orig-lat orig-lon #:max-precision 5)))
      (every
        (lambda (phrase)
          (let* ((result (decode-hierarchical phrase))
                 (coords (decode-result-coordinates result))
                 (bounds (decode-result-bounds result))
                 (decoded-lat (coordinates-latitude coords))
                 (decoded-lon (coordinates-longitude coords))
                 (lat-error (/ (- (bounds-lat-max bounds) (bounds-lat-min bounds)) 2))
                 (lon-error (/ (- (bounds-lon-max bounds) (bounds-lon-min bounds)) 2)))
            (and (<= (abs (- decoded-lat orig-lat)) lat-error)
                 (<= (abs (- decoded-lon orig-lon)) lon-error))))
        phrases))))

(test-end "saywhere-urn-examples")
