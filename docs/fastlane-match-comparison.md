# match vs fastlane match

What differs between this tool and [fastlane match](https://docs.fastlane.tools/actions/match/), and
what alignment would take. fastlane facts come from its source on `master`
(`match/lib/match/{runner,encryption,storage,generator,utils}.rb`, `fastlane_core/provisioning_profile.rb`).

## In one sentence

fastlane match is a **sync** tool (create/renew in the Developer Portal, store encrypted, install);
this `match` is an **install-only** tool (fetch existing files, decrypt, install). Today it is equal
to `fastlane match --readonly` in intent, but it cannot read a bucket written by fastlane.

## Step by step

| # | fastlane `match <type>` | this `match install remote-storage` | Status |
|---|---|---|---|
| 1 | Download the storage (git clone, or S3 objects under `<prefix><team_id>/`) into a temp dir | List the **whole** bucket, filter keys by regex, download matches | Different (`--team-id` limits matches to keys under a `<team_id>/` folder) |
| 2 | Decrypt every `*.{cer,p12,mobileprovision,provisionprofile}`; wrong password = abort | Decrypt each downloaded file; a failing decrypt is **logged and ignored** | Gap — install continues with ciphertext |
| 3 | Log in to the portal (API key), check app IDs exist (skipped with `readonly`) | — | Missing |
| 4 | Find the cert for `type`; missing → create it (or fail in `readonly`); expired → fail or renew (`renew_expired_certs`) | Take whatever cert files match the regex; no validity check | Missing creation/expiry check |
| 5 | Import cert + key in the keychain unless already installed | Delete-then-import `.cer` then `.p12` with `P12_PASSWORD`, then set partition list | Equivalent (more keychain handling here) |
| 6 | For each app identifier: find `profiles/<type>/<Prefix>_<bundle>[_platform].<ext>`; missing / `force` / new devices → regenerate via portal | Take files matching `<Type>/<bundle>/` | Missing regeneration, different naming |
| 7 | Check the profile still exists in the portal; deleted → drop and regenerate | — | Missing |
| 8 | Install profile to `~/Library/Developer/Xcode/UserData/Provisioning Profiles/<UUID>.<ext>` | Same folder, keeps the bucket file name | Different file name |
| 9 | Export `sigh_<bundle>_<type>[_platform]` (UUID), `…_team-id`, `…_profile-name`, `…_profile-path`, `…_certificate-name` | Prints a report | Missing |
| 10 | If anything changed: encrypt and push (git commit/push, S3 upload) | `match push` uploads one file **unencrypted** | Missing |

## Concept mapping

| Concept | fastlane | this tool |
|---|---|---|
| Storage | `git`, `s3`, `google_cloud`, `gitlab_secure_files` | `remote-storage` (S3), `apple-developer-api` (direct ASC export) |
| Types | `appstore`, `adhoc`, `development`, `enterprise`, `developer_id`, `mac_installer_distribution`, `developer_id_installer` | `AppStore`, `Development`, `Notary` |
| Platforms | `ios`, `tvos`, `macos`, `catalyst` | `iOS`, `iPadOS`, `tvOS`, `watchOS`, `visionOS`, `macOS`, `macCatalyst` |
| Cert folders | `certs/distribution` (appstore + adhoc), `certs/development`, `certs/enterprise`, `certs/developer_id_application`, `certs/developer_id_installer`, `certs/mac_installer_distribution` | Regex on several Apple cert-type names; `optimized` adds a `certs/<Type>/` level |
| Cert files | `<certificate-id>.cer` + `<certificate-id>.p12` | `<cert-type>.cer/.p12` (`optimized`) or any name |
| Profile folders | `profiles/appstore`, `profiles/adhoc`, `profiles/development`, `profiles/enterprise`, `profiles/developer_id` | `<Type>/<bundle-id>/` (`default`/`optimized`), `profiles/<Type>/` (`fastlane`) |
| Profile files | `AppStore_<bundle>.mobileprovision`, `AdHoc_…`, `Development_…`, `InHouse_…`, `Direct_…`; `_tvos`/`_catalyst` suffix; `.provisionprofile` for macOS/Catalyst | Any name |
| Encryption | **v2** (written by default): `match_encrypted_v2__` + AES-256-GCM, PBKDF2-HMAC-SHA256 10 000 it., base64. **v1** (read fallback): OpenSSL `Salted__` AES-256-CBC, EVP_BytesToKey MD5 (then SHA256), base64 | OpenSSL AES-256-CBC **with `-pbkdf2 -md md5`** (PBKDF2-HMAC-MD5, 10 000 it.), base64 |
| Encrypted backends | `git`, `s3` (unless `s3_skip_encryption`); GCS and GitLab are not encrypted | S3 always; ASC export is plain |
| Password | `MATCH_PASSWORD` | `ENCRYPTION_SECRET` |
| `.p12` password | none (key stored unprotected inside the encrypted file) | `P12_PASSWORD` required |
| Modes | `readonly`, `force`, `force_for_new_devices`, `include_all_certificates`, `renew_expired_certs`, `additional_cert_types`, `skip_provisioning_profiles` | `--dry-run` only |
| Other actions | `match nuke`, `match import`, `match change_password`, `match decrypt/encrypt`, `match init` (Matchfile) | `delete-profiles`, `keychain *`, `encrypt`, `decrypt`, `push` |
| Config file | `Matchfile` | flags + env vars only |

## Blocking incompatibilities

These stop a bucket written by fastlane from being used by this tool (and vice versa):

1. **Encryption format.** `-pbkdf2 -md md5` is neither fastlane v1 (EVP_BytesToKey, 1 iteration)
   nor v2 (AES-GCM with the `match_encrypted_v2__` prefix). fastlane files fail to decrypt, and
   because step 2 swallows the error, the ciphertext is then imported as if it were a certificate.
2. **`--system-type fastlane` profile regex** looks for `profiles/AppStore/`, `profiles/Development/`
   — fastlane folders are lower-case `appstore`, `development`. No `adhoc`, `enterprise`,
   `developer_id` mapping exists. The pattern `.*<bundle>[^/]*` also picks up
   `com.app.widget` when asked for `com.app`.
3. **`.p12` password.** fastlane `.p12` files carry no password; this tool always passes `-P
   $P12_PASSWORD` to `security import`. Needs a check with a real fastlane bucket (an empty
   `P12_PASSWORD` may work).
4. **Team scoping.** fastlane keys are `<s3_object_prefix><team_id>/certs/...`; here `--team-id`
   limits matches to keys under a `<team_id>/` folder. Without it, several teams in one bucket mix.

## Other issues found while comparing

- `match push` uploads the file **unencrypted**, and uses the absolute local path as the S3 key.
  Its help says "Install provisioning profiles and certificates" and documents the wrong default
  bucket (`ios-certificates-fastlane` vs the real `ios-certificates-profiles`).
- `--type` help lists `appstore, adhoc, enterprise or development`, but the accepted values are
  `AppStore`, `Development`, `Notary`.
- The install commands log under the `encrypt` component name.
- `EncryptionServiceDefault` breaks the repo rule "failures are always `.error` and propagate".

## Proposed alignment, in order

Each step is usable on its own; 1–3 make this tool a drop-in for `fastlane match --readonly`
against an existing fastlane S3 bucket.

1. **Read fastlane encryption.** Decrypt v2 (`match_encrypted_v2__`, AES-256-GCM, PBKDF2-SHA256)
   and v1 (`Salted__`, EVP_BytesToKey MD5→SHA256) in Swift (CryptoKit + CommonCrypto, no new
   dependency); keep the current PBKDF2-MD5 format as a third fallback for existing buckets. Make
   decrypt failures fatal. Accept `MATCH_PASSWORD` as an alias of `ENCRYPTION_SECRET`.
2. **fastlane layout as a real system type.** `--type appstore|adhoc|development|enterprise|developer_id|…`
   mapped to fastlane cert/profile folders, exact `<Prefix>_<bundle>[_platform].<ext>` file names,
   `<team_id>/` prefix, empty `.p12` password allowed.
3. **Install like fastlane.** Profile file named `<UUID>.<ext>`; export the `sigh_*` environment
   variables (printed as `export` lines or written to `$GITHUB_ENV`/a dotenv file, since a child
   process cannot set its parent's environment).
4. **Write path.** `match push`/`match import` encrypting in fastlane v2 format under the fastlane
   layout, so buckets stay readable by both tools.
5. **Sync mode (optional, large).** Use `apple-developer-api` to create missing certificates and
   (re)generate profiles (`force`, `force_for_new_devices`), then upload — i.e. non-readonly fastlane
   match. Plus `nuke`. Only worth it if fastlane is to be removed from the pipeline entirely.
