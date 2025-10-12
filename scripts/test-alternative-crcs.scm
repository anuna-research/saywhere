#!/usr/bin/env -S guile -L . -e main -s
!#
;;; test-alternative-crcs.scm --- Test different CRC configurations

(use-modules (ice-9 format)
             (ice-9 rdelim)
             (srfi srfi-8)
             (rnrs bytevectors))

;; CRC-8-CCITT (polynomial 0x07, what we're using)
(define *crc8-ccitt-table*
  '#(0 7 14 9 28 27 18 21 56 63 54 49 36 35 42 45
     112 119 126 121 108 107 98 101 72 79 70 65 84 83 90 93
     224 231 238 233 252 251 242 245 216 223 214 209 196 195 202 205
     144 151 158 153 140 139 130 133 168 175 166 161 180 179 186 189
     199 192 201 206 219 220 213 210 255 248 241 246 227 228 237 234
     183 176 185 190 171 172 165 162 143 136 129 134 147 148 157 154
     39 32 41 46 59 60 53 50 31 24 17 22 3 4 13 10
     87 80 89 94 75 76 69 66 111 104 97 102 115 116 125 122
     137 142 135 128 149 146 155 156 177 182 191 184 173 170 163 164
     249 254 247 240 229 226 235 236 193 198 207 200 221 218 211 212
     105 110 103 96 117 114 123 124 81 86 95 88 77 74 67 68
     25 30 23 16 5 2 11 12 33 38 47 40 61 58 51 52
     78 73 64 71 82 85 92 91 118 113 120 127 106 109 100 99
     62 57 48 55 34 37 44 43 6 1 8 15 26 29 20 19
     174 169 160 167 178 181 188 187 150 145 152 159 138 141 132 131
     222 217 208 215 194 197 204 203 230 225 232 239 250 253 244 243))

;; CRC-8-MAXIM/Dallas (polynomial 0x31)
(define *crc8-maxim-table*
  '#(0 94 188 226 97 63 221 131 194 156 126 32 163 253 31 65
     157 195 33 127 252 162 64 30 95 1 227 189 62 96 130 220
     35 125 159 193 66 28 254 160 225 191 93 3 128 222 60 98
     190 224 2 92 223 129 99 61 124 34 192 158 29 67 161 255
     70 24 250 164 39 121 155 197 132 218 56 102 229 187 89 7
     219 133 103 57 186 228 6 88 25 71 165 251 120 38 196 154
     101 59 217 135 4 90 184 230 167 249 27 69 198 152 122 36
     248 166 68 26 153 199 37 123 58 100 134 216 91 5 231 185
     140 210 48 110 237 179 81 15 78 16 242 172 47 113 147 205
     17 79 173 243 112 46 204 146 211 141 111 49 178 236 14 80
     175 241 19 77 206 144 114 44 109 51 209 143 12 82 176 238
     50 108 142 208 83 13 239 177 240 174 76 18 145 207 45 115
     202 148 118 40 171 245 23 73 8 86 180 234 105 55 213 139
     87 9 235 181 54 104 138 212 149 203 41 119 244 170 72 22
     233 183 85 11 136 214 52 106 43 117 151 201 74 20 246 168
     116 42 200 150 21 75 169 247 182 232 10 84 215 137 107 53))

;; Simple checksum function
(define (crc8-compute table bytes init)
  (let ((len (bytevector-length bytes)))
    (let loop ((i 0) (crc init))
      (if (>= i len)
          crc
          (loop (+ i 1)
                (vector-ref table (logxor crc (bytevector-u8-ref bytes i))))))))

;; Load wordlist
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

