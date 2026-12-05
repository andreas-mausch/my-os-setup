{ pkgs }:
{
  node = pkgs.nodejs_latest;
  jdk = pkgs.jdk27;
  python = pkgs.python315;
  maven = pkgs.maven.override { jdk_headless = pkgs.jdk27; };
}
