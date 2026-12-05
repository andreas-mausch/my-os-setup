function git-bundle-remote
  if test (count $argv) -ne 1
    echo 'Usage: git-bundle-remote REPOSITORY' >&2
    return 2
  end

  set -l name (command basename -s .git -- "$argv[1]")
  set -l bundle "$PWD/$(command date --iso-8601)_$name.git.bundle"
  if test -e "$bundle"; or test -L "$bundle"
    echo "Bundle already exists: $bundle" >&2
    return 1
  end

  set -l temporary_directory (command mktemp -d)
  or return 1
  # Build beside the destination, then publish with an exclusive hard link.
  # Concurrent calls cannot overwrite an existing bundle or each other's work.
  set -l temporary_bundle (command mktemp "$PWD/.git-bundle-remote.XXXXXXXX")
  if test $status -ne 0
    command rm -rf -- "$temporary_directory"
    return 1
  end

  command git clone --mirror -- "$argv[1]" "$temporary_directory/repo"
  and command git -C "$temporary_directory/repo" bundle create "$temporary_bundle" --all
  and command ln -T -- "$temporary_bundle" "$bundle"
  set -l result $status

  command rm -f -- "$temporary_bundle"
  command rm -rf -- "$temporary_directory"
  return $result
end
