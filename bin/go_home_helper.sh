#!/usr/bin/env bash
##----------------------------------------------------------------------------
## go_home_helper.sh
##
## Toggles the monitor between its DisplayPort (home) and Thunderbolt (work)
## inputs, for use from a desktop keybinding.  The work is done by the
## "toggle_input" shell function in .aliases.  The name predates the toggle;
## it is kept because installed shortcuts point at it.
##
## A keybinding runs a non-interactive shell, so none of the shell setup has
## happened yet.  bashrc_jjk is sourced instead of .bashrc because .bashrc
## returns immediately when the shell is not interactive, before it gets as
## far as the linuxjjk hook.
##----------------------------------------------------------------------------
source "$(dirname "$(realpath "$0")")/../bashrc_jjk" || exit 1

##  A keybinding has no terminal, so toggle_input's complaint goes nowhere.
if ! toggle_input; then
    notify-send -u critical "go_home_helper" \
                "Could not switch the monitor's input"
    exit 1
fi
