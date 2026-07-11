;;; server/web.scm --- SayWhere RESTful API server
;;; Copyright (C) 2025 SayWhere Contributors
;;;
;;; This program is free software: you can redistribute it and/or modify
;;; it under the terms of the GNU General Public License as published by
;;; the Free Software Foundation, either version 3 of the License, or
;;; (at your option) any later version.

(define-module (server web)
  #:use-module (web server)
  #:use-module (web request)
  #:use-module (web response)
  #:use-module (web uri)
  #:use-module (ice-9 format)
  #:use-module (ice-9 textual-ports)
  #:use-module (ice-9 exceptions)
  #:use-module (ice-9 match)
  #:use-module (ice-9 hash-table)
  #:use-module (rnrs bytevectors)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-19) ; dates
  #:use-module (srfi srfi-43) ; vectors
  #:use-module (server json)
  #:use-module (saywhere core)
  #:use-module (saywhere wordlist)
  #:use-module (saywhere checksum)
  #:export (start-server))

;;; ============================================================
;;; Utility Functions
;;; ============================================================

(define (exception-message ex)
  "Extract message from exception object"
  (if (exception? ex)
      (format #f "~a" ex)
      (format #f "~a" ex)))

;;; ============================================================
;;; Configuration
;;; ============================================================

(define *api-version* "1.0.0")
(define *rfc-version* "RFC-SAYWHERE-001")
(define *altitude-step* 3.0) ; meters per altitude unit
(define *max-batch-size* 100)
(define *rate-limit-requests* 100) ; requests per minute
(define *cache-max-age* 31536000) ; 1 year in seconds

;;; ============================================================
;;; Rate Limiting
;;; ============================================================

(define *rate-limit-table* (make-hash-table))

(define (get-client-ip request)
  "Extract client IP from request"
  ;; In production, check X-Forwarded-For header
  "127.0.0.1")

(define (check-rate-limit request)
  "Check if client has exceeded rate limit"
  (let* ((client-ip (get-client-ip request))
         (current-time (current-time))
         (entry (hash-ref *rate-limit-table* client-ip)))
    (if entry
        (let ((count (car entry))
              (timestamp (cdr entry)))
          (if (< (- (time-second current-time) (time-second timestamp)) 60)
              ;; Within 1 minute window
              (if (>= count *rate-limit-requests*)
                  #f ; Rate limit exceeded
                  (begin
                    (hash-set! *rate-limit-table* client-ip
                              (cons (+ count 1) timestamp))
                    #t))
              ;; Reset window
              (begin
                (hash-set! *rate-limit-table* client-ip
                          (cons 1 current-time))
                #t)))
        ;; New client
        (begin
          (hash-set! *rate-limit-table* client-ip
                    (cons 1 current-time))
          #t))))

;;; ============================================================
;;; Content Negotiation
;;; ============================================================

(define (get-accept-type request)
  "Extract preferred content type from Accept header"
  (let ((accept (request-accept request)))
    (cond
     ((null? accept) 'application/json)
     ((assoc-ref (car accept) 'application/geo+json) 'application/geo+json)
     ((assoc-ref (car accept) 'application/ld+json) 'application/ld+json)
     (else 'application/json))))

;;; ============================================================
;;; RFC 7807 Problem Details
;;; ============================================================

(define* (problem-details #:key type title status detail instance invalid-params suggestions links)
  "Create RFC 7807 Problem Details response"
  (let ((problem `(("type" . ,(or type "about:blank"))
                   ("title" . ,title)
                   ("status" . ,status)
                   ("detail" . ,detail))))
    (when instance
      (set! problem (append problem `(("instance" . ,instance)))))
    (when invalid-params
      (set! problem (append problem `(("invalidParams" . ,invalid-params)))))
    (when suggestions
      (set! problem (append problem `(("suggestions" . ,suggestions)))))
    (when links
      (set! problem (append problem `(("links" . ,links)))))
    (values
     (build-response
      #:code status
      #:headers '((content-type . (application/problem+json))
                  (cache-control . (no-cache))))
     (scm->json-string problem))))

(define* (error-invalid-coordinates instance #:key lat lon)
  "Invalid coordinates error"
  (problem-details
   #:type "https://api.example.com/problems/invalid-coordinates"
   #:title "Invalid Coordinates"
   #:status 400
   #:detail "Coordinates out of valid range"
   #:instance instance
   #:invalid-params `#((("name" . "lat")
                        ("value" . ,lat)
                        ("reason" . "Latitude must be between -90 and 90"))
                       (("name" . "lon")
                        ("value" . ,lon)
                        ("reason" . "Longitude must be between -180 and 180")))))

(define* (error-missing-parameter instance param)
  "Missing required parameter error"
  (problem-details
   #:type "https://api.example.com/problems/missing-parameter"
   #:title "Missing Required Parameter"
   #:status 400
   #:detail (format #f "Required parameter '~a' is missing" param)
   #:instance instance))

(define* (error-word-not-found instance words suggestions)
  "Word not found in wordlist error"
  (problem-details
   #:type "https://api.example.com/problems/word-not-found"
   #:title "Word Not Found"
   #:status 404
   #:detail "One or more words not found in wordlist"
   #:instance instance
   #:suggestions suggestions))

(define* (error-rate-limit-exceeded instance)
  "Rate limit exceeded error"
  (problem-details
   #:type "https://api.example.com/problems/rate-limit-exceeded"
   #:title "Rate Limit Exceeded"
   #:status 429
   #:detail (format #f "Rate limit of ~a requests per minute exceeded" *rate-limit-requests*)
   #:instance instance))

(define* (error-invalid-word-count instance count)
  "Invalid word count error"
  (problem-details
   #:type "https://api.example.com/problems/invalid-word-count"
   #:title "Invalid Word Count"
   #:status 400
   #:detail (format #f "Invalid word count: ~a. Must be 1-6 words" count)
   #:instance instance))

(define* (error-checksum-validation-failed instance location-words provided-checksum expected-checksum)
  "Checksum validation failed error"
  (problem-details
   #:type "https://api.example.com/problems/checksum-validation-failed"
   #:title "Terminal Checksum Validation Failed"
   #:status 400
   #:detail "Terminal checksum word does not match computed value. Phrase may have transmission errors."
   #:instance instance
   #:invalid-params `#((("name" . "words")
                        ("reason" . "Terminal checksum validation failed")
                        ("providedChecksum" . ,provided-checksum)
                        ("expectedChecksum" . ,expected-checksum)
                        ("locationWords" . ,(string-join location-words "."))))
   #:suggestions '("Verify the phrase was transmitted correctly"
                  "Request the sender to repeat the location phrase"
                  "Check for word substitution, omission, or transposition errors")))

;;; ============================================================
;;; HATEOAS Links
;;; ============================================================

(define (make-link rel href type title)
  "Create HATEOAS link object"
  `(("rel" . ,rel)
    ("href" . ,href)
    ("type" . ,type)
    ("title" . ,title)))

(define (get-encode-links lat lon words lang)
  "Generate HATEOAS links for encode response"
  (let ((self-href (format #f "/api/v1/saywhere/encode?lat=~a&lon=~a&words=~a&lang=~a"
                          lat lon words lang)))
    `#(,(make-link "self" self-href "application/json" "This resource")
       ,(make-link "alternate" self-href "application/geo+json" "GeoJSON representation")
       ,(make-link "collection" "/api/v1/saywhere/" "application/json" "API root"))))

(define (get-decode-links word-phrase lang)
  "Generate HATEOAS links for decode response"
  (let ((self-href (format #f "/api/v1/saywhere/decode?words=~a&lang=~a"
                          word-phrase lang)))
    `#(,(make-link "self" self-href "application/json" "This resource")
       ,(make-link "alternate" self-href "application/geo+json" "GeoJSON representation")
       ,(make-link "collection" "/api/v1/saywhere/" "application/json" "API root"))))

;;; ============================================================
;;; Query Parameter Parsing
;;; ============================================================

(define (parse-query-string uri)
  "Parse query string from URI into alist"
  (let ((query (uri-query uri)))
    (if query
        (map (lambda (pair)
               (let ((parts (string-split pair #\=)))
                 (cons (string->symbol (car parts))
                       (if (pair? (cdr parts))
                           (uri-decode (cadr parts))
                           #t))))
             (string-split query #\&))
        '())))

(define (get-query-param params key default)
  "Get query parameter value with default"
  (let ((value (assoc-ref params key)))
    (or value default)))

(define (parse-number str default)
  "Parse string to number with default"
  (if (string? str)
      (or (string->number str) default)
      default))

;;; ============================================================
;;; Response Builders
;;; ============================================================

(define (get-precision-meters word-count)
  "Get approximate precision in meters for word count"
  (case word-count
    ((1) "~900km")
    ((2) "~28km")
    ((3) "~900m")
    ((4) "~27m")
    ((5) "~90cm")
    ((6) "~2.7cm")
    (else "unknown")))

(define* (build-hierarchical-array phrases #:key (include-checksum #f))
  "Build hierarchical array for response with optional checksums.

  Args:
    phrases: List of word phrases at each precision level
    include-checksum: Boolean - if true, compute and include checksum for each phrase
                      (skips 1-word phrases as they don't need validation)

  Returns:
    Vector of hierarchical objects with optional checksum information"
  (let loop ((i 1) (result '()))
    (if (> i (length phrases))
        (list->vector (reverse result))
        (let* ((phrase (list-ref phrases (- i 1)))
               (location-words (string-split phrase #\.))
               ;; Only compute checksum for phrases with 2+ words
               (checksum-info (if (and include-checksum (>= i 2))
                                 (let ((checksum-index (compute-terminal-checksum-crc8 location-words)))
                                   `(("checksumWord" . ,(get-checksum-word checksum-index))
                                     ("checksumAlgorithm" . "crc8")
                                     ("fullPhrase" . ,(string-append phrase "." (get-checksum-word checksum-index)))))
                                 '())))
          (loop (+ i 1)
                (cons `(("words" . ,phrase)
                       ("wordCount" . ,i)
                       ("precision" . ,(get-precision-meters i))
                       ,@checksum-info
                       ("href" . ,(format #f "/api/v1/saywhere/decode?words=~a" phrase)))
                      result))))))

(define (get-timestamp)
  "Get current ISO 8601 timestamp"
  (date->string (current-date) "~4"))

(define* (build-encode-response lat lon words lang phrases #:key alt checksum-word include-checksum)
  "Build encode endpoint response following spec"
  (let* ((word-phrase (if (>= words 1)
                          (list-ref phrases (- words 1))
                          (car phrases)))
         (word-list (string-split word-phrase #\.))
         ;; Add checksum word to phrase if provided
         (full-phrase (if checksum-word
                         (string-append word-phrase "." checksum-word)
                         word-phrase))
         (response `(("@context" . "https://schema.org")
                    ("@type" . "Place")
                    ("identifier" . (("@type" . "PropertyValue")
                                    ("propertyID" . "saywhere")
                                    ("value" . ,full-phrase)))
                    ("words" . ,full-phrase)
                    ,@(if checksum-word
                          `(("locationWords" . ,word-phrase))
                          '())
                    ("wordCount" . ,(length word-list))
                    ,@(if checksum-word
                          `(("checksumWord" . ,checksum-word)
                            ("hasChecksum" . #t)
                            ("checksumAlgorithm" . "crc8")
                            ("checksumValid" . #t))
                          `(("checksumWord" . null)
                            ("hasChecksum" . #f)))
                    ("geo" . (("@type" . "GeoCoordinates")
                             ("latitude" . ,lat)
                             ("longitude" . ,lon)))
                    ("precisionMeters" . ,(get-precision-meters (length word-list)))
                    ("language" . ,lang)
                    ("hierarchical" . ,(build-hierarchical-array phrases #:include-checksum include-checksum))
                    ("links" . ,(get-encode-links lat lon words lang))
                    ("meta" . (("timestamp" . ,(get-timestamp))
                              ("apiVersion" . ,*api-version*)
                              ("rfc" . ,*rfc-version*)
                              ("encoding" . "hierarchical")
                              ("cacheControl" . ,(format #f "public, max-age=~a, immutable" *cache-max-age*)))))))
    response))

(define* (build-decode-response word-phrase lang coords #:key alt checksum-word checksum-valid checksum-algorithm location-words)
  "Build decode endpoint response following spec with optional checksum information"
  (let* ((word-list (string-split word-phrase #\.))
         (word-count (length word-list))
         (lat (coordinates-latitude coords))
         (lon (coordinates-longitude coords))
         (response `(("@context" . "https://schema.org")
                    ("@type" . "Place")
                    ("identifier" . (("@type" . "PropertyValue")
                                    ("propertyID" . "saywhere")
                                    ("value" . ,word-phrase)))
                    ("words" . ,word-phrase)
                    ,@(if checksum-word
                          `(("locationWords" . ,location-words))
                          '())
                    ("wordCount" . ,word-count)
                    ,@(if checksum-word
                          `(("checksumWord" . ,checksum-word)
                            ("hasChecksum" . #t)
                            ("checksumAlgorithm" . ,checksum-algorithm)
                            ("checksumValid" . ,checksum-valid))
                          `(("checksumWord" . null)
                            ("hasChecksum" . #f)))
                    ("urn" . ,(format #f "urn:saywhere:~a:~a" lang word-phrase))
                    ("geo" . (("@type" . "GeoCoordinates")
                             ("latitude" . ,lat)
                             ("longitude" . ,lon)))
                    ("precisionMeters" . ,(get-precision-meters word-count))
                    ("language" . ,lang)
                    ("links" . ,(get-decode-links word-phrase lang))
                    ("meta" . (("timestamp" . ,(get-timestamp))
                              ("apiVersion" . ,*api-version*)
                              ("rfc" . ,*rfc-version*)
                              ("encoding" . "hierarchical")
                              ("cacheControl" . ,(format #f "public, max-age=~a, immutable" *cache-max-age*)))))))
    response))

;;; ============================================================
;;; Endpoint Handlers
;;; ============================================================

(define (handle-api-root request)
  "Handle GET /api/v1/saywhere/ - API discovery endpoint"
  (let ((response `(("@context" . "https://www.w3.org/ns/hydra/context.jsonld")
                   ("@id" . "/api/v1/saywhere/")
                   ("@type" . "ApiDocumentation")
                   ("title" . "SayWhere API")
                   ("description" . "Geographic coordinate to memorable word phrase conversion")
                   ("version" . ,*api-version*)
                   ("entrypoint" . "/api/v1/saywhere/")
                   ("links" . #(,(make-link "self" "/api/v1/saywhere/" "application/json" "API Root")
                               ,(make-link "service-doc" "/api/v1/saywhere/openapi.json"
                                          "application/openapi+json" "OpenAPI Specification")
                               ,(make-link "about" "https://docs.example.com/saywhere"
                                          "text/html" "API Documentation")))
                   ("operations" . #((("name" . "encode")
                                     ("method" . "GET")
                                     ("path" . "/api/v1/saywhere/encode")
                                     ("description" . "Convert coordinates to word phrase"))
                                    (("name" . "decode")
                                     ("method" . "GET")
                                     ("path" . "/api/v1/saywhere/decode")
                                     ("description" . "Convert word phrase to coordinates"))
                                    (("name" . "batch")
                                     ("method" . "POST")
                                     ("path" . "/api/v1/saywhere/batch")
                                     ("description" . "Process multiple encode/decode operations"))
                                    (("name" . "wordlist")
                                     ("method" . "GET")
                                     ("path" . "/api/v1/saywhere/wordlist")
                                     ("description" . "Retrieve wordlist metadata"))))
                   ("supportedFormats" . #("application/json" "application/geo+json" "application/ld+json"))
                   ("supportedLanguages" . #("en"))
                   ("rateLimit" . (("anonymous" . (("requests" . ,*rate-limit-requests*)
                                                   ("period" . "minute"))))))))
    (values
     (build-response
      #:code 200
      #:headers `((content-type . (application/json))
                  (cache-control . (public (max-age . 3600)))))
     (scm->json-string response))))

(define (handle-encode request)
  "Handle GET /api/v1/saywhere/encode"
  (let* ((uri (request-uri request))
         (params (parse-query-string uri))
         (path (uri-path uri))
         (lat-str (get-query-param params 'lat #f))
         (lon-str (get-query-param params 'lon #f))
         (words-str (get-query-param params 'words "3"))
         (lang (get-query-param params 'lang "en"))
         (alt-str (get-query-param params 'alt #f))
         (checksum-str (get-query-param params 'checksum #f)))

    ;; Validate required parameters
    (cond
     ((not lat-str)
      (error-missing-parameter path "lat"))
     ((not lon-str)
      (error-missing-parameter path "lon"))
     (else
      (guard (ex
              ((error? ex)
               (problem-details
                #:type "https://api.example.com/problems/invalid-coordinates"
                #:title "Invalid Coordinates"
                #:status 400
                #:detail (exception-message ex)
                #:instance path)))
        (let ((lat (string->number lat-str))
              (lon (string->number lon-str))
              (words (parse-number words-str 3))
              (alt (if alt-str (parse-number alt-str 0) #f))
              (checksum-requested (and checksum-str
                                      (or (string=? checksum-str "true")
                                          (string=? checksum-str "1")))))

          ;; Validate coordinates
          (unless (and lat (>= lat -90) (<= lat 90))
            (error "Latitude must be between -90 and 90"))
          (unless (and lon (>= lon -180) (<= lon 180))
            (error "Longitude must be between -180 and 180"))
          (unless (and (>= words 1) (<= words 6))
            (error "words parameter must be 1-6"))

          ;; Encode coordinates
          (let ((phrases (encode-hierarchical lat lon #:max-precision words)))
            ;; Compute checksum if requested
            (let ((checksum-word (if checksum-requested
                                    (let* ((target-phrase (if (>= words 1)
                                                            (list-ref phrases (- words 1))
                                                            (car phrases)))
                                          (location-words (string-split target-phrase #\.))
                                          (checksum-index (compute-terminal-checksum-crc8 location-words)))
                                      (get-checksum-word checksum-index))
                                    #f)))
              (let ((response (build-encode-response lat lon words lang phrases
                                                    #:alt alt
                                                    #:checksum-word checksum-word
                                                    #:include-checksum checksum-requested)))
                (values
                 (build-response
                  #:code 200
                  #:headers `((content-type . (application/json))
                             (cache-control . (public (max-age . ,*cache-max-age*) immutable))))
                 (scm->json-string response)))))))))))

(define (parse-urn words)
  "Parse URN format: urn:saywhere:lang:words or plain words"
  (if (string-prefix? "urn:saywhere:" words)
      (let ((parts (string-split words #\:)))
        (if (>= (length parts) 4)
            (cons (list-ref parts 2)  ; language
                  (string-join (list-tail parts 3) ":")) ; remaining is phrase
            (cons "en" words)))
      (cons "en" words)))

(define (handle-decode request)
  "Handle GET /api/v1/saywhere/decode"
  (let* ((uri (request-uri request))
         (params (parse-query-string uri))
         (path (uri-path uri))
         (words-param (get-query-param params 'words #f))
         (lang-param (get-query-param params 'lang #f)))

    ;; Validate required parameters
    (if (not words-param)
        (error-missing-parameter path "words")
        (guard (ex
                ((error? ex)
                 (problem-details
                  #:type "https://api.example.com/problems/word-not-found"
                  #:title "Word Not Found"
                  #:status 404
                  #:detail (exception-message ex)
                  #:instance path)))
          ;; Parse URN if present
          (let* ((urn-parsed (parse-urn words-param))
                 (urn-lang (car urn-parsed))
                 (words (cdr urn-parsed))
                 (lang (or lang-param urn-lang "en"))
                 (word-list (string-split words #\.))
                 (word-count (length word-list))
                 ;; Check if last word is a checksum word
                 (last-word (if (null? word-list) #f (last word-list)))
                 (has-checksum (and last-word (checksum-word? last-word))))

            ;; Validate word count (allow extra word if it's a checksum)
            (unless (and (>= word-count 1) (<= word-count (if has-checksum 7 6)))
              (throw 'error (error-invalid-word-count path word-count)))

            ;; If checksum detected, validate it and separate location words
            (if has-checksum
                (let* ((location-words (take word-list (- word-count 1)))
                       (location-phrase (string-join location-words "."))
                       (checksum-word last-word)
                       (validation-result (validate-terminal-checksum location-words checksum-word)))
                  (case validation-result
                    ((crc8-valid simple-valid)
                     ;; Checksum is valid, decode the location phrase
                     (let* ((result (decode-hierarchical location-phrase))
                            (coords (decode-result-coordinates result))
                            (algorithm (if (eq? validation-result 'crc8-valid) "crc8" "simple"))
                            (response (build-decode-response words lang coords
                                                            #:checksum-word checksum-word
                                                            #:checksum-valid #t
                                                            #:checksum-algorithm algorithm
                                                            #:location-words location-phrase)))
                       (values
                        (build-response
                         #:code 200
                         #:headers `((content-type . (application/json))
                                    (cache-control . (public (max-age . ,*cache-max-age*) immutable))))
                        (scm->json-string response))))
                    (else
                     ;; Checksum validation failed. Report the word this phrase
                     ;; should have carried under the method its checksum word
                     ;; selected, not always the CRC-8 one.
                     (let ((expected-checksum
                            (if (additive-checksum-word? checksum-word)
                                (get-additive-checksum-word
                                 (compute-terminal-checksum-simple location-words))
                                (get-checksum-word
                                 (compute-terminal-checksum-crc8 location-words)))))
                       (error-checksum-validation-failed path location-words checksum-word expected-checksum)))))
                ;; No checksum, decode normally
                (let ((result (decode-hierarchical words)))
                  (let ((coords (decode-result-coordinates result)))
                    (let ((response (build-decode-response words lang coords)))
                      (values
                       (build-response
                        #:code 200
                        #:headers `((content-type . (application/json))
                                   (cache-control . (public (max-age . ,*cache-max-age*) immutable))))
                       (scm->json-string response)))))))))))


(define (handle-batch request body)
  "Handle POST /api/v1/saywhere/batch"
  (guard (ex
          ((error? ex)
           (problem-details
            #:type "https://api.example.com/problems/invalid-request"
            #:title "Invalid Batch Request"
            #:status 400
            #:detail (exception-message ex)
            #:instance "/api/v1/saywhere/batch")))
    (let* ((json-body (json-string->scm (utf8->string body)))
           (operations (assoc-ref json-body "operations"))
           (language (assoc-ref json-body "language")))

      ;; Validate batch size
      (unless (<= (vector-length operations) *max-batch-size*)
        (error (format #f "Batch size exceeds maximum of ~a" *max-batch-size*)))

      ;; Process operations
      (let ((results (vector-map
                      (lambda (i op)
                        (let ((operation (assoc-ref op "operation"))
                              (data (assoc-ref op "data")))
                          (guard (ex
                                  (else
                                   `(("index" . ,i)
                                     ("success" . #f)
                                     ("error" . (("code" . "PROCESSING_ERROR")
                                                ("message" . "Operation failed"))))))
                            (cond
                             ((string=? operation "encode")
                              (let ((lat (assoc-ref data "latitude"))
                                    (lon (assoc-ref data "longitude")))
                                (let ((phrases (encode-hierarchical lat lon #:max-precision 3)))
                                  `(("index" . ,i)
                                    ("success" . #t)
                                    ("result" . (("words" . ,(list-ref phrases 2))
                                                ("coordinates" . (("latitude" . ,lat)
                                                                 ("longitude" . ,lon)))))))))
                             ((string=? operation "decode")
                              (let* ((words (assoc-ref data "words"))
                                     (result (decode-hierarchical words))
                                     (coords (decode-result-coordinates result)))
                                `(("index" . ,i)
                                  ("success" . #t)
                                  ("result" . (("coordinates" . (("latitude" . ,(coordinates-latitude coords))
                                                                ("longitude" . ,(coordinates-longitude coords)))))))))
                             (else
                              `(("index" . ,i)
                                ("success" . #f)
                                ("error" . (("code" . "INVALID_OPERATION")
                                           ("message" . "Unknown operation type")))))))))
                      operations)))

        ;; Build response
        (let* ((successful (vector-count (lambda (r) (assoc-ref r "success")) results))
               (failed (- (vector-length results) successful))
               (response `(("success" . #t)
                          ("data" . (("results" . ,results)
                                    ("summary" . (("total" . ,(vector-length results))
                                                 ("successful" . ,successful)
                                                 ("failed" . ,failed)))))
                          ("meta" . (("timestamp" . ,(get-timestamp)))))))
          (values
           (build-response
            #:code 200
            #:headers '((content-type . (application/json))))
           (scm->json-string response)))))))

(define (handle-wordlist request)
  "Handle GET /api/v1/saywhere/wordlist"
  (let* ((wordlist (get-default-wordlist))
         (word-count (vector-length (wordlist-words wordlist)))
         (response `(("success" . #t)
                    ("data" . (("wordlists" . #((("language" . "en")
                                                ("languageName" . "English")
                                                ("version" . ,*api-version*)
                                                ("wordCount" . ,word-count)
                                                ("updatedAt" . ,(get-timestamp))
                                                ("characteristics" . (("minWordLength" . 3)
                                                                     ("maxWordLength" . 8)
                                                                     ("phoneticDistinctness" . "high"))))))
                              ("encodingSpace" . (("totalCombinations" . "8796093022208")
                                                 ("earthCoverage" . "100%")
                                                 ("altitudeStep" . ,*altitude-step*)
                                                 ("altitudeStepUnit" . "meters")))))
                    ("meta" . (("timestamp" . ,(get-timestamp))
                              ("apiVersion" . ,*api-version*))))))
    (values
     (build-response
      #:code 200
      #:headers '((content-type . (application/json))
                  (cache-control . (public (max-age . 86400)))))
     (scm->json-string response))))

(define (handle-options request)
  "Handle OPTIONS requests for CORS"
  (values (build-response
           #:code 204
           #:headers '((access-control-allow-origin . "*")
                      (access-control-allow-methods . "GET, POST, OPTIONS")
                      (access-control-allow-headers . "Content-Type, Accept")
                      (access-control-max-age . 86400)))
          ""))

(define (serve-static-file request file-path content-type)
  "Serve static files from filesystem"
  (guard (ex
          (else
           (values
            (build-response #:code 404
                           #:headers '((content-type . (text/plain))))
            "File not found")))
    (let ((content (call-with-input-file file-path get-string-all)))
      (values
       (build-response
        #:code 200
        #:headers `((content-type . (,content-type))
                   (cache-control . (public (max-age . 3600)))))
       content))))

(define (handle-info-page request)
  "Handle catch-all routes with informative HTML page"
  (let* ((path (uri-path (request-uri request)))
         (html (string-append
                "<!DOCTYPE html>\n"
                "<html lang=\"en\">\n"
                "<head>\n"
                "  <meta charset=\"UTF-8\">\n"
                "  <meta name=\"viewport\" content=\"width=device-width, initial-scale=1.0\">\n"
                "  <title>SayWhere API</title>\n"
                "  <style>\n"
                "    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 800px; margin: 40px auto; padding: 0 20px; line-height: 1.6; color: #333; }\n"
                "    h1 { color: #2c3e50; border-bottom: 2px solid #3498db; padding-bottom: 10px; }\n"
                "    h2 { color: #34495e; margin-top: 30px; }\n"
                "    .info { background: #ecf0f1; padding: 15px; border-radius: 5px; margin: 20px 0; }\n"
                "    .endpoint { background: #fff; border-left: 4px solid #3498db; padding: 10px 15px; margin: 10px 0; }\n"
                "    .method { display: inline-block; background: #3498db; color: white; padding: 2px 8px; border-radius: 3px; font-size: 0.85em; font-weight: bold; }\n"
                "    .path { font-family: 'Courier New', monospace; color: #e74c3c; }\n"
                "    .example { font-family: 'Courier New', monospace; color: #27ae60; font-size: 0.9em; }\n"
                "    a { color: #3498db; text-decoration: none; }\n"
                "    a:hover { text-decoration: underline; }\n"
                "  </style>\n"
                "</head>\n"
                "<body>\n"
                "  <h1>SayWhere API v" *api-version* "</h1>\n"
                "  <p>Geographic coordinate to memorable word phrase conversion service</p>\n"
                "  \n"
                "  <div class=\"info\">\n"
                "    <strong>Requested Path:</strong> <span class=\"path\">" path "</span><br>\n"
                "    <strong>Message:</strong> This path is not part of the API. Please use the API root endpoint for available operations.\n"
                "  </div>\n"
                "  \n"
                "  <h2>Available Endpoints</h2>\n"
                "  \n"
                "  <div class=\"endpoint\">\n"
                "    <span class=\"method\">GET</span> <span class=\"path\">/api/v1/saywhere/</span><br>\n"
                "    <small>API discovery and documentation</small>\n"
                "  </div>\n"
                "  \n"
                "  <div class=\"endpoint\">\n"
                "    <span class=\"method\">GET</span> <span class=\"path\">/api/v1/saywhere/encode</span><br>\n"
                "    <small>Convert coordinates to word phrase</small><br>\n"
                "    <span class=\"example\">Example: <a href=\"/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060\">/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060</a></span>\n"
                "  </div>\n"
                "  \n"
                "  <div class=\"endpoint\">\n"
                "    <span class=\"method\">GET</span> <span class=\"path\">/api/v1/saywhere/decode</span><br>\n"
                "    <small>Convert word phrase to coordinates</small><br>\n"
                "    <span class=\"example\">Example: <a href=\"/api/v1/saywhere/decode?words=grape.column.hip\">/api/v1/saywhere/decode?words=grape.column.hip</a></span>\n"
                "  </div>\n"
                "  \n"
                "  <div class=\"endpoint\">\n"
                "    <span class=\"method\">POST</span> <span class=\"path\">/api/v1/saywhere/batch</span><br>\n"
                "    <small>Process multiple encode/decode operations</small>\n"
                "  </div>\n"
                "  \n"
                "  <div class=\"endpoint\">\n"
                "    <span class=\"method\">GET</span> <span class=\"path\">/api/v1/saywhere/wordlist</span><br>\n"
                "    <small>Get wordlist metadata</small>\n"
                "  </div>\n"
                "  \n"
                "  <div class=\"endpoint\">\n"
                "    <span class=\"method\">GET</span> <span class=\"path\">/health</span><br>\n"
                "    <small>Health check endpoint</small>\n"
                "  </div>\n"
                "  \n"
                "  <h2>Quick Links</h2>\n"
                "  <ul>\n"
                "    <li><a href=\"/api/v1/saywhere/\">API Root - Start here</a></li>\n"
                "    <li><a href=\"/health\">Health Check</a></li>\n"
                "  </ul>\n"
                "</body>\n"
                "</html>\n")))
    (values
     (build-response
      #:code 200
      #:headers '((content-type . (text/html))
                  (cache-control . (public (max-age . 3600)))))
     html)))

;;; ============================================================
;;; Main Request Handler
;;; ============================================================

(define (handle-request request body)
  "Main HTTP request handler with rate limiting"
  (let ((path (uri-path (request-uri request)))
        (method (request-method request)))

    (format #t "[~a] ~a ~a~%" (get-timestamp) method path)

    ;; Check rate limit (except for health check)
    (if (and (not (string=? path "/health"))
             (not (check-rate-limit request)))
        (error-rate-limit-exceeded path)

        ;; Route to handlers
        (guard (ex
                (else
                 (format #t "Error: ~a~%" ex)
                 (problem-details
                  #:type "https://api.example.com/problems/internal-error"
                  #:title "Internal Server Error"
                  #:status 500
                  #:detail "An unexpected error occurred"
                  #:instance path)))
          (match (cons method path)
            ;; CORS preflight
            (('OPTIONS . _)
             (handle-options request))

            ;; API Root
            (('GET . "/api/v1/saywhere/")
             (handle-api-root request))

            ;; Encode endpoint
            (('GET . "/api/v1/saywhere/encode")
             (handle-encode request))

            ;; Decode endpoint
            (('GET . "/api/v1/saywhere/decode")
             (handle-decode request))

            ;; Batch endpoint
            (('POST . "/api/v1/saywhere/batch")
             (handle-batch request body))

            ;; Wordlist endpoint
            (('GET . "/api/v1/saywhere/wordlist")
             (handle-wordlist request))

            ;; Health check
            (('GET . "/health")
             (values
              (build-response #:code 200 #:headers '((content-type . (application/json))))
              (scm->json-string '(("status" . "ok")))))

            ;; Web application root
            (('GET . "/")
             (serve-static-file request "web/index.html" 'text/html))

            ;; Static files from web directory
            (('GET . path)
             (cond
              ((string-prefix? "/js/" path)
               (serve-static-file request (string-append "web" path) 'application/javascript))
              ((string-prefix? "/css/" path)
               (serve-static-file request (string-append "web" path) 'text/css))
              ((string-prefix? "/data/" path)
               (serve-static-file request (string-append "." path) 'application/json))
              ((string-prefix? "/api/" path)
               ;; Show API info page for unmatched API routes
               (handle-info-page request))
              (else
               ;; All other routes serve the web app (for client-side routing)
               (serve-static-file request "web/index.html" 'text/html))))

            ;; Catch-all for non-GET requests
            (_
             (handle-info-page request)))))))

;;; ============================================================
;;; Server Startup
;;; ============================================================

(define* (start-server #:key (port 8000) (host "127.0.0.1"))
  "Start the SayWhere RESTful API server"
  (format #t "~%╔═══════════════════════════════════════════════════════╗~%")
  (format #t "║          SayWhere RESTful API Server v~a          ║~%" *api-version*)
  (format #t "╚═══════════════════════════════════════════════════════╝~%~%")
  (format #t "Server:    http://~a:~a~%" host port)
  (format #t "API Root:  http://~a:~a/api/v1/saywhere/~%~%" host port)

  (format #t "Loading wordlist...~%")
  (get-default-wordlist)
  (format #t "✓ Wordlist loaded successfully~%~%")

  (format #t "Available endpoints:~%")
  (format #t "  GET  /api/v1/saywhere/           API discovery~%")
  (format #t "  GET  /api/v1/saywhere/encode     Coordinates → Words~%")
  (format #t "  GET  /api/v1/saywhere/decode     Words → Coordinates~%")
  (format #t "  POST /api/v1/saywhere/batch      Batch operations~%")
  (format #t "  GET  /api/v1/saywhere/wordlist   Wordlist metadata~%")
  (format #t "  GET  /health                     Health check~%~%")

  (format #t "Rate limit: ~a requests/minute~%~%" *rate-limit-requests*)
  (format #t "Starting server...~%~%")

  (run-server handle-request 'http `(#:host ,host #:port ,port)))
