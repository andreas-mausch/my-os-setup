# Microphone mute on login

Desktop-derived profiles mute the default audio source at every graphical
login through PipeWire's PulseAudio interface. This replaces Manjaro's XFCE
autostart entry using `amixer set Capture nocap`.

The user service waits up to 30 attempts for a default source. It runs once per
graphical session, not on console/SSH login or screen unlock. Users can unmute
normally afterward; output audio is untouched. Other input devices and devices
connected later are not automatically muted. This is a login convenience,
not a guarantee against microphone access during session startup.

Inspect failures with `journalctl --user -u mute-microphone-on-login.service`.
Actual microphone behavior in Plasma still needs an interactive test.
