;;; saywhere/wordlist-simple.scm --- Simple wordlist management for SayWhere
;;; Copyright (C) 2025 SayWhere Contributors

(define-module (saywhere wordlist)
  #:use-module (ice-9 format)
  #:use-module (ice-9 textual-ports)
  #:use-module (ice-9 rdelim)
  #:use-module (srfi srfi-9)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-43) ; vector
  #:use-module (rnrs bytevectors)
  #:use-module (saywhere sha256)
  #:export (wordlist?
            make-wordlist
            wordlist-version
            wordlist-language
            wordlist-words
            wordlist-word-count
            wordlist-word->index
            wordlist-index->word
            load-wordlist
            validate-wordlist
            validate-word
            get-default-wordlist
            create-word-index-map
            wordlist-canonical-digest
            *canonical-en-sha256*))

;;; Canonical wordlist digest (spec "Canonical Wordlist and Integrity"):
;;; SHA-256 of each word in index order, UTF-8, every word terminated by a
;;; single LF, no other octets. This is the digest of the official BIP-39
;;; english.txt bytes. It is computed over the extracted words, never over
;;; the container file: JSON whitespace or key order must not matter.
(define *canonical-en-sha256*
  "2f5eed53a4727b4bf8880d8f3f199efc90e58503646d9ff8eff3a2ed3b24dbda")

;;; Data structures
(define-record-type <wordlist>
  (make-wordlist version language description created word-count words word-index-map)
  wordlist?
  (version wordlist-version)
  (language wordlist-language) 
  (description wordlist-description)
  (created wordlist-created)
  (word-count wordlist-word-count)
  (words wordlist-words)         ; vector of words
  (word-index-map wordlist-word-index-map)) ; hash table: word -> index

;;; Helper functions
(define (create-word-index-map words)
  "Create hash table mapping words to their indices"
  (let ((index-map (make-hash-table)))
    (vector-for-each (lambda (i word)
                      (hash-set! index-map word i))
                    words)
    index-map))

(define (validate-word word)
  "Validate word according to RFC requirements"
  (unless (and (string? word)
               (>= (string-length word) 3)
               (<= (string-length word) 15)
               (string-every char-set:lower-case word))
    (error "Invalid word format" word)))

;;; Wordlist operations
(define (wordlist-word->index wordlist word)
  "Get index of word in wordlist, or #f if not found"
  (hash-ref (wordlist-word-index-map wordlist) word))

(define (wordlist-index->word wordlist index)
  "Get word at index in wordlist"
  (if (and (>= index 0) (< index (vector-length (wordlist-words wordlist))))
      (vector-ref (wordlist-words wordlist) index)
      (error "Word index out of range" index)))

(define (wordlist-canonical-digest wordlist)
  "SHA-256 hex digest of WORDLIST's canonical serialization."
  (sha256-hex
   (string->utf8
    (string-append (string-join (vector->list (wordlist-words wordlist)) "\n")
                   "\n"))))

;;; Wordlist validation
(define (validate-wordlist wordlist)
  "Validate wordlist according to RFC requirements"
  (let ((words (wordlist-words wordlist)))

    ;; Check size - must be exactly 2048 for BIP-39 hierarchical mode
    (unless (= (vector-length words) 2048)
      (error "Wordlist must contain exactly 2048 words (BIP-39 standard)" (vector-length words)))

    ;; Check each word
    (vector-for-each (lambda (i word) (validate-word word)) words)

    ;; Check for duplicates
    (let ((unique-words (delete-duplicates (vector->list words))))
      (unless (= (length unique-words) (vector-length words))
        (error "Wordlist contains duplicate words")))

    ;; Verify the canonical-serialization digest (spec MUST). This
    ;; implementation supports exactly one wordlist identity (en/1.0.0);
    ;; a mismatch is fatal.
    (let ((actual (wordlist-canonical-digest wordlist)))
      (unless (string=? actual *canonical-en-sha256*)
        (error "Wordlist digest mismatch: canonical serialization hashes to"
               actual)))

    #t))

;;; Simple JSON parsing for wordlist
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

;;; File I/O
(define (load-wordlist filename)
  "Load wordlist from JSON file"
  (let ((words-list (parse-simple-json-wordlist filename)))
    (unless (= (length words-list) 2048)
      (error "Invalid wordlist size - must be exactly 2048 words (BIP-39 standard)" (length words-list)))

    (let ((words-vector (list->vector words-list)))
      (let ((wordlist (make-wordlist "1.0.0" "en" "BIP-39 English wordlist for SayWhere"
                                   "2025-10-10" (length words-list) words-vector
                                   (create-word-index-map words-vector))))
        (validate-wordlist wordlist)
        wordlist))))

;;; Default wordlist management
(define *default-wordlist* #f)

(define (get-default-wordlist)
  "Get the default wordlist, loading it if necessary"
  (unless *default-wordlist*
    (set! *default-wordlist* (load-wordlist "data/bip39-english.json")))
  *default-wordlist*)

(define (set-default-wordlist! wordlist)
  "Set the default wordlist"
  (validate-wordlist wordlist)
  (set! *default-wordlist* wordlist))
