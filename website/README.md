# Spirit OS website

Home page (features, community & docs, download) and the documentation of
Spirit OS. Laravel 13, plain Blade, CSS and JavaScript in `public/` (no build
step, no database needed for visitors).

| Where | What |
|---|---|
| `resources/docs/NN-slug.md` | Documentation pages. `NN` is the order; front matter holds `title` and `section`. |
| `resources/views/home.blade.php` | Home page |
| `resources/views/docs.blade.php` | Documentation layout |
| `public/css/site.css`, `public/js/site.js` | Theme and behaviour |
| `config/spirit.php` | Version, editions, sizes, checksums, download source, community links |

## Run locally

```bash
composer install
cp .env.example .env && php artisan key:generate
php artisan serve
php artisan test
```

## A new release

After building new ISOs, set in the environment (or `.env`):
`SPIRIT_VERSION`, `SPIRIT_BASE`, and per edition `SPIRIT_<AMD|NVIDIA>_SIZE`
(bytes) and `SPIRIT_<AMD|NVIDIA>_SHA256` (from `output/iso/*.sha256`).
Upload the ISOs under the same file names.

## Laravel Cloud

1. Create an application from the repository holding this folder (Laravel
   Cloud deploys from GitHub, GitLab or Bitbucket; a private repository is fine).
   If the repository is the whole Spirit OS project, set the app's root to `website/`.
2. Build command: `composer install --no-dev --optimize-autoloader`. No `npm` step.
3. Create an **object storage bucket**, attach it to the environment as a disk
   (for example `isos`), and upload `SpiritOS-amd.iso` and `SpiritOS-nvidia.iso`.
4. Environment variables: `SPIRIT_DOWNLOAD_DISK=isos` plus the release values
   above. Alternatively set `SPIRIT_AMD_URL` / `SPIRIT_NVIDIA_URL` to direct links.
5. Until a download source is set, the buttons show "Coming soon".

`/download/{amd|nvidia}` redirects to a link to the file in the bucket, valid
for `SPIRIT_DOWNLOAD_LINK_HOURS` (12 by default).
