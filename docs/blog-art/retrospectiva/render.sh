#!/bin/zsh
# Artes do post "Retrospectiva 2026" do blog: 800×450 CSS @2x = 1600×900 (16:9).
#   docs/blog-art/retrospectiva/render.sh            # todas
#   docs/blog-art/retrospectiva/render.sh capa       # uma
# capa → capa.jpg (capa do post); as outras → .webp (corpo).
# As telas em telas/*.webp saem do app: ver render_slides_test.dart.
set -e
DIR=${0:A:h}
REPO=${DIR:h:h:h}
CH="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
MI="$(dirname "$(dirname "$(which flutter)")")/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf"
FONTS="$REPO/nexago_app/assets/fonts"
cat > "$DIR/fonts.css" <<CSS
@font-face { font-family: Sora; src: url('file://$FONTS/Sora/Sora-Variable.ttf'); font-weight: 100 800; }
@font-face { font-family: JB; src: url('file://$FONTS/JetBrainsMono/JetBrainsMono-Bold.ttf'); font-weight: 700; }
@font-face { font-family: MI; src: url('file://$MI'); }
CSS
PROFILE=$(mktemp -d)
trap 'rm -rf "$PROFILE" "$DIR/fonts.css"' EXIT
names=(${@:-${(f)"$(cd "$DIR" && ls *.html | sed 's/\.html$//')"}})
for n in $names; do
  "$CH" --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files \
    --user-data-dir="$PROFILE" --force-device-scale-factor=2 --window-size=800,450 \
    --virtual-time-budget=3000 --screenshot="$DIR/$n.png" "file://$DIR/$n.html" >/dev/null 2>&1
  if [[ $n == capa ]]; then
    sips -s format jpeg -s formatOptions 88 "$DIR/$n.png" --out "$DIR/$n.jpg" >/dev/null
    echo "$n.jpg"
  else
    cwebp -quiet -q 92 -m 6 "$DIR/$n.png" -o "$DIR/$n.webp"
    echo "$n.webp"
  fi
  rm "$DIR/$n.png"
done
