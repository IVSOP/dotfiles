#!/bin/bash

cd $HOME/.config/polybar/current-theme

THEME_PATH=$(rofi-themer-read "polybar/theme")
WINS_PATH=$(rofi-themer-read "polybar/polywins")

if ! [[ -z $THEME_PATH ]]
then
	ln -sfT $HOME/$THEME_PATH polybar
fi

if ! [[ -z $WINS_PATH ]]
then
	ln -sfT $HOME/$WINS_PATH polywins-colors
fi
