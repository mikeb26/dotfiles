;;; 61-cc.el --- C, C++ and C#

;; Shared style for C, C++ and C#: 4-column indent, braces and case
;; labels not indented, #directives at the left margin, wrap at 80.
(defun my-cc-style ()
  (setq-local fill-column 80)
  (setq c-basic-offset 4)
  (c-set-offset 'substatement-open 0)
  (c-set-offset 'case-label 0)
  (setq c-comment-only-line-offset 0)
  (setq c-electric-pound-behavior '(alignleft))
  ;; make the ENTER key indent next line properly
  (local-set-key "\C-m" 'newline-and-indent))

;; C and C++ indent with tabs, one tab per level. C# (like Java, Python
;; and shell) uses spaces, its usual convention.
(defun my-cc-tabs ()
  (setq indent-tabs-mode t)
  (setq tab-width c-basic-offset))

;; C: also the statement skeletons below, typed as abbrevs
(defun my-c-mode-hook ()
  (my-cc-style)
  (my-cc-tabs)
  (abbrev-mode 1))
(add-hook 'c-mode-hook #'my-c-mode-hook)

(defun my-c++-mode-hook ()
  (my-cc-style)
  (my-cc-tabs))
(add-hook 'c++-mode-hook #'my-c++-mode-hook)

(defun my-csharp-mode-hook ()
  (my-cc-style))
(add-hook 'csharp-mode-hook #'my-csharp-mode-hook)

;; C statement skeletons: type the abbrev (ifs, ife, fori, whilei, doi,
;; switchs) followed by a space.
(define-skeleton skel-if
  "if statement" nil
  "if (" > _ ") {" '(indent-for-tab-command)\n
  '(indent-for-tab-command)\n
  "}" '(indent-for-tab-command))

(define-skeleton skel-if-else
  "if-else statement" nil
  "if (" > _ ") {" '(indent-for-tab-command)\n
  '(indent-for-tab-command)\n
  "} else {" '(indent-for-tab-command)\n
  '(indent-for-tab-command)\n
  "}" '(indent-for-tab-command))

(define-skeleton skel-for
  "for statement" nil
  "for (uint64_t ii = 0; ii < " > _"; ii++) {" '(indent-for-tab-command)\n
  '(indent-for-tab-command)\n
  "}" '(indent-for-tab-command))

(define-skeleton skel-while
  "while statement" nil
  "while (" > _") {" '(indent-for-tab-command)\n
  '(indent-for-tab-command)\n
  "}" '(indent-for-tab-command))

(define-skeleton skel-do
  "do statement" nil
  "do {" '(indent-for-tab-command)\n
  > _ '(indent-for-tab-command)\n
  "} while();" '(indent-for-tab-command))

(define-skeleton skel-switch
  "switch statement" nil
  "switch (" > _ ") {" '(indent-for-tab-command)\n
  "case :" '(indent-for-tab-command)\n
  "default:" '(indent-for-tab-command)\n
  "}" '(indent-for-tab-command))

(with-eval-after-load 'cc-mode
  (define-abbrev c-mode-abbrev-table "ifs" "" 'skel-if)
  (define-abbrev c-mode-abbrev-table "ife" "" 'skel-if-else)
  (define-abbrev c-mode-abbrev-table "switchs" "" 'skel-switch)
  (define-abbrev c-mode-abbrev-table "fori" "" 'skel-for)
  (define-abbrev c-mode-abbrev-table "whilei" "" 'skel-while)
  (define-abbrev c-mode-abbrev-table "doi" "" 'skel-do))

;; keyboard macro: C hello-world template (M-x dummy)
(fset 'dummy
   [?# ?i ?n ?c ?l ?u ?d ?e ?  ?< ?s ?t ?d ?i ?o ?. ?h ?> return return ?v ?o ?i ?d ?  ?f ?o ?o ?\( ?v ?o ?i ?d ?\) return ?{ return return ?} return return ?i ?n ?t ?  ?m ?a ?i ?n ?\( ?i ?n ?t ?  ?a ?r ?g ?c ?, ?  ?c ?h ?a ?r ?  ?* ?a ?r ?g ?v ?\[ ?\] ?\) return ?{ return ?  ?  ?  ?f ?o ?o ?\( ?\) ?\; return return ?  ?  ?  ?r ?e ?t ?u ?r ?n ?  ?0 ?\; return ?} return up up up up up up up up up tab])
