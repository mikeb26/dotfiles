;;; 70-ai.el --- gptel: ChatGPT and Claude inside any buffer

;; C-c g opens gptel's menu (send, pick a model or backend, options).
;; C-c r rewrites the selected region from an instruction you type.
;;
;; API keys are read from ~/.authinfo.gpg (or ~/.authinfo), never from
;; this repository. One line per service:
;;   machine api.openai.com login apikey password sk-...
;;   machine api.anthropic.com login apikey password sk-ant-...
;; API use is billed separately from ChatGPT and Claude subscriptions.

;; gptel needs a newer compat library than Emacs 30 ships with.
(unless (package-installed-p 'compat '(31 1))
  (package-refresh-contents)
  (package-install 'compat))

(use-package gptel
  :ensure t
  :bind (("C-c g" . gptel-menu)
         ("C-c r" . gptel-rewrite))
  :config
  ;; Both services are available from the C-c g menu; Claude is the default.
  (gptel-make-openai "ChatGPT" :stream t :key #'gptel-api-key-from-auth-source)
  (setq gptel-backend
        (gptel-make-anthropic "Claude"
          :stream t
          :key #'gptel-api-key-from-auth-source
          :models '(claude-sonnet-5-5 claude-opus-5-5 claude-haiku-5-5)))
  (setq gptel-model 'claude-sonnet-5-5))
