;;; saywhere.scm --- SayWhere main module
;;; Copyright (C) 2025 SayWhere Contributors
;;;
;;; This program is free software: you can redistribute it and/or modify
;;; it under the terms of the GNU General Public License as published by
;;; the Free Software Foundation, either version 3 of the License, or
;;; (at your option) any later version.

(define-module (saywhere))

;; Re-export main functionality from submodules
(use-modules (saywhere core)
             (saywhere wordlist)
             (saywhere geohash))

(re-export encode-coordinates
           decode-words
           load-wordlist
           validate-phrase)
