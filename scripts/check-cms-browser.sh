#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "$0")/.." && pwd)
project=$root
mode=workspace
archive=
candidate=
install_browser=false
engine=${CMS_BROWSER_ENGINE:-chromium}
provider=${CMS_BROWSER_PROVIDER:-}
usage() {
    printf 'Usage: bash %s [--archive package.tgz | --candidate VERSION | --published] [--install-browser]\n' "$0" >&2
    exit 2
}
while [[ $# -gt 0 ]]; do
    case "$1" in
        --archive)
            [[ $mode == workspace && $# -ge 2 ]] || usage
            mode=archive
            archive=$(realpath "$2")
            shift ;;
        --candidate)
            [[ $mode == workspace && $# -ge 2 && $2 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || usage
            mode=candidate
            candidate=$2
            shift ;;
        --published)
            [[ $mode == workspace ]] || usage
            mode=published ;;
        --install-browser) install_browser=true ;;
        *) usage ;;
    esac
    shift
done
case "$engine" in chromium|firefox|webkit) ;; *) usage ;; esac
case "$provider" in ""|github|gitlab|gitea|forgejo) ;; *) usage ;; esac
[[ -z $provider || $engine == chromium ]] || usage

scratch=$(mktemp -d "${TMPDIR:-/tmp}/sveltia-browser.XXXXXX")
cleanup() {
    if [[ ${CMS_BROWSER_KEEP_TMP:-0} == 1 ]]; then
        printf 'Kept browser workspace: %s\n' "$scratch" >&2
    else
        rm -rf -- "$scratch"
    fi
}
trap cleanup EXIT
export ASTRO_TELEMETRY_DISABLED=1

if [[ $mode == candidate ]]; then
    # Resolve the candidate against a copy of the workspace lock, not the checkout.
    project=$scratch/candidate
    mkdir -p "$project/example"
    cp -R "$root"/{package.json,pnpm-lock.yaml,pnpm-workspace.yaml,src,tsconfig.json,vite.config.ts} "$project"
    cp "$root/example/package.json" "$project/example"
    (
        cd "$project"
        node --input-type=commonjs - "$candidate" <<'JS'
const { writeFileSync } = require("node:fs");
const manifest = require("./package.json");
manifest.dependencies["@sveltia/cms"] = process.argv[2];
writeFileSync("package.json", JSON.stringify(manifest, null, 4) + "\n");
JS
        vp install --no-frozen-lockfile --prefer-offline
        vp run build
        vp pm pack --out "$scratch/candidate.tgz"
    )
    archive=$scratch/candidate.tgz
fi

site=$scratch/site
mkdir -p "$site/content/posts" "$site/content/bundles"
cp -R "$root/scripts/browser/site/." "$site"
printf '{"type":"module"}\n' > "$site/package.json"

if [[ ! -f $project/node_modules/astro/package.json ]]; then
    printf '%s\n' 'Run vp install --frozen-lockfile first.' >&2
    exit 1
fi
astro=$(node -p 'require(process.argv[1]).version' "$project/node_modules/astro/package.json")

if [[ $mode == published ]]; then
    # Keep Astro fixed. Let npm resolve the release and its Sveltia dependency
    # as it would for a new consumer, not from the workspace lockfile.
    (
        cd "$site"
        npm install --registry=https://registry.npmjs.org/ --prefer-online --engine-strict \
            --package-lock --no-audit --no-fund astro-loader-sveltia-cms@latest "astro@$astro"
        node --input-type=commonjs - <<'JS'
const { packages } = require("./package-lock.json");
const path = "node_modules/astro-loader-sveltia-cms";
const integration = packages[path];
const cms = packages[`${path}/node_modules/@sveltia/cms`] ?? packages["node_modules/@sveltia/cms"];
console.log(`npm resolution: integration ${integration.version}, Sveltia ${cms.version} (${integration.dependencies["@sveltia/cms"]})`);
JS
    )
else
    if [[ ( -z $archive && ! -f $project/dist/admin.astro ) || ! -d $project/node_modules/@sveltia/cms ]]; then
        printf '%s\n' 'Run vp install --frozen-lockfile and vp run build first.' >&2
        exit 1
    fi
    version=$(node -p 'require(process.argv[1]).version' "$project/node_modules/@sveltia/cms/package.json")
    if [[ $mode == candidate && $version != "$candidate" ]]; then
        printf 'Expected Sveltia %s, got %s\n' "$candidate" "$version" >&2
        exit 1
    fi
    printf 'Selected Sveltia %s\n' "$version"

    package=$site/node_modules/astro-loader-sveltia-cms
    mkdir -p "$package"
    if [[ -n $archive ]]; then
        tar -xzf "$archive" --strip-components=1 -C "$package"
    else
        cp -R "$project"/{dist,package.json} "$package"
    fi
    # Astro resolves scripts in the injected component relative to the site root.
    ln -s "$project/node_modules" "$package/node_modules"
    ln -s "$project/node_modules/astro" "$site/node_modules/astro"
fi
printf 'CMS browser gate (%s): Astro %s, %s, %s\n' "$mode" "$astro" "$engine" "${provider:-test-repo}"

browser_tools=$scratch/tools
npm install --prefix "$browser_tools" --no-save --no-package-lock --prefer-offline --ignore-scripts @playwright/test@1.65.0
if "$install_browser"; then
    "$browser_tools/node_modules/.bin/playwright" install --with-deps "$engine"
fi
check=check.mjs
if [[ -n $provider ]]; then
    check=check-provider.mjs
fi
cp "$root/scripts/browser/$check" "$browser_tools"
node "$browser_tools/$check" "$site"
