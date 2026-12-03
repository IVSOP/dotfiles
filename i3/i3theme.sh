#!/bin/bash

THEME_PATH=$(rofi-themer-read "i3")

if ! [[ -z $THEME_PATH ]]
then
	cd $HOME/.config/i3
	ln -sfT $HOME/$THEME_PATH i3theme
fi
