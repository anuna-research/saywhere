;;; saywhere/wordlist.scm --- Wordlist management for SayWhere
;;; Copyright (C) 2025 SayWhere Contributors
;;;
;;; This program is free software: you can redistribute it and/or modify
;;; it under the terms of the GNU General Public License as published by
;;; the Free Software Foundation, either version 3 of the License, or
;;; (at your option) any later version.

(define-module (saywhere wordlist)
  #:use-module (ice-9 format)
  #:use-module (ice-9 textual-ports)
  #:use-module (ice-9 rdelim)
  #:use-module (srfi srfi-9)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-43) ; vector
  #:export (wordlist?
            make-wordlist
            wordlist-version
            wordlist-language
            wordlist-words
            wordlist-word-count
            wordlist-word->index
            wordlist-index->word
            load-wordlist
            save-wordlist
            validate-wordlist
            get-default-wordlist
            create-word-index-map))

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

;;; Wordlist validation
(define (validate-wordlist wordlist)
  "Validate wordlist according to RFC requirements"
  (let ((words (wordlist-words wordlist)))
    
    ;; Check size
    (unless (= (vector-length words) 10000)
      (error "Wordlist must contain exactly 10000 words" (vector-length words)))
    
    ;; Check each word
    (vector-for-each (lambda (i word) (validate-word word)) words)
    
    ;; Check for duplicates
    (let ((unique-words (delete-duplicates (vector->list words))))
      (unless (= (length unique-words) 10000)
        (error "Wordlist contains duplicate words")))
    
    #t))

;;; File I/O
(define (load-wordlist filename)
  "Load wordlist from JSON file"
  (let ((json-data (call-with-input-file filename
                     (lambda (port)
                       (json->scm port)))))
    
    (let ((version (assoc-ref json-data "version"))
          (language (assoc-ref json-data "language"))
          (description (assoc-ref json-data "description"))
          (created (assoc-ref json-data "created"))
          (word-count (assoc-ref json-data "word_count"))
          (words-list (assoc-ref json-data "words")))
      
      (unless (and version language description created word-count words-list)
        (error "Invalid wordlist JSON format"))
      
      (unless (= word-count 10000)
        (error "Invalid wordlist size" word-count))
      
      (let ((words-vector (list->vector words-list)))
        (let ((wordlist (make-wordlist version language description created 
                                     word-count words-vector
                                     (create-word-index-map words-vector))))
          (validate-wordlist wordlist)
          wordlist)))))

(define (save-wordlist wordlist filename)
  "Save wordlist to JSON file"
  (validate-wordlist wordlist)
  
  (let ((json-data `(("version" . ,(wordlist-version wordlist))
                    ("language" . ,(wordlist-language wordlist))
                    ("description" . ,(wordlist-description wordlist))
                    ("created" . ,(wordlist-created wordlist))
                    ("word_count" . ,(wordlist-word-count wordlist))
                    ("words" . ,(vector->list (wordlist-words wordlist))))))
    
    (call-with-output-file filename
      (lambda (port)
        (scm->json json-data port)))))

;;; Default wordlist management
(define *default-wordlist* #f)

(define (get-default-wordlist)
  "Get the default wordlist, loading it if necessary"
  (unless *default-wordlist*
    (set! *default-wordlist* (load-wordlist "data/wordlist-en-v1.0.0.json")))
  *default-wordlist*)

(define (set-default-wordlist! wordlist)
  "Set the default wordlist"
  (validate-wordlist wordlist)
  (set! *default-wordlist* wordlist))
