;;; init.el --- Mike's Emacs configuration

;; Packages come first, then every init.d/NN-*.el file loads in name
;; order. Each file loads on its own: an error in one is reported as a
;; warning and the rest still load. init.d/90-local-*.el files are for
;; settings specific to one machine and are not checked in.

;; Emacs 27+ activates installed packages before reading this file, so
;; there is no need to call `package-initialize' here.
(require 'package)
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/"))
;; Take gptel and its menu library from the stable archives, not MELPA
;; snapshots, and allow upgrading libraries that ship with Emacs (transient
;; and compat) when a package needs newer versions.
(setq package-pinned-packages '((gptel . "nongnu") (transient . "gnu") (compat . "gnu")))
(setq package-install-upgrade-built-in t)
(require 'use-package)

;; init.d/ is found beside this file: in ~/.emacs.d when the files are
;; copied there, or beside the real file when init.el is a symlink.
(defconst mbrown-config-dir
  (file-name-directory (file-truename (or load-file-name buffer-file-name)))
  "Directory holding init.el and init.d/.")

(defun mbrown-load-init-files ()
  "Load init.d/*.el in name order, reporting errors without stopping."
  (dolist (file (directory-files (expand-file-name "init.d" mbrown-config-dir)
                                 t "\\`[0-9].*\\.el\\'"))
    (condition-case err
        (load file nil t t)
      (error
       (display-warning 'init
                        (format "%s: %s" (file-name-nondirectory file)
                                (error-message-string err))
                        :error)))))
(mbrown-load-init-files)

;;;
;;; Customize
;;;

(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(package-selected-packages
   '(compat dockerfile-mode doom-themes go-mode gptel ligature terraform-mode
            yaml-mode))
 '(warning-suppress-types '((comp))))
