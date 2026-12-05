# Sveltia CMS 5 migration

Integration **0.4.0** changes the default from Sveltia CMS **0.269.2** to
**5.0.4** initially (the workspace now locks **5.0.6**). Astro's peer range is unchanged. Sveltia skipped versions 1 through 4.
The [5.0 release notes](https://github.com/sveltia/sveltia-cms/releases/tag/v5.0.0)
and [upstream migration guide](https://sveltiacms.app/docs/migration/earlier-versions)
list the removed settings. Replace them in the Astro integration's `config`
before upgrading: they prevent the Sveltia 5 admin from loading, even if Astro
builds successfully.

| Removed setting                                       | Replacement                                                                           |
| ----------------------------------------------------- | ------------------------------------------------------------------------------------- |
| Backend `automatic_deployments`                       | `skip_ci` with the opposite boolean                                                   |
| i18n `save_all_locales`                               | `initial_locales: all` for the old `false`; omit `initial_locales` for the old `true` |
| i18n `omit_default_locale_from_filename`              | `omit_default_locale_from_file_path`                                                  |
| i18n `multiple_folders_i18n_root`                     | `multiple_root_folders`; the file layout does not change                              |
| `{{fields._slug}}` and `{{fields._slug \| localize}}` | `slug: { editable: true }` and `slug: { editable: true, i18n: true }`, respectively   |
| Collection `slug_length`                              | `maxlength` under the global `slug` options                                           |
| Collection `yaml_quote: true`                         | `quote: double` under the global `output.yaml` options                                |

Moving `slug_length` and `yaml_quote` to global settings can affect other
collections. The [example config](../example/astro.config.mjs) shows the
replacement `output: { yaml: { quote: "double" } }`. The i18n replacements
configure the CMS editor; they do not add localized layout support to
`sveltiaLoader`. The upgrade does not rewrite existing source files. See the
[compatibility matrix](compatibility.md) for loader-supported storage.

Sveltia 5 still exports `CmsConfig` and the named `init({ config })` function
from `@sveltia/cms`. Its npm module does not initialize automatically. The
integration keeps explicit initialization with the injected config and
`load_config_file: false`. The browser gate checks that the admin does not
request a separate config file.

## Browser gate

Linux CI uses an Ubuntu runner with Node **22.23.4**, `npm`, and Vite+ (`vp`,
with pnpm **12.21.0** from the workspace). No Git provider token, OAuth app,
media key, or configured remote repository is needed.

```sh
vp install --frozen-lockfile
vp run build
vp pm pack --out "$RUNNER_TEMP/astro-loader-sveltia-cms.tgz"
bash scripts/check-cms-browser.sh --archive "$RUNNER_TEMP/astro-loader-sveltia-cms.tgz" --install-browser
```

`--install-browser` runs `playwright install --with-deps chromium` from the
pinned `@playwright/test@1.65.0` installed in a temporary npm prefix. The
installer needs public registry/browser downloads and may use `sudo` for
Ubuntu system packages. For local runs with the matching Chromium and libraries
already installed, omit `--install-browser`. With no package selection flag,
the gate uses the workspace's built `dist/`. That mode and `--archive` both use
the frozen workspace's Sveltia and Astro dependencies.

For an isolated trial, `--candidate VERSION` copies the workspace metadata and
source, selects the exact version in the temporary manifest, and installs,
builds, and packs it before running the same browser gate. It does not change
the checkout's manifest or lockfile.

```sh
bash scripts/check-cms-browser.sh --candidate 5.5.0 --install-browser
```

The scheduled compatibility probe also runs `--published`. After a frozen
workspace install, it installs the integration from npm's `latest` tag in a
fresh project with the workspace's exact Astro version. npm resolves the
published Sveltia range independently of the workspace lockfile. This check can
find regressions that reach fresh installs without a new integration release.

`CMS_BROWSER_KEEP_TMP=1` retains the temporary workspace for diagnosis.
`CMS_BROWSER_FIXTURE_DIR` optionally records the initial JSON save and the final
Markdown bundle and image as exact bytes. The compatibility workflow uploads these saved bytes as `cms-fixtures`.
The packed consumer check replays the versioned captures in `fixtures/`,
including the original 0.269.2 files. Browser requests outside the loopback
preview origin are blocked.

## Verified coverage

The December 3, 2026 [PR CI run](https://github.com/joknoll/astro-loader-sveltia-cms/actions/runs/47058562169) passed the Chromium round trip with the locked **5.0.6**. Firefox and WebKit results for 5.0.6 and the exact 5.5.0 candidate must be verified separately.

The isolated **5.0.4** trial passed in Chromium, Firefox and WebKit on Ubuntu
with Astro **7.4.13** and Node **22.23.4**. The same round trip previously passed
in Chromium on **0.269.2** and **5.0.3**. The versioned captures of the JSON
entry, Markdown bundle and PNG were byte-identical across all three versions.

The round trip verifies:

- The built admin route loads under a non-root base path and the real `test-repo`
  backend opens without credentials.
- An entry with an inferred JSON format is created, read after a CMS reload,
  updated, renamed through the Slug panel, and deleted in the editor. The old
  paths disappear from the test repository. Astro renders the saved text and
  new ID, then drops the deleted entry on a rebuild of the same site.
- The editor uploads a PNG into a `{{slug}}/index` Markdown page bundle. The
  backend stores the original image bytes next to the Markdown and writes a
  relative image reference, quoted by the migrated `output.yaml.quote` setting.
  Astro renders the Markdown body and Chromium loads
  the resized image from the build's asset path.

`test-repo` saves to Chromium's origin-private filesystem (OPFS), not the host
checkout. The check reads the saved bytes from OPFS without reserializing and
copies them into the disposable Astro site before each build. It does not
simulate a Git commit or delete, use a mocked CMS backend, or verify live Git
provider authentication or Git writes, editorial workflow, localization, or
every widget and format.

The separate [compatibility workflow](../.github/workflows/compatibility.yml) probes
Playwright Firefox and WebKit on Ubuntu. WebKit uses a disposable persistent
profile for origin-private file storage. These probes are separate from the
required Chromium check. The scheduled
Chromium provider probes check the token sign-in UI for GitHub, GitLab, Gitea,
and Forgejo with network access blocked; they never enter a token, authenticate,
or issue a Git write. Live provider compatibility requires a separately
authorized disposable repository.
