#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app=".build/Silent Prompt.app"
contents="$app/Contents"
mkdir -p "$contents"/{MacOS,Resources/Models,Frameworks}

if [[ ! -x .venv/bin/python ]]; then
    uv venv --python 3.12 .venv
fi
uv pip install --python .venv/bin/python torch==2.8.0 numpy==2.2.6 safetensors==0.8.0 mlx==0.33.0
for asset in .build/models/{en,es}.{txt,safetensors}; do
    if [[ ! -s "$asset" || Scripts/models.py -nt "$asset" ]]; then
        .venv/bin/python Scripts/models.py
        break
    fi
done

swift build -c release
cp "$(swift build -c release --show-bin-path)/SilentPrompt" "$contents/MacOS/"
cp Resources/Info.plist "$contents/"
cp -R Resources/Licenses "$contents/Resources/"
cp -c .build/models/{en,es}.{txt,safetensors} "$contents/Resources/Models/"

mlx="$(.venv/bin/python -c 'import mlx.core as m, pathlib; print(pathlib.Path(m.__file__).parent)')"
cp -c "$mlx"/lib/{libmlx.dylib,libjaccl.dylib} "$contents/Frameworks/"
# MLX looks beside its dynamic library. Keep the Metal data in signed resources.
cp -c "$mlx/lib/mlx.metallib" "$contents/Resources/"
ln -sfn ../Resources/mlx.metallib "$contents/Frameworks/mlx.metallib"
clang++ -O3 -std=c++20 -mmacosx-version-min=26.2 -I"$mlx/include" -L"$mlx/lib" \
    -Wl,-rpath,@executable_path/../Frameworks -lmlx Engine/*.cpp -o "$contents/MacOS/lipread"
cp Resources/SilentPrompt.icon/Assets/LipMark.svg "$contents/Resources/"
# actool can reuse its working directory across builds in different worktrees.
xcrun actool "$PWD/Resources/SilentPrompt.icon" --compile "$PWD/$contents/Resources" \
    --platform macosx --target-device mac --minimum-deployment-target 26.2 \
    --app-icon SilentPrompt --output-partial-info-plist "$PWD/.build/Icon.plist" \
    --output-format human-readable-text --warnings --notices
for asset in "$contents"/Resources/{Assets.car,SilentPrompt.icns}; do
    [[ -s "$asset" ]] || { echo "Missing icon asset: $asset" >&2; exit 1; }
done

for file in "$contents"/Frameworks/*.dylib "$contents/MacOS/lipread" "$app"; do
    codesign --force --sign - "$file"
done
codesign --verify --deep --strict "$app"
echo "Built $app"
