# Purple Ops — terminal welcome v2
# Community FIGlet art (terminal-art/*.txt, truecolor gradient) + 2-line
# cheat + a rotating tip so every shell teaches you something.
#
# Kill switches:
#   WELCOME_OFF=1   -> silent, no art, cheat or tip
#   WELCOME_ART=0   -> cheat + tip only, no art
#   WELCOME_TIPS=0  -> no tip line (art + cheat only)
#   WELCOME_FORCE=1 -> print without TTY/interactive (testing)
#
# Add your own art: drop a .txt into ~/.config/terminal-art/
# (truecolor escapes render fine in kitty)

() {
  [[ ${WELCOME_OFF:-0} == "1" ]] && return 0
  [[ -o interactive || ${WELCOME_FORCE:-0} == "1" ]] || return 0
  [[ ${WELCOME_FORCE:-0} == "1" || -t 1 ]] || return 0

  local art_dir="${WELCOME_ART_DIR:-$HOME/.config/terminal-art}"

  if [[ ${WELCOME_ART:-1} != "0" && -d $art_dir ]]; then
    local arts=($art_dir/*.txt(N))
    (( ${#arts} )) && cat -- "${arts[RANDOM % ${#arts} + 1]}"
  fi

  print -P ""
  print -P "  %F{245}%D{%A · %d %B %Y · %H:%M}%f"
  print -P "  %F{141}─── tmux%f  %F{123}c%f new window   %F{123}X%f close window   %F{123}?%f guide   %F{123}Tab%f last window"
  print -P "  %F{141}─── tools%f %F{123}y%f yazi   %F{123}g%f lazygit   %F{123}m%f btop   %F{123}f%f find"

  if [[ ${WELCOME_TIPS:-1} != "0" && -f $HOME/.config/shell/tips.txt ]]; then
    local tips=("${(@f)"$(< "$HOME/.config/shell/tips.txt")"}")
    if (( ${#tips} )); then
      print -P "  %F{221}─── tip%f   %F{253}${tips[RANDOM % ${#tips} + 1]}%f"
    fi
  fi
  print -P ""
} "$@"
