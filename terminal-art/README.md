# Terminal art rotation — community edition

Every interactive shell shows one random art from this folder, rendered in a
purple → cyan truecolor gradient (kitty renders it natively).

## Sources (all community, all free to share)

| File               | Source / author                              | License        |
|--------------------|----------------------------------------------|----------------|
| tux.txt            | cowsay — Tux the Linux penguin               | cowsay (GPL)   |
| dragon.txt         | cowsay — dragon                              | cowsay (GPL)   |
| dragon-and-cow.txt | cowsay — dragon-and-cow                      | cowsay (GPL)   |
| stegosaurus.txt    | cowsay — stegosaurus                         | cowsay (GPL)   |
| skeleton.txt       | cowsay — "Scowleton"                         | cowsay (GPL)   |
| daemon.txt         | cowsay — BSD daemon                          | cowsay (GPL)   |
| fox.txt            | cowsay — fox                                 | cowsay (GPL)   |
| kitty.txt          | cowsay — kitty                               | cowsay (GPL)   |
| elephant-in-snake.txt | cowsay                                    | cowsay (GPL)   |
| flaming-sheep.txt  | cowsay                                       | cowsay (GPL)   |
| purple-ops.txt     | pyfiglet font `ansi_shadow` (FIGlet fonts)   | FIGlet (free)  |

Repo: https://github.com/cowsay-org/cowsay — upstream `.cow` files were
converted to static text (eyes/thoughts placeholders resolved), no code used.
purple-ops.txt: `pyfiglet.figlet_format('PURPLE OPS', font='ansi_shadow')` with
a per-line truecolor gradient.

## Add your own

Drop any `.txt` file here — it joins the rotation on the next shell.
Width ≤ 80 columns looks best. Truecolor escapes work fine in kitty.

## How it's wired

`~/.config/shell/welcome.zsh` (sourced from `.zshrc`) prints the art,
a 2-line tmux/tools cheat sheet, and a **random tip** from
`~/.config/shell/tips.txt` (one bite-sized fact per line).

## Kill switches

- `WELCOME_OFF=1` — silent
- `WELCOME_ART=0` — cheat + tip only
- `WELCOME_TIPS=0` — art + cheat only
- `WELCOME_FORCE=1` — print without a TTY (debugging)
- `WELCOME_ART_DIR=/path` — different art folder
