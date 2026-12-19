#!/bin/sh
set -eu
plugin=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
if [ "$(uname -s)" != Darwin ]; then
    echo "Use the ChatGPT desktop app on macOS or Windows." >&2
    exit 1
fi
if [ ! -r .codex/config.toml ] || [ -r ../outside.txt ]; then
    echo "Open Decision614/Forecasting with the duke_forecasting permissions." >&2
    exit 1
fi
for r in /Library/Frameworks/R.framework/Resources/bin/Rscript Rscript; do
    if command -v "$r" >/dev/null 2>&1 && "$r" --vanilla -e 'quit(status=if (getRversion() >= "4.6.0" && getRversion() < "4.7.0" && .Platform$pkgType != "source") 0L else 1L)'; then
        exec "$r" --vanilla "$plugin/setup.R" "$@"
    fi
done
case "$(uname -m)" in
    arm64) arch=arm64; platform=sonoma-arm64; digest=a678b4db1fcd71b1b1cc58edcfa4a8d36ee012a02659dde9eab9366e93571157 ;;
    x86_64) arch=x86_64; platform=big-sur-x86_64; digest=aa9b1dba09cc69710571ad93efba26a9bcb5a0098543dadc4bb8e419a423195e ;;
    *) echo "Unsupported architecture" >&2; exit 2 ;;
esac
pkg="R-4.6.2-$arch.pkg"
mkdir -p install
curl -q --fail --location --retry 2 "https://cran.r-project.org/bin/macosx/$platform/base/$pkg" -o "install/$pkg"
(cd install && echo "$digest  $pkg" | shasum -a 256 -c -)
signature=$(pkgutil --check-signature "install/$pkg")
echo "$signature" | grep -F 'Developer ID Installer: Simon Urbanek (VZLD955F6P)'
echo "Open the verified install/$pkg in Finder. Finish installing R, then run setup again."
