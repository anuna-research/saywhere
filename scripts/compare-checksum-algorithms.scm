#!/usr/bin/env -S guile -e main -s
!#
;;; compare-checksum-algorithms.scm --- Compare different hand-calculable checksum algorithms

(use-modules (ice-9 format)
             (ice-9 rdelim)
             (srfi srfi-8))

;; Load BIP39 wordlist
(define (parse-simple-json-wordlist filename)
  (call-with-input-file filename
    (lambda (port)
      (let ((lines (read-delimited-lines port)))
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
  (let loop ((lines '()))
    (let ((line (read-line port)))
      (if (eof-object? line)
          (reverse lines)
          (loop (cons line lines))))))

(define (load-bip39-wordlist)
  (let ((words-list (parse-simple-json-wordlist "data/bip39-english.json")))
    (list->vector words-list)))

;; Letter value helper
(define (letter-value char)
  (- (char->integer char) (char->integer #\a) -1))  ; a=1, z=26

;; Algorithm 1: Current (first letter + length + count)
(define (checksum-algorithm-1 words)
  (let* ((first-letter-sum (apply + (map (lambda (w) (letter-value (string-ref w 0))) words)))
         (length-sum (apply + (map string-length words)))
         (word-count (length words))
         (total (+ first-letter-sum length-sum word-count)))
    (modulo total 32)))

;; Algorithm 2: First and last letter with prime multipliers
(define (checksum-algorithm-2 words)
  (let* ((first-sum (apply + (map (lambda (w) (* 3 (letter-value (string-ref w 0)))) words)))
         (last-sum (apply + (map (lambda (w) (* 7 (letter-value (string-ref w (- (string-length w) 1))))) words)))
         (length-sum (apply + (map (lambda (w) (* 11 (string-length w))) words)))
         (total (+ first-sum last-sum length-sum)))
    (modulo total 32)))

;; Algorithm 3: Sum of all letter values in all words
(define (checksum-algorithm-3 words)
  (let ((total (apply + (map (lambda (word)
                              (apply + (map letter-value (string->list word))))
                            words))))
    (modulo total 32)))

;; Algorithm 4: Weighted positional sum
(define (checksum-algorithm-4 words)
  (let ((total (apply + (map (lambda (word)
                              (let loop ((chars (string->list word)) (pos 1) (sum 0))
                                (if (null? chars)
                                    sum
                                    (loop (cdr chars)
                                          (+ pos 1)
                                          (+ sum (* pos (letter-value (car chars))))))))
                            words))))
    (modulo total 32)))

;; Algorithm 5: First, middle, last letters with different primes
(define (checksum-algorithm-5 words)
  (let ((total (apply + (map (lambda (word)
                              (let* ((len (string-length word))
                                     (first (* 3 (letter-value (string-ref word 0))))
                                     (middle (* 5 (letter-value (string-ref word (quotient len 2)))))
                                     (last (* 7 (letter-value (string-ref word (- len 1))))))
                                (+ first middle last)))
                            words))))
    (modulo total 32)))

;; Algorithm 6: Alternating sum with XOR-like behavior
(define (checksum-algorithm-6 words)
  (let ((total (apply + (map-index (lambda (i word)
                                    (let ((word-sum (apply + (map letter-value (string->list word)))))
                                      (if (even? i)
                                          word-sum
                                          (- word-sum))))
                                  words))))
    (modulo (abs total) 32)))

(define (map-index f lst)
  (let loop ((i 0) (lst lst) (result '()))
    (if (null? lst)
        (reverse result)
        (loop (+ i 1) (cdr lst) (cons (f i (car lst)) result)))))

;; Algorithm 7: Byte-like mixing with carries
(define (checksum-algorithm-7 words)
  (let loop ((words words) (acc 0))
    (if (null? words)
        (modulo acc 32)
        (let* ((word (car words))
               (word-value (apply + (map letter-value (string->list word))))
               (new-acc (modulo (+ (* acc 31) word-value) 256)))
          (loop (cdr words) new-acc)))))

;; Algorithm 8: Product-based (multiplicative hash)
(define (checksum-algorithm-8 words)
  (let ((product (apply * (map (lambda (word)
                                (+ 1 (apply + (map letter-value (string->list word)))))
                              words))))
    (modulo product 32)))

;; Test distribution for an algorithm
(define (test-algorithm name algo-func wordlist sample-size)
  (format #t "Testing ~a (~a samples)...~%" name sample-size)
  (let ((distribution (make-vector 32 0))
        (total 0))

    ;; Test 1-word phrases
    (do ((i 0 (+ i 1)))
        ((>= i (quotient sample-size 3)))
      (let* ((word-idx (random (vector-length wordlist)))
             (word (vector-ref wordlist word-idx))
             (checksum-idx (algo-func (list word))))
        (vector-set! distribution checksum-idx
                    (+ 1 (vector-ref distribution checksum-idx)))
        (set! total (+ total 1))))

    ;; Test 2-word phrases
    (do ((i 0 (+ i 1)))
        ((>= i (quotient sample-size 3)))
      (let* ((w1 (vector-ref wordlist (random (vector-length wordlist))))
             (w2 (vector-ref wordlist (random (vector-length wordlist))))
             (checksum-idx (algo-func (list w1 w2))))
        (vector-set! distribution checksum-idx
                    (+ 1 (vector-ref distribution checksum-idx)))
        (set! total (+ total 1))))

    ;; Test 3-word phrases
    (do ((i 0 (+ i 1)))
        ((>= i (quotient sample-size 3)))
      (let* ((w1 (vector-ref wordlist (random (vector-length wordlist))))
             (w2 (vector-ref wordlist (random (vector-length wordlist))))
             (w3 (vector-ref wordlist (random (vector-length wordlist))))
             (checksum-idx (algo-func (list w1 w2 w3))))
        (vector-set! distribution checksum-idx
                    (+ 1 (vector-ref distribution checksum-idx)))
        (set! total (+ total 1))))

    ;; Calculate statistics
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
      (values chi-square std-dev min-count max-count))))

;; Main comparison
(define (main args)
  (format #t "=== Comparing Hand-Calculable Checksum Algorithms ===~%~%")

  (let ((sample-size 150000)
        (wordlist (load-bip39-wordlist)))
    (format #t "Loaded ~a words~%~%" (vector-length wordlist))

    (format #t "~40a ~12a ~12a ~10a ~10a~%"
            "Algorithm" "Chi-Square" "Std Dev" "Min" "Max")
    (format #t "~a~%" (make-string 90 #\-))

    (let ((algorithms
           (list
            (cons "1. Current (first+len+count)" checksum-algorithm-1)
            (cons "2. First+Last+Len (primes 3,7,11)" checksum-algorithm-2)
            (cons "3. Sum all letters" checksum-algorithm-3)
            (cons "4. Weighted positional" checksum-algorithm-4)
            (cons "5. First+Mid+Last (primes 3,5,7)" checksum-algorithm-5)
            (cons "6. Alternating sum" checksum-algorithm-6)
            (cons "7. Byte-mixing with carries" checksum-algorithm-7)
            (cons "8. Product-based" checksum-algorithm-8))))

      (for-each (lambda (algo-pair)
                 (let ((name (car algo-pair))
                       (func (cdr algo-pair)))
                   (receive (chi-sq std-dev min-val max-val)
                       (test-algorithm name func wordlist sample-size)
                     (format #t "~40a ~12,2f ~12,2f ~10d ~10d~%"
                             name chi-sq std-dev min-val max-val))))
               algorithms))

    (format #t "~%=== Interpretation ===~%")
    (format #t "For uniform distribution (32 categories, 150k samples):~%")
    (format #t "  - Expected chi-square: 31~%")
    (format #t "  - Critical value (p=0.05): 44.3~%")
    (format #t "  - Expected std dev: 67.4~%")
    (format #t "~%Lower chi-square and std dev = more uniform = better~%")))