;; Test different CRC strategies
(define (test-strategy name compute-func wordlist sample-size)
  (let ((distribution (make-vector 32 0))
        (total 0))
    (do ((i 0 (+ i 1)))
        ((>= i (quotient sample-size 3)))
      (let* ((w (vector-ref wordlist (random (vector-length wordlist))))
             (idx (compute-func (list w))))
        (vector-set! distribution idx (+ 1 (vector-ref distribution idx)))
        (set! total (+ total 1))))
    (do ((i 0 (+ i 1)))
        ((>= i (quotient sample-size 3)))
      (let* ((w1 (vector-ref wordlist (random (vector-length wordlist))))
             (w2 (vector-ref wordlist (random (vector-length wordlist))))
             (idx (compute-func (list w1 w2))))
        (vector-set! distribution idx (+ 1 (vector-ref distribution idx)))
        (set! total (+ total 1))))
    (do ((i 0 (+ i 1)))
        ((>= i (quotient sample-size 3)))
      (let* ((w1 (vector-ref wordlist (random (vector-length wordlist))))
             (w2 (vector-ref wordlist (random (vector-length wordlist))))
             (w3 (vector-ref wordlist (random (vector-length wordlist))))
             (idx (compute-func (list w1 w2 w3))))
        (vector-set! distribution idx (+ 1 (vector-ref distribution idx)))
        (set! total (+ total 1))))
    (let* ((expected (/ total 32.0))
           (chi-square (apply + (map (lambda (count)
                                      (/ (expt (- count expected) 2) expected))
                                    (vector->list distribution))))
           (variance (/ (apply + (map (lambda (count)
                                       (expt (- count expected) 2))
                                     (vector->list distribution)))
                       32))
           (std-dev (sqrt variance)))
      (values chi-square std-dev))))

;; Different strategies
(define (strategy-ccitt-mod32-with-dots words)
  (let* ((phrase (string-join words "."))
         (bytes (string->utf8 phrase))
         (crc (crc8-compute *crc8-ccitt-table* bytes 0)))
    (modulo crc 32)))

(define (strategy-ccitt-mod32-no-dots words)
  (let* ((phrase (string-join words ""))  ; No separators
         (bytes (string->utf8 phrase))
         (crc (crc8-compute *crc8-ccitt-table* bytes 0)))
    (modulo crc 32)))

(define (strategy-ccitt-low5bits-with-dots words)
  (let* ((phrase (string-join words "."))
         (bytes (string->utf8 phrase))
         (crc (crc8-compute *crc8-ccitt-table* bytes 0)))
    (logand crc #x1F)))  ; Take low 5 bits directly

(define (strategy-maxim-mod32-with-dots words)
  (let* ((phrase (string-join words "."))
         (bytes (string->utf8 phrase))
         (crc (crc8-compute *crc8-maxim-table* bytes 0)))
    (modulo crc 32)))

(define (strategy-ccitt-init-ff words)
  (let* ((phrase (string-join words "."))
         (bytes (string->utf8 phrase))
         (crc (crc8-compute *crc8-ccitt-table* bytes 255)))  ; Init with 0xFF
    (modulo crc 32)))

(define (strategy-ccitt-xor-fold words)
  (let* ((phrase (string-join words "."))
         (bytes (string->utf8 phrase))
         (crc (crc8-compute *crc8-ccitt-table* bytes 0))
         ;; XOR-fold: XOR high 3 bits with low 5 bits
         (folded (logxor (logand crc #x1F) (ash crc -5))))
    folded))

(define (main args)
  (format #t "=== Testing Alternative CRC Strategies ===~%~%")
  (let ((sample-size 150000)
        (wordlist (load-bip39-wordlist)))
    (format #t "~50a ~12a ~12a~%"
            "Strategy" "Chi-Square" "Std Dev")
    (format #t "~a~%" (make-string 80 #\-))

    (let ((strategies
           (list
            (cons "CRC-8-CCITT with dots, MOD 32" strategy-ccitt-mod32-with-dots)
            (cons "CRC-8-CCITT no dots, MOD 32" strategy-ccitt-mod32-no-dots)
            (cons "CRC-8-CCITT with dots, AND 0x1F" strategy-ccitt-low5bits-with-dots)
            (cons "CRC-8-MAXIM with dots, MOD 32" strategy-maxim-mod32-with-dots)
            (cons "CRC-8-CCITT init 0xFF, MOD 32" strategy-ccitt-init-ff)
            (cons "CRC-8-CCITT with dots, XOR-fold" strategy-ccitt-xor-fold))))

      (for-each (lambda (strat-pair)
                 (let ((name (car strat-pair))
                       (func (cdr strat-pair)))
                   (format #t "Testing ~a...~%" name)
                   (receive (chi-sq std-dev)
                       (test-strategy name func wordlist sample-size)
                     (format #t "~50a ~12,2f ~12,2f~%~%"
                             name chi-sq std-dev))))
               strategies))

    (format #t "Target: Chi-square < 44.3 for uniform distribution~%")))
