set -g __fish_prompt_last_status 0
set -g __fish_prompt_cmd_duration ""

function fish_preexec --on-event fish_preexec
    set -g __fish_prompt_last_status 0
    set -g __fish_prompt_cmd_duration ""
end

function fish_postexec --on-event fish_postexec
    set -g __fish_prompt_last_status $status
    set -g __fish_prompt_cmd_duration $CMD_DURATION
end

function fish_prompt
    set -l last_status $__fish_prompt_last_status
    set -l cmd_duration $__fish_prompt_cmd_duration

    # 1. Current Time (HH:MM:SS)
    set_color 888888
    printf '%s ' (command date '+%H:%M:%S')

    # Show the remote identity only in SSH sessions.
    if set -q SSH_CONNECTION; or set -q SSH_TTY
        set_color yellow
        echo -n (whoami)"@"(prompt_hostname)" "
    end

    # 2. Current Directory
    set_color cyan
    echo -n (prompt_pwd)" "

    # 3. Python Virtual Environment
    if set -q VIRTUAL_ENV
        set_color yellow
        echo -n "("(basename "$VIRTUAL_ENV")") "
    end

    # 4. Git Branch & Status
    if type -q fish_git_prompt
        set -g __fish_git_prompt_show_informative_status 1
        set -g __fish_git_prompt_showcolorhints 1
        set -g __fish_git_prompt_showuntrackedfiles 1
        set -g __fish_git_prompt_color yellow
        set -g __fish_git_prompt_color_branch yellow
        set -g __fish_git_prompt_char_cleanstate ''
        echo -n (fish_git_prompt "(%s)")" "
    end

    # 5. Command Execution Time (Threshold set to 3000ms / 3s)
    set -l threshold_ms 3000
    if test -n "$cmd_duration"; and test $cmd_duration -ge $threshold_ms
        set -l duration_sec (math -s1 "$cmd_duration / 1000")
        set_color yellow
        echo -n ""$duration_sec"s "
    end

    # 6. Non-success Exit Code
    if test $last_status -ne 0
        set_color red
        echo -n "[$last_status] "
    else
        set_color normal
    end

    # Prompt symbol ($ or # for root)
    if fish_is_root_user
        set_color red
        echo -n "# "
    else
        echo -n "\$ "
    end

    set_color normal

    # Clear so empty lines don't show stale values
    set -g __fish_prompt_last_status 0
    set -g __fish_prompt_cmd_duration ""
end

# The right prompt is intentionally empty; the time is shown on the left.
function fish_right_prompt; end
