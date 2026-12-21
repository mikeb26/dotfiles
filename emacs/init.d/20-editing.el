;;; 20-editing.el --- Indentation, text mode, commit messages, C-w

;; Indent with spaces by default. C, C++, Go and Makefiles use tabs: see the C
;; section below; go-mode and makefile-mode turn tabs on themselves.
(setq-default indent-tabs-mode nil)

;; New buffers and files Emacs doesn't recognize open in text mode.
;; Text modes (plain text, Markdown, ...) wrap at 74 columns.
(setq-default major-mode 'text-mode)
(defun mbrown-text-hook ()
  (setq-local fill-column 74)
  (auto-fill-mode 1))
(add-hook 'text-mode-hook #'mbrown-text-hook)

;; Git commit messages: wrap the body at 72 columns, the usual git
;; convention (keep the summary line to about 50).
(define-derived-mode commit-msg-mode text-mode "Commit"
  "Major mode for git commit and tag messages."
  (setq-local comment-start "#"))
(defun mbrown-commit-msg-hook ()
  (setq-local fill-column 72)
  (display-fill-column-indicator-mode 1))
(add-hook 'commit-msg-mode-hook #'mbrown-commit-msg-hook)
(add-to-list 'auto-mode-alist
             '("/\\(COMMIT\\|TAG\\|MERGE\\)_\\(EDIT\\)?MSG\\'" . commit-msg-mode))

;; C-w works like the shell (bash's unix-word-rubout): delete back to the
;; previous space. With a region selected it still cuts the region.
(defun mbrown-kill-region-or-shell-word ()
  "Kill the active region, or the text back to the previous whitespace."
  (interactive)
  (if (use-region-p)
      (kill-region (region-beginning) (region-end))
    (kill-region (point)
                 (progn (skip-chars-backward " \t\n")
                        (skip-chars-backward "^ \t\n")
                        (point)))))
(global-set-key (kbd "C-w") #'mbrown-kill-region-or-shell-word)
