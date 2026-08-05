;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!


;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets. It is optional.
;; (setq user-full-name "John Doe"
;;       user-mail-address "john@doe.com")

;; Doom exposes five (optional) variables for controlling fonts in Doom:
;;
;; - `doom-font' -- the primary font to use
;; - `doom-variable-pitch-font' -- a non-monospace font (where applicable)
;; - `doom-big-font' -- used for `doom-big-font-mode'; use this for
;;   presentations or streaming.
;; - `doom-symbol-font' -- for symbols
;; - `doom-serif-font' -- for the `fixed-pitch-serif' face
;;
;; See 'C-h v doom-font' for documentation and more examples of what they
;; accept. For example:
;;
;;(setq doom-font (font-spec :family "Fira Code" :size 12 :weight 'semi-light)
;;      doom-variable-pitch-font (font-spec :family "Fira Sans" :size 13))
;;
;; If you or Emacs can't find your font, use 'M-x describe-font' to look them
;; up, `M-x eval-region' to execute elisp code, and 'M-x doom/reload-font' to
;; refresh your font settings. If Emacs still can't find your font, it likely
;; wasn't installed correctly. Font issues are rarely Doom issues!

;; There are two ways to load a theme. Both assume the theme is installed and
;; available. You can either set `doom-theme' or manually load a theme with the
;; `load-theme' function. This is the default:
(setq doom-theme 'doom-one)

;; This determines the style of line numbers in effect. If set to `nil', line
;; numbers are disabled. For relative line numbers, set this to `relative'.
(setq display-line-numbers-type t)

;; If you use `org' and don't want your org files in the default location below,
;; change `org-directory'. It must be set before org loads!
(setq org-directory "~/org/")

;; Native macOS fullscreen/display-change handling has been noisy on macOS 26
;; with Emacs 30.2 and can make the GUI look hung after maximize/display events.
(when (eq system-type 'darwin)
  (setq ns-use-native-fullscreen nil
        ns-use-fullscreen-animation nil))

;; Load private, machine-local helpers from outside the public dotfiles repo.
(defconst jack/doom-local-dir (expand-file-name "~/.local/share/doom-local/")
  "Machine-local Doom helper directory.")

(load "server")
(unless (server-running-p) (server-start))

(when (file-directory-p jack/doom-local-dir)
  (add-to-list 'load-path jack/doom-local-dir)
  (require 'tms-req nil t))

(defun jack/open-doom-local ()
  "Browse machine-local Doom helpers."
  (interactive)
  (unless (file-directory-p jack/doom-local-dir)
    (user-error "Local Doom helper directory doesn't exist (%s)"
                (abbreviate-file-name jack/doom-local-dir)))
  (doom-project-browse jack/doom-local-dir))

(map! :leader
      (:prefix ("f" . "file")
       :desc "Browse local Doom helpers" "L" #'jack/open-doom-local))

;; Avoid persisting/restoring serialized GUI window state. Recent autosaves
;; captured pixel-sized fullscreen layouts and produced Doom/Flycheck errors.
(after! persp-mode
  (setq persp-auto-save-opt 0))


;; Whenever you reconfigure a package, make sure to wrap your config in an
;; `with-eval-after-load' block, otherwise Doom's defaults may override your
;; settings. E.g.
;;
;;   (with-eval-after-load 'PACKAGE
;;     (setq x y))
;;
;; The exceptions to this rule:
;;
;;   - Setting file/directory variables (like `org-directory')
;;   - Setting variables which explicitly tell you to set them before their
;;     package is loaded (see 'C-h v VARIABLE' to look them up).
;;   - Setting doom variables (which start with 'doom-' or '+').
;;
;; Here are some additional functions/macros that will help you configure Doom.
;;
;; - `load!' for loading external *.el files relative to this one
;; - `add-load-path!' for adding directories to the `load-path', relative to
;;   this file. Emacs searches the `load-path' when you load packages with
;;   `require' or `use-package'.
;; - `map!' for binding new keys
;;
;; To get information about any of these functions/macros, move the cursor over
;; the highlighted symbol at press 'K' (non-evil users must press 'C-c c k').
;; This will open documentation for it, including demos of how they are used.
;; Alternatively, use `C-h o' to look up a symbol (functions, variables, faces,
;; etc).
;;
;; You can also try 'gd' (or 'C-c c d') to jump to their definition and see how
;; they are implemented.

(require 'subr-x)

(add-to-list 'safe-local-eval-forms
             '(progn (pp-buffer) (indent-buffer)))

(defun jack/project-root ()
  "Return the current project root, or `default-directory'."
  (or (and (fboundp 'doom-project-root) (doom-project-root))
      default-directory))

(after! projectile
  (dolist (file '("pnpm-workspace.yaml"
                  "package.json"
                  "tsconfig.json"
                  "deno.json"
                  ".git"
                  ".jj"))
    (add-to-list 'projectile-project-root-files file)))

(after! lsp-mode
  (setq lsp-file-watch-threshold 20000
        lsp-enable-suggest-server-download nil))

(defun jack/xref-find-definition-or-references-at-mouse (event)
  "Find the clicked identifier, or its references when already at its definition."
  (interactive "e")
  (mouse-set-point event)
  (let* ((backend (xref-find-backend))
         (identifier (xref-backend-identifier-at-point backend))
         (bounds (bounds-of-thing-at-point 'symbol))
         (at-definition
          (and identifier
               bounds
               (seq-some
                (lambda (definition)
                  (let ((marker
                         (xref-location-marker
                          (xref-item-location definition))))
                    (and (eq (current-buffer) (marker-buffer marker))
                         (<= (car bounds) (marker-position marker))
                         (< (marker-position marker) (cdr bounds)))))
                (xref-backend-definitions backend identifier)))))
    (unless identifier
      (user-error "No identifier here"))
    (if at-definition
        (xref-find-references identifier)
      (xref-find-definitions identifier))))

(global-set-key (kbd "s-<mouse-1>")
                #'jack/xref-find-definition-or-references-at-mouse)

(defun jack/eval--read-and-track (reader marker stream)
  "Read from STREAM and update MARKER to the expression start."
  (set-marker marker (point))
  (funcall reader stream))

(defun jack/eval--resignal-at (buffer window marker error-data)
  "Show BUFFER at MARKER in WINDOW, then signal ERROR-DATA again."
  (when (buffer-live-p buffer)
    (if (window-live-p window)
        (progn
          (set-window-buffer window buffer)
          (select-window window))
      (pop-to-buffer buffer))
    (goto-char marker))
  (signal (car error-data) (cdr error-data)))

(defun jack/eval-buffer-jump-to-error (original &rest args)
  "Run ORIGINAL and move to the failing top-level form on error."
  (let* ((buffer (get-buffer (or (car args) (current-buffer))))
         (window (selected-window))
         (marker (with-current-buffer buffer (copy-marker (point-min))))
         (reader (or load-read-function #'read)))
    (condition-case error-data
        (let ((load-read-function
               (apply-partially #'jack/eval--read-and-track reader marker)))
          (apply original args))
      (error
       (jack/eval--resignal-at buffer window marker error-data)))))

(defun jack/eval-region-jump-to-error
    (original start end &optional printflag read-function)
  "Run ORIGINAL and move to the failing top-level form on error."
  (let ((buffer (current-buffer))
        (window (selected-window))
        (marker (copy-marker start)))
    (condition-case error-data
        (funcall original start end printflag
                 (apply-partially #'jack/eval--read-and-track
                                  (or read-function #'read)
                                  marker))
      (error
       (jack/eval--resignal-at buffer window marker error-data)))))

(defun jack/eval-last-sexp-jump-to-error (original &rest args)
  "Run ORIGINAL and move to the evaluated expression on error."
  (let ((buffer (current-buffer))
        (window (selected-window))
        (marker (copy-marker (point))))
    (condition-case error-data
        (progn
          (save-excursion
            (backward-sexp)
            (set-marker marker (point)))
          (let ((eval-expression-debug-on-error nil))
            (apply original args)))
      (error
       (jack/eval--resignal-at buffer window marker error-data)))))

(dolist (advice '((eval-buffer . jack/eval-buffer-jump-to-error)
                  (eval-region . jack/eval-region-jump-to-error)
                  (eval-last-sexp . jack/eval-last-sexp-jump-to-error)))
  (unless (advice-member-p (cdr advice) (car advice))
    (advice-add (car advice) :around (cdr advice))))

(after! treesit
  (setq treesit-extra-load-path (list (expand-file-name "tree-sitter" doom-user-dir)
                                      (expand-file-name "tree-sitter" user-emacs-directory))
        treesit-language-source-alist
        '((bash "https://github.com/tree-sitter/tree-sitter-bash")
          (css "https://github.com/tree-sitter/tree-sitter-css")
          (html "https://github.com/tree-sitter/tree-sitter-html")
          (javascript "https://github.com/tree-sitter/tree-sitter-javascript" "master" "src")
          (jsdoc "https://github.com/tree-sitter/tree-sitter-jsdoc" "master" "src")
          (json "https://github.com/tree-sitter/tree-sitter-json")
          (tsx "https://github.com/tree-sitter/tree-sitter-typescript" "master" "tsx/src")
          (typescript "https://github.com/tree-sitter/tree-sitter-typescript" "master" "typescript/src")
          (toml "https://github.com/tree-sitter-grammars/tree-sitter-toml")
          (yaml "https://github.com/ikatyang/tree-sitter-yaml"))))

(add-to-list 'auto-mode-alist '("\\.toml\\'" . conf-toml-mode))
(when (fboundp 'toml-ts-mode)
  (add-to-list 'auto-mode-alist '("\\.toml\\'" . toml-ts-mode)))

(use-package! nushell-mode
  :mode ("\\.nu\\'" . nushell-mode)
  :interpreter ("nu" . nushell-mode))

(use-package! verb
  :after org
  :config
  (define-key org-mode-map (kbd "C-c C-r") verb-command-map))

(use-package! pgmacs
  :commands (pgmacs pgmacs-open pgmacs-open-string pgmacs-open-uri)
  :init
  ;; PGmacs' background Emacs thread crashed Emacs-arm64-11 on macOS
  ;; when opening the local TMS database. Keep PGmacs available via
  ;; M-x, but force its metadata queries onto the main thread.
  (setq pgmacs-use-worker-thread nil))

(after! sql
  (setq sql-postgres-program (or (executable-find "psql") "psql"))
  (add-hook 'sql-interactive-mode-hook #'toggle-truncate-lines))

(defun jack/sql-postgres-local (database)
  "Open an interactive local PostgreSQL SQLi buffer for DATABASE."
  (interactive "sDatabase: ")
  (let ((sql-product 'postgres)
        (sql-user "postgres")
        (sql-password "postgres")
        (sql-database database)
        (sql-server "localhost")
        (sql-port 5455))
    (sql-postgres)))

(defun jack/sql-arrow-tms ()
  "Open the local Arrow TMS database."
  (interactive)
  (jack/sql-postgres-local "tms"))

(defun jack/sql-arrow-masref ()
  "Open the local Arrow masref database."
  (interactive)
  (jack/sql-postgres-local "masref"))

(defun jack/sql-arrow-dispatch ()
  "Open the local Arrow dispatch database."
  (interactive)
  (jack/sql-postgres-local "dispatch"))

(defun jack/resterm--command (&optional file)
  "Build the resterm command for FILE."
  (string-join
   (delq nil (list "resterm" (when file (shell-quote-argument file))))
   " "))

(defun jack/resterm (&optional file)
  "Open resterm in a Ghostel terminal at the project root.
When FILE is non-nil, open that request file."
  (interactive)
  (let* ((default-directory (jack/project-root))
         (file (or file buffer-file-name))
         (command (jack/resterm--command file))
         (buffer-name (format "*resterm:%s*"
                              (file-name-nondirectory
                               (directory-file-name default-directory)))))
    (if (require 'ghostel-compile nil t)
        (let ((ghostel-compile-buffer-name buffer-name))
          (ghostel-compile command t))
      (compile command))))

(defun jack/resterm-run-current-file ()
  "Run the current .http/.rest file with resterm's headless runner."
  (interactive)
  (unless buffer-file-name
    (user-error "Current buffer is not visiting a file"))
  (let ((default-directory (jack/project-root)))
    (compile (format "resterm run %s" (shell-quote-argument buffer-file-name)))))

(defun jack/linear-load-api-key ()
  "Load the Linear API key from LINEAR_API_KEY or macOS auth-source."
  (require 'auth-source)
  (setq linear-emacs-api-key
        (or (getenv "LINEAR_API_KEY")
            (when-let* ((match (car (auth-source-search :host "api.linear.app"
                                                        :user "apikey"
                                                        :max 1)))
                        (secret (plist-get match :secret)))
              (if (functionp secret) (funcall secret) secret)))))

(use-package! linear-emacs
  :after org
  :commands (linear-emacs-list-issues
             linear-emacs-new-issue
             linear-emacs-enable-org-sync
             linear-emacs-disable-org-sync
             linear-emacs-sync-org-to-linear)
  :init
  (setq linear-emacs-org-file-path (expand-file-name "linear.org" org-directory))
  :config
  (jack/linear-load-api-key)
  (setq linear-emacs-issues-state-mapping
        '(("Todo" . "TODO")
          ("In Progress" . "DOING")
          ("In Review" . "REVIEW")
          ("Blocked" . "HOLD")
          ("Done" . "DONE")))
  (add-hook 'find-file-hook
            (defun jack/linear-enable-org-sync-h ()
              (when (and buffer-file-name
                         (string-equal (file-truename buffer-file-name)
                                       (file-truename linear-emacs-org-file-path)))
                (linear-emacs-enable-org-sync)))))

(use-package! agent-shell
  :commands (agent-shell agent-shell-omp-start)
  :init
  (setq agent-shell-preferred-agent-config 'omp
        agent-shell-session-strategy 'prompt
        agent-shell-display-action
        '((display-buffer-reuse-window display-buffer-in-side-window)
          (side . right)
          (slot . 1)
          (window-width . 0.38)
          (dedicated . t)))
  :config
  (require 'agent-shell-omp)
  (setq agent-shell-omp-acp-command
        (list (or (executable-find "omp") (expand-file-name "~/.bun/bin/omp")) "acp")
        agent-shell-omp-environment
        (agent-shell-make-environment-variables :inherit-env t)))

(use-package! ghostel
  :commands (ghostel ghostel-project ghostel-project-list-buffers)
  :init
  (setq ghostel-shell (list (or (executable-find "nu") "/opt/homebrew/bin/nu")
                            "--login")
        ghostel-macos-login-shell nil
        ghostel-module-directory (expand-file-name "ghostel/" doom-user-dir)
        ghostel-module-auto-install 'download))

;; Needs `:editor evil', which is disabled in favour of `:editor meow'.
;; (use-package! evil-ghostel
;;   :after (ghostel evil)
;;   :hook (ghostel-mode . evil-ghostel-mode))




(defun jack/env-vars--alist ()
  "Return `process-environment' as a sorted alist of (NAME . VALUE)."
  (sort
   (delq nil
         (mapcar (lambda (entry)
                   (when-let* ((index (string-match "=" entry)))
                     (cons (substring entry 0 index)
                           (substring entry (1+ index)))))
                 process-environment))
   (lambda (left right)
     (string< (car left) (car right)))))


(defun jack/env-vars--sensitive-p (name)
  "Return non-nil when NAME probably contains secret material."
  (string-match-p
   (rx (or "TOKEN" "SECRET" "PASSWORD" "PASS" "KEY" "AUTH" "COOKIE" "CREDENTIAL"))
   (upcase name)))

(defun jack/env-vars--display-value (name value)
  "Return a safe display string for environment variable NAME with VALUE."
  (cond
   ((jack/env-vars--sensitive-p name) "<redacted>")
   ((string-empty-p value) "<empty>")
   ((> (length value) 100) (concat (substring value 0 100) "…"))
   (t value)))

(defun jack/env-insert-name ()
  "Pick an environment variable and insert its name at point."
  (interactive)
  (let* ((vars (jack/env-vars--alist))
         (completion-extra-properties
          `(:annotation-function
            ,(lambda (name)
               (when-let* ((value (alist-get name vars nil nil #'string=)))
                 (concat "  " (jack/env-vars--display-value name value))))))
         (name (completing-read "Env var: " (mapcar #'car vars) nil t)))
    (insert name)))

(defun jack/env-insert-shell-reference ()
  "Pick an environment variable and insert it as a shell-style reference."
  (interactive)
  (let* ((vars (jack/env-vars--alist))
         (name (completing-read "Env var: " (mapcar #'car vars) nil t)))
    (insert "${" name "}")))

(defun jack/env-browse ()
  "Open a buffer listing available environment variables.
Sensitive-looking values are redacted."
  (interactive)
  (with-current-buffer (get-buffer-create "*environment-variables*")
    (let ((inhibit-read-only t))
      (erase-buffer)
      (insert (format "%-42s %s\n" "NAME" "VALUE"))
      (insert (make-string 100 ?-) "\n")
      (dolist (pair (jack/env-vars--alist))
        (insert (format "%-42s %s\n"
                        (car pair)
                        (jack/env-vars--display-value (car pair) (cdr pair)))))
      (goto-char (point-min))
      (view-mode 1))
    (pop-to-buffer (current-buffer))))

(defun jack/env-copy-name ()
  "Pick an environment variable and copy its name to the kill ring."
  (interactive)
  (let* ((vars (jack/env-vars--alist))
         (name (completing-read "Env var: " (mapcar #'car vars) nil t)))
    (kill-new name)
    (message "Copied %s" name)))


;;; jj workspaces --- jump to another workspace of the current repo.

(defconst jack/jj-workspace--template
  (concat "self.name() ++ \"\\t\" ++ self.root() ++ \"\\t\" ++ "
          "self.target().bookmarks().map(|b| b.name()).join(\" \") ++ \" \" ++ "
          "self.target().parents()"
          ".map(|c| c.bookmarks().map(|b| b.name()).join(\" \")).join(\" \")"
          " ++ \"\\n\"")
  "`jj workspace list' template: name, root, then the bookmarks on the
working-copy commit and on its parents.")
;; ponytail: two levels of bookmark lookup only.  Deeper ancestors resolve to
;; `dev'/`main' for most workspaces, which is noise rather than information, and
;; a true nearest-ancestor walk costs one jj call per workspace.  Widen only if
;; the labels turn out too sparse in practice.

(defun jack/jj-workspace--candidates ()
  "Return an alist of (LABEL . ROOT) for the current jj repo's workspaces.
LABEL is the workspace name followed by any nearby bookmarks, so `orderless'
matches on either.  `--ignore-working-copy' keeps this read-only and lets it
work in repos whose working copy has gone stale.  Workspaces whose root no
longer exists on disk are dropped: jj renders those roots as \"<Error: ...>\"."
  (let (candidates)
    (dolist (line (process-lines "jj" "--ignore-working-copy"
                                 "workspace" "list"
                                 "-T" jack/jj-workspace--template))
      (pcase-let ((`(,name ,root ,bookmarks) (split-string line "\t")))
        (unless (or (null root)
                    (string-empty-p name)
                    (string-prefix-p "<Error:" root))
          (push (cons (string-join (delete-dups
                                    (cons name (split-string bookmarks nil t)))
                                   "  ")
                      (file-name-as-directory root))
                candidates))))
    (nreverse candidates)))

(defun jack/jj-workspace-visit ()
  "Pick a workspace of the current jj repo and open its root in `dired'.
Candidates match on the workspace name or on a bookmark near its working-copy
commit."
  (interactive)
  (unless (locate-dominating-file default-directory ".jj")
    (user-error "Not inside a jj repo"))
  (let ((candidates (condition-case err (jack/jj-workspace--candidates)
                      (error (user-error "jj workspace list failed: %s"
                                         (error-message-string err))))))
    (unless candidates
      (user-error "No jj workspaces with a live root here"))
    (dired (cdr (assoc (completing-read "Workspace: " candidates nil t)
                       candidates)))))


;; Agent/editor entrypoints.
(autoload 'mcp-hub "mcp-hub" nil t)
(autoload 'pi-coding-agent "pi-coding-agent" nil t)
(setq pi-coding-agent-executable
      (list (or (executable-find "omp") (expand-file-name "~/.bun/bin/omp"))))
(defalias 'pi 'pi-coding-agent)
;; (umap! :leader)


;; Doom's non-evil leader bindings (used by `:editor meow') bind SPC e to the
;; command `+eval/line-or-region', unlike the evil ones. Free it so the "eca"
;; prefix below can claim it; `map!' can't turn a bound command into a prefix.
(define-key doom-leader-map "e" nil)

(map!
 :g
 "M-x" nil
 "U" nil
 :leader
 :desc "M-x" "SPC" #'execute-extended-command

 (:prefix ("e" . "eca")
  :desc "Start/switch ECA" "e" #'eca
  :desc "Stop ECA" "x" #'eca-stop
  :desc "Restart ECA" "R" #'eca-restart
  :desc "ECA workspaces" "w" #'eca-workspaces
  :desc "Switch ECA chat" "s" #'eca-switch-to-chat
  :desc "Switch project chat" "p" #'eca-switch-to-project-chat
  :desc "Add file/region to prompt" "f" #'eca-chat-add-context-to-user-prompt
  :desc "Add filepath to prompt" "l" #'eca-chat-add-filepath-to-user-prompt
  :desc "Toggle ECA chat window" "t" #'eca-chat-toggle-window
  :desc "Show context usage" "c" #'eca-chat-show-context)

 (:prefix ("j" . "jack")
          :desc "Visit jj workspace" "w" #'jack/jj-workspace-visit
          (:prefix ("a" . "agents")
           :desc "Agent shell" "a" #'agent-shell
           :desc "MCP hub" "m" #'mcp-hub
           :desc "Start OMP ACP shell" "o" #'agent-shell-omp-start
           :desc "OMP rich chat" "p" #'pi-coding-agent
           :desc "Send region to agent" "r" #'agent-shell-send-region
           :desc "Send current file to agent" "f" #'agent-shell-send-current-file)
          (:prefix ("r" . "rest")
           :desc "Open resterm TUI" "t" #'jack/resterm
           :desc "Run current request file" "r" #'jack/resterm-run-current-file)
          (:prefix ("p" . "postgres")
           :desc "SQL tms" "p" #'jack/sql-arrow-tms
           :desc "SQL tms" "t" #'jack/sql-arrow-tms
           :desc "SQL masref" "m" #'jack/sql-arrow-masref
           :desc "SQL dispatch" "d" #'jack/sql-arrow-dispatch)
          (:prefix ("l" . "linear")
           :desc "List Linear issues" "l" #'linear-emacs-list-issues
           :desc "Create Linear issue" "n" #'linear-emacs-new-issue
           :desc "Enable org sync" "e" #'linear-emacs-enable-org-sync
           :desc "Sync org issue" "s" #'linear-emacs-sync-org-to-linear)
          (:prefix ("e" . "env")
           :desc "Browse env vars" "b" #'jack/env-browse
           :desc "Insert env var name" "i" #'jack/env-insert-name
           :desc "Insert ${ENV} reference" "s" #'jack/env-insert-shell-reference
           :desc "Copy env var name" "y" #'jack/env-copy-name)
          (:prefix ("t" . "terminal")
           :desc "Ghostel" "g" #'ghostel
           :desc "Ghostel project" "p" #'ghostel-project
           :desc "Ghostel project buffers" "b" #'ghostel-project-list-buffers
           :desc "Ghostel project" "v" #'ghostel-project))
 (:prefix ("o" . "open")
  :desc "Ghostel project terminal" "t" #'ghostel-project))


;;; Modal editing --- the `:editor meow' module, auto-cloned in init.el.
;;
;; The module owns meow itself, the Doom leader/localleader port onto Keypad
;; state, and the layout bindings (chosen by its `+qwerty'/`+colemak' flag). All
;; that's left here is switching layout at runtime via its own setup functions.


(defvar jack/keyboard-layout (if (modulep! :editor meow +colemak) 'colemak 'qwerty)
  "Keyboard layout meow is currently bound for: `qwerty' or `colemak'.
Initialised from the module flag on `:editor meow' in init.el, then changed at
runtime by `jack/set-keyboard-layout'.")

(defun jack/meow--clear-state-keys (keymap)
  "Remove KEYMAP's bindings for printable ASCII keys, leaving SPC alone.
The module's two layout setups don't bind the same key set, so switching without
this leaves stale bindings behind.  Bindings are *removed* rather than set to
nil, so Motion state still falls through to the major mode's own keys."
  (dolist (char (number-sequence ?! ?~))
    (define-key keymap (vector char) nil t)))

(defun jack/set-keyboard-layout (layout)
  "Bind meow for LAYOUT, either `qwerty' or `colemak'.
Reuses the `:editor meow' module's own binding functions."
  (interactive (list (intern (completing-read "Keyboard layout: "
                                              '("qwerty" "colemak") nil t))))
  (let ((setup (pcase layout
                 ('qwerty #'+meow--setup-qwerty)
                 ('colemak #'+meow--setup-colemak)
                 (_ (user-error "Unknown layout: %s" layout)))))
    (mapc #'jack/meow--clear-state-keys
          (list meow-normal-state-keymap meow-motion-state-keymap))
    (funcall setup)
    ;; Both layout setups bind <escape> to `ignore'; restore the module's own
    ;; overrides, which Doom's popup handling relies on.
    (meow-normal-define-key '("<escape>" . +meow-escape))
    (meow-motion-define-key '("<escape>" . doom/escape))
    ;; `U' is redo, matching my Neovim/Helix configs; both layouts bind it to
    ;; `meow-undo-in-selection', so it must be re-applied after `setup'. `u'
    ;; stays `meow-undo' -- it runs the real `undo', so chaining works and
    ;; `undo-redo' picks up the sequence correctly.
    (meow-normal-define-key '("U" . undo-redo))
    (setq jack/keyboard-layout layout))
  (message "Keyboard layout: %s" layout))

(defun jack/toggle-keyboard-layout ()
  "Toggle meow's keybindings between QWERTY and Colemak."
  (interactive)
  (jack/set-keyboard-layout
   (if (eq jack/keyboard-layout 'colemak) 'qwerty 'colemak)))

(map! :leader
      (:prefix ("t" . "toggle")
       :desc "Qwerty/colemak layout" "L" #'jack/toggle-keyboard-layout))

;; Re-apply the module's layout through our own wrapper, so the tweaks above
;; (notably `U' as redo) are in place from startup and not just after a toggle.
(jack/set-keyboard-layout jack/keyboard-layout)
