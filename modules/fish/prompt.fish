function fish_prompt
  set -l last_status $status
  set -l cyan (set_color -o cyan)
  set -l yellow (set_color -o yellow)
  set -l red (set_color -o red)
  set -l blue (set_color -o blue)
  set -l green (set_color -o green)
  set -l normal (set_color normal)
  set -l status_indicator
  set -l git_info

  if test $last_status = 0
      set status_indicator "$green✔︎ "
  else
      set status_indicator "$red✗ "
  end
  set -l cwd $cyan(basename (prompt_pwd))

  set -l git_branch (command git symbolic-ref --quiet --short HEAD 2>/dev/null)
  if test -z "$git_branch"
    # Detached HEAD still identifies the current revision; outside a repo
    # rev-parse returns nothing and no Git information is displayed.
    set git_branch (command git rev-parse --short HEAD 2>/dev/null)
  end
  if test -n "$git_branch"
    set -l branch_color $blue
    if test "$git_branch" = master
      set branch_color $red
    end
    set git_info "$normal ($branch_color$git_branch$normal)"
    if test -n "$(command git status --porcelain --ignore-submodules=dirty 2>/dev/null)"
      set git_info "$git_info$yellow ✗"
    end
  end

  echo -n -s $status_indicator $cwd $git_info $normal ' '
end

function fish_right_prompt
  set_color 424242 normal
  date '+%H:%M:%S'
  set_color normal
end
