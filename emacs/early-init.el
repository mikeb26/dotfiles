;;; early-init.el --- Frame look, set before the first frame is drawn

;; Settings here apply before Emacs draws its first frame, so it opens
;; with the final font and size instead of being resized afterwards.

;; JetBrowns Mono, full height, no menu bar, tool bar or scroll bars.
;; 12 points, times the desktop's scale: GTK doubles Emacs's menus at 2x,
;; but Emacs leaves its own text alone.
(setq default-frame-alist
      `((font . ,(format "JetBrownsMono %d"
                         (* 12 (max 1 (string-to-number
                                       (or (getenv "GDK_SCALE") "1"))))))
        (fullscreen . fullheight)
        (menu-bar-lines . 0)
        (tool-bar-lines . 0)
        (vertical-scroll-bars . nil)))

;; Size frames in pixels, not whole characters, so two frames can fill
;; the screen exactly.
(setq frame-resize-pixelwise t)
