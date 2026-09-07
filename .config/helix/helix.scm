;; helix.scm — loaded first; every `provide`d function becomes a typed :command.
(require (prefix-in editor. "helix/editor.scm"))
(require (prefix-in cmd. "helix/commands.scm"))
(require (prefix-in static. "helix/static.scm"))
(require (prefix-in misc. "helix/misc.scm"))
(require (prefix-in ts. "helix/treesitter.scm"))
(require "helix/ext.scm") ; brings in eval-buffer / evalp
(require "req.scm")

;; Re-provide the eval helpers so they become :commands (ext.scm exports them,
;; but only what THIS file provides is registered as a typed command).
(provide shell git-add open-hx-scm open-init-scm eval-buffer evalp eval-selection

  show-ghost
  show-keymap-ghost
  clear-ghost)

(define (current-path)
  (let* ([focus (editor.editor-focus)]
         [focus-doc-id (editor.editor->doc-id focus)])
    (editor.editor-document->path focus-doc-id)))

;;@doc
;; Evaluate the current selection in Helix's embedded Steel runtime.
(define (eval-selection)
  (misc.set-status! (eval-string (static.current-highlighted-text!))))

;;@doc
;; Run a shell command; % is replaced with the current file path.
(define (shell . args)
  (cmd.run-shell-command
    (string-join
      (map (lambda (x) (if (equal? x "%") (current-path) x)) args)
      " ")))

;
; ;;@doc
; ;; git add the current file
(define (git-add)
  (shell "git" "add" "%"))
;
(define (git-blame)
  (let ([line (number->string (+ 1 (static.get-current-line-number)))])
    (shell "git" "blame" "-L" (string-append line "," line) "%")))

(provide git-blame)
;
; (misc.set-status! (git-blame))
;
; ;;@doc
; ;; Open helix.scm
(define (open-hx-scm)
  (cmd.open static.get-helix-scm-path))
;
; ;;@doc
; ;; Open init.scm
(define (open-init-scm)
  (cmd.open static.get-init-scm-path))
;
(define (copy-filepath)
  (cmd.clipboard-yank (current-path)))
;
; ;;@doc
; ;; Report the length of the current selection.
; (define (get-sexp-or-selection)
; (misc.set-status!
;
;     ; (string-join
;     ; '("the text selected is"
;
;     ; (static.current-highlighted-text!)
;     ; "lol"
;     ; )
;     (string-length (static.current-highlighted-text!))))
;
; ; )
;
; (provide get-sexp-or-selection)
;
(define *ghost* #f)
;
; ;;@doc
; ;; Remove ghost text previously added by show-ghost.
(define (clear-ghost)
  (when *ghost*
    (misc.remove-inlay-hint (car *ghost*) (cdr *ghost*))
    (set! *ghost* #f)))
;
; ;;@doc
; ;; Show ghost text at the cursor.
(define (show-ghost [text "  ghost text"])
  (clear-ghost)
  (let ([position (misc.cursor-position)])
    (misc.add-inlay-hint position text)
    (set! *ghost* (cons position text))))
;
; ;;@doc
; ;; Show the keymap's example ghost text at the cursor.
(define (show-keymap-ghost)
  (show-ghost "  hello from the keymap"))

;
