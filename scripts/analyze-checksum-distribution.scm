#!/usr/bin/env -S guile -e main -s
!#
;;; analyze-checksum-distribution.scm --- Analyze terminal checksum distribution

(use-modules (ice-9 format)
             (ice-9 rdelim)
             (srfi srfi-8))  ; for receive (equivalent to let-values)

;; Terminal checksum wordlist (32 words)
(define checksum-32
  #("red" "blue" "green" "yellow" "orange" "purple" "pink" "brown"
    "black" "white" "gray" "silver" "gold" "bronze" "cyan" "magenta"
    "cat" "dog" "fox" "bear" "lion" "wolf" "eagle" "hawk"
    "deer" "fish" "frog" "snake" "owl" "crow" "seal" "whale"))

;; Compute terminal checksum for a list of words
(define (compute-terminal-checksum words)
  "Compute terminal checksum from location word properties."
  (let* ((first-letter-sum
          (apply + (map (lambda (word)
                         (- (char->integer (string-ref word 0))
                            (char->integer #\a)
                            -1))  ; a=1, b=2, ..., z=26
                       words)))
         (length-sum (apply + (map string-length words)))
         (word-count (length words))
         (total (+ first-letter-sum length-sum word-count))
         (checksum-index (modulo total 32)))
    checksum-index))

;; Load BIP39 wordlist using simple JSON parsing
(define (parse-simple-json-wordlist filename)
  "Parse simple JSON wordlist format"
  (call-with-input-file filename
    (lambda (port)
      (let ((lines (read-delimited-lines port)))
        ;; Extract words from JSON format (very simple parser)
        (let loop ((lines lines) (words '()) (in-words #f))
          (if (null? lines)
              (reverse words)
              (let ((line (string-trim-both (car lines))))
                (cond
                 ((string-contains line "\"words\"")
                  (loop (cdr lines) words #t))
                 ((and in-words (string-prefix? "\"" line) (string-suffix? "\"," line))
                  (let ((word (substring line 1 (- (string-length line) 2))))
                    (loop (cdr lines) (cons word words) in-words)))
                 ((and in-words (string-prefix? "\"" line) (string-suffix? "\"" line))
                  (let ((word (substring line 1 (- (string-length line) 1))))
                    (loop (cdr lines) (cons word words) in-words)))
                 (else
                  (loop (cdr lines) words in-words))))))))))

(define (read-delimited-lines port)
  "Read all lines from port"
  (let loop ((lines '()))
    (let ((line (read-line port)))
      (if (eof-object? line)
          (reverse lines)
          (loop (cons line lines))))))

(define (load-bip39-wordlist)
  (let ((words-list (parse-simple-json-wordlist "data/bip39-english.json")))
    (list->vector words-list)))

;; Generate all possible 1-3 word combinations and analyze distribution
(define (analyze-distribution wordlist sample-size)
  (let ((distribution (make-vector 32 0))
        (total 0))

    ;; Analyze 1-word phrases
    (format #t "Analyzing 1-word phrases (~a samples)...~%" sample-size)
    (do ((i 0 (+ i 1)))
        ((>= i sample-size))
      (let* ((word-idx (random (vector-length wordlist)))
             (word (vector-ref wordlist word-idx))
             (checksum-idx (compute-terminal-checksum (list word))))
        (vector-set! distribution checksum-idx
                    (+ 1 (vector-ref distribution checksum-idx)))
        (set! total (+ total 1))))

    ;; Analyze 2-word phrases
    (format #t "Analyzing 2-word phrases (~a samples)...~%" sample-size)
    (do ((i 0 (+ i 1)))
        ((>= i sample-size))
      (let* ((word1-idx (random (vector-length wordlist)))
             (word2-idx (random (vector-length wordlist)))
             (word1 (vector-ref wordlist word1-idx))
             (word2 (vector-ref wordlist word2-idx))
             (checksum-idx (compute-terminal-checksum (list word1 word2))))
        (vector-set! distribution checksum-idx
                    (+ 1 (vector-ref distribution checksum-idx)))
        (set! total (+ total 1))))

    ;; Analyze 3-word phrases
    (format #t "Analyzing 3-word phrases (~a samples)...~%~%" sample-size)
    (do ((i 0 (+ i 1)))
        ((>= i sample-size))
      (let* ((word1-idx (random (vector-length wordlist)))
             (word2-idx (random (vector-length wordlist)))
             (word3-idx (random (vector-length wordlist)))
             (word1 (vector-ref wordlist word1-idx))
             (word2 (vector-ref wordlist word2-idx))
             (word3 (vector-ref wordlist word3-idx))
             (checksum-idx (compute-terminal-checksum (list word1 word2 word3))))
        (vector-set! distribution checksum-idx
                    (+ 1 (vector-ref distribution checksum-idx)))
        (set! total (+ total 1))))

    ;; Return results
    (values distribution total)))

;; Display results
(define (display-results distribution total)
  (format #t "=== Terminal Checksum Distribution Analysis ===~%~%")
  (format #t "Total samples: ~a~%" total)
  (format #t "Expected count per checksum (uniform): ~a~%~%" (/ total 32))

  (format #t "~5@a ~12@a ~8@a ~10@a ~10@a~%"
          "Index" "Checksum" "Count" "Percent" "Expected%")
  (format #t "~a~%" (make-string 60 #\-))

  (let ((expected-pct (/ 100.0 32)))
    (do ((i 0 (+ i 1)))
        ((>= i 32))
      (let* ((count (vector-ref distribution i))
             (pct (* 100.0 (/ count total)))
             (checksum-word (vector-ref checksum-32 i)))
        (format #t "~5d ~12a ~8d ~9,2f% ~9,2f%~%"
                i checksum-word count pct expected-pct))))

  ;; Calculate statistics
  (format #t "~%=== Statistical Analysis ===~%")
  (let* ((expected (/ total 32))
         (chi-square (apply +
                           (map (lambda (count)
                                 (/ (expt (- count expected) 2) expected))
                                (vector->list distribution))))
         (mean (/ total 32))
         (variance (/ (apply +
                            (map (lambda (count)
                                  (expt (- count mean) 2))
                                 (vector->list distribution)))
                     32))
         (std-dev (sqrt variance))
         (min-count (apply min (vector->list distribution)))
         (max-count (apply max (vector->list distribution))))
    (format #t "Chi-square statistic: ~,2f~%" chi-square)
    (format #t "Mean: ~,2f~%" mean)
    (format #t "Standard deviation: ~,2f~%" std-dev)
    (format #t "Min count: ~a~%" min-count)
    (format #t "Max count: ~a~%" max-count)
    (format #t "Range: ~a~%~%" (- max-count min-count))

    ;; Interpretation
    (format #t "=== Interpretation ===~%")
    (format #t "For a uniform distribution with 32 categories and ~a samples:~%" total)
    (format #t "  - Expected chi-square: 31 (degrees of freedom)~%")
    (format #t "  - Critical value (p=0.05): 44.3~%")
    (format #t "  - Critical value (p=0.01): 50.9~%~%")
    (cond
     ((< chi-square 44.3)
      (format #t "✓ Distribution appears UNIFORM (chi-square < 44.3)~%"))
     ((< chi-square 50.9)
      (format #t "⚠ Distribution is BORDERLINE (44.3 < chi-square < 50.9)~%"))
     (else
      (format #t "✗ Distribution is NOT UNIFORM (chi-square > 50.9)~%")))

    (format #t "~%Standard deviation: ~,2f (lower is more uniform)~%" std-dev)
    (format #t "Expected std deviation for uniform: ~,2f~%"
            (sqrt (/ (* mean (- 32 1)) 32)))))

(define (main args)
  (let ((sample-size (if (> (length args) 1)
                        (string->number (cadr args))
                        10000)))  ; Default 10k samples per phrase length
    (format #t "Loading BIP39 wordlist...~%")
    (let ((wordlist (load-bip39-wordlist)))
      (format #t "Loaded ~a words~%~%" (vector-length wordlist))

      (receive (distribution total)
          (analyze-distribution wordlist sample-size)
        (display-results distribution total)))))
