;;; 30-appearance.el --- Theme, colors, ligatures and mode line

(use-package doom-themes
  :ensure t
  :config
  (load-theme 'doom-ayu-dark t))

;; Ghostty colors on top of doom-ayu-dark. These are plain face settings,
;; not Customize ones, so Customize never copies them into init.el.
(defun mbrown-ghostty-faces (&rest _)
  (set-face-attribute 'default nil :background "#07080a" :foreground "#bfbdb6")
  (set-face-attribute 'region nil :background "#b5d5ff" :foreground "#000000")
  (set-face-attribute 'font-lock-string-face nil :foreground "#a8ff60")
  (set-face-attribute 'font-lock-doc-face nil :foreground "#cfffab")
  (set-face-attribute 'font-lock-keyword-face nil :foreground "#96cafe")
  (set-face-attribute 'font-lock-function-name-face nil :foreground "#b5dcff")
  (set-face-attribute 'font-lock-type-face nil :foreground "#ffffb6"))
(mbrown-ghostty-faces)
;; reapply them if a theme is loaded later
(add-hook 'enable-theme-functions #'mbrown-ghostty-faces)

;; JetBrains Mono ligatures
;; https://github.com/mickeynp/ligature.el/wiki#jetbrains-mono
(use-package ligature
  :ensure t
  :config
  (ligature-set-ligatures 'prog-mode '("--" "---" "==" "===" "!=" "!==" "=!="
                              "=:=" "=/=" "<=" ">=" "&&" "&&&" "&=" "++" "+++" "***" ";;" "!!"
                              "??" "???" "?:" "?." "?=" "<:" ":<" ":>" ">:" "<:<" "<>" "<<<" ">>>"
                              "<<" ">>" "||" "-|" "_|_" "|-" "||-" "|=" "||=" "##" "###" "####"
                              "#{" "#[" "]#" "#(" "#?" "#_" "#_(" "#:" "#!" "#=" "^=" "<$>" "<$"
                              "$>" "<+>" "<+" "+>" "<*>" "<*" "*>" "</" "</>" "/>" "<!--" "<#--"
                              "-->" "->" "->>" "<<-" "<-" "<=<" "=<<" "<<=" "<==" "<=>" "<==>"
                              "==>" "=>" "=>>" ">=>" ">>=" ">>-" ">-" "-<" "-<<" ">->" "<-<" "<-|"
                              "<=|" "|=>" "|->" "<->" "<~~" "<~" "<~>" "~~" "~~>" "~>" "~-" "-~"
                              "~@" "[||]" "|]" "[|" "|}" "{|" "[<" ">]" "|>" "<|" "||>" "<||"
                              "|||>" "<|||" "<|>" "..." ".." ".=" "..<" ".?" "::" ":::" ":=" "::="
                              ":?" ":?>" "//" "///" "/*" "*/" "/=" "//=" "/==" "@_" "__" "???"
                              "<:<" ";;;"))
  (global-ligature-mode t))

;; mode line: show time and column
(display-time)
(setq column-number-mode t)

;; C-c m toggles hiding the minor modes in the mode line
(define-minor-mode minor-mode-blackout-mode
  "Hides minor modes from the mode line."
  :init-value t)

(catch 'done
  (mapc (lambda (x)
          (when (and (consp x)
                     (equal (cadr x) '("" minor-mode-alist)))
            (let ((original (copy-sequence x)))
              (setcar x 'minor-mode-blackout-mode)
              (setcdr x (list "" original)))
            (throw 'done t)))
        mode-line-modes))

(global-set-key (kbd "C-c m") 'minor-mode-blackout-mode)
