;;; 60-go.el --- Go: go-mode, eglot and gopls

;; go-mode + the built-in eglot client talking to gopls, the setup the
;; Go team documents at https://go.dev/gopls/editor/emacs. Install
;; gopls with your newest toolchain so it understands the latest
;; language features:
;;   go install -mod=mod golang.org/x/tools/gopls@latest
;; M-. jumps to a definition, M-? finds all references, M-, goes back.

;; Find go and gopls even when Emacs is started from the desktop.
(dolist (dir (list "/usr/local/go/bin" (expand-file-name "~/go/bin")))
  (when (file-directory-p dir)
    (add-to-list 'exec-path dir)
    (setenv "PATH" (concat dir path-separator (getenv "PATH")))))

(defun mbrown-go-organize-imports ()
  "Add and remove imports, as goimports would. Does nothing if
there is nothing to change."
  (ignore-errors
    (eglot-code-actions (point-min) (point-max) "source.organizeImports" t)))

(defun mbrown-go-mode-hook ()
  ;; gofmt and organize imports on save, in Go buffers only
  (add-hook 'before-save-hook #'mbrown-go-organize-imports -20 t)
  (add-hook 'before-save-hook #'eglot-format-buffer -10 t)
  (setq tab-width 4)
  (setq-local fill-column 80)
  (display-fill-column-indicator-mode 1)
  (auto-fill-mode 1))

;; gopls's extra checks (staticcheck: unused results, deprecated APIs,
;; simplifications). Only gopls reads the :gopls section.
(setq-default eglot-workspace-configuration '(:gopls (:staticcheck t)))

(use-package go-mode
  :ensure t
  :hook ((go-mode . eglot-ensure)
         (go-mode . mbrown-go-mode-hook)))
