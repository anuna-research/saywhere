;;; server/web.scm --- SayWhere web server
;;; Copyright (C) 2025 SayWhere Contributors

(define-module (server web)
  #:use-module (web server)
  #:use-module (web request)
  #:use-module (web response)
  #:use-module (web uri)
  #:use-module (ice-9 format)
  #:use-module (ice-9 textual-ports)
  #:use-module (ice-9 exceptions)
  #:use-module (srfi srfi-1)
  #:use-module (saywhere core)
  #:use-module (saywhere wordlist)
  #:export (start-server))

;;; JSON response helpers
(define (json-response data)
  "Create JSON response"
  (values (build-response 
           #:code 200
           #:headers '((content-type . (application/json))))
          (format #f "~a" data)))

(define (json-error code message)
  "Create JSON error response"
  (values (build-response 
           #:code code
           #:headers '((content-type . (application/json))))
          (format #f "{\"success\": false, \"error\": {\"message\": \"~a\"}}" message)))

(define (parse-json-request body)
  "Simple JSON parsing for request body"
  ;; This is a very simple JSON parser for demonstration
  ;; In production, use a proper JSON library
  (let ((str (if (string? body) body (utf8->string body))))
    (cond
     ((string-contains str "latitude")
      (let ((lat-start (+ (string-index str #\:) 1))
            (lat-end (string-index str #\,)))
        (if (and lat-start lat-end)
            `((latitude . ,(string->number (string-trim-both (substring str lat-start lat-end)))))
            '())))
     (else '()))))

;;; Route handlers
(define (handle-encode request body)
  "Handle POST /api/v1/saywhere/encode"
  (guard (ex
          (else (json-error 400 "Invalid request")))
    (let ((params (parse-json-request body)))
      (let ((lat (assoc-ref params 'latitude))
            (lon (assoc-ref params 'longitude)))
        (if (and lat lon)
            (let ((result (encode-coordinates lat lon)))
              (json-response 
               (format #f "{\"success\": true, \"data\": {\"words\": \"~a\", \"coordinates\": {\"latitude\": ~a, \"longitude\": ~a}}}"
                       (encode-result-phrase result) lat lon)))
            (json-error 400 "Missing latitude or longitude"))))))

(define (handle-decode request body)
  "Handle POST /api/v1/saywhere/decode"
  (guard (ex
          (else (json-error 400 "Invalid request")))
    (let ((params (parse-json-request body)))
      (let ((words (assoc-ref params 'words)))
        (if words
            (let ((result (decode-words words)))
              (let ((coords (decode-result-coordinates result)))
                (json-response 
                 (format #f "{\"success\": true, \"data\": {\"coordinates\": {\"latitude\": ~a, \"longitude\": ~a}}}"
                         (coordinates-latitude coords)
                         (coordinates-longitude coords)))))
            (json-error 400 "Missing words parameter"))))))

(define (handle-wordlist request)
  "Handle GET /api/v1/saywhere/wordlist"
  (json-response 
   "{\"success\": true, \"data\": {\"wordlists\": [{\"language\": \"en\", \"version\": \"1.0.0\", \"wordCount\": 2050}]}}"))

(define (handle-options request)
  "Handle OPTIONS requests for CORS"
  (values (build-response 
           #:code 200
           #:headers '((access-control-allow-origin . "*")
                      (access-control-allow-methods . "GET, POST, OPTIONS")
                      (access-control-allow-headers . "Content-Type")))
          ""))

;;; Main request handler
(define (handle-request request body)
  "Main HTTP request handler"
  (let ((path (uri-path (request-uri request)))
        (method (request-method request)))
    
    (format #t "~a ~a~%" method path)
    
    (cond
     ;; CORS preflight
     ((eq? method 'OPTIONS)
      (handle-options request))
     
     ;; Encode endpoint
     ((and (eq? method 'POST) (string=? path "/api/v1/saywhere/encode"))
      (handle-encode request body))
     
     ;; Decode endpoint  
     ((and (eq? method 'POST) (string=? path "/api/v1/saywhere/decode"))
      (handle-decode request body))
     
     ;; Wordlist endpoint
     ((and (eq? method 'GET) (string=? path "/api/v1/saywhere/wordlist"))
      (handle-wordlist request))
     
     ;; Health check
     ((and (eq? method 'GET) (string=? path "/health"))
      (json-response "{\"status\": \"ok\"}"))
     
     ;; Not found
     (else
      (json-error 404 "Not found")))))

;;; Server startup
(define* (start-server #:key (port 8000) (host "127.0.0.1"))
  "Start the SayWhere web server"
  (format #t "Starting SayWhere server on ~a:~a~%" host port)
  (format #t "Loading wordlist...~%")
  
  ;; Preload wordlist
  (get-default-wordlist)
  (format #t "Wordlist loaded successfully~%")
  
  (format #t "API endpoints:~%")
  (format #t "  POST /api/v1/saywhere/encode~%")
  (format #t "  POST /api/v1/saywhere/decode~%") 
  (format #t "  GET  /api/v1/saywhere/wordlist~%")
  (format #t "  GET  /health~%")
  
  (run-server handle-request 'http `(#:host ,host #:port ,port)))
