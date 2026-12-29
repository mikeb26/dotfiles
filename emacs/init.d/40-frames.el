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

(defun mbrown-tile-frames (&optional frames)
  "Put the two frames side by side, filling the monitor's work area
(the screen minus the taskbar)."
  (interactive)
  (let ((frames (or frames (mbrown-frames))))
    (when (= (length frames) 2)
      (pcase-let* ((`(,left ,right) frames)
                   (`(,x ,y ,w ,_h) (frame-monitor-workarea left))
                   (half (/ w 2)))
        (mbrown-place-frame left x y half)
        (mbrown-place-frame right (+ x half) y (- w half))))))

;; Keep the actual frame, including its splits and point in each buffer.
;; An invisible frame still counts toward the limit, but must not receive
;; files from emacsclient while Ghostty occupies its half of the screen.
(defvar mbrown-ghostty-hidden-frame nil)

(defun mbrown-available-frames ()
  (remq mbrown-ghostty-hidden-frame (mbrown-frames)))

(defun mbrown-ghostty-split ()
  "Show the left frame and return Ghostty's rectangle in X pixels."
  (pcase-let* ((`(,left ,right) (mbrown-available-frames))
               (`(,x ,y ,w ,h) (frame-monitor-workarea left))
               (half (/ w 2))
               (middle (+ x half)))
    (select-frame left)
    (raise-frame left)
    (mbrown-place-frame left x y half)
    (when right
      (make-frame-invisible right)
      (setq mbrown-ghostty-hidden-frame right))
    ;; xfwm4 follows the mouse. Leave the pointer alone if it is already
    ;; on the terminal side, especially when Ghostty has several panes.
    (pcase-let ((`(,px . ,py) (mouse-absolute-pixel-position)))
      (unless (and (<= middle px) (< px (+ x w)) (<= y py) (< py (+ y h)))
        (set-mouse-absolute-pixel-position
         (+ middle (/ (- w half) 2)) (+ y (/ h 2)))))
    (list middle y (- w half) h)))

(defun mbrown-ghostty-restore ()
  "Bring back the same right frame, if the split hid one."
  (when (frame-live-p mbrown-ghostty-hidden-frame)
    (let ((left (car (mbrown-available-frames)))
          (right mbrown-ghostty-hidden-frame))
      (make-frame-visible right)
      (setq mbrown-ghostty-hidden-frame nil)
      (mbrown-tile-frames (list left right))
      (raise-frame right)
      (raise-frame left))))

(defun mbrown-show-buffers (frames buffers)
  "Show one buffer per frame, leaving existing splits and unused frames alone."
  (select-frame-set-input-focus (car frames))
  (switch-to-buffer (car buffers))
  (when (and (cadr frames) (cadr buffers))
    (set-window-buffer (frame-selected-window (cadr frames)) (cadr buffers)))
  (when (cddr buffers)
    (list-buffers-noselect nil buffers)))

(defun mbrown-startup-buffers ()
  "Look up the buffers Emacs already visited, in command-line order."
  (let ((default-directory command-line-default-directory))
    (seq-keep #'get-file-buffer (cdr command-line-args))))

(defvar mbrown-frames-ready nil)
(defun mbrown-startup-frames ()
  "In a graphical session, start with two side-by-side frames."
  (when (and (display-graphic-p) (= (length (mbrown-frames)) 1))
    (let ((buffers (mbrown-startup-buffers)))
      (if (cdr buffers)
          (delete-other-windows)  ; undo Emacs's startup split
        (setq buffers (list (or (car buffers) (window-buffer))
                            (get-scratch-buffer-create))))
      (let ((frames (list (selected-frame) (make-frame))))
        (mbrown-tile-frames frames)
        (mbrown-show-buffers frames buffers))))
  ;; The server can accept requests before window-setup-hook runs.
  (setq mbrown-frames-ready t))

;; Let the `emacs' shell function (see emacs.bash) open files in this
;; Emacs. Only a graphical Emacs runs the server, so `emacs -nw' and
;; Emacs over ssh stay separate single-frame sessions.
(when window-system
  ;; Build the buffer list without displaying it, once the frames are ready.
  (setq inhibit-startup-buffer-menu t)
  (add-hook 'window-setup-hook #'mbrown-startup-frames)
  (require 'server)
  (unless (server-running-p)
    (server-start)))

;; Place the files before the server selects the first one.  Otherwise it
;; can replace the buffer on the right when that frame had focus.
(defvar mbrown-server-buffers nil)
(defun mbrown-server-visit-files (visit files client &optional nowait)
  (let ((buffers (funcall visit files client nowait)))
    (setq mbrown-server-buffers (unless nowait buffers))
    (when (and nowait buffers (display-graphic-p) (not (process-get client 'frame)))
      (mbrown-show-buffers (mbrown-available-frames) buffers))
    buffers))
(advice-add 'server-visit-files :around #'mbrown-server-visit-files)

;; Waiting clients ($EDITOR) still get the list of files to finish with C-x #.
(defun mbrown-server-switch ()
  (when (cdr mbrown-server-buffers)
    (switch-to-buffer (list-buffers-noselect nil mbrown-server-buffers)))
  (setq mbrown-server-buffers nil))
(add-hook 'server-switch-hook #'mbrown-server-switch)
