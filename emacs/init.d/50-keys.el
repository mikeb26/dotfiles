;;; 50-keys.el --- Key and mouse bindings

(global-set-key "\C-xg" 'goto-line)
(global-set-key [(control h)] 'delete-backward-char)
(global-set-key [delete] 'delete-char)

(global-set-key [f1] 'other-window)
(global-set-key [f2] 'other-frame)

(defun toggle-current-window-dedication ()
  (interactive)
  (let* ((window (selected-window))
         (dedicated (window-dedicated-p window)))
    (set-window-dedicated-p window (not dedicated))
    (message "Window %sdedicated to %s"
             (if dedicated "no longer " "")
             (buffer-name))))
(global-set-key [f10] 'toggle-current-window-dedication)

(global-set-key [f11] 'kill-current-buffer)

(defun close-frame-or-kill-emacs ()
  "Delete this frame, or exit Emacs if it is the last one."
  (interactive)
  (condition-case err
      (delete-frame)
    (error
     (if (string= "Attempt to delete the sole visible or iconified frame"
                  (cadr err))
         (save-buffers-kill-terminal)))))
(global-set-key [f12] 'close-frame-or-kill-emacs)

;; Scroll wheel: 10 lines, Shift+wheel a full page (like PgUp/PgDn).
;; Ctrl+wheel and Meta+wheel do nothing.
(setopt mouse-wheel-scroll-amount '(10 ((shift) . nil))
        mouse-wheel-progressive-speed nil)
