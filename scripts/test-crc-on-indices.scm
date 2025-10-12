#!/usr/bin/env -S guile -L . -e main -s
!#
;;; test-crc-on-indices.scm --- Test CRC-8 over word indices instead of strings

(use-modules (ice-9 format)
             (ice-9 rdelim)
             (srfi srfi-8)
             (rnrs bytevectors))

;; CRC-8-CCITT table
(define *crc8-table*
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

(define (crc8-update crc byte)
  (vector-ref *crc8-table* (logxor crc byte)))

(define (crc8-bytes-init bv init)
  (let ((len (bytevector-length bv)))
    (let loop ((i 0) (crc init))
      (if (>= i len)
          crc
          (loop (+ i 1)
                (crc8-update crc (bytevector-u8-ref bv i)))))))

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

;; Create word->index map
(define (create-word-index-map wordlist)
  (let ((map (make-hash-table)))
    (do ((i 0 (+ i 1)))
        ((>= i (vector-length wordlist)) map)
      (hash-set! map (vector-ref wordlist i) i))))

;; Strategy 1: CRC over string (current)
(define (checksum-string words)
  (let* ((phrase (string-join words "."))
         (bytes (string->utf8 phrase))
         (crc (crc8-bytes-init bytes 255)))
    (modulo crc 32)))

;; Strategy 2: CRC over indices (16-bit big-endian)
(define (checksum-indices-be words word-map)
  (let* ((indices (map (lambda (w) (hash-ref word-map w)) words))
         (num-bytes (* 2 (length indices)))  ; 2 bytes per index
         (bytes (make-bytevector num-bytes)))
    ;; Pack indices as 16-bit big-endian
    (let loop ((i 0) (idxs indices))
      (unless (null? idxs)
        (let ((idx (car idxs)))
          (bytevector-u8-set! bytes (* i 2) (ash idx -8))      ; High byte
          (bytevector-u8-set! bytes (+ (* i 2) 1) (logand idx 255))  ; Low byte
          (loop (+ i 1) (cdr idxs)))))
    (let ((crc (crc8-bytes-init bytes 255)))
      (modulo crc 32))))

;; Strategy 3: CRC over indices (11-bit packed)
(define (checksum-indices-packed words word-map)
  (let* ((indices (map (lambda (w) (hash-ref word-map w)) words))
         ;; Pack 11-bit indices efficiently
         (num-bits (* 11 (length indices)))
         (num-bytes (ceiling (/ num-bits 8)))
         (bytes (make-bytevector num-bytes 0)))
    ;; Pack 11-bit values
    (let loop ((bit-pos 0) (idxs indices))
      (unless (null? idxs)
        (let ((idx (car idxs)))
          ;; Write 11 bits starting at bit-pos
          (do ((b 0 (+ b 1)))
              ((>= b 11))
            (let* ((bit-val (logand (ash idx (- b 10)) 1))
                   (byte-idx (quotient (+ bit-pos b) 8))
                   (bit-in-byte (modulo (+ bit-pos b) 8))
                   (old-byte (bytevector-u8-ref bytes byte-idx)))
              (bytevector-u8-set! bytes byte-idx
                                 (logior old-byte (ash bit-val (- 7 bit-in-byte))))))
          (loop (+ bit-pos 11) (cdr idxs)))))
    (let ((crc (crc8-bytes-init bytes 255)))
      (modulo crc 32))))

;; Test distribution
(define (test-strategy name compute-func wordlist word-map sample-size)
  (let ((distribution (make-vector 32 0))
        (total 0))
    (do ((i 0 (+ i 1)))
        ((>= i (quotient sample-size 3)))
      (let* ((w (vector-ref wordlist (random (vector-length wordlist))))
             (idx (compute-func (list w) word-map)))
        (vector-set! distribution idx (+ 1 (vector-ref distribution idx)))
        (set! total (+ total 1))))
    (do ((i 0 (+ i 1)))
        ((>= i (quotient sample-size 3)))
      (let* ((w1 (vector-ref wordlist (random (vector-length wordlist))))
             (w2 (vector-ref wordlist (random (vector-length wordlist))))
             (idx (compute-func (list w1 w2) word-map)))
        (vector-set! distribution idx (+ 1 (vector-ref distribution idx)))
        (set! total (+ total 1))))
    (do ((i 0 (+ i 1)))
        ((>= i (quotient sample-size 3)))
      (let* ((w1 (vector-ref wordlist (random (vector-length wordlist))))
             (w2 (vector-ref wordlist (random (vector-length wordlist))))
             (w3 (vector-ref wordlist (random (vector-length wordlist))))
             (idx (compute-func (list w1 w2 w3) word-map)))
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

(define (main args)
  (format #t "=== Testing CRC-8 over Word Indices vs Strings ===~%~%")
  (let ((sample-size 150000)
        (wordlist (load-bip39-wordlist))
        (word-map (create-word-index-map (load-bip39-wordlist))))
    (format #t "~50a ~12a ~12a~%"
            "Strategy" "Chi-Square" "Std Dev")
    (format #t "~a~%" (make-string 80 #\-))

    (format #t "Testing CRC-8 over string (current)...~%")
    (receive (chi-sq std-dev)
        (test-strategy "String" (lambda (words map) (checksum-string words)) wordlist word-map sample-size)
      (format #t "~50a ~12,2f ~12,2f~%~%" "CRC-8 over string (current)" chi-sq std-dev))

    (format #t "Testing CRC-8 over indices (16-bit BE)...~%")
    (receive (chi-sq std-dev)
        (test-strategy "Indices-BE" checksum-indices-be wordlist word-map sample-size)
      (format #t "~50a ~12,2f ~12,2f~%~%" "CRC-8 over indices (16-bit BE)" chi-sq std-dev))

    (format #t "Testing CRC-8 over indices (11-bit packed)...~%")
    (receive (chi-sq std-dev)
        (test-strategy "Indices-Packed" checksum-indices-packed wordlist word-map sample-size)
      (format #t "~50a ~12,2f ~12,2f~%~%" "CRC-8 over indices (11-bit packed)" chi-sq std-dev))

    (format #t "~%Target: Chi-square < 44.3 for uniform distribution~%")
    (format #t "Lower is better. Ideal uniform: χ² ≈ 31~%")))
