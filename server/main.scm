#!/usr/bin/env guile
!#
;;; server/main.scm --- SayWhere server entry point

(add-to-load-path ".")

(use-modules (server web)
             (ice-9 getopt-long))

(define option-spec
  '((port (single-char #\p) (value #t))
    (host (single-char #\h) (value #t))
    (help (single-char #\?) (value #f))))

(define (show-help)
  (display "SayWhere API Server\n")
  (display "Usage: guile server/main.scm [options]\n")
  (display "Options:\n")
  (display "  -p, --port PORT    Server port (default: 8000)\n")
  (display "  -h, --host HOST    Server host (default: 127.0.0.1)\n")
  (display "  -?, --help         Show this help\n"))

(let* ((options (getopt-long (command-line) option-spec))
       (help? (option-ref options 'help #f))
       ;; Read from env vars first, then CLI args, then defaults
       (env-port (getenv "PORT"))
       (env-host (getenv "HOST"))
       (port (string->number
              (option-ref options 'port
                         (or env-port "8000"))))
       (host (option-ref options 'host
                        (or env-host "127.0.0.1"))))

  (if help?
      (show-help)
      (start-server #:port port #:host host)))
