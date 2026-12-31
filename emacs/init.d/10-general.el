;;; 10-general.el --- General behavior and the clipboard

;; don't prompt me when I kill a buffer opened by emacsclient
(remove-hook 'kill-buffer-query-functions 'server-kill-buffer-query-function)

;; no filename~ backup files
(setq make-backup-files nil)

;; don't ask to save abbrevs
(setq save-abbrevs nil)

;; default autosaves are too frequent
(setq auto-save-timeout 1800)  ; 30 minutes
(setq auto-save-interval 5760) ; 3x80x24 characters

;; don't add a final newline if the file doesn't have one
(setq require-final-newline nil)

;; answer y/n instead of yes/no
(setq use-short-answers t)

;; no version control noise please
(setq vc-handled-backends nil)
;; automatically follow symlinks to version controlled files
(setq vc-follow-symlinks t)

;; reopen files where I left off, and keep minibuffer history
;; (M-x, find-file, search) across restarts
(save-place-mode 1)
(savehist-mode 1)

;; In graphical Emacs, save the old clipboard text in the kill ring
;; before replacing it so M-y can still reach it.
(setq save-interprogram-paste-before-kill t)
(setq kill-do-not-save-duplicates t)

;; Like Ghostty's copy-on-select = both: selecting with the mouse copies,
;; and every copy or kill sets both the clipboard and X's primary
;; selection. A keyboard selection (C-SPC) copies nothing until you M-w.
(setq mouse-drag-copy-region t)
(setq select-active-regions nil)
(defun mbrown-select-text (text)
  "Put TEXT on both the clipboard and the primary selection."
  (let ((select-enable-primary t))
    (gui-select-text text)))
(setq interprogram-cut-function #'mbrown-select-text)

;; In emacs -nw, use OSC 52 only for writes, including over SSH.
;; With getSelection, even C-k reads the clipboard. Ghostty's permission
;; dialog interrupts the read and Emacs can insert the reply as keystrokes.
;; C-y yanks from the kill ring. Use Ctrl+Shift+V for the desktop clipboard.
(setq xterm-extra-capabilities '(modifyOtherKeys reportBackground setSelection))

;; make scripts that start with #! executable when saved
(add-hook 'after-save-hook #'executable-make-buffer-file-executable-if-script-p)

;; show colors from go test, make, etc. in M-x compile output
(add-hook 'compilation-filter-hook #'ansi-color-compilation-filter)

;; don't disable upcase and downcase region functions
(put 'upcase-region 'disabled nil)
(put 'downcase-region 'disabled nil)

;; no startup screen, empty *scratch*
(setq inhibit-startup-message t)
(setq initial-scratch-message nil)
