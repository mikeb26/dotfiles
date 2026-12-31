#!/bin/bash
# Run from the repository root. Use Xvfb on a headless machine.
set -euo pipefail
if [ -z "${DISPLAY:-}" ] && command -v xvfb-run >/dev/null; then
    exec xvfb-run -a bash "$0"
fi

# F4 then F3 should leave point in the lower right, in the same buffer.
# Check the actual bindings even when a graphical display is unavailable.
command emacs -Q --batch -l emacs/init.d/50-keys.el -l cl-lib --eval '
  (with-temp-buffer
    (cl-assert (eq mouse-autoselect-window t))
    (cl-assert (eq (key-binding (kbd "C-x 2")) (quote split-window-below)))
    (cl-assert (eq (key-binding (kbd "C-x 3")) (quote split-window-right)))
    (switch-to-buffer (current-buffer))
    (insert "some text")
    (goto-char 4)
    (let ((left (selected-window)))
      (call-interactively (key-binding [f4]))
      (let ((right (selected-window)))
        (cl-assert (eq right (window-in-direction (quote right) left)))
        (call-interactively (key-binding [f3]))
        (cl-assert (eq (selected-window) (window-in-direction (quote below) right)))
        (cl-assert (eq (current-buffer) (window-buffer left)))
        (cl-assert (= (point) 4)))))'

work=$(mktemp -d)
pid=
trap 'if [ -n "$pid" ]; then kill "$pid" || true; fi; rm -rf -- "$work"' EXIT
export HOME=$work XDG_RUNTIME_DIR=$work EMACS_SOCKET_NAME=$work/emacs/server
export WAYLAND_DISPLAY=

# Capture what a real emacs -nw sends to the terminal. Two C-k presses
# should copy "one\n" to the clipboard, and C-y should put it back.
cat >"$HOME/.emacs" <<'EL'
(load-file "emacs/init.d/10-general.el")
(setq xterm-query-timeout 0.01 xterm-query-redisplay-timeout 0.01)
(add-hook 'emacs-startup-hook
          (lambda ()
            (execute-kbd-macro (kbd "one RET two M-< C-k C-k C-y"))
            (kill-emacs (if (equal (buffer-string) "one\ntwo") 0 1))))
EL
TERM=xterm-256color timeout 10 script -qec 'emacs -nw --no-site-file' /dev/null \
    </dev/null >"$work/tty"
# OSC 52 writes "one\n" in base64 to CLIPBOARD and PRIMARY. A ? requests a read.
grep -Fq $'\e]52;c;b25lCg==\a' "$work/tty"
grep -Fq $'\e]52;p;b25lCg==\a' "$work/tty"
if grep -Eq $'\e]52;[^;]*;[?]' "$work/tty"; then
    echo "Terminal Emacs requested a clipboard read" >&2
    exit 1
fi

if [ -z "${DISPLAY:-}" ]; then
    echo "Skipping graphical Emacs tests without a display or xvfb-run." >&2
    exit 0
fi

. emacs/emacs.bash
frames=$PWD/emacs/init.d/40-frames.el
cd "$work"
touch main.go go.mod README.md "other file" extra

# Only load the frame settings. Use a private server, even with Emacs running.
start_emacs()
{
    command emacs -Q -l "$frames" "$@" &
    pid=$!
    for i in {1..100}; do
        if [ -S "$EMACS_SOCKET_NAME" ] &&
            emacsclient -e '(= (length (frame-list)) 2)' | grep -qx t; then
            return
        fi
        sleep .05
    done
    echo "Emacs did not start" >&2
    exit 1
}

stop_emacs()
{
    emacsclient -e '(kill-emacs 0)'
    wait "$pid"
    pid=
}

# Check the frame positions and all visible windows independently of the config.
check_frames()
{
    local actual
    actual=$(emacsclient -e '
      (let ((frames (sort (frame-list) :key (lambda (f) (car (frame-position f))))))
        (cons (eq (car frames) (selected-frame))
              (mapcar (lambda (f)
                        (mapcar (lambda (w) (buffer-name (window-buffer w)))
                                (window-list f)))
                      frames)))')
    diff -u <(echo "$1") <(echo "$actual")
}

start_emacs
check_frames '(t ("*scratch*") ("*scratch*"))'
stop_emacs
start_emacs main.go
check_frames '(t ("main.go") ("*scratch*"))'
stop_emacs
start_emacs main.go go.mod
check_frames '(t ("main.go") ("go.mod"))'
emacsclient -e '(not (get-buffer "*Buffer List*"))' | grep -qx t
stop_emacs
start_emacs main.go go.mod README.md
check_frames '(t ("main.go") ("go.mod"))'
emacsclient -e '(and (get-buffer "README.md") (kill-buffer "*Buffer List*"))' | grep -qx t

# Start on the right and keep the split on that frame.
emacsclient -e '(progn (other-frame 1) (split-window-below) t)' >/dev/null
emacs
check_frames '(nil ("main.go") ("go.mod" "go.mod"))'
emacs "other file"
check_frames '(t ("other file") ("go.mod" "go.mod"))'
emacs README.md main.go extra
check_frames '(t ("README.md") ("main.go" "go.mod"))'
emacsclient -e '(and (get-buffer "extra") (get-buffer "*Buffer List*") t)' | grep -qx t

# Split twice, starting on the right. Opening more files in the meantime
# must leave the hidden frame and both of its windows intact.
emacsclient -e '(progn (other-frame 1) (setq saved-right (selected-frame)) t)' | grep -qx t
emacsclient -e '(mbrown-ghostty-split)' '(mbrown-ghostty-split)' >/dev/null
emacs "other file" extra
emacsclient -e '(and (not (frame-visible-p saved-right))
                     (= (length (frame-list)) 2)
                     (equal (buffer-name (window-buffer (selected-window))) "other file"))' |
    grep -qx t
emacsclient -e '(mbrown-ghostty-restore)' '(mbrown-ghostty-restore)' >/dev/null
emacsclient -e '(frame-visible-p saved-right)' | grep -qx t
check_frames '(t ("other file") ("main.go" "go.mod"))'

emacsclient -e '(delete-frame)' >/dev/null
emacsclient -e '(mbrown-ghostty-split)' '(mbrown-ghostty-restore)' >/dev/null
emacs main.go README.md
check_frames '(t ("main.go" "go.mod"))'
stop_emacs
