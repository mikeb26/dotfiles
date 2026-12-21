;;; 62-infra.el --- YAML, CloudFormation, Terraform, Dockerfiles, JSON

;; These files must never be wrapped as you type, so give them real modes
;; instead of the text-mode default. JSON already uses the built-in
;; js-json-mode.

;; YAML, including CloudFormation templates. yaml-mode derives from
;; text-mode, so turn off the text-mode wrapping.
(use-package yaml-mode
  :ensure t
  :hook (yaml-mode . turn-off-auto-fill))

(use-package terraform-mode
  :ensure t)

(use-package dockerfile-mode
  :ensure t)
