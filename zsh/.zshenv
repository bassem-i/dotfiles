export LANG="en_US.UTF-8"

## ---------------------------------------------------------------------------------------
## Local ~/.zshrc.
## Shared interactive config lives in ~/.config/zsh/zshrc (stowed). ~/.zshrc is a
## local, untracked stub that sources it, so tools that append to ~/.zshrc (kep,
## installers) don't modify the dotfiles repo. A dangling symlink left by the old
## layout is replaced too.

if [[ ! -e ~/.zshrc ]]; then
  rm -f ~/.zshrc
  print -r -- '# Local zshrc (not tracked). Tools may append below.
source ~/.config/zsh/zshrc' > ~/.zshrc
fi

## ---------------------------------------------------------------------------------------
## Device specific config.

if [ -d ~/Workspace/dotfiles/devices/$(hostname) ]; then
  source ~/Workspace/dotfiles/devices/$(hostname)/.zshenv
fi
