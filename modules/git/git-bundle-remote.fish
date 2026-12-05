function git-bundle-remote
  mkdir -p /tmp/gitbundlerepo
  and git clone --mirror $argv /tmp/gitbundlerepo
  and git -C /tmp/gitbundlerepo bundle create "$(pwd)/$(date --iso-8601)_$(basename -s .git $(git -C /tmp/gitbundlerepo remote get-url origin)).git.bundle" --all
  and rm -rf /tmp/gitbundlerepo
end
