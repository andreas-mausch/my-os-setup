function generate-password
  argparse 'l/length=' -- $argv
  or return 2
  if test (count $argv) -ne 0
    echo 'Usage: generate-password [--length=N]' >&2
    return 2
  end

  set -l length 12
  if set -q _flag_length
    set length $_flag_length[-1]
  end
  if not string match -qr '^[1-9][0-9]*$' -- "$length"
    echo 'Length must be a positive integer.' >&2
    return 2
  end

  # Uniform rejection sampling from the OS random source, using base58.
  set -l password (command env LC_ALL=C tr -dc '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz' </dev/urandom | command head -c "$length")
  if test $status -ne 0; or test (string length -- "$password") -ne "$length"
    echo 'Password generation failed.' >&2
    return 1
  end
  # Group by four without a trailing separator; length excludes separators.
  printf '%s\n' (string replace --all --regex '(.{4})(?=.)' '$1-' -- "$password")
end
