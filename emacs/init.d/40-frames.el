;;; 40-frames.el --- Two side-by-side frames and the emacsclient server

;; Frame font, size and bars are set in early-init.el.

;; also turn the bars off in terminal Emacs (emacs -nw)
(tool-bar-mode -1)
(menu-bar-mode -1)
(scroll-bar-mode -1)

;; frame title is the buffer name
(setq frame-title-format '("%b"))

;; The window manager (xfwm4) focuses whatever window is under the mouse.
;; Tell Emacs, so switching frames (F2, emacsclient) moves the pointer
;; into the new frame; otherwise the WM hands focus straight back.
(setq focus-follows-mouse t)

;; Never more than two frames (C-x 5 2, emacsclient -c, ... all fail).
(defconst mbrown-max-frames 2)

(defun mbrown-frames ()
  "Return the top-level frames from left to right."
  (sort (seq-remove (lambda (f)
                      (or (frame-parameter f 'parent-frame)
                          (and (daemonp) (eq f terminal-frame))))
                    (frame-list))
        (lambda (a b) (< (car (frame-position a)) (car (frame-position b))))))

(defun mbrown-limit-frames (&optional parameters)
  (unless (alist-get 'parent-frame parameters)
    (when (>= (length (mbrown-frames)) mbrown-max-frames)
      (user-error "Already %d frames open" mbrown-max-frames))))
(advice-add 'make-frame :before #'mbrown-limit-frames)

(defun mbrown-place-frame (frame x y outer-width)
  "Move FRAME's top-left corner to X,Y and make it OUTER-WIDTH pixels
wide, window decorations included."
  (let* ((outer (car (alist-get 'outer-size (frame-geometry frame))))
         (extra (- outer (frame-text-width frame))))
    (set-frame-width frame (- outer-width extra) nil t)
    (set-frame-position frame x y)))

(defun mbrown-tile-frames ()
  "Put the two frames side by side, filling the monitor's work area
(the screen minus the taskbar)."
  (interactive)
  (let ((frames (seq-filter (lambda (f) (not (frame-parameter f 'parent-frame)))
                            (frame-list))))
    (when (= (length frames) 2)
      (pcase-let* ((`(,x ,y ,w ,_h) (frame-monitor-workarea (car frames)))
                   (half (/ w 2))
                   (`(,left ,right) (sort frames
                                          (lambda (a b)
                                            (< (car (frame-position a))
                                               (car (frame-position b)))))))
        (mbrown-place-frame left x y half)
        (mbrown-place-frame right (+ x half) y (- w half))))))

(defun mbrown-startup-frames ()
  "In a graphical session, start with two side-by-side frames."
  (when (and (display-graphic-p) (= (length (mbrown-frames)) 1))
    (let ((left (selected-frame)))
      (make-frame)
      (mbrown-tile-frames)
      (select-frame-set-input-focus left))))
(add-hook 'window-setup-hook #'mbrown-startup-frames)

;; Let the `emacs' shell function (see emacs.bash) open files in this
;; Emacs. Only a graphical Emacs runs the server, so `emacs -nw' and
;; Emacs over ssh stay separate single-frame sessions.
(when window-system
  (require 'server)
  (unless (server-running-p)
    (server-start)))

;; Files sent from the shell open in the current frame, which comes to
;; the front. Several files at once show a buffer list of them.
(defvar mbrown-server-buffers nil)
(defun mbrown-note-server-buffers (buffers)
  (setq mbrown-server-buffers buffers))
(advice-add 'server-visit-files :filter-return #'mbrown-note-server-buffers)

(defun mbrown-server-switch ()
  (when (cdr mbrown-server-buffers)
    (switch-to-buffer (list-buffers-noselect nil mbrown-server-buffers)))
  (setq mbrown-server-buffers nil)
  (select-frame-set-input-focus (selected-frame)))
(add-hook 'server-switch-hook #'mbrown-server-switch)
