# Landing page sync

The public site in `website/` is static HTML. Release-dependent values (version,
APK filename, SHA-256 filename, download URLs) are written into those files so
the pages stay readable without JavaScript.

`module.prop` is the source of truth. It is updated by
`tools/release/sync_version.sh` after each release-please release, and that
script also runs `tools/website/sync.sh`.

| Script | What it does |
| ------ | ------------ |
| `sync.sh` | Rewrites `website/index.html`, `website/es/index.html`, `website/donate/index.html`, `website/es/donate/index.html`, `website/llms.txt` and `website/sitemap.xml` to the version in `module.prop`. |
| `check.sh` | Fails if those files still name another version, if the prototype limits on the page have been removed, or if the donation pages or `FUNDING.yml` no longer name the public donate URL and address. |

GitHub Pages runs `sync.sh` again at deploy time, so the live site cannot stay
on an old version even if a commit missed the rewrite. Pull requests that touch
the site or the version files run `check.sh`.

A release-please PR updates `.release-please-manifest.json` and `CHANGELOG.md`
only. `module.prop` and `website/` still name the current release, so
`check.sh` succeeds against `module.prop`. The landing is rewritten after the
GitHub Release exists, and Pages deploys only after the APK is attached.

Do not put a historical Custos version (`v1.6.0`, and so on) on the landing
page. The sync treats every `vX.Y.Z` there as the current release.
