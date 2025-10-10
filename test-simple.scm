#!/usr/bin/env guile
!#
(add-to-load-path ".")

(use-modules (saywhere core)
             (saywhere wordlist)
             (saywhere geohash)
             (ice-9 format))

(format #t "SayWhere Simple Test~%")
(format #t "==================~%")

;; Test geohash
(format #t "Testing geohash:~%")
(let ((geohash (geohash-encode 40.7128 -74.0060 9)))
  (format #t "  Encoded (40.7128, -74.0060) -> ~a~%" geohash)
  (let ((result (geohash-decode geohash)))
    (format #t "  Decoded -> (~a, ~a)~%" 
            (geohash-decode-result-latitude result)
            (geohash-decode-result-longitude result))))

;; Test wordlist
(format #t "~%Testing wordlist:~%")
(let ((wordlist (get-default-wordlist)))
  (format #t "  Loaded wordlist with ~a words~%" (wordlist-word-count wordlist))
  (format #t "  First word: ~a~%" (wordlist-index->word wordlist 0))
  (format #t "  Last word: ~a~%" (wordlist-index->word wordlist (- (wordlist-word-count wordlist) 1))))

;; Test encoding
(format #t "~%Testing SayWhere encoding:~%")
(let ((result (encode-coordinates 40.7128 -74.0060)))
  (format #t "  Encoded: ~a~%" (encode-result-phrase result))
  
  ;; Test decoding
  (format #t "~%Testing SayWhere decoding:~%")
  (let ((decode-result (decode-words (encode-result-phrase result))))
    (let ((coords (decode-result-coordinates decode-result)))
      (format #t "  Decoded: (~a, ~a)~%" 
              (coordinates-latitude coords)
              (coordinates-longitude coords))
      
      ;; Check if coordinates are close
      (let ((lat-diff (abs (- 40.7128 (coordinates-latitude coords))))
            (lon-diff (abs (- -74.0060 (coordinates-longitude coords)))))
        (format #t "  Latitude difference: ~a~%" lat-diff)
        (format #t "  Longitude difference: ~a~%" lon-diff)
        (if (and (< lat-diff 0.01) (< lon-diff 0.01))
            (format #t "  ✓ Roundtrip test PASSED~%")
            (format #t "  ✗ Roundtrip test FAILED~%"))))))

(format #t "~%Test completed.~%")
