# Interactive preferences; keep Fish's universal-variable state user-managed.
set -g fish_greeting ''

alias duf 'duf --only local'
alias scan-network 'sudo nmap -v0 -sn -oG - (ip -4 route show scope link dev (ip -4 route show default | awk \'{print $5; exit}\') | awk \'{print $1; exit}\' | tee /dev/stderr)'
