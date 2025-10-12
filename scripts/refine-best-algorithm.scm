#!/usr/bin/env -S guile -e main -s
!#
;;; refine-best-algorithm.scm --- Refine the weighted positional algorithm

(use-modules (ice-9 format)
             (ice-9 rdelim)
             (srfi srfi-8))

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

(define (letter-value char)
  (- (char->integer char) (char->integer #\a) -1))

;; Variant 1: Weighted positional with MOD 256 intermediate
(define (checksum-v1 words)
  (let ((total (apply + (map (lambda (word)
                              (let loop ((chars (string->list word)) (pos 1) (sum 0))
                                (if (null? chars)
                                    (modulo sum 256)
                                    (loop (cdr chars)
                                          (+ pos 1)
                                          (+ sum (* pos (letter-value (car chars))))))))
                            words))))
    (modulo total 32)))

;; Variant 2: Sum all letters MOD 256, then MOD 32
(define (checksum-v2 words)
  (let ((total (modulo (apply + (map (lambda (word)
                                      (apply + (map letter-value (string->list word))))
                                    words))
                      256)))
    (modulo total 32)))

;; Variant 3: XOR-like mixing with rotation
(define (checksum-v3 words)
  (let loop ((words words) (acc 0))
    (if (null? words)
        (modulo acc 32)
        (let* ((word (car words))
               (word-sum (apply + (map letter-value (string->list word))))
               ;; Rotate left by 5 bits (within byte) and add
               (rotated (logior (logand (ash acc 5) 255)
                               (ash acc -3)))
               (new-acc (modulo (+ rotated word-sum) 256)))
          (loop (cdr words) new-acc)))))

;; Variant 4: Polynomial hash (a*x + b) MOD 251 (prime)
(define (checksum-v4 words)
  (let loop ((words words) (acc 0))
    (if (null? words)
        (modulo acc 32)
        (let* ((word (car words))
               (word-sum (apply + (map letter-value (string->list word))))
               ;; Polynomial: (31*acc + word_sum) mod 251
               (new-acc (modulo (+ (* 31 acc) word-sum) 251)))
          (loop (cdr words) new-acc)))))

;; Variant 5: Weighted with Fibonacci-like coefficients
(define (checksum-v5 words)
  (let ((total (apply + (map (lambda (word)
                              (let loop ((chars (string->list word))
                                        (fib-prev 1)
                                        (fib-curr 1)
                                        (sum 0))
                                (if (null? chars)
                                    sum
                                    (loop (cdr chars)
                                          fib-curr
                                          (+ fib-prev fib-curr)
                                          (+ sum (* fib-curr (letter-value (car chars))))))))
                            words))))
    (modulo total 32)))

;; Variant 6: Reverse-weighted (last char has more weight)
(define (checksum-v6 words)
  (let ((total (apply + (map (lambda (word)
                              (let* ((chars (reverse (string->list word))))
                                (let loop ((chars chars) (pos 1) (sum 0))
                                  (if (null? chars)
                                      sum
                                      (loop (cdr chars)
                                            (+ pos 1)
                                            (+ sum (* pos (letter-value (car chars)))))))))
                            words))))
    (modulo total 32)))

;; Variant 7: Mix of forward and backward weighted
(define (checksum-v7 words)
  (let ((total (apply + (map (lambda (word)
                              (let* ((chars (string->list word))
                                     (len (length chars)))
                                (let loop ((chars chars) (pos 1) (sum 0))
                                  (if (null? chars)
                                      sum
                                      (let* ((forward-weight pos)
                                             (backward-weight (- (+ len 1) pos))
                                             (avg-weight (quotient (+ forward-weight backward-weight) 2)))
                                        (loop (cdr chars)
                                              (+ pos 1)
                                              (+ sum (* avg-weight (letter-value (car chars))))))))))
                            words))))
    (modulo total 32)))

;; Variant 8: Prime-weighted positions (2, 3, 5, 7, 11, 13, ...)
(define (checksum-v8 words)
  (let ((primes #(2 3 5 7 11 13 17 19 23 29 31 37 41 43 47)))
    (let ((total (apply + (map (lambda (word)
                                (let loop ((chars (string->list word)) (pos 0) (sum 0))
                                  (if (null? chars)
                                      sum
                                      (let ((prime (if (< pos (vector-length primes))
                                                      (vector-ref primes pos)
                                                      (+ 47 (* 2 (- pos (vector-length primes)))))))
                                        (loop (cdr chars)
                                              (+ pos 1)
                                              (+ sum (* prime (letter-value (car chars)))))))))
                              words))))
      (modulo total 32))))

(define (test-algorithm name algo-func wordlist sample-size)
  (let ((distribution (make-vector 32 0))
        (total 0))
    (do ((i 0 (+ i 1)))
        ((>= i (quotient sample-size 3)))
      (let* ((word-idx (random (vector-length wordlist)))
             (word (vector-ref wordlist word-idx))
             (checksum-idx (algo-func (list word))))
        (vector-set! distribution checksum-idx
                    (+ 1 (vector-ref distribution checksum-idx)))
        (set! total (+ total 1))))
    (do ((i 0 (+ i 1)))
        ((>= i (quotient sample-size 3)))
      (let* ((w1 (vector-ref wordlist (random (vector-length wordlist))))
             (w2 (vector-ref wordlist (random (vector-length wordlist))))
             (checksum-idx (algo-func (list w1 w2))))
        (vector-set! distribution checksum-idx
                    (+ 1 (vector-ref distribution checksum-idx)))
        (set! total (+ total 1))))
    (do ((i 0 (+ i 1)))
        ((>= i (quotient sample-size 3)))
      (let* ((w1 (vector-ref wordlist (random (vector-length wordlist))))
             (w2 (vector-ref wordlist (random (vector-length wordlist))))
             (w3 (vector-ref wordlist (random (vector-length wordlist))))
             (checksum-idx (algo-func (list w1 w2 w3))))
        (vector-set! distribution checksum-idx
                    (+ 1 (vector-ref distribution checksum-idx)))
        (set! total (+ total 1))))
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
           (std-dev (sqrt variance)))
      (values chi-square std-dev))))

(define (main args)
  (format #t "=== Refining Hand-Calculable Checksum Algorithms ===~%~%")
  (let ((sample-size 150000)
        (wordlist (load-bip39-wordlist)))
    (format #t "~50a ~12a ~12a~%"
            "Algorithm" "Chi-Square" "Std Dev")
    (format #t "~a~%" (make-string 80 #\-))

    (let ((algorithms
           (list
            (cons "V1: Weighted pos (MOD 256 intermediate)" checksum-v1)
            (cons "V2: Sum all letters (MOD 256 → 32)" checksum-v2)
            (cons "V3: XOR-like with rotation" checksum-v3)
            (cons "V4: Polynomial hash (prime 251)" checksum-v4)
            (cons "V5: Fibonacci-weighted positions" checksum-v5)
            (cons "V6: Reverse-weighted (last=heavy)" checksum-v6)
            (cons "V7: Bidirectional weighted average" checksum-v7)
            (cons "V8: Prime-weighted positions" checksum-v8))))

      (for-each (lambda (algo-pair)
                 (let ((name (car algo-pair))
                       (func (cdr algo-pair)))
                   (format #t "Testing ~a...~%" name)
                   (receive (chi-sq std-dev)
                       (test-algorithm name func wordlist sample-size)
                     (format #t "~50a ~12,2f ~12,2f~%"
                             name chi-sq std-dev))))
               algorithms))

    (format #t "~%Target: Chi-square < 44.3, Std Dev < 100~%")))
