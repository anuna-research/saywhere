;;; tests/test-wordlist.scm --- Tests for wordlist functionality  
;;; Copyright (C) 2025 SayWhere Contributors

(use-modules (srfi srfi-64)  ; testing framework
             (rnrs bytevectors)
             (saywhere sha256)
             (saywhere wordlist))

;;; Test suite for wordlist functionality
(test-begin "wordlist")

;;; Test wordlist data structure
(test-group "wordlist-structure"
  (test-assert "create wordlist"
    (let ((words (list->vector (map (lambda (i) (format #f "word~3,'0d" i)) 
                                   (iota 10000)))))
      (let ((wordlist (make-wordlist "1.0.0" "en" "Test wordlist" "2025-10-10" 
                                   10000 words (create-word-index-map words))))
        (and (wordlist? wordlist)
             (string=? (wordlist-version wordlist) "1.0.0")
             (string=? (wordlist-language wordlist) "en")
             (= (wordlist-word-count wordlist) 10000)))))
  
  (test-assert "word lookup by index"
    (let ((words (list->vector '("apple" "banana" "cherry"))))
      (let ((wordlist (make-wordlist "1.0.0" "en" "Test" "2025-10-10" 
                                   3 words (create-word-index-map words))))
        (and (string=? (wordlist-index->word wordlist 0) "apple")
             (string=? (wordlist-index->word wordlist 1) "banana")
             (string=? (wordlist-index->word wordlist 2) "cherry")))))
  
  (test-assert "word lookup by name"
    (let ((words (list->vector '("apple" "banana" "cherry"))))
      (let ((wordlist (make-wordlist "1.0.0" "en" "Test" "2025-10-10"
                                   3 words (create-word-index-map words))))
        (and (= (wordlist-word->index wordlist "apple") 0)
             (= (wordlist-word->index wordlist "banana") 1)
             (= (wordlist-word->index wordlist "cherry") 2)
             (not (wordlist-word->index wordlist "notfound"))))))
  
  (test-error "word index out of range"
    (let ((words (list->vector '("apple" "banana" "cherry"))))
      (let ((wordlist (make-wordlist "1.0.0" "en" "Test" "2025-10-10"
                                   3 words (create-word-index-map words))))
        (wordlist-index->word wordlist 10)))))

;;; Test word validation
(test-group "word-validation"
  (test-error "word too short"
    (validate-word "ab"))
  
  (test-error "word too long"
    (validate-word "thiswordiswaytoolongtobevalid"))
  
  (test-error "word with uppercase"
    (validate-word "Apple"))
  
  (test-error "word with numbers"
    (validate-word "word123"))
  
  (test-error "word with special characters"
    (validate-word "word-test"))
  
  (test-assert "valid word"
    (validate-word "apple")))

;;; Test wordlist validation
(test-group "wordlist-validation"
  (test-error "wordlist wrong size"
    (let ((words (list->vector '("apple" "banana" "cherry"))))
      (let ((wordlist (make-wordlist "1.0.0" "en" "Test" "2025-10-10"
                                   3 words (create-word-index-map words))))
        (validate-wordlist wordlist))))
  
  (test-error "wordlist with invalid word"
    (let ((words (list->vector (append '("ab") ; too short
                                      (map (lambda (i) (format #f "word~3,'0d" i))
                                           (iota 9999))))))
      (let ((wordlist (make-wordlist "1.0.0" "en" "Test" "2025-10-10"
                                   10000 words (create-word-index-map words))))
        (validate-wordlist wordlist))))
  
  (test-error "wordlist with duplicates"
    (let ((words (list->vector (append '("apple" "apple") ; duplicate
                                      (map (lambda (i) (format #f "word~3,'0d" i))
                                           (iota 9998))))))
      (let ((wordlist (make-wordlist "1.0.0" "en" "Test" "2025-10-10"
                                   10000 words (create-word-index-map words))))
        (validate-wordlist wordlist)))))

;;; SHA-256 primitive (FIPS 180-4 test vectors)
(test-group "sha256"
  (test-equal "empty message"
    "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
    (sha256-hex (string->utf8 "")))

  (test-equal "abc"
    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    (sha256-hex (string->utf8 "abc")))

  (test-equal "two-block message"
    "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
    (sha256-hex (string->utf8
                 "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"))))

;;; Canonical-serialization digest (spec "Canonical Wordlist and Integrity")
(test-group "wordlist-digest"
  (test-equal "loaded wordlist matches the pinned canonical digest"
    *canonical-en-sha256*
    (wordlist-canonical-digest (get-default-wordlist)))

  ;; One wrong word must be a fatal digest mismatch even though the list
  ;; still has 2048 unique, well-formed words. (Explicit catch rather than
  ;; test-error: this srfi-64's test-error never matches, see other groups.)
  (test-assert "tampered wordlist is rejected"
    (let ((words (vector-copy (wordlist-words (get-default-wordlist)))))
      (vector-set! words 814 "grapes")
      (catch #t
        (lambda ()
          (validate-wordlist
           (make-wordlist "1.0.0" "en" "tampered" "2025-10-10" 2048 words
                          (create-word-index-map words)))
          #f)
        (lambda args #t))))

  ;; Reordering changes coordinates, so it must fail the same way.
  (test-assert "reordered wordlist is rejected"
    (let* ((words (vector-copy (wordlist-words (get-default-wordlist))))
           (w0 (vector-ref words 0)))
      (vector-set! words 0 (vector-ref words 1))
      (vector-set! words 1 w0)
      (catch #t
        (lambda ()
          (validate-wordlist
           (make-wordlist "1.0.0" "en" "reordered" "2025-10-10" 2048 words
                          (create-word-index-map words)))
          #f)
        (lambda args #t)))))

;;; Test file I/O (these will be implemented after creating the actual wordlist file)
(test-group "file-io"
  (test-skip "load wordlist from JSON file")
  (test-skip "save wordlist to JSON file")
  (test-skip "roundtrip save and load"))

(test-end "wordlist")
