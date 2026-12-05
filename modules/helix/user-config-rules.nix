{ configFile }:
''
  d %h/.config/helix :0755 - - -
  C %h/.config/helix/config.toml :0644 - - - ${configFile}
''
