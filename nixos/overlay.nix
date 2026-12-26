final: prev: {
  waybar = prev.waybar.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ./patches/waybar-workspace-hover.patch
    ];
  });
}
