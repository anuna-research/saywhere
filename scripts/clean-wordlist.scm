#!/usr/bin/env guile
!#
;;; scripts/clean-wordlist.scm --- Clean the wordlist to only contain valid words

(use-modules (ice-9 format)
             (ice-9 textual-ports)
             (ice-9 rdelim)
             (srfi srfi-1))

(define (validate-word word)
  "Check if word meets RFC requirements"
  (and (string? word)
       (>= (string-length word) 3)
       (<= (string-length word) 15)
       (string-every char-set:lower-case word)
       (not (string-any char-set:digit word))))

(define (read-delimited-lines port)
  "Read all lines from port"
  (let loop ((lines '()))
    (let ((line (read-line port)))
      (if (eof-object? line)
          (reverse lines)
          (loop (cons line lines))))))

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

(define (write-json-wordlist words filename)
  "Write wordlist as JSON file manually"
  (call-with-output-file filename
    (lambda (port)
      (format port "{\n")
      (format port "  \"version\": \"1.0.0\",\n")
      (format port "  \"language\": \"en\",\n")
      (format port "  \"description\": \"English wordlist for SayWhere\",\n")
      (format port "  \"created\": \"2025-10-10\",\n")
      (format port "  \"word_count\": ~a,\n" (length words))
      (format port "  \"words\": [\n")
      
      ;; Write words array
      (let loop ((remaining words) (first #t))
        (unless (null? remaining)
          (unless first (format port ",\n"))
          (format port "    \"~a\"" (car remaining))
          (loop (cdr remaining) #f)))
      
      (format port "\n  ]\n")
      (format port "}\n"))))

;; Main execution
(let* ((original-words (parse-simple-json-wordlist "data/wordlist-en-v1.0.0.json"))
       (valid-words (filter validate-word original-words))
       (sorted-words (sort valid-words string<?)))
  
  (format #t "Original words: ~a~%" (length original-words))
  (format #t "Valid words: ~a~%" (length valid-words))
  
  ;; Take first 10,000 valid words  
  (let ((final-words (take sorted-words (min 10000 (length sorted-words)))))
    (format #t "Taking ~a words for final wordlist~%" (length final-words))
    
    (write-json-wordlist final-words "data/wordlist-en-v1.0.0-clean.json")
    (format #t "Clean wordlist saved to data/wordlist-en-v1.0.0-clean.json~%")))
