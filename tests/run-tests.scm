#!/usr/bin/env guile
!#
;;; tests/run-tests.scm --- Test runner for SayWhere
;;; Copyright (C) 2025 SayWhere Contributors

(use-modules (srfi srfi-64))

;; Add current directory to load path if not already there
(unless (member "." %load-path)
  (set! %load-path (cons "." %load-path)))

;;; Configure test runner
(test-runner-factory 
 (lambda () 
   (let ((runner (test-runner-simple)))
     (test-runner-on-group-begin! runner
       (lambda (runner suite-name count)
         (format #t "~%=== Starting test group: ~a ===~%" suite-name)))
     (test-runner-on-group-end! runner
       (lambda (runner)
         (format #t "=== Group completed ===~%")))
     runner)))

;;; Run all tests
(format #t "~%SayWhere Test Suite~%")
(format #t "==================~%")

;; Determine the correct path to test files
(define test-dir 
  (if (file-exists? "tests/test-geohash.scm") 
      "tests/" 
      ""))

;; Load and run each test file
(load (string-append test-dir "test-geohash.scm"))
(load (string-append test-dir "test-wordlist.scm"))
(load (string-append test-dir "test-core.scm"))

(format #t "~%All tests completed.~%")

(let ((runner (test-runner-get)))
  (let ((pass-count (test-runner-pass-count runner))
        (fail-count (test-runner-fail-count runner))
        (skip-count (test-runner-skip-count runner)))
    (format #t "~%Results: ~a passed, ~a failed, ~a skipped~%"
            pass-count fail-count skip-count)
    
    ;; Exit with error code if any tests failed
    (if (> fail-count 0)
        (exit 1)
        (exit 0))))
