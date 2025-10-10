;;; server/json.scm --- Simple JSON library for SayWhere
;;; Copyright (C) 2025 SayWhere Contributors
;;;
;;; This program is free software: you can redistribute it and/or modify
;;; it under the terms of the GNU General Public License as published by
;;; the Free Software Foundation, either version 3 of the License, or
;;; (at your option) any later version.

(define-module (server json)
  #:use-module (ice-9 format)
  #:use-module (ice-9 textual-ports)
  #:use-module (ice-9 rdelim)
  #:use-module (srfi srfi-1)
  #:export (scm->json-string
            json-string->scm))

;;; ============================================================
;;; JSON Serialization (Scheme → JSON)
;;; ============================================================

(define (escape-json-string str)
  "Escape special characters in JSON string"
  (let loop ((chars (string->list str))
             (result '()))
    (if (null? chars)
        (list->string (reverse result))
        (let ((char (car chars)))
          (case char
            ((#\") (loop (cdr chars) (cons* #\" #\\ result)))
            ((#\\) (loop (cdr chars) (cons* #\\ #\\ result)))
            ((#\newline) (loop (cdr chars) (cons* #\n #\\ result)))
            ((#\return) (loop (cdr chars) (cons* #\r #\\ result)))
            ((#\tab) (loop (cdr chars) (cons* #\t #\\ result)))
            (else (loop (cdr chars) (cons char result))))))))

(define (scm->json-string obj)
  "Convert Scheme object to JSON string"
  (cond
   ;; null/nil
   ((null? obj) "null")
   ((not obj) "false")
   ((eq? obj #t) "true")

   ;; numbers
   ((number? obj)
    (if (exact? obj)
        (number->string obj)
        (number->string (exact->inexact obj))))

   ;; strings
   ((string? obj)
    (string-append "\"" (escape-json-string obj) "\""))

   ;; symbols
   ((symbol? obj)
    (string-append "\"" (symbol->string obj) "\""))

   ;; vectors → JSON arrays
   ((vector? obj)
    (string-append "["
                   (string-join (map scm->json-string (vector->list obj)) ",")
                   "]"))

   ;; alists → JSON objects
   ((and (pair? obj) (pair? (car obj)) (or (symbol? (caar obj)) (string? (caar obj))))
    (let ((entries (map (lambda (entry)
                         (let ((key (car entry))
                               (value (cdr entry)))
                           (string-append
                            "\""
                            (if (symbol? key) (symbol->string key) key)
                            "\":"
                            (scm->json-string value))))
                       obj)))
      (string-append "{" (string-join entries ",") "}")))

   ;; regular lists → JSON arrays
   ((list? obj)
    (string-append "["
                   (string-join (map scm->json-string obj) ",")
                   "]"))

   ;; fallback
   (else
    (string-append "\"" (format #f "~a" obj) "\""))))

;;; ============================================================
;;; JSON Parsing (JSON → Scheme)
;;; ============================================================

(define (skip-whitespace port)
  "Skip whitespace characters in input port"
  (let ((char (peek-char port)))
    (when (and (not (eof-object? char))
               (or (char=? char #\space)
                   (char=? char #\newline)
                   (char=? char #\return)
                   (char=? char #\tab)))
      (read-char port)
      (skip-whitespace port))))

(define (parse-json-value port)
  "Parse a JSON value from input port"
  (skip-whitespace port)
  (let ((char (peek-char port)))
    (cond
     ((eof-object? char) (error "Unexpected end of input"))

     ;; null
     ((char=? char #\n)
      (let ((word (read-delimited " ,\n\r\t]}" port)))
        (if (string=? word "null")
            '()
            (error "Invalid literal" word))))

     ;; true
     ((char=? char #\t)
      (let ((word (read-delimited " ,\n\r\t]}" port)))
        (if (string=? word "true")
            #t
            (error "Invalid literal" word))))

     ;; false
     ((char=? char #\f)
      (let ((word (read-delimited " ,\n\r\t]}" port)))
        (if (string=? word "false")
            #f
            (error "Invalid literal" word))))

     ;; string
     ((char=? char #\")
      (read-char port) ; consume "
      (parse-json-string port))

     ;; number
     ((or (char-numeric? char) (char=? char #\-))
      (let ((num-str (read-delimited " ,\n\r\t]}" port)))
        (string->number num-str)))

     ;; array
     ((char=? char #\[)
      (parse-json-array port))

     ;; object
     ((char=? char #\{)
      (parse-json-object port))

     (else
      (error "Unexpected character" char)))))

(define (parse-json-string port)
  "Parse a JSON string from input port"
  (let loop ((chars '()))
    (let ((char (read-char port)))
      (cond
       ((eof-object? char)
        (error "Unexpected end of string"))
       ((char=? char #\")
        (list->string (reverse chars)))
       ((char=? char #\\)
        (let ((next (read-char port)))
          (case next
            ((#\") (loop (cons #\" chars)))
            ((#\\) (loop (cons #\\ chars)))
            ((#\/) (loop (cons #\/ chars)))
            ((#\n) (loop (cons #\newline chars)))
            ((#\r) (loop (cons #\return chars)))
            ((#\t) (loop (cons #\tab chars)))
            (else (loop (cons next chars))))))
       (else
        (loop (cons char chars)))))))

(define (parse-json-array port)
  "Parse a JSON array from input port"
  (read-char port) ; consume [
  (skip-whitespace port)
  (if (char=? (peek-char port) #\])
      (begin
        (read-char port) ; consume ]
        '#())
      (let loop ((elements '()))
        (let ((value (parse-json-value port)))
          (skip-whitespace port)
          (let ((char (read-char port)))
            (cond
             ((char=? char #\])
              (list->vector (reverse (cons value elements))))
             ((char=? char #\,)
              (loop (cons value elements)))
             (else
              (error "Expected , or ] in array" char))))))))

(define (parse-json-object port)
  "Parse a JSON object from input port"
  (read-char port) ; consume {
  (skip-whitespace port)
  (if (char=? (peek-char port) #\})
      (begin
        (read-char port) ; consume }
        '())
      (let loop ((entries '()))
        ;; Parse key
        (skip-whitespace port)
        (unless (char=? (peek-char port) #\")
          (error "Expected string key in object"))
        (read-char port) ; consume "
        (let ((key (parse-json-string port)))
          ;; Expect :
          (skip-whitespace port)
          (unless (char=? (read-char port) #\:)
            (error "Expected : after key"))
          ;; Parse value
          (let ((value (parse-json-value port)))
            (skip-whitespace port)
            (let ((char (read-char port)))
              (cond
               ((char=? char #\})
                (reverse (cons (cons key value) entries)))
               ((char=? char #\,)
                (loop (cons (cons key value) entries)))
               (else
                (error "Expected , or } in object" char)))))))))

(define (json-string->scm str)
  "Parse JSON string to Scheme object"
  (call-with-input-string str
    (lambda (port)
      (parse-json-value port))))
