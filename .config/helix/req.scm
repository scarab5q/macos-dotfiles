(require-builtin steel/process)
(require-builtin steel/json)
(require "steel/result")

(provide http-get http-get-json http-post-json)

(define (curl args)
  (let* ([proc (~> (command "curl" (append (list "-fsSL" "--max-time" "10") args))
                with-stdout-piped
                with-stderr-piped
                spawn-process
                unwrap-ok)]
         [stdout (read-port-to-string (child-stdout proc))]
         [stderr (read-port-to-string (child-stderr proc))]
         [status (unwrap-ok (wait proc))])
    (if (= status 0)
      stdout
      (error! (string-append "curl failed: " stderr)))))

(define (http-get url)
  (curl (list url)))

(define (http-get-json url)
  (string->jsexpr (http-get url)))

(define (http-post-json url payload)
  (curl (list "-X" "POST"
         "-H"
         "Content-Type: application/json"
         "-d"
         (value->jsexpr-string payload)
         url)))
